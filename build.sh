#!/bin/bash
# Baut Schnipsel.app für Apple-Chip und Intel sowie ein DMG zum Weitergeben nach ./build.
# Braucht nur die Command Line Tools.
set -euo pipefail
cd "$(dirname "$0")"

VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Resources/Info.plist)
SCRATCH=.build/universal

# Ein Build je Prozessor, danach zu einer App zusammengefügt.
for ARCH in arm64 x86_64; do
    swift build -c release --triple "$ARCH-apple-macosx14.0" --scratch-path "$SCRATCH/$ARCH"
done

APP=build/Schnipsel.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create -output "$APP/Contents/MacOS/Schnipsel" \
    "$SCRATCH/arm64/arm64-apple-macosx/release/Schnipsel" \
    "$SCRATCH/x86_64/x86_64-apple-macosx/release/Schnipsel"
strip -x "$APP/Contents/MacOS/Schnipsel"
cp Resources/Info.plist "$APP/Contents/"
cp LICENSE.md "$APP/Contents/Resources/"
cp -R Resources/en.lproj Resources/de.lproj "$APP/Contents/Resources/"

swift Tools/make_icon.swift build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf build/AppIcon.iconset

# Kein Entwicklerkonto nötig. Gibt es im Schlüsselbund ein selbst erstelltes
# Codesigning-Zertifikat namens "Schnipsel", bleibt die Freigabe „Bedienungshilfen“
# auch nach einem neuen Build erhalten – auf diesem Mac und bei allen, die die App bekommen.
# Sonst wird ad hoc signiert.
IDENTITY="-"
if security find-identity -p codesigning | grep -q '"Schnipsel"'; then
    IDENTITY="Schnipsel"
fi
codesign --force --sign "$IDENTITY" "$APP"

# Installationspaket: App, Verknüpfung zu „Programme“, Anleitung und gestaltetes Fenster.
# Fensterlayout und Hintergrund stammen aus Resources/dmg/DS_Store, das einmalig mit Finder
# erstellt wurde. Es verweist auf den Laufwerksnamen, daher muss VOLUME so bleiben.
VOLUME="Schnipsel Installation"
# Englisch und Deutsch in einer Datei. Der Name muss zu Resources/dmg/DS_Store passen.
GUIDE="Start Here · Hier geht’s los.pdf"
STAGE=build/dmg
DMG="build/Schnipsel-$VERSION.dmg"
rm -rf "$STAGE" build/Schnipsel*.dmg
mkdir -p "$STAGE/.background"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Programme"
swift Tools/make_guide.swift "$STAGE/$GUIDE" \
    "$APP/Contents/Resources/AppIcon.icns" "$VERSION"
swift Tools/make_dmg_background.swift build/background
tiffutil -cathidpicheck build/background/background.png build/background/background@2x.png \
    -out "$STAGE/.background/background.tiff" 2>/dev/null
rm -rf build/background
cp Resources/dmg/DS_Store "$STAGE/.DS_Store"
hdiutil create -volname "$VOLUME" -srcfolder "$STAGE" -fs HFS+ -format UDZO -quiet "$DMG"
rm -rf "$STAGE"

echo "Fertig: $APP und $DMG"
