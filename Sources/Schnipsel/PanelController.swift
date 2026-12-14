import AppKit
import Carbon.HIToolbox
import SchnipselCore
import SwiftUI

/// Nimmt Tastatureingaben an, ohne die aktive App in den Hintergrund zu schieben.
final class FloatingPanel: NSPanel {
    /// Aus, wenn Schnipsel über Spotlight & Co. liegt: die sollen den Fokus behalten.
    var allowsKey = true
    override var canBecomeKey: Bool { allowsKey }
    override var canBecomeMain: Bool { false }
}

/// Klicks wirken sofort, auch wenn das Panel gerade nicht Schlüsselfenster ist.
private final class PanelHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    let model = PanelModel()

    let store: HistoryStore
    let preferences: Preferences
    let monitor: ClipboardMonitor
    let panel: FloatingPanel
    let keyTap = KeyTap()
    var keyMonitor: Any?
    var scrollMonitor: Any?
    var outsideClickMonitor: Any?
    var pointerAtOpen = NSPoint.zero
    var lastPointer: CGPoint?
    var scrollIdle: DispatchWorkItem?
    var lastScroll: TimeInterval = 0
    /// Verhindert, dass ein altes Ausblenden ein neu geöffnetes Panel schließt.
    var generation = 0
    /// Tasten kommen über `KeyTap`, das Panel wird nicht Schlüsselfenster.
    var isKeyless = false
    private(set) var isOpen = false

    let camera = CameraImporter()
    let stack = PasteStack()
    var usage: UsageStore?
    /// Touch ID läuft: das Panel darf dabei nicht schließen.
    var isAuthenticating = false

    var openSettings: () -> Void = {}
    /// Im Demo-Modus bleibt das Panel auch ohne Fokus offen.
    var staysOpen = false

    init(store: HistoryStore, preferences: Preferences, monitor: ClipboardMonitor) {
        self.store = store
        self.preferences = preferences
        self.monitor = monitor
        panel = FloatingPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                              backing: .buffered, defer: true)
        super.init()

        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.animationBehavior = .none
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.title = "Schnipsel Verlauf"
        panel.delegate = self

        var actions = PanelActions()
        actions.paste = { [weak self] index in
            // ⌘-Klick markiert für den Einfüge-Stapel.
            if NSEvent.modifierFlags.contains(.command) { self?.toggleMark(index) } else { self?.paste(at: index) }
        }
        actions.perform = { [weak self] in self?.perform($0) }
        actions.importFromCamera = { [weak self] in self?.startCameraImport() }
        actions.cameraView = camera.view
        actions.delete = { [weak self] in self?.delete($0) }
        actions.togglePin = { [weak self] in self?.togglePin($0) }
        actions.hover = { [weak self] in self?.hover($0) }
        actions.clear = { [weak self] in self?.clear() }
        actions.dismiss = { [weak self] in self?.close() }
        actions.dragProvider = { [weak store] item in store?.dragProvider(for: item) ?? NSItemProvider() }
        actions.openSettings = { [weak self] in
            self?.close()
            self?.openSettings()
        }
        actions.requestPermission = { [weak self] in
            self?.close()
            Paster.requestPermission()
        }
        let host = PanelHostingView(rootView: HistoryView(store: store, model: model, actions: actions))
        host.sizingOptions = []
        panel.contentView = host

        stack.write = { [weak self] item in self?.write(item, asText: false, invertFormatting: false) ?? false }
        stack.onPasted = { [weak self] item in
            self?.monitor.ignoreCurrentContent()
            self?.usage?.logPaste(item, characters: item.characterCount)
        }
        keyTap.handler = { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) ?? false }
        }
        store.onChange = { [weak self] in
            guard let self, self.isOpen else { return }
            self.refresh()
        }
    }

    func toggle() {
        isOpen ? close() : open()
    }

    /// Das globale Kürzel. Ist Schnipsel offen und endet das Kürzel auf einer Ziffer (⌘1),
    /// fügt es wie die anderen ⌘-Ziffern ein, statt zu schließen.
    func hotKeyPressed() {
        let code = Int(preferences.hotKey.keyCode)
        if isOpen, let index = Self.digitKeys.firstIndex(of: code) ?? Self.keypadKeys.firstIndex(of: code) {
            paste(at: index, asText: false, invertFormatting: false)
        } else {
            toggle()
        }
    }

    func open() {
        monitor.checkNow()
        let focus = FocusProbe.current()
        generation += 1
        isOpen = true
        pointerAtOpen = NSEvent.mouseLocation
        lastPointer = nil

        let anchor = focus.caret.map { NSPoint(x: $0.midX, y: $0.midY) } ?? pointerAtOpen
        let screen = NSScreen.screens.first { NSMouseInRect(anchor, $0.frame, false) } ?? NSScreen.main
        guard let screen else { return }

        model.query = ""
        model.selection = 0
        model.pastingID = nil
        model.hovered = nil
        model.pointerX = nil
        model.previewID = nil
        model.scrollOffset = 0
        model.marked = []
        model.unlocked = false
        model.palette = nil
        model.ai = nil
        model.qrImage = nil
        model.toast = nil
        model.liftedID = nil
        model.canPaste = Paster.isAllowed
        model.isPaused = monitor.isPaused
        refresh(keepSelection: false)
        place(on: screen, caret: preferences.position == .caret ? focus.caret : nil)

        // Liegt der Fokus z. B. in Spotlight, bleibt er dort; Tasten kommen dann über `KeyTap`.
        isKeyless = focus.isInFloatingPanel && model.canPaste && !staysOpen
        panel.allowsKey = !isKeyless
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        if isKeyless, keyTap.start() {
            outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                MainActor.assumeIsolated { self?.close() }
            }
        } else {
            isKeyless = false
            panel.allowsKey = true
            panel.makeKey()
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                let handled = MainActor.assumeIsolated { self?.handle(event) ?? false }
                return handled ? nil : event
            }
        }
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            let handled = MainActor.assumeIsolated { self?.handleScroll(event) ?? false }
            return handled ? nil : event
        }
        panel.contentView?.layoutSubtreeIfNeeded()

        // Erst im nächsten Durchlauf, damit SwiftUI den Ausgangszustand gezeichnet hat.
        DispatchQueue.main.async { [model] in
            MainActor.assumeIsolated { model.isShown = true }
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.1
            panel.animator().alphaValue = 1
        }
    }

    func close(then completion: (() -> Void)? = nil) {
        guard isOpen else { return }
        isOpen = false
        generation += 1
        let closing = generation
        removeMonitors()
        model.isShown = false

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.14
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.generation == closing else { return }
                self.panel.orderOut(nil)
                self.model.pastingID = nil
                self.model.previewID = nil
                self.model.previewImage = nil
                completion?()
            }
        })
    }

    func windowDidResignKey(_ notification: Notification) {
        if !staysOpen && !isKeyless && !isAuthenticating && !camera.isWaiting { close() }
    }

    func removeMonitors() {
        keyTap.stop()
        for monitor in [keyMonitor, scrollMonitor, outsideClickMonitor].compactMap({ $0 }) {
            NSEvent.removeMonitor(monitor)
        }
        keyMonitor = nil
        scrollMonitor = nil
        outsideClickMonitor = nil
    }

    // MARK: - Inhalt und Größe

    /// Liste neu filtern; die Auswahl bleibt möglichst auf demselben Eintrag.
    func refresh(keepSelection: Bool = true) {
        let selectedID = keepSelection ? model.selectedItem?.id : nil
        model.displayed = store.filtered(SearchQuery(model.query))
        model.totalCount = store.items.count
        if let selectedID, let index = model.displayed.firstIndex(where: { $0.id == selectedID }) {
            model.selection = index
        } else {
            model.selection = max(0, min(keepSelection ? model.selection : 0, model.displayed.count - 1))
        }
        if let previewID = model.previewID, !model.displayed.contains(where: { $0.id == previewID }) {
            model.previewID = nil
        }
        clampScroll()
    }

    func clampScroll() {
        let limit = max(0, model.contentHeight - model.visibleListHeight)
        if model.scrollOffset > limit { model.scrollOffset = limit }
    }

    func place(on screen: NSScreen, caret: NSRect?) {
        let area = screen.visibleFrame.insetBy(dx: 8, dy: 8)
        let chrome = Metrics.chromeHeight(banner: !model.canPaste)
        let baseList = Metrics.listHeight(rows: preferences.visibleRows)
        let firstList = model.displayed.isEmpty ? Metrics.emptyHeight : min(baseList, model.contentHeight)
        let baseHeight = chrome + firstList

        // `edge` ist die Oberkante (wächst nach unten) bzw. Unterkante (wächst nach oben).
        var x: CGFloat
        var edge: CGFloat
        var growsUp = false
        if let caret {
            x = caret.minX - 26
            let below = caret.minY - 6 - area.minY
            let above = area.maxY - caret.maxY - 6
            if below >= baseHeight || below >= above {
                edge = caret.minY - 6
            } else {
                growsUp = true
                edge = caret.maxY + 6
            }
        } else if preferences.position == .pointer {
            x = pointerAtOpen.x - 40
            edge = pointerAtOpen.y + 20
        } else {
            x = area.midX - Metrics.width / 2
            edge = area.midY + baseHeight / 2 + area.height * 0.06
        }
        if growsUp {
            edge = max(area.minY, min(edge, area.maxY - baseHeight))
        } else {
            edge = min(area.maxY, max(edge, area.minY + baseHeight))
        }
        let available = min(growsUp ? area.maxY - edge : edge - area.minY, area.height * 0.85)

        let listRoom = max(Metrics.rowHeight, available - chrome)
        let maxRows = max(1, Int((listRoom - 2 * Metrics.listPadding + Metrics.rowSpacing) / Metrics.rowStep))
        model.maxListHeight = Metrics.listHeight(rows: maxRows)
        model.baseListHeight = min(baseList, model.maxListHeight)
        model.listHeight = model.baseListHeight
        model.previewHeight = max(model.baseListHeight, min(listRoom, 360))
        model.growsUp = growsUp
        model.fromCaret = caret != nil

        let tallest = chrome + max(model.maxListHeight, model.previewHeight, Metrics.emptyHeight)
        let size = NSSize(width: Metrics.width + 2 * Metrics.margin, height: tallest + 2 * Metrics.margin)
        x = min(max(x, area.minX), area.maxX - Metrics.width)
        let originY = growsUp ? edge - Metrics.margin : edge + Metrics.margin - size.height
        panel.setFrame(NSRect(x: x - Metrics.margin, y: originY, width: size.width, height: size.height), display: false)
    }

    // MARK: - Scrollen und Mitwachsen

    /// Zuerst wächst die Liste bis zur maximalen Höhe, danach scrollt sie.
    /// Zurück nach oben schrumpft sie während der Geste wieder auf die Startgröße.
    func handleScroll(_ event: NSEvent) -> Bool {
        guard model.previewID == nil, !model.displayed.isEmpty else { return false }
        let precise = event.hasPreciseScrollingDeltas
        let delta = event.scrollingDeltaY * (precise ? 1 : Metrics.rowStep)
        let content = model.contentHeight
        var height = min(model.listHeight, content)
        var offset = model.scrollOffset

        if delta < 0 {
            var amount = -delta
            let grow = min(amount, max(0, min(model.maxListHeight, content) - height))
            height += grow
            amount -= grow
            offset = min(offset + amount, max(0, content - height))
        } else if delta > 0 {
            var amount = delta
            let back = min(amount, offset)
            offset -= back
            amount -= back
            if amount > 0, event.momentumPhase.isEmpty {
                height = max(model.baseListHeight, height - amount)
            }
        }

        if precise {
            model.listHeight = height
            model.scrollOffset = offset
        } else {
            withAnimation(.smooth(duration: 0.18)) {
                model.listHeight = height
                model.scrollOffset = offset
            }
        }
        markScrolling()
        // Beim Scrollen bleiben Auswahl und Linse an ihrer Zeile; die Knöpfe verschwinden,
        // bis der Zeiger sich wieder bewegt.
        lastScroll = ProcessInfo.processInfo.systemUptime
        if model.hovered != nil { model.hovered = nil }
        if !precise || event.phase == .ended || event.momentumPhase == .ended {
            snapListHeight()
        }
        return true
    }

    /// Nach der Geste rastet die Höhe auf ganze Zeilen ein.
    func snapListHeight() {
        let rows = ((model.listHeight - 2 * Metrics.listPadding + Metrics.rowSpacing) / Metrics.rowStep).rounded()
        let snapped = min(max(Metrics.listHeight(rows: max(1, Int(rows))), model.baseListHeight), model.maxListHeight)
        guard abs(snapped - model.listHeight) > 0.5 else { return }
        withAnimation(.smooth(duration: 0.22)) {
            model.listHeight = snapped
            clampScroll()
        }
    }

    func markScrolling() {
        if !model.isScrolling { model.isScrolling = true }
        scrollIdle?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.model.isScrolling = false }
        }
        scrollIdle = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }

    /// Hält die Auswahl sichtbar: erst wachsen, dann scrollen.
    func ensureVisible() {
        let top = Metrics.rowTop(model.selection) - Metrics.listPadding
        let bottom = Metrics.rowTop(model.selection) + Metrics.rowHeight + Metrics.listPadding
        var height = min(model.listHeight, model.contentHeight)
        var offset = model.scrollOffset
        if bottom > offset + height {
            let needed = bottom - offset
            if needed <= model.maxListHeight {
                height = needed
            } else {
                height = model.maxListHeight
                offset = bottom - height
            }
        } else if top < offset {
            offset = top
        }
        offset = min(max(0, offset), max(0, model.contentHeight - height))
        guard height != min(model.listHeight, model.contentHeight) || offset != model.scrollOffset else { return }
        withAnimation(.smooth(duration: 0.2)) {
            model.listHeight = max(height, model.baseListHeight)
            model.scrollOffset = offset
        }
    }

    func index(atY y: CGFloat) -> Int? {
        let index = Int(((y + model.scrollOffset - Metrics.listPadding) / Metrics.rowStep).rounded(.down))
        return model.displayed.indices.contains(index) ? index : nil
    }

    // MARK: - Aktionen

    /// `asText`: bei Bildern den erkannten Text einfügen.
    /// `invertFormatting`: ⇧ gehalten, also anders als in den Einstellungen gewählt.
    func paste(at index: Int, asText: Bool = false, invertFormatting: Bool = false) {
        guard model.pastingID == nil, model.displayed.indices.contains(index) else { return }
        let item = model.displayed[index]
        // Gesperrtes erst nach Touch ID.
        if item.isLocked && !model.unlocked {
            return unlock { [weak self] in self?.paste(at: index, asText: asText, invertFormatting: invertFormatting) }
        }
        guard write(item, asText: asText, invertFormatting: invertFormatting) else {
            NSSound.beep()
            return
        }
        monitor.ignoreCurrentContent()
        haptic(.levelChange)
        usage?.logPaste(item, characters: item.characterCount)

        // Die Linse fließt zur Zeile und füllt sich mit der Akzentfarbe,
        // dann blendet das Panel aus und es wird eingefügt.
        model.selection = index
        model.hovered = nil
        ensureVisible()
        withAnimation(.easeOut(duration: 0.12)) { model.pastingID = item.id }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            MainActor.assumeIsolated {
                self?.close {
                    guard Paster.isAllowed else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
                        Paster.sendPasteKeystroke()
                    }
                }
            }
        }
    }

    func delete(_ id: ClipItem.ID) {
        withAnimation(.smooth(duration: 0.3)) {
            store.remove(id: id)
        }
    }

    func deleteSelected() {
        if let item = model.selectedItem { delete(item.id) }
    }

    func clear() {
        withAnimation(.smooth(duration: 0.32)) {
            store.clear()
            model.scrollOffset = 0
        }
    }

    func togglePin(_ id: ClipItem.ID) {
        withAnimation(.smooth(duration: 0.32)) {
            store.togglePin(id: id)
            if let index = model.displayed.firstIndex(where: { $0.id == id }) {
                model.selection = index
            }
        }
        ensureVisible()
        haptic(.generic)
    }

    func hover(_ point: CGPoint?) {
        lastPointer = point
        guard model.pastingID == nil else { return }
        // Rollt die Liste unter dem ruhenden Zeiger, ist das kein Hover.
        if point != nil, ProcessInfo.processInfo.systemUptime - lastScroll < 0.2 { return }
        guard let point else {
            model.hovered = nil
            model.pointerX = nil
            return
        }
        // Öffnet sich das Panel unter dem ruhenden Zeiger, bleibt Eintrag 1 gewählt.
        guard NSEvent.mouseLocation != pointerAtOpen else { return }
        let index = index(atY: point.y)
        model.pointerX = point.x
        if model.hovered != index { model.hovered = index }
        // Die Linse animiert sich selbst, daher kein `withAnimation`.
        if let index, model.previewID == nil, model.selection != index { select(index) }
    }

    func select(_ index: Int) {
        model.selection = index
        haptic(.alignment)
    }

    func move(by offset: Int) {
        let count = model.displayed.count
        guard count > 0 else { return }
        // Die Tastatur übernimmt: Knöpfe ausblenden, ↩-Hinweis zeigen.
        model.hovered = nil
        select((model.selection + offset + count) % count)
        ensureVisible()
        if model.previewID != nil, let item = model.selectedItem {
            showPreview(of: item)
        }
    }

    func setQuery(_ query: String) {
        model.query = query
        model.scrollOffset = 0
        model.previewID = nil
        withAnimation(.smooth(duration: 0.22)) {
            refresh(keepSelection: false)
        }
    }

    func togglePreview() {
        if model.previewID != nil {
            withAnimation(.smooth(duration: 0.24)) { model.previewID = nil }
            clampScroll()
        } else if let item = model.selectedItem {
            if item.isLocked && !model.unlocked {
                return unlock { [weak self] in self?.togglePreview() }
            }
            ensureVisible()
            showPreview(of: item)
        }
    }

    func showPreview(of item: ClipItem) {
        let content = store.previewContent(for: item)
        model.previewText = content.text
        model.previewImage = content.image
        model.previewLines = item.kind == .image ? store.cachedTextLines(for: item) : []
        if model.previewLines == nil {
            store.textLines(for: item) { [weak self] lines in
                guard let self, self.model.previewID == item.id else { return }
                self.model.previewLines = lines
            }
        }
        withAnimation(.smooth(duration: 0.26)) { model.previewID = item.id }
    }

    func haptic(_ pattern: NSHapticFeedbackManager.FeedbackPattern) {
        guard preferences.haptics else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
    }

    // MARK: - Tastatur

    /// Über Tastencodes, damit 1–9 auf jedem Tastaturlayout und auch mit gehaltenem ⌘ gehen.
    static let digitKeys: [Int] = [
        kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5,
        kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9,
    ]
    static let keypadKeys: [Int] = [
        kVK_ANSI_Keypad1, kVK_ANSI_Keypad2, kVK_ANSI_Keypad3, kVK_ANSI_Keypad4, kVK_ANSI_Keypad5,
        kVK_ANSI_Keypad6, kVK_ANSI_Keypad7, kVK_ANSI_Keypad8, kVK_ANSI_Keypad9,
    ]

    func handle(_ event: NSEvent) -> Bool {
        let code = Int(event.keyCode)
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let command = flags.contains(.command)
        let option = flags.contains(.option)

        // Palette, KI-Ergebnis und QR-Code fangen Tasten zuerst ab.
        if let handled = handleOverlay(event) { return handled }

        // Das eigene Tastenkürzel übernimmt das System: es schließt das Panel wieder.
        if let combo = KeyCombo(event: event), combo.keyCode == preferences.hotKey.keyCode,
           combo.modifiers == preferences.hotKey.modifiers {
            return false
        }
        // ⇧↑ / ⇧↓ markieren für den Einfüge-Stapel.
        if flags.contains(.shift), code == kVK_UpArrow || code == kVK_DownArrow {
            extendMark(by: code == kVK_DownArrow ? 1 : -1)
            return true
        }
        // 1–9, auch mit gedrückter ⌘-Taste (⌘1, ⌘2 …).
        if let index = Self.digitKeys.firstIndex(of: code) ?? Self.keypadKeys.firstIndex(of: code) {
            if !event.isARepeat { paste(at: index, asText: option, invertFormatting: flags.contains(.shift)) }
            return true
        }

        switch code {
        case kVK_Escape:
            if !model.marked.isEmpty {
                withAnimation(.smooth(duration: 0.2)) { model.marked = [] }
            } else if model.previewID != nil {
                togglePreview()
            } else if !model.query.isEmpty {
                setQuery("")
            } else {
                close()
            }
            return true
        case kVK_Return, kVK_ANSI_KeypadEnter:
            if !model.marked.isEmpty {
                startStack()
            } else {
                paste(at: model.selection, asText: option, invertFormatting: flags.contains(.shift))
            }
            return true
        case kVK_DownArrow:
            move(by: 1)
            return true
        case kVK_UpArrow:
            move(by: -1)
            return true
        case kVK_Tab:
            move(by: flags.contains(.shift) ? -1 : 1)
            return true
        case kVK_RightArrow:
            if model.previewID == nil { togglePreview() }
            return true
        case kVK_LeftArrow:
            if model.previewID != nil { togglePreview() }
            return true
        case kVK_Space where !command && (model.previewID != nil || model.query.isEmpty):
            togglePreview()
            return true
        case kVK_Delete:
            if !command, !model.query.isEmpty {
                setQuery(String(model.query.dropLast()))
            } else {
                deleteSelected()
            }
            return true
        case kVK_ForwardDelete:
            deleteSelected()
            return true
        default:
            break
        }

        if command {
            switch event.charactersIgnoringModifiers?.lowercased() {
            case ",":
                close()
                openSettings()
            case "w":
                close()
            case "p":
                if let item = model.selectedItem { togglePin(item.id) }
            case "k":
                openPalette()
            case "l":
                toggleLock()
            case "f":
                liftSubject()
            case "j":
                showQRCode()
            case "a" where flags.contains(.shift):
                sendViaAirDrop()
            default:
                return false
            }
            return true
        }
        if flags.contains(.control) { return false }

        // Alles andere ist Suchtext.
        if let characters = event.characters, !characters.isEmpty,
           characters.unicodeScalars.allSatisfy({
               $0.properties.generalCategory != .control && $0.properties.generalCategory != .privateUse
           }) {
            setQuery(model.query + characters)
            return true
        }
        return false
    }
}
