import AppKit
import SchnipselCore

/// macOS meldet Änderungen der Zwischenablage nicht, also wird `changeCount` abgefragt.
/// Das ist nur ein Zahlenvergleich; der Inhalt wird erst bei einer Änderung gelesen.
@MainActor
final class ClipboardMonitor {
    let pasteboard: NSPasteboard
    var onCapture: ((ClipItem, Data?, Data?) -> Void)?
    /// Passwörter übernehmen (Einstellung, standardmäßig aus).
    var allowsSecrets: () -> Bool = { false }

    private(set) var isPaused = false
    private var lastChangeCount: Int
    private var timer: Timer?
    private let worker = DispatchQueue(label: "schnipsel.capture", qos: .userInitiated)
    private var activity: NSObjectProtocol?

    init(pasteboard: NSPasteboard) {
        self.pasteboard = pasteboard
        // Beim Start auch den aktuellen Inhalt übernehmen.
        lastChangeCount = pasteboard.changeCount - 1
    }

    func start() {
        // Ohne das drosselt App Nap den Timer und Kopiertes ginge verloren.
        activity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep, reason: "Zwischenablage beobachten")

        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.stopTimer() }
        }
        workspace.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.startTimer() }
        }
        startTimer()
    }

    func setPaused(_ paused: Bool) {
        isPaused = paused
        // Was während der Pause kopiert wurde, bleibt unberücksichtigt.
        lastChangeCount = pasteboard.changeCount
    }

    /// Eigene Schreibvorgänge sollen nicht als neue Kopie gelten.
    func ignoreCurrentContent() {
        lastChangeCount = pasteboard.changeCount
    }

    func checkNow() {
        let count = pasteboard.changeCount
        guard count != lastChangeCount else { return }
        lastChangeCount = count
        guard !isPaused, let capture = PasteboardReader.read(pasteboard, allowsSecrets: allowsSecrets()) else { return }
        let isRemote = PasteboardReader.isRemote(pasteboard)

        let app = NSWorkspace.shared.frontmostApplication
        let name = app?.localizedName
        let bundleID = app?.bundleIdentifier
        worker.async { [weak self] in
            guard var result = capture.makeItem() else { return }
            if isRemote {
                // Per Handoff: die Quell-App ist hier nicht bekannt.
                result.item.remote = true
                result.item.sourceApp = "Anderes Gerät"
            } else {
                result.item.sourceApp = name
                result.item.sourceBundleID = bundleID
            }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.onCapture?(result.item, result.blob, result.formatting) }
            }
        }
    }

    private func startTimer() {
        stopTimer()
        let timer = Timer(timeInterval: 0.4, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkNow() }
        }
        timer.tolerance = 0.15
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
}
