import AppKit
import SchnipselCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let isDemo = CommandLine.arguments.contains("--demo") || CommandLine.arguments.contains("--snapshot")
    /// Für Tests: eigene Zwischenablage und eigener Datenordner statt der echten.
    private let testPasteboard = ProcessInfo.processInfo.environment["SCHNIPSEL_PASTEBOARD"]
    private let testDirectory = ProcessInfo.processInfo.environment["SCHNIPSEL_DATA_DIR"]

    private var preferences: Preferences!
    private var store: HistoryStore!
    private var monitor: ClipboardMonitor!
    private var panel: PanelController!
    private let hotKey = HotKey()
    private var statusItem: NSStatusItem!
    private var settingsWindow: NSWindow?
    private let recognitionQueue = DispatchQueue(label: "schnipsel.ocr", qos: .utility)
    private let screenshots = ScreenshotWatcher()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let isSandboxed = isDemo || testPasteboard != nil || testDirectory != nil

        let defaults = isSandboxed ? UserDefaults(suiteName: "app.schnipsel.mac.test")! : .standard
        if isSandboxed { defaults.removePersistentDomain(forName: "app.schnipsel.mac.test") }
        preferences = Preferences(defaults: defaults)

        let directory: URL = if let testDirectory {
            URL(fileURLWithPath: testDirectory)
        } else if isDemo {
            FileManager.default.temporaryDirectory.appendingPathComponent("schnipsel-demo")
        } else {
            FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Schnipsel")
        }
        store = HistoryStore(storage: HistoryStorage(directory: directory), persists: preferences.persists)

        let pasteboard: NSPasteboard = if let testPasteboard {
            NSPasteboard(name: .init(testPasteboard))
        } else if isDemo {
            NSPasteboard(name: .init("app.schnipsel.demo"))
        } else {
            .general
        }
        monitor = ClipboardMonitor(pasteboard: pasteboard)
        monitor.onCapture = { [weak self] item, blob, formatting in
            withAnimation(.smooth(duration: 0.3)) {
                self?.store.add(item, blob: blob, formatting: formatting)
            }
            self?.recognizeText(in: item, imageData: blob)
        }

        panel = PanelController(store: store, preferences: preferences, monitor: monitor)
        panel.openSettings = { [weak self] in self?.showSettings() }

        preferences.onRecognizesTextChange = { [weak self] enabled in
            if enabled { self?.recognizeMissingText() }
        }
        preferences.onImportsScreenshotsChange = { [weak self] enabled in
            enabled ? self?.screenshots.start() : self?.screenshots.stop()
        }
        screenshots.onScreenshot = { [weak self] url in self?.importScreenshot(at: url) }
        screenshots.onAccessChange = { [weak self] allowed in self?.preferences.screenshotAccessDenied = !allowed }
        preferences.onPersistsChange = { [weak self] in self?.store.setPersists($0) }
        preferences.onHotKeyChange = { [weak self] in self?.registerHotKey() }
        hotKey.onPress = { [weak self] in self?.panel.toggle() }

        makeMainMenu()
        makeStatusItem()

        if isDemo {
            runDemo()
            return
        }
        monitor.start()
        registerHotKey()
        recognizeMissingText()
        if preferences.importsScreenshots { screenshots.start() }

        // Eine Menüleisten-App ist sonst unsichtbar: beim ersten Start die Einstellungen zeigen.
        if !isSandboxed, !defaults.bool(forKey: "welcomed") {
            defaults.set(true, forKey: "welcomed")
            showSettings()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.flush()
    }

    /// Erneutes Öffnen aus Finder/Spotlight, falls das Menüleistensymbol hinter der Notch liegt.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return false
    }

    /// Texterkennung läuft nacheinander im Hintergrund und nur für neue Bilder.
    private func recognizeText(in item: ClipItem, imageData: Data?) {
        guard preferences.recognizesText, item.kind == .image else { return }
        let url = store.blobURL(for: item)
        let fingerprint = item.fingerprint
        store.setRecognizing(fingerprint, true)
        recognitionQueue.async { [weak self] in
            let text = imageData.map(TextRecognizer.recognize(imageData:)) ?? url.map(TextRecognizer.recognize(imageAt:)) ?? ""
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self?.store.setOCRText(text, fingerprint: fingerprint)
                    self?.store.setRecognizing(fingerprint, false)
                }
            }
        }
    }

    /// Ein neues Bildschirmfoto kommt in den Verlauf – nicht in die Zwischenablage selbst.
    private func importScreenshot(at url: URL) {
        guard preferences.importsScreenshots, !monitor.isPaused else { return }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            // Schreibtisch, Dokumente und Downloads sind geschützt: ohne Freigabe schlägt das Lesen fehl.
            guard let data = try? Data(contentsOf: url) else {
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { self?.preferences.screenshotAccessDenied = true }
                }
                return
            }
            guard data.count <= 60_000_000, var result = Capture.image(data).makeItem() else { return }
            result.item.sourceApp = "Bildschirmfoto"
            result.item.sourceBundleID = "com.apple.screenshot.launcher"
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.preferences.screenshotAccessDenied = false
                    withAnimation(.smooth(duration: 0.3)) {
                        self.store.add(result.item, blob: result.blob)
                    }
                    self.recognizeText(in: result.item, imageData: result.blob)
                }
            }
        }
    }

    private func recognizeMissingText() {
        for item in store.itemsMissingText {
            recognizeText(in: item, imageData: nil)
        }
    }

    private func registerHotKey() {
        preferences.hotKeyFailed = !hotKey.register(preferences.hotKey)
    }

    // MARK: - Menüs

    private func makeStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "list.clipboard",
                                           accessibilityDescription: "Schnipsel")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        add("Verlauf zeigen    \(preferences.hotKey.display)", #selector(showPanel), to: menu)
        menu.addItem(.separator())
        add("Aufzeichnung pausieren", #selector(togglePause), to: menu).state = monitor.isPaused ? .on : .off
        add("Verlauf löschen", #selector(clearHistory), to: menu)
        menu.addItem(.separator())
        add("Einstellungen …", #selector(showSettings), to: menu, key: ",")
        add("Schnipsel beenden", #selector(NSApplication.terminate(_:)), to: menu, key: "q").target = NSApp
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector, to menu: NSMenu, key: String = "") -> NSMenuItem {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    /// Unsichtbar, liefert aber ⌘W, ⌘Q und Co. für das Einstellungsfenster.
    private func makeMainMenu() {
        let main = NSMenu()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Schnipsel beenden", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let editMenu = NSMenu(title: "Bearbeiten")
        editMenu.addItem(withTitle: "Kopieren", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Einsetzen", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Alles auswählen", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let windowMenu = NSMenu(title: "Fenster")
        windowMenu.addItem(withTitle: "Schließen", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenu.addItem(withTitle: "Minimieren", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        for submenu in [appMenu, editMenu, windowMenu] {
            let item = NSMenuItem()
            item.submenu = submenu
            main.addItem(item)
        }
        NSApp.mainMenu = main
    }

    @objc private func showPanel() {
        panel.open()
    }

    @objc private func togglePause() {
        monitor.setPaused(!monitor.isPaused)
        statusItem.button?.appearsDisabled = monitor.isPaused
    }

    @objc private func clearHistory() {
        store.clear()
    }

    @objc private func showSettings() {
        if settingsWindow == nil {
            let view = SettingsView(preferences: preferences, store: store) { [weak self] recording in
                recording ? self?.hotKey.unregister() : self?.registerHotKey()
            }
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.title = "Schnipsel – Einstellungen"
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    // MARK: - Demo

    private func runDemo() {
        store.clear()
        preferences.visibleRows = 6
        let receipt = Snapshot.receiptImage()
        let samples: [(ClipItem, String, String, TimeInterval)] = [
            (.text("Treffen wir uns Donnerstag um 14 Uhr? Ich bringe die Entwürfe mit."), "Mail", "com.apple.mail", 4),
            (.image(png: receipt, width: 900, height: 360), "Vorschau", "com.apple.Preview", 60),
            (.text("https://developer.apple.com/design/human-interface-guidelines"), "Safari", "com.apple.Safari", 130),
            (.text("func greet(name: String) -> String {\n    return \"Hallo, \\(name)!\"\n}"), "Terminal", "com.apple.Terminal", 620),
            (.text("#FF9F0A"), "Vorschau", "com.apple.Preview", 1900),
            (.files(["/System/Applications/Calculator.app"]), "Finder", "com.apple.finder", 4000),
            (.text("Einkaufsliste: Hafermilch, Zitronen, Basilikum, gutes Brot"), "Notizen", "com.apple.Notes", 9000),
            (.text("Die Präsentation liegt im geteilten Ordner unter Projekte/2026/Kickoff."), "Mail", "com.apple.mail", 20000),
            (.text("ssh deploy@staging.example.com -p 2222"), "Terminal", "com.apple.Terminal", 40000),
            (.text("Musterstraße 12, 10115 Berlin"), "Notizen", "com.apple.Notes", 90000),
            (.text("Danke für das schnelle Feedback, ich passe die Rechnung morgen an."), "Mail", "com.apple.mail", 120000),
        ]
        for (var item, app, bundleID, age) in samples.reversed() {
            item.sourceApp = app
            item.sourceBundleID = bundleID
            item.date = Date(timeIntervalSinceNow: -age)
            store.add(item, blob: item.kind == .image ? receipt : nil)
            if item.kind == .image {
                store.setOCRText(TextRecognizer.recognize(imageData: receipt), fingerprint: item.fingerprint)
            }
        }
        if let address = store.items.first(where: { $0.text.hasPrefix("Musterstraße") }) {
            store.togglePin(id: address.id)
        }
        store.flush()
        let arguments = CommandLine.arguments
        if let index = arguments.firstIndex(of: "--snapshot"), arguments.indices.contains(index + 1) {
            Snapshot.render(store: store, to: URL(fileURLWithPath: arguments[index + 1]))
            NSApp.terminate(nil)
            return
        }
        panel.staysOpen = true
        if CommandLine.arguments.contains("--settings") {
            showSettings()
        } else {
            panel.open()
        }
    }
}
