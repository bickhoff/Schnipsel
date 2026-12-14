<p align="center">
  <img src="docs/icon.png" width="128" alt="Schnipsel-Icon">
</p>

<h1 align="center">Schnipsel</h1>

<p align="center">
  Dein Zwischenablage-Verlauf auf <kbd>⌘1</kbd> – schnell, schön und ganz auf deinem Mac.
</p>

<p align="center">
  <img src="docs/verlauf-hell.jpg" width="640" alt="Schnipsel mit Verlauf">
</p>

Schnipsel merkt sich alles, was du kopierst, und legt es dir mit <kbd>⌘1</kbd> direkt an die Einfügemarke.
Mit <kbd>1</kbd>–<kbd>9</kbd> fügst du einen Eintrag ein – standardmäßig **ohne Formatierung**.

## Funktionen

- **Am Textcursor:** Das Fenster erscheint dort, wo du gerade tippst.
- **Einfügen ohne Formatierung** mit <kbd>1</kbd>–<kbd>9</kbd> (auch <kbd>⌘1</kbd>–<kbd>⌘9</kbd>) oder <kbd>↩</kbd>. Mit <kbd>⇧</kbd> bleibt die Formatierung erhalten; die Grundeinstellung lässt sich umdrehen.
- **Bildschirmfotos** erscheinen automatisch im Verlauf, auch wenn macOS sie als Datei sichert (abschaltbar).
- **Mitwachsende Liste:** Beim Scrollen wächst das Panel mit; gelöscht wird nichts automatisch.
- **Suchen** durch einfaches Lostippen – unabhängig von Groß-/Kleinschreibung und Umlauten.
- **Vorschau** mit der <kbd>Leertaste</kbd>: ganzer Text, Code, Bilder, Farben (HEX, RGB, HSL) und Dateien.
- **Text in Bildern erkennen** (Live Text, lokal): Bilder werden durchsuchbar, <kbd>⌥</kbd> + Zahl fügt den Text ein.
- **Anheften** mit <kbd>⌘P</kbd>: Wichtiges bleibt oben mit fester Nummer.
- **Ziehen & Ablegen** in jede App.
- **Funktioniert auch in Spotlight**, Alfred und Raycast.
- **Aktionen mit <kbd>⌘K</kbd>:** Text korrigieren, zusammenfassen, umformulieren oder übersetzen – mit Apple Intelligence, vollständig lokal (ab macOS 26).
- **Motiv freistellen** (<kbd>⌘F</kbd>), **QR-Code** (<kbd>⌘J</kbd>) und **AirDrop** (<kbd>⌘⇧A</kbd>) direkt aus dem Verlauf.
- **Einfüge-Stapel:** mehrere Einträge markieren (<kbd>⇧↑↓</kbd>), dann fügt jedes <kbd>⌘V</kbd> den nächsten ein.
- **Einmalcodes** werden erkannt, mit Countdown angezeigt und nach zwei Minuten gelöscht.
- **Touch ID** für gesperrte Einträge (<kbd>⌘L</kbd>); **Passwörter** als Opt-in, gespeichert im Schlüsselbund.
- **Erkannte Daten:** Termine, Adressen, Telefonnummern und Rechnungen werden zu anklickbaren Aktionen.
- **iPhone-Kamera:** Dokumente mit dem iPhone scannen – der Text landet im Verlauf.
- **Bildschirmfoto-Manager:** alle Screenshots nach Thema sortiert, mit Texterkennung, Objekterkennung und Apple Intelligence. <kbd>Leertaste</kbd> zeigt das gewählte Foto groß, <kbd>←</kbd> <kbd>→</kbd> blättern.
- **Rückblick:** ein Dashboard mit deiner Nutzung – woher, wann, wie viel gesparte Tippzeit.
- **Liquid Glass** ab macOS 26, Trackpad-Haptik und fließende Animationen.
- **Privat:** Alles bleibt auf deinem Mac. Inhalte aus Passwortmanagern (als vertraulich markiert) werden nie gespeichert.
- **Sparsam:** im Leerlauf praktisch keine Rechenzeit und rund 18 MB Speicher.

<p align="center">
  <img src="docs/suche.jpg" width="420" alt="Suche">
  <img src="docs/vorschau-bild.jpg" width="420" alt="Vorschau mit erkanntem Text">
</p>

## Tastenkürzel

