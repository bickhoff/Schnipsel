# Mitwirken

Danke, dass du Schnipsel besser machen möchtest!

## Fehler melden und Ideen

- **Fehler:** Bitte ein [Issue](../../issues/new/choose) mit der Vorlage „Fehler melden“ öffnen. Hilfreich sind macOS-Version, Schnipsel-Version (Einstellungen → unten) und die Schritte, mit denen sich der Fehler zeigt.
- **Ideen:** Gern als Issue mit der Vorlage „Idee vorschlagen“.
- **Sicherheitslücken** bitte nicht öffentlich, sondern wie in [SECURITY.md](SECURITY.md) beschrieben melden.

## Code beitragen

1. Repository forken und einen Branch anlegen.
2. Bauen und testen – es genügen die Command Line Tools:
   ```bash
   ./build.sh
   ./test.sh
   ```
3. Pull Request öffnen und kurz beschreiben, was sich ändert und wie du es geprüft hast.

### Leitlinien

- **Sparsam bleiben:** Schnipsel läuft ständig im Hintergrund. Keine Timer oder Abfragen, die im Leerlauf Rechenzeit kosten.
- **Privat bleiben:** keine Netzwerkzugriffe, keine Telemetrie. Alles läuft lokal.
- **Logik in den Kern:** Was ohne Oberfläche auskommt, gehört nach `Sources/SchnipselCore` und bekommt einen Test.
- **Sprache:** Oberfläche, Kommentare und Commit-Nachrichten auf Deutsch.
- **Stil:** Swift 6, `@Observable`, SwiftUI für Ansichten, AppKit, wo SwiftUI nicht reicht.

## Lizenz von Beiträgen

Schnipsel steht unter der [PolyForm Noncommercial License 1.0.0](LICENSE.md). Mit einem Pull Request erklärst du dich einverstanden, dass dein Beitrag unter derselben Lizenz veröffentlicht wird, und dass Benjamin Bickhoff ihn auch unter anderen Bedingungen weitergeben darf.
