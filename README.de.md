<p align="center">
  <img src="docs/icon.png" width="128" alt="Schnipsel-Icon">
</p>

<h1 align="center">Schnipsel</h1>

<p align="center">
  <a href="README.md">English</a> · <b>Deutsch</b>
</p>

<p align="center">
  Dein Zwischenablage-Verlauf auf <kbd>⌘1</kbd> – schnell, schön und ganz auf deinem Mac.
</p>

<p align="center">
  <a href="../../releases/latest"><img src="https://img.shields.io/badge/Download-DMG-0A84FF?logo=apple&logoColor=white" alt="Download"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-111?logo=apple&logoColor=white" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/Apple%20Chip%20%2B%20Intel-universal-555" alt="Universal">
  <a href="LICENSE.md"><img src="https://img.shields.io/badge/Lizenz-PolyForm%20Noncommercial-2EA44F" alt="Lizenz: PolyForm Noncommercial"></a>
</p>

<p align="center">
  <a href="#funktionen">Funktionen</a> ·
  <a href="#installation">Installation</a> ·
  <a href="#tastenkürzel">Tastenkürzel</a> ·
  <a href="#datenschutz">Datenschutz</a> ·
  <a href="#selbst-bauen">Selbst bauen</a> ·
  <a href="CHANGELOG.md">Änderungen</a> ·
  <a href="#lizenz">Lizenz</a>
</p>

<p align="center">
  <img src="docs/demo.gif" width="640" alt="Demo: ⌘1 öffnet Schnipsel am Textcursor, 1 fügt den ersten Eintrag ein, Tippen sucht und ↩ fügt den Treffer ein">
</p>

Schnipsel merkt sich alles, was du kopierst, und legt es dir mit <kbd>⌘1</kbd> direkt an die Einfügemarke.
Mit <kbd>1</kbd>–<kbd>9</kbd> fügst du einen Eintrag ein – standardmäßig **ohne Formatierung**.

## Funktionen

- **Am Textcursor:** Das Fenster erscheint dort, wo du gerade tippst.
- **Einfügen ohne Formatierung** mit <kbd>1</kbd>–<kbd>9</kbd> (auch <kbd>⌘1</kbd>–<kbd>⌘9</kbd>) oder <kbd>↩</kbd>. Mit <kbd>⇧</kbd> bleibt die Formatierung erhalten; die Grundeinstellung lässt sich umdrehen.
- **Bildschirmfotos** erscheinen automatisch im Verlauf, auch wenn macOS sie als Datei sichert (abschaltbar).
- **Mitwachsende Liste:** Beim Scrollen wächst das Panel mit; gelöscht wird nichts automatisch.
- **Suchen** durch einfaches Lostippen – unabhängig von Groß-/Kleinschreibung und Umlauten.
- **Vorschau** mit der <kbd>Leertaste</kbd>: ganzer Text, Code, Bilder, Farben (HEX, RGB, HSL) und Dateien mit Quick-Look-Vorschau – bei einem PDF etwa die erste Seite.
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
- **Bildschirmfoto-Manager:** alle Screenshots nach Thema sortiert, mit Texterkennung, Objekterkennung und Apple Intelligence. <kbd>Leertaste</kbd> öffnet das gewählte Foto in der Übersicht wie im Finder, <kbd>←</kbd> <kbd>→</kbd> blättern.
- **Rückblick:** ein Dashboard mit deiner Nutzung – woher, wann, wie viel gesparte Tippzeit.
- **Liquid Glass** ab macOS 26, Trackpad-Haptik und fließende Animationen.
- **Privat:** Alles bleibt auf deinem Mac. Inhalte aus Passwortmanagern (als vertraulich markiert) werden nie gespeichert.
- **Deutsch und Englisch:** Die App folgt der Systemsprache.
- **Sparsam:** im Leerlauf praktisch keine Rechenzeit und rund 18 MB Speicher.

<p align="center">
  <img src="docs/suche.jpg" width="420" alt="Suche">
  <img src="docs/vorschau-bild.jpg" width="420" alt="Vorschau mit erkanntem Text">
</p>

### Bildschirmfoto-Manager

Alle Bildschirmfotos aus deinem Screenshot-Ordner, automatisch nach Thema sortiert (Rechnungen, Code, Chats, Fehlermeldungen …), nach Zeit gruppiert und über ihren Text durchsuchbar. Texterkennung, Objekterkennung und Apple Intelligence laufen dabei vollständig auf deinem Mac.

<p align="center">
  <img src="docs/bildschirmfotos.jpg" width="640" alt="Bildschirmfoto-Manager mit Themen und Zeitabschnitten">
</p>

### Rückblick

Wie viel du kopierst, woher, wann und wie viel Tippzeit Schnipsel dir spart.

<p align="center">
  <img src="docs/rueckblick.jpg" width="640" alt="Rückblick-Dashboard">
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

Im Bildschirmfoto-Manager öffnet die <kbd>Leertaste</kbd> das gewählte Foto in der Übersicht, <kbd>←</kbd> <kbd>→</kbd> blättern.

## Installation

1. Die neueste `Schnipsel-x.y.dmg` unter [Releases](../../releases) laden.
2. Öffnen und **Schnipsel** auf **Programme** ziehen.
3. Schnipsel ist nicht von Apple beglaubigt. Beim ersten Start meldet macOS deshalb, dass die App nicht überprüft werden konnte: **Fertig** klicken, dann unter **Systemeinstellungen → Datenschutz & Sicherheit** auf **Dennoch öffnen**.
4. In den Einstellungen, die sich beim ersten Start öffnen, bei **Bedienungshilfen** auf **Erlauben …** klicken und Schnipsel einschalten. Ohne diese Freigabe wird nur kopiert, nicht eingefügt.

