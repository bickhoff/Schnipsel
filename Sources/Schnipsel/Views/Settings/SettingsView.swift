import AppKit
import SchnipselCore
import SwiftUI

struct SettingsView: View {
    @Bindable var preferences: Preferences
    let store: HistoryStore
    var openDashboard: () -> Void = {}
    var openLibrary: () -> Void = {}
    var resetUsage: () -> Void = {}
    /// Während der Aufnahme darf das alte Kürzel nicht auslösen.
    let setRecording: (Bool) -> Void

    @State private var canPaste = Paster.isAllowed
    @State private var diskUsage: Int64?
    private let refresh = Timer.publish(every: 1, on: .main, in: .common)

    var body: some View {
        Form {
            Section("Verlauf") {
                LabeledContent {
                    HStack(spacing: 8) {
                        Slider(value: Binding(
                            get: { Double(preferences.visibleRows) },
                            set: { value in
                                let rounded = Int(value.rounded())
                                if rounded != preferences.visibleRows { preferences.visibleRows = rounded }
                            }
                        ), in: Double(Preferences.visibleRowsRange.lowerBound)...Double(Preferences.visibleRowsRange.upperBound))
                        .labelsHidden()
                        .frame(width: 170)
                        Text("\(preferences.visibleRows)")
                            .font(.system(.body, design: .rounded).weight(.semibold))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .animation(.snappy, value: preferences.visibleRows)
                            .frame(width: 24, alignment: .trailing)
                        Stepper("Anzahl", value: $preferences.visibleRows, in: Preferences.visibleRowsRange).labelsHidden()
                    }
                } label: {
                    Text("Sichtbare Einträge beim Öffnen")
                    Text("Beim Scrollen wächst die Liste mit. Es wird nichts automatisch gelöscht.")
                }
                Toggle("Verlauf nach Neustart behalten", isOn: $preferences.persists)
                LabeledContent {
                    Button("Verlauf löschen", role: .destructive) {
                        store.clear()
                        store.diskUsage { diskUsage = $0 }
                    }
                    .disabled(store.items.allSatisfy(\.isPinned))
                } label: {
                    Text(storageSummary)
                    Text("Angeheftete Einträge bleiben beim Löschen erhalten.")
                }
            }

            Section("Bedienung") {
                LabeledContent {
                    ShortcutRecorder(combo: $preferences.hotKey, setRecording: setRecording)
                } label: {
                    Text("Tastenkürzel")
                    if preferences.hotKeyFailed {
                        Text("Dieses Kürzel konnte nicht registriert werden.").foregroundStyle(.red)
                    } else {
                        Text("Gilt systemweit und hat Vorrang vor Kürzeln anderer Apps, etwa ⌘1 für den ersten Browser-Tab.")
                    }
                }
                Picker(selection: $preferences.position) {
                    Text("Am Textcursor").tag(PanelPosition.caret)
                    Text("In der Bildschirmmitte").tag(PanelPosition.center)
                    Text("Am Mauszeiger").tag(PanelPosition.pointer)
                } label: {
                    Text("Fenster öffnen")
                    Text("Ist kein Textcursor zu finden, erscheint es in der Mitte.")
                }
                Toggle(isOn: $preferences.pastesPlainText) {
                    Text("Ohne Formatierung einfügen")
                    Text("Schriften, Farben und Links der Quelle bleiben draußen. Mit ⇧ beim Einfügen gilt jeweils das Gegenteil.")
                }
                Toggle(isOn: $preferences.importsScreenshots) {
                    Text("Bildschirmfotos übernehmen")
                    Text("Neue Bildschirmfotos erscheinen automatisch im Verlauf, auch wenn sie als Datei gesichert werden.")
                    if preferences.screenshotAccessDenied {
                        Text("macOS verweigert den Zugriff auf den Ordner mit deinen Bildschirmfotos.")
                            .foregroundStyle(.red)
                    }
                }
                if preferences.screenshotAccessDenied {
                    LabeledContent("Ordnerzugriff fehlt") {
                        Button("Freigabe öffnen …") {
                            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders") {
                                NSWorkspace.shared.open(url)
                            }
                        }
                    }
                }
                Toggle(isOn: $preferences.haptics) {
                    Text("Haptisches Feedback")
                    Text("Ein feines Klicken im Trackpad beim Wählen und Einfügen.")
                }
                Toggle(isOn: $preferences.recognizesText) {
                    Text("Text in Bildern erkennen")
                    Text("Lokal auf diesem Mac. Bilder werden so durchsuchbar und lassen sich mit ⌥ als Text einfügen.")
                }
                Toggle(isOn: Binding(get: { preferences.launchesAtLogin },
                                     set: { preferences.setLaunchesAtLogin($0) })) {
                    Text("Beim Anmelden starten")
                    if let error = preferences.loginItemError {
                        Text(error).foregroundStyle(.red)
                    }
                }
            }

            Section("Sicherheit") {
                Toggle(isOn: $preferences.capturesPasswords) {
                    Text("Passwörter übernehmen")
                    Text("Aus Passwortmanagern kopierte Passwörter landen verschlüsselt im Schlüsselbund, nie im Verlauf, und sind nur mit Touch ID nutzbar. Standardmäßig aus.")
                }
                Toggle(isOn: $preferences.expiresCodes) {
                    Text("Einmalcodes nach 2 Minuten löschen")
                    Text("Erkannte Bestätigungscodes zeigen einen ablaufenden Ring und verschwinden danach von selbst.")
                }
            }

            Section("Rückblick und Bildschirmfotos") {
                Toggle(isOn: $preferences.tracksUsage) {
                    Text("Nutzung für den Rückblick erfassen")
                    Text("Zählt nur auf diesem Mac, wann und wo du kopierst und einfügst.")
                }
                LabeledContent("Rückblick") {
                    HStack {
                        Button("Zurücksetzen", role: .destructive, action: resetUsage)
                        Button("Öffnen …", action: openDashboard)
                    }
                }
                LabeledContent {
                    Button("Öffnen …", action: openLibrary)
                } label: {
                    Text("Bildschirmfotos")
                    Text("Deine Bildschirmfotos, sortiert mit Texterkennung, Objekterkennung und Apple Intelligence.")
                }
            }

            Section("Berechtigungen") {
                LabeledContent {
                    if canPaste {
                        Label("Erlaubt", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Erlauben …", action: Paster.requestPermission)
                    }
                } label: {
                    Text("Bedienungshilfen")
                    Text("Nötig, um direkt einzufügen. „Erlauben“ ersetzt auch einen veralteten Eintrag einer früheren Version.")
                }
                if pasteboardDenied {
                    Text("macOS blockiert den Zugriff auf die Zwischenablage. Erlaube ihn unter Datenschutz & Sicherheit → Aus anderen Apps einfügen.")
                        .foregroundStyle(.red)
                }
            }

            Section {
                Text("Alles bleibt auf diesem Mac. Als vertraulich markierte Inhalte, etwa aus Passwortmanagern, werden nie gespeichert.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 560, height: 860)
        .onReceive(refresh.autoconnect()) { _ in
            let allowed = Paster.isAllowed
            if allowed != canPaste { withAnimation(.spring) { canPaste = allowed } }
        }
        .onAppear {
            canPaste = Paster.isAllowed
            store.diskUsage { diskUsage = $0 }
        }
    }

    private var storageSummary: String {
        let count = store.items.count == 1 ? String(localized: "1 Eintrag") : String(localized: "\(store.items.count.formatted()) Einträge")
        guard let diskUsage else { return count }
        return count + " · " + ByteCountFormatter.string(fromByteCount: diskUsage, countStyle: .file)
    }

    private var pasteboardDenied: Bool {
        if #available(macOS 15.4, *) {
            return NSPasteboard.general.accessBehavior == .alwaysDeny
        }
        return false
    }
}

private struct ShortcutRecorder: View {
    @Binding var combo: KeyCombo
    let setRecording: (Bool) -> Void

    @State private var monitor: Any?

    private var isRecording: Bool { monitor != nil }

    var body: some View {
        Button {
            isRecording ? stop() : start()
        } label: {
            Text(isRecording ? String(localized: "Tasten drücken … (esc)") : combo.display)
                .font(.system(.body, design: .rounded).weight(.semibold))
                .frame(minWidth: 70)
                .contentTransition(.opacity)
        }
        .tint(isRecording ? Color.accentColor : nil)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isRecording)
        .onDisappear(perform: stop)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stop() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { _ in stop() }
    }

    private func start() {
        setRecording(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 {
                stop()
            } else if let recorded = KeyCombo(event: event) {
                stop()
                combo = recorded
            } else {
                NSSound.beep()
            }
            return nil
        }
    }

    private func stop() {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
        setRecording(false)
    }
}