| Taste | Wirkung |
| --- | --- |
| <kbd>⌘1</kbd> | Verlauf öffnen und schließen (in den Einstellungen änderbar) |
| <kbd>1</kbd>–<kbd>9</kbd> | Eintrag einfügen |
| <kbd>⌥</kbd> + <kbd>1</kbd>–<kbd>9</kbd> | Erkannten Text eines Bildes einfügen |
| <kbd>⇧</kbd> + <kbd>1</kbd>–<kbd>9</kbd> oder <kbd>↩</kbd> | Mit Formatierung einfügen (bzw. ohne, je nach Einstellung) |
| <kbd>↑</kbd> <kbd>↓</kbd> | Auswählen |
| <kbd>↩</kbd> | Auswahl einfügen |
| <kbd>Leertaste</kbd> | Vorschau |
| Tippen | Suchen |
| <kbd>⌘P</kbd> | Anheften oder lösen |
| <kbd>⌘K</kbd> | Aktionen und Apple Intelligence |
| <kbd>⌘L</kbd> | Mit Touch ID sperren |
| <kbd>⇧</kbd> + <kbd>↑</kbd> <kbd>↓</kbd> | Für den Einfüge-Stapel markieren |
| <kbd>⌫</kbd> | Eintrag entfernen (bei leerer Suche) |
| <kbd>esc</kbd> | Vorschau, Suche oder Fenster schließen |

## Installation

1. Die neueste `Schnipsel-x.y.dmg` unter [Releases](../../releases) laden.
2. Öffnen und **Schnipsel** auf **Programme** ziehen.
3. Schnipsel ist nicht von Apple beglaubigt. Beim ersten Start meldet macOS deshalb, dass die App nicht überprüft werden konnte: **Fertig** klicken, dann unter **Systemeinstellungen → Datenschutz & Sicherheit** auf **Dennoch öffnen**.
4. In den Einstellungen, die sich beim ersten Start öffnen, bei **Bedienungshilfen** auf **Erlauben …** klicken und Schnipsel einschalten. Ohne diese Freigabe wird nur kopiert, nicht eingefügt.

Eine bebilderte Anleitung liegt auch in der DMG.

**Voraussetzungen:** macOS 14 Sonoma oder neuer, Apple-Chip oder Intel.

## Selbst bauen

Es genügen die Command Line Tools (`xcode-select --install`), Xcode ist nicht nötig.

```bash
./build.sh
```

Das erzeugt `build/Schnipsel.app` (Apple-Chip + Intel) und `build/Schnipsel-<Version>.dmg`.

```bash
./test.sh
```

führt die Tests aus.

### Signatur

Ohne Apple-Developer-Account signiert `build.sh` ad hoc. Dann gilt die Freigabe „Bedienungshilfen“ nur für genau diesen Build und muss nach jedem Update neu erteilt werden.

Liegt im Schlüsselbund ein eigenes Codesigning-Zertifikat namens **„Schnipsel“**, nutzt `build.sh` es automatisch. macOS bindet die Freigabe dann an Bundle-ID und Zertifikat, sodass sie Updates übersteht – auch bei allen, die deine Builds verwenden. Signiere Releases deshalb immer mit demselben Zertifikat.

## Aufbau

| Pfad | Inhalt |
| --- | --- |
| `Sources/SchnipselCore` | Verlauf, Suche, Zwischenablage, Speicherung, Texterkennung – ohne Oberfläche, mit Tests |
| `Sources/Schnipsel` | App: Menüleiste, Tastenkürzel, Panel, Einstellungen |
| `Sources/Schnipsel/Views` | SwiftUI-Oberfläche |
| `Tools` | Icon und Anleitung, beim Bauen gezeichnet |
| `Tests` | Tests für den Kern |

Gespeichert wird unter `~/Library/Application Support/Schnipsel`, nur für den eigenen Benutzer lesbar.

## Lizenz

Schnipsel steht unter der [PolyForm Noncommercial License 1.0.0](LICENSE.md).

- **Erlaubt:** den Code lesen, selbst bauen, verändern und für nicht-kommerzielle Zwecke nutzen und weitergeben – privat, im Hobby, in Schulen, Hochschulen und gemeinnützigen Einrichtungen.
- **Nicht erlaubt:** Schnipsel oder darauf aufbauende Werke zu verkaufen oder kommerziell einzusetzen.
- Wer es weitergibt, muss die Lizenz und diesen Hinweis mitgeben:

```
Required Notice: Copyright 2026 Benjamin Bickhoff
```

Damit ist Schnipsel „source-available“, aber nicht Open Source im Sinne der OSI.
