# Änderungen

Alle nennenswerten Änderungen an Schnipsel. Das Format folgt [Keep a Changelog](https://keepachangelog.com/de/1.1.0/), die Versionen [Semantic Versioning](https://semver.org/lang/de/).

## [1.6.2] – 2026-12-14

### Neu
- Kopierte Dateien zeigen in der Vorschau ein Quick-Look-Bild, etwa die erste Seite eines PDFs; mehrere Dateien bekommen kleine Vorschauen statt Icons.

### Verbessert
- Bildschirmfoto-Manager: Die <kbd>Leertaste</kbd> öffnet die Übersicht von macOS wie im Finder. Sie zeigt das ganze Bildschirmfoto, lässt sich vergrößern und auf Vollbild stellen; <kbd>←</kbd> <kbd>→</kbd> blättern weiter.

## [1.6.1] – 2026-12-14

### Behoben
- Absturz kurz nach dem Start, sobald etwas kopiert wurde (seit 1.5.3). Das Speichern der Statistik und des Bildschirmfoto-Index lief im Hintergrund mit der Isolation des Hauptthreads, was Swift 6 zur Laufzeit abbricht. Dasselbe betraf die Rückmeldung von Touch ID.

## [1.6.0] – 2026-12-14

### Neu
- Englische Oberfläche: Schnipsel folgt der Systemsprache (Deutsch oder Englisch).
- README auf Englisch, die deutsche Fassung liegt in `README.de.md`.
- Die Anleitung in der DMG enthält eine englische und eine deutsche Fassung, der DMG-Hintergrund ist zweisprachig.
- `Tools/localize.py` prüft, ob jeder Text im Code übersetzt ist.

### Verbessert
- Datums- und Prozentangaben richten sich nach den Regionseinstellungen.
- Apple Intelligence schlägt Titel für Bildschirmfotos in der Sprache der Oberfläche vor.

## [1.5.3] – 2026-12-14

### Neu
- Bildschirmfoto-Manager: <kbd>Leertaste</kbd> zeigt das gewählte Foto groß, <kbd>←</kbd> <kbd>→</kbd> blättern, <kbd>esc</kbd> schließt.

### Verbessert
- Bildschirmfoto-Manager scrollt flüssig: ein einziges träges Raster, Vorschaubilder werden im Hintergrund dekodiert und zwischengespeichert.
- Keine Hover-Effekte, während das Raster unter dem ruhenden Zeiger durchrollt.

## [1.5.2] – 2026-12-14

### Neu
- <kbd>⌘1</kbd>–<kbd>⌘9</kbd> fügen bei offenem Panel ein, genau wie <kbd>1</kbd>–<kbd>9</kbd>.

### Behoben
- „Vom iPhone importieren“ findet iPhone und iPad wieder (derselbe Systemeintrag wie im Finder).
- Verlauf: Ruckeln beim Scrollen und eine nachfedernde Auswahl unter dem Zeiger.

## [1.5.1] – 2026-12-14

### Verbessert
- Bildschirmfoto-Manager neu gestaltet: Themen-Galerie, zugeschnittene Kacheln, Hover-Aktionen, Analyse-Fortschritt.

## [1.5.0] – 2026-12-14

### Neu
- Aktionen mit <kbd>⌘K</kbd>, auch mit Apple Intelligence (korrigieren, zusammenfassen, umformulieren, übersetzen).
- Motiv freistellen, QR-Code, AirDrop.
- Einfüge-Stapel, Einmalcodes mit Countdown, erkannte Daten als Aktionen, Rechnen im Verlauf.
- Touch-ID-Sperre und Passwörter als Opt-in im Schlüsselbund.
- Dokumente mit der iPhone-Kamera scannen.
- Rückblick-Dashboard und Bildschirmfoto-Manager.
- Menüleisten-Symbol zeigt neue Einträge, Handoff-Kennzeichnung.

## [1.4.0] – 2026-12-13

### Verbessert
- Sichtbare Texterkennung mit Scan-Strahl und aufleuchtenden Zeilen.

## [1.3.2] – 2026-12-13

### Behoben
- Zugriff auf den Screenshot-Ordner wird aktiv angefragt, damit Bildschirmfotos zuverlässig erscheinen.

## [1.3.1] – 2026-12-13

### Behoben
- Bildschirmfotos aus geschützten Ordnern (Schreibtisch) werden erkannt.

## [1.3.0] – 2026-12-13

### Neu
- Bildschirmfotos erscheinen im Verlauf (abschaltbar).
- Einfügen ohne Formatierung ist abschaltbar; <kbd>⇧</kbd> dreht die Einstellung um.

## [1.2.0] – 2026-12-13

Erste veröffentlichte Version: Verlauf auf <kbd>⌘1</kbd>, Einfügen mit <kbd>1</kbd>–<kbd>9</kbd>, Suche, Vorschau, Texterkennung, Anheften, Ziehen & Ablegen, Liquid Glass.

[1.6.2]: ../../releases/tag/v1.6.2
[1.6.1]: ../../releases/tag/v1.6.1
[1.6.0]: ../../releases/tag/v1.6.0
[1.5.3]: ../../releases/tag/v1.5.3
[1.5.2]: ../../releases/tag/v1.5.2
[1.5.1]: ../../releases/tag/v1.5.1
[1.5.0]: ../../releases/tag/v1.5.0
[1.4.0]: ../../releases/tag/v1.4.0
[1.3.2]: ../../releases/tag/v1.3.2
[1.3.1]: ../../releases/tag/v1.3.1
[1.3.0]: ../../releases/tag/v1.3.0
[1.2.0]: ../../releases/tag/v1.2.0
