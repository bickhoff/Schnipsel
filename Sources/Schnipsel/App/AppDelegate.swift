import AppKit
import Carbon.HIToolbox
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
    private var usage: UsageStore!
    private let statusModel = StatusIconModel()
    private var expiryWork: DispatchWorkItem?
    private var dashboardWindow: NSWindow?
    private var libraryWindow: NSWindow?
    private var library: ScreenshotLibrary!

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
        usage = UsageStore(directory: directory, seed: store.items)
        usage.isEnabled = preferences.tracksUsage
        library = ScreenshotLibrary(directory: directory)

        let pasteboard: NSPasteboard = if let testPasteboard {
            NSPasteboard(name: .init(testPasteboard))
        } else if isDemo {
            NSPasteboard(name: .init("app.schnipsel.demo"))
        } else {
            .general
        }
        monitor = ClipboardMonitor(pasteboard: pasteboard)
        monitor.allowsSecrets = { [weak self] in self?.preferences.capturesPasswords ?? false }
        monitor.onCapture = { [weak self] item, blob, formatting in
            self?.capture(item, blob: blob, formatting: formatting)
        }

        // Für „Vom iPhone importieren“: Schnipsel nimmt Bilder und PDFs über die Dienste an.
        NSApp.registerServicesMenuSendTypes([], returnTypes: [.png, .tiff, .pdf, .init("public.jpeg"), .init("public.heic")])
        panel = PanelController(store: store, preferences: preferences, monitor: monitor)
        panel.openSettings = { [weak self] in self?.showSettings() }
        panel.usage = usage
        panel.camera.onImport = { [weak self] pages in self?.importDocument(pages) }
        preferences.onTracksUsageChange = { [weak self] in self?.usage.isEnabled = $0 }

        preferences.onRecognizesTextChange = { [weak self] enabled in
            if enabled { self?.recognizeMissingText() }
        }
        preferences.onImportsScreenshotsChange = { [weak self] enabled in
            enabled ? self?.screenshots.start() : self?.screenshots.stop()
        }
        screenshots.onScreenshot = { [weak self] url in
            self?.importScreenshot(at: url)
            self?.library.add(url)
        }
        screenshots.onAccessChange = { [weak self] allowed in self?.preferences.screenshotAccessDenied = !allowed }
        preferences.onPersistsChange = { [weak self] in self?.store.setPersists($0) }
        preferences.onHotKeyChange = { [weak self] in self?.registerHotKey() }
        hotKey.onPress = { [weak self] in self?.panel.hotKeyPressed() }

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
        scheduleExpiry()

        // Eine Menüleisten-App ist sonst unsichtbar: beim ersten Start die Einstellungen zeigen.
        if !isSandboxed, !defaults.bool(forKey: "welcomed") {
            defaults.set(true, forKey: "welcomed")
            showSettings()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.flush()
        usage.flush()
        library.flush()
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
        statusModel.isRecognizing = true
        recognitionQueue.async { [weak self] in
            let text = imageData.map(TextRecognizer.recognize(imageData:)) ?? url.map(TextRecognizer.recognize(imageAt:)) ?? ""
            DispatchQueue.main.async {
                self?.store.setOCRText(text, fingerprint: fingerprint)
                self?.store.setRecognizing(fingerprint, false)
                self?.statusModel.isRecognizing = !(self?.store.recognizing.isEmpty ?? true)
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
                    self?.preferences.screenshotAccessDenied = true
                }
                return
            }
            guard data.count <= 60_000_000, var result = Capture.image(data).makeItem() else { return }
            result.item.sourceApp = SourceName.screenshot
            result.item.sourceBundleID = "com.apple.screenshot.launcher"
            DispatchQueue.main.async {
                guard let self else { return }
                self.preferences.screenshotAccessDenied = false
                withAnimation(.smooth(duration: 0.3)) {
                    self.store.add(result.item, blob: result.blob)
                }
                self.recognizeText(in: result.item, imageData: result.blob)
            }
        }
    }

    /// Ein neuer Eintrag aus der Zwischenablage.
    private func capture(_ item: ClipItem, blob: Data?, formatting: Data?) {
        var item = item
        var blob = blob
        if item.isSecret {
            // Das Passwort kommt in den Schlüsselbund, nie in den Verlauf.
            if let blob { SecretStore.save(String(decoding: blob, as: UTF8.self), for: item.fingerprint) }
            blob = nil
        } else if item.kind == .text, let code = OneTimeCode.detect(in: item.text) {
            item.oneTimeCode = code
            if preferences.expiresCodes { item.expiresAt = Date().addingTimeInterval(120) }
        }
        withAnimation(.smooth(duration: 0.3)) {
            store.add(item, blob: blob, formatting: formatting)
        }
        usage.logCopy(item)
        statusModel.captures += 1
        if item.expiresAt != nil { scheduleExpiry() }
        recognizeText(in: item, imageData: blob)
    }

    /// Entfernt verfallene Einmalcodes und plant den nächsten Termin.
    private func scheduleExpiry() {
        expiryWork?.cancel()
        guard let next = store.removeExpired() else { return }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                withAnimation(.smooth(duration: 0.3)) { self?.scheduleExpiry() }
            }
        }
        expiryWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0.5, next.timeIntervalSinceNow + 0.2), execute: work)
    }

    /// iPhone-Kamera: Seiten erkennen, Bild und Text in den Verlauf.
    private func importDocument(_ pages: [Data]) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let texts = pages.map(TextRecognizer.recognize(imageData:))
            guard var image = Capture.image(pages[0]).makeItem() else { return }
            image.item.sourceApp = SourceName.camera
            image.item.remote = true
            image.item.ocrText = texts[0]
            let fullText = texts.filter { !$0.isEmpty }.joined(separator: "\n\n")
            DispatchQueue.main.async {
                guard let self else { return }
                withAnimation(.smooth(duration: 0.3)) {
                    self.store.add(image.item, blob: image.blob)
                }
                var selected = image.item.id
                if !fullText.isEmpty {
                    var text = ClipItem.text(fullText)
                    text.sourceApp = SourceName.camera
                    text.remote = true
                    withAnimation(.smooth(duration: 0.3)) { self.store.add(text, blob: text.blobName == nil ? nil : Data(fullText.utf8)) }
                    selected = text.id
                }
                self.statusModel.captures += 1
                self.panel.didImportDocument(selecting: selected)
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
        // Lebendiges Symbol: hüpft beim Kopieren, Punkt während der Texterkennung.
        if let button = statusItem.button {
            let icon = PassthroughHostingView(rootView: StatusIconView(model: statusModel))
            icon.frame = button.bounds
            icon.autoresizingMask = [.width, .height]
            button.addSubview(icon)
            button.setAccessibilityLabel("Schnipsel")
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        add(String(localized: "Verlauf zeigen    \(preferences.hotKey.display)"), #selector(showPanel), to: menu)
        menu.addItem(.separator())
        add(String(localized: "Bildschirmfotos …"), #selector(showLibrary), to: menu)
        add(String(localized: "Mit iPhone scannen …"), #selector(scanWithPhone), to: menu)
        add(String(localized: "Rückblick …"), #selector(showDashboard), to: menu)
        menu.addItem(.separator())
        add(String(localized: "Aufzeichnung pausieren"), #selector(togglePause), to: menu).state = monitor.isPaused ? .on : .off
        add(String(localized: "Verlauf löschen"), #selector(clearHistory), to: menu)
        menu.addItem(.separator())
        add(String(localized: "Einstellungen …"), #selector(showSettings), to: menu, key: ",")
        add(String(localized: "Schnipsel beenden"), #selector(NSApplication.terminate(_:)), to: menu, key: "q").target = NSApp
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
        appMenu.addItem(withTitle: String(localized: "Schnipsel beenden"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let editMenu = NSMenu(title: String(localized: "Bearbeiten"))
        editMenu.addItem(withTitle: String(localized: "Kopieren"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: String(localized: "Einsetzen"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: String(localized: "Alles auswählen"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let windowMenu = NSMenu(title: String(localized: "Fenster"))
        windowMenu.addItem(withTitle: String(localized: "Schließen"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenu.addItem(withTitle: String(localized: "Minimieren"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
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
        statusModel.isPaused = monitor.isPaused
    }

    @objc private func clearHistory() {
        store.clear()
    }

    @objc private func scanWithPhone() {
        panel.open()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.panel.startCameraImport()
        }
    }

    @objc func showDashboard() {
        if dashboardWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: DashboardView(usage: usage)))
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            window.titlebarAppearsTransparent = true
            window.title = String(localized: "Rückblick")
            window.isReleasedWhenClosed = false
            window.setContentSize(NSSize(width: 860, height: 760))
            window.center()
            dashboardWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        dashboardWindow?.makeKeyAndOrderFront(nil)
    }

    /// Leertaste, Esc und Pfeile im Bildschirmfoto-Fenster.
    private func handleLibraryKey(_ code: Int) -> Bool {
        switch code {
        case kVK_Space where library.selection != nil || library.previewPath != nil:
            withAnimation(.smooth(duration: 0.25)) { library.togglePreview() }
        case kVK_Escape where library.previewPath != nil:
            withAnimation(.smooth(duration: 0.25)) { library.previewPath = nil }
        case kVK_LeftArrow where library.previewPath != nil:
            library.stepPreview(-1)
        case kVK_RightArrow where library.previewPath != nil:
            library.stepPreview(1)
        default:
            return false
        }
        return true
    }

    @objc func showLibrary() {
        if libraryWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: LibraryView(library: library)))
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            window.title = String(localized: "Bildschirmfotos")
            window.isReleasedWhenClosed = false
            window.setContentSize(NSSize(width: 1120, height: 760))
            window.center()
            libraryWindow = window
            // Leertaste wie im Finder: große Vorschau; ← → blättern, Esc schließt.
            NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self, weak window] event in
                let code = Int(event.keyCode)
                let plain = event.modifierFlags.intersection([.command, .option, .control]).isEmpty
                let isOurs = event.window === window && window != nil
                let handled = MainActor.assumeIsolated { () -> Bool in
                    guard let self, let window, isOurs, plain, !(window.firstResponder is NSText) else { return false }
                    return self.handleLibraryKey(code)
                }
                return handled ? nil : event
            }
            NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self, weak window] event in
                MainActor.assumeIsolated {
                    if let window, event.window === window { self?.library.holdAnalysis() }
                }
                return event
            }
        }
        library.refresh()
        NSApp.activate(ignoringOtherApps: true)
        libraryWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func showSettings() {
        if settingsWindow == nil {
            let view = SettingsView(preferences: preferences, store: store,
                                    openDashboard: { [weak self] in self?.showDashboard() },
                                    openLibrary: { [weak self] in self?.showLibrary() },
                                    resetUsage: { [weak self] in self?.usage.reset() }) { [weak self] recording in
                recording ? self?.hotKey.unregister() : self?.registerHotKey()
            }
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.title = String(localized: "Schnipsel – Einstellungen")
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
        for item in store.items { store.remove(id: item.id) } // auch Angeheftetes aus früheren Läufen
        preferences.visibleRows = 6
        let receipt = Snapshot.receiptImage()
        // Beispiele in der Sprache der Oberfläche, damit Bildschirmfotos für die README stimmig sind.
        let de = AppLanguage.isGerman
        let notes = de ? "Notizen" : "Notes"
        let preview = de ? "Vorschau" : "Preview"
        let samples: [(ClipItem, String, String, TimeInterval)] = [
            (.text(de ? "Treffen wir uns Donnerstag um 14 Uhr? Ich bringe die Entwürfe mit."
                      : "Shall we meet on Thursday at 2 pm? I’ll bring the drafts."), "Mail", "com.apple.mail", 4),
            (.image(png: receipt, width: 900, height: 360), preview, "com.apple.Preview", 60),
            (.text("https://developer.apple.com/design/human-interface-guidelines"), "Safari", "com.apple.Safari", 130),
            (.text("func greet(name: String) -> String {\n    return \"\(de ? "Hallo" : "Hello"), \\(name)!\"\n}"), "Terminal", "com.apple.Terminal", 620),
            (.text("#FF9F0A"), preview, "com.apple.Preview", 1900),
            (.files(["/System/Applications/Calculator.app"]), "Finder", "com.apple.finder", 4000),
            (.text(de ? "Einkaufsliste: Hafermilch, Zitronen, Basilikum, gutes Brot"
                      : "Shopping list: oat milk, lemons, basil, good bread"), notes, "com.apple.Notes", 9000),
            (.text(de ? "Die Präsentation liegt im geteilten Ordner unter Projekte/2026/Kickoff."
                      : "The presentation is in the shared folder under Projects/2026/Kickoff."), "Mail", "com.apple.mail", 20000),
            (.text("ssh deploy@staging.example.com -p 2222"), "Terminal", "com.apple.Terminal", 40000),
            (.text(Snapshot.demoAddress), notes, "com.apple.Notes", 90000),
            (.text(de ? "Danke für das schnelle Feedback, ich passe die Rechnung morgen an."
                      : "Thanks for the quick feedback, I’ll update the invoice tomorrow."), "Mail", "com.apple.mail", 120000),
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
        if let address = store.items.first(where: { $0.text == Snapshot.demoAddress }) {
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