Eine bebilderte Anleitung auf Deutsch und Englisch liegt auch in der DMG.

**Voraussetzungen:** macOS 14 Sonoma oder neuer, Apple-Chip oder Intel. Apple-Intelligence-Aktionen brauchen macOS 26 und einen Mac mit Apple Intelligence; alles andere läuft auch ohne.

### Berechtigungen

| Berechtigung | Wofür |
| --- | --- |
| Bedienungshilfen | Einfügen per simuliertem <kbd>⌘V</kbd> und Position des Textcursors |
| Schreibtisch / Dokumente / Downloads | Bildschirmfotos aus dem Screenshot-Ordner lesen |
| Kamera | Nur für „Vom iPhone importieren“ (Integrationskamera) |

## Datenschutz

- Schnipsel stellt **selbst keine Internetverbindungen** her: keine Analyse, keine Telemetrie, keine Cloud.
- Verlauf, Statistik und Bildschirmfoto-Index liegen unter `~/Library/Application Support/Schnipsel` und sind nur für deinen Benutzer lesbar.
- Texterkennung, Objekterkennung und Apple Intelligence laufen lokal auf dem Gerät.
- Inhalte, die Passwortmanager als vertraulich markieren, werden nie gespeichert. Wer Passwörter ausdrücklich aufbewahren möchte (Opt-in), bekommt sie im Schlüsselbund abgelegt, nie im Verlauf.

## Selbst bauen

Es genügen die Command Line Tools (`xcode-select --install`), Xcode ist nicht nötig.

```bash
./build.sh
```

Das erzeugt `build/Schnipsel.app` (Apple-Chip + Intel) und `build/Schnipsel-<Version>.dmg`.

```bash
./test.sh
```

führt die Tests aus. Ein GitHub-Workflow baut und testet jeden Push und Pull Request.

### Übersetzungen

Die deutschen Texte im Code sind zugleich die Schlüssel, die englischen stehen in `Resources/en.lproj/Localizable.strings`.

```bash
python3 Tools/localize.py
```

liest die Schlüssel aus dem Compiler und meldet fehlende oder unbenutzte Übersetzungen.

### Release veröffentlichen

1. Version in `Resources/Info.plist` erhöhen und `CHANGELOG.md` ergänzen.
2. `./build.sh` auf dem eigenen Mac ausführen, damit das Release mit dem eigenen Zertifikat signiert ist (siehe unten).
3. Einen Tag `vX.Y.Z` setzen und `build/Schnipsel-X.Y.Z.dmg` als Release hochladen.

### Signatur

Ohne Apple-Developer-Account signiert `build.sh` ad hoc. Dann gilt die Freigabe „Bedienungshilfen“ nur für genau diesen Build und muss nach jedem Update neu erteilt werden.

Liegt im Schlüsselbund ein eigenes Codesigning-Zertifikat namens **„Schnipsel“**, nutzt `build.sh` es automatisch. macOS bindet die Freigabe dann an Bundle-ID und Zertifikat, sodass sie Updates übersteht – auch bei allen, die deine Builds verwenden. Signiere Releases deshalb immer mit demselben Zertifikat.

## Aufbau

| Pfad | Inhalt |
| --- | --- |
| `Sources/SchnipselCore` | Verlauf, Suche, Zwischenablage, Speicherung, Erkennung von Codes, Daten und Rechnungen, Statistik – ohne Oberfläche, mit Tests |
| `Sources/Schnipsel/App` | Start, Menüleiste, globales Tastenkürzel, Einstellungen |
| `Sources/Schnipsel/Panel` | Das Verlaufsfenster: Tastatur, Einfügen, Textcursor, Einfüge-Stapel |
| `Sources/Schnipsel/Clipboard` | Beobachten der Zwischenablage, Verlauf und Nutzung im Speicher |
| `Sources/Schnipsel/Screenshots` | Bildschirmfotos finden und im Hintergrund analysieren |
| `Sources/Schnipsel/Services` | Apple Intelligence, Touch ID, Schlüsselbund, Bildwerkzeuge, iPhone-Kamera |
| `Sources/Schnipsel/Views` | SwiftUI-Oberfläche, nach Fenster gegliedert |
| `Sources/Schnipsel/Support` | Hilfen für Übersetzungen; `--snapshot <Ordner>` zeichnet die Bilder dieser Seite mit Beispieldaten |
| `Tests` | Tests für den Kern (Swift Testing) |
| `Tools` | Icon, Anleitung und DMG-Hintergrund, beim Bauen gezeichnet; Demo-GIF und Vorschaubild; Prüfung der Übersetzungen |
| `Resources` | `Info.plist`, Übersetzungen und das Fensterlayout der DMG |
| `docs` | Bilder für diese Seite |

Der Code ist im Sprachmodus Swift 6 mit vollständiger Nebenläufigkeitsprüfung geschrieben.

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

## Mitwirken

Fehlerberichte, Ideen und Pull Requests sind willkommen. Siehe [CONTRIBUTING.md](CONTRIBUTING.md). Sicherheitslücken bitte vertraulich melden, siehe [SECURITY.md](SECURITY.md).
