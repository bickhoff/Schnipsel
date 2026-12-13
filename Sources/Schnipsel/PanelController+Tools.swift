import AppKit
import Carbon.HIToolbox
import SchnipselCore
import SwiftUI

/// Werkzeuge im Panel: Aktionen (⌘K), Apple Intelligence, Freistellen, QR, AirDrop,
/// Touch ID, Einfüge-Stapel und iPhone-Kamera.
extension PanelController {
    // MARK: - Schreiben

    /// Legt einen Eintrag passend in die Zwischenablage: Passwort aus dem Schlüsselbund, Einmalcode pur,
    /// mit ⌥ den erkannten Text bzw. das Rechenergebnis, sonst mit oder ohne Formatierung.
    func write(_ item: ClipItem, asText: Bool, invertFormatting: Bool) -> Bool {
        let pasteboard = monitor.pasteboard
        if item.isSecret {
            guard let secret = SecretStore.read(item.fingerprint) else { return false }
            return PasteboardWriter.writeText(secret, concealed: true, to: pasteboard)
        }
        if let code = item.oneTimeCode {
            return PasteboardWriter.writeText(code, to: pasteboard)
        }
        if asText, let text = item.recognizedText {
            return PasteboardWriter.writeText(text, to: pasteboard)
        }
        if asText, let result = item.mathResult {
            return PasteboardWriter.writeText(MathExpression.format(result), to: pasteboard)
        }
        let keepsFormatting = preferences.pastesPlainText == invertFormatting
        return PasteboardWriter.write(item, blobURL: store.blobURL(for: item),
                                      formattingURL: keepsFormatting ? store.formattingURL(for: item) : nil,
                                      to: pasteboard)
    }

