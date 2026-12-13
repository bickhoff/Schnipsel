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

# Installationspaket: App, Verknüpfung zu „Programme“ und eine Anleitung.
STAGE=build/dmg
DMG="build/Schnipsel-$VERSION.dmg"
rm -rf "$STAGE" build/Schnipsel*.dmg
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Programme"
swift Tools/make_guide.swift "$STAGE/So richtest du Schnipsel ein.pdf" \
    "$APP/Contents/Resources/AppIcon.icns" "$VERSION"
hdiutil create -volname "Schnipsel $VERSION" -srcfolder "$STAGE" -format UDZO -quiet "$DMG"
rm -rf "$STAGE"

echo "Fertig: $APP und $DMG"