    /// Fügt freien Text ein, etwa ein KI-Ergebnis.
    func pasteText(_ text: String) {
        guard PasteboardWriter.writeText(text, to: monitor.pasteboard) else { return NSSound.beep() }
        monitor.ignoreCurrentContent()
        haptic(.levelChange)
        close {
            guard Paster.isAllowed else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) { Paster.sendPasteKeystroke() }
        }
    }

    // MARK: - Touch ID

    func unlock(then action: @escaping () -> Void) {
        guard !model.unlocked else { return action() }
        isAuthenticating = true
        Authenticator.authenticate(reason: "gesperrte Einträge verwenden") { [weak self] success in
            guard let self else { return }
            self.isAuthenticating = false
            guard self.isOpen else { return }
            if !self.isKeyless { self.panel.makeKey() }
            guard success else { return NSSound.beep() }
            withAnimation(.smooth(duration: 0.3)) { self.model.unlocked = true }
            self.haptic(.generic)
            action()
        }
    }

    func toggleLock() {
        guard let item = model.selectedItem, !item.isSecret else { return }
        let change = { [weak self] in
            guard let self else { return }
            withAnimation(.smooth(duration: 0.3)) { self.store.setLocked(id: item.id, !(item.locked ?? false)) }
            self.haptic(.generic)
        }
        // Sperren geht sofort, Entsperren nur mit Touch ID.
        item.locked == true ? unlock(then: change) : change()
    }

    // MARK: - Einfüge-Stapel

    func toggleMark(_ index: Int) {
        guard model.displayed.indices.contains(index) else { return }
        let id = model.displayed[index].id
        withAnimation(.smooth(duration: 0.2)) {
            if let position = model.marked.firstIndex(of: id) {
                model.marked.remove(at: position)
            } else {
                model.marked.append(id)
            }
        }
        haptic(.alignment)
    }

    /// ⇧↓: aktuellen und nächsten Eintrag markieren (wie im Finder).
    func extendMark(by offset: Int) {
        if let item = model.selectedItem, !model.marked.contains(item.id) { toggleMark(model.selection) }
        move(by: offset)
        if let item = model.selectedItem, !model.marked.contains(item.id) { toggleMark(model.selection) }
    }

    func startStack() {
        let items = model.marked.compactMap { id in store.items.first { $0.id == id } }
        guard let first = items.first else { return }
        if items.contains(where: \.isLocked) && !model.unlocked {
            return unlock { [weak self] in self?.startStack() }
        }
        guard write(first, asText: false, invertFormatting: false) else { return NSSound.beep() }
        monitor.ignoreCurrentContent()
        usage?.logPaste(first, characters: first.characterCount)
        haptic(.levelChange)
        model.marked = []
        close { [weak self] in
            guard Paster.isAllowed else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
                Paster.sendPasteKeystroke()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    MainActor.assumeIsolated { self?.stack.start(items, near: FocusProbe.current().caret) }
                }
            }
        }
    }

    // MARK: - Aktionen (⌘K)

    func openPalette() {
        guard let item = model.selectedItem else { return }
        if item.isLocked && !model.unlocked { return unlock { [weak self] in self?.openPalette() } }
        var actions: [ClipAction] = []
        let textual = [.text, .code, .link].contains(item.kind) && !item.isSecret && item.oneTimeCode == nil
        if textual && Intelligence.isAvailable {
            actions += IntelligenceTask.allCases.map(ClipAction.intelligence)
        }
        if let result = item.mathResult {
            actions.append(.pasteResult(MathExpression.format(result)))
        }
        if textual {
            for chip in DetectedData.detect(in: store.fullText(of: item, limit: 8000)) {
                switch chip.kind {
                case .date(let date, let duration): actions.append(.calendar(date, duration, item.preview))
                case .address(let address): actions.append(.map(address))
                case .phone(let number): actions.append(.call(number))
                case .link(let url): actions.append(.open(url))
                }
            }
        }
        if item.kind == .image { actions.append(.liftSubject) }
        if !item.isSecret && item.kind != .image && item.kind != .files { actions.append(.qrCode) }
        if !item.isSecret { actions.append(.airDrop) }
        actions.append(.pin(isPinned: item.isPinned))
        if !item.isSecret { actions.append(.lock(isLocked: item.locked == true)) }
        actions.append(.delete)

        var state = PaletteState(actions: actions)
        if textual && !Intelligence.isAvailable {
            state.notice = "Apple Intelligence steht ab macOS 26 zur Verfügung, wenn es in den Systemeinstellungen eingeschaltet ist."
        }
        withAnimation(.smooth(duration: 0.24)) {
            model.previewID = nil
            model.palette = state
        }
    }

    func perform(_ action: ClipAction) {
        guard let item = model.selectedItem else { return }
        withAnimation(.smooth(duration: 0.2)) { model.palette = nil }
        switch action {
        case .intelligence(let task):
            runIntelligence(task, on: item)
        case .pasteResult(let result):
            pasteText(result)
        case .liftSubject:
            liftSubject()
        case .qrCode:
            showQRCode()
        case .airDrop:
            sendViaAirDrop()
        case .calendar(let date, let duration, let title):
            if let url = ImageTools.calendarFile(title: title, start: date, duration: duration) { openExternally(url) }
        case .map(let address):
            let query = address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            if let url = URL(string: "maps://?q=\(query)") { openExternally(url) }
        case .call(let number):
            if let url = URL(string: "tel:" + number.filter { $0.isNumber || $0 == "+" }) { openExternally(url) }
        case .open(let url):
            openExternally(url)
        case .pin:
            togglePin(item.id)
        case .lock:
            toggleLock()
        case .delete:
            delete(item.id)
        }
    }

    func openExternally(_ url: URL) {
        close { NSWorkspace.shared.open(url) }
    }

    /// Tasten, solange Palette, KI-Ergebnis oder QR-Code offen sind. `nil`: kein Overlay offen.
    func handleOverlay(_ event: NSEvent) -> Bool? {
        let code = Int(event.keyCode)
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        if var palette = model.palette {
            let count = palette.filtered.count
            switch code {
            case kVK_Escape:
                withAnimation(.smooth(duration: 0.2)) { model.palette = nil }
            case kVK_DownArrow, kVK_Tab:
                if count > 0 { palette.selection = (palette.selection + 1) % count }
            case kVK_UpArrow:
                if count > 0 { palette.selection = (palette.selection - 1 + count) % count }
            case kVK_Return, kVK_ANSI_KeypadEnter:
                if palette.filtered.indices.contains(palette.selection) { perform(palette.filtered[palette.selection]) }
                return true
            case kVK_Delete:
                if palette.query.isEmpty {
                    withAnimation(.smooth(duration: 0.2)) { model.palette = nil }
                    return true
                }
                palette.query.removeLast()
                palette.selection = 0
            default:
                guard !flags.contains(.command), !flags.contains(.control), let characters = event.characters,
                      !characters.isEmpty, characters.unicodeScalars.allSatisfy({ $0.properties.generalCategory != .control
                          && $0.properties.generalCategory != .privateUse }) else { return true }
                palette.query += characters
                palette.selection = 0
            }
            if model.palette != nil { model.palette = palette }
            haptic(.alignment)
            return true
        }

        if let ai = model.ai {
            switch code {
            case kVK_Escape:
                withAnimation(.smooth(duration: 0.24)) { model.ai = nil }
            case kVK_Return, kVK_ANSI_KeypadEnter:
                if case .done(_, let result) = ai { pasteText(result) }
            default:
                break
            }
            return true
        }

        if model.qrImage != nil {
            if code == kVK_Escape || code == kVK_Space {
                withAnimation(.smooth(duration: 0.24)) { model.qrImage = nil }
            } else if flags.contains(.command), flags.contains(.shift), event.charactersIgnoringModifiers?.lowercased() == "a" {
                sendViaAirDrop()
            }
            return true
        }
        return nil
    }

    // MARK: - Apple Intelligence

    func runIntelligence(_ task: IntelligenceTask, on item: ClipItem) {
        let text = store.fullText(of: item, limit: 80_000)
        withAnimation(.smooth(duration: 0.3)) { model.ai = .running(task) }
        Task { @MainActor [weak self] in
            let state: AIState
            do {
                state = .done(task, try await Intelligence.run(task, on: text))
            } catch {
                state = .failed(error.localizedDescription)
            }
            guard let self, self.model.ai == .running(task) else { return }
            withAnimation(.smooth(duration: 0.4)) { self.model.ai = state }
            self.haptic(.levelChange)
        }
    }

    // MARK: - Bilder, QR, AirDrop

    func liftSubject() {
        guard let item = model.selectedItem, item.kind == .image, let url = store.blobURL(for: item) else { return }
        showToast("Motiv wird freigestellt …", sticky: true)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let png = (try? Data(contentsOf: url)).flatMap(ImageTools.liftSubject(from:))
            let result = png.flatMap { Capture.image($0).makeItem() }
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self, self.isOpen else { return }
                    guard var result else { return self.showToast("Kein Motiv gefunden") }
                    result.item.sourceApp = "Freigestellt"
                    result.item.sourceBundleID = item.sourceBundleID
                    result.item.ocrText = ""
                    withAnimation(.smooth(duration: 0.3)) {
                        self.store.add(result.item, blob: result.blob)
                    }
                    self.model.toast = nil
                    guard let index = self.model.displayed.firstIndex(where: { $0.id == result.item.id }) else { return }
                    self.model.selection = index
                    self.model.liftedID = result.item.id
                    self.ensureVisible()
                    self.showPreview(of: result.item)
                    self.haptic(.levelChange)
                }
            }
        }
    }

    func showQRCode() {
        guard let item = model.selectedItem, !item.isSecret, item.kind != .image, item.kind != .files else { return }
        guard let image = ImageTools.qrCode(for: store.fullText(of: item, limit: 2_000)) else {
            return showToast("Zu lang für einen QR-Code")
        }
        withAnimation(.smooth(duration: 0.26)) {
            model.previewID = nil
            model.qrImage = image
        }
    }

    func sendViaAirDrop() {
        guard let item = model.selectedItem, !item.isSecret,
              let service = NSSharingService(named: .sendViaAirDrop) else { return }
        let items: [Any] = switch item.kind {
        case .image: store.blobURL(for: item).map { [$0] } ?? []
        case .files: item.filePaths.map { URL(fileURLWithPath: $0) }
        default: [store.fullText(of: item) as NSString]
        }
        guard !items.isEmpty, service.canPerform(withItems: items) else { return showToast("AirDrop ist gerade nicht verfügbar") }
        close { service.perform(withItems: items) }
    }

    func showToast(_ text: String, sticky: Bool = false) {
        withAnimation(.smooth(duration: 0.25)) { model.toast = text }
        guard !sticky else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            MainActor.assumeIsolated {
                guard self?.model.toast == text else { return }
                withAnimation(.smooth(duration: 0.25)) { self?.model.toast = nil }
            }
        }
    }

    // MARK: - iPhone-Kamera

    func startCameraImport() {
        if isKeyless {
            // Für das Menü braucht das Panel den Fokus.
            keyTap.stop()
            isKeyless = false
            panel.allowsKey = true
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                let handled = MainActor.assumeIsolated { self?.handle(event) ?? false }
                return handled ? nil : event
            }
        }
        camera.showMenu()
    }

    /// Nach dem Import: den neuen Text auswählen.
    func didImportDocument(selecting id: ClipItem.ID?) {
        guard isOpen else { return }
        refresh(keepSelection: false)
        if let id, let index = model.displayed.firstIndex(where: { $0.id == id }) { model.selection = index }
        ensureVisible()
        showToast("Dokument erfasst")
        haptic(.levelChange)
    }
}
