#!/bin/bash
# Builds and signs dist/Anglais.app. With --install, also puts it in /Applications and opens it.
# Set UNIVERSAL=1 to also run on Intel Macs.
set -euo pipefail
cd "$(dirname "$0")/.."

# A stable signature keeps the Accessibility permission across builds. Set SIGN_IDENTITY to choose one.
find_identity() { security find-identity -v -p codesigning | awk -v kind="$1" '$0 ~ kind {print $2; exit}'; }
identity="${SIGN_IDENTITY:-$(find_identity "Developer ID Application")}"
identity="${identity:-$(find_identity "Apple Development")}"
options=(--options runtime --timestamp)
if [ "${identity:--}" = "-" ]; then
    echo "Signing for this Mac only: macOS will ask for the Accessibility permission again after every build."
    identity="-"
    options=()
fi

flags=(-c release)
[ -n "${UNIVERSAL:-}" ] && flags+=(--arch arm64 --arch x86_64)
swift build "${flags[@]}"
app=dist/Anglais.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build "${flags[@]}" --show-bin-path)/Anglais" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"

if [ ! -f Resources/AppIcon.icns ]; then
    iconset="$(mktemp -d)/AppIcon.iconset"
    mkdir "$iconset"
    swiftc -parse-as-library Sources/Anglais/Design/Theme.swift scripts/icon.swift -o .build/icon-maker
    .build/icon-maker "$iconset"
    iconutil -c icns "$iconset" -o Resources/AppIcon.icns
fi
cp Resources/AppIcon.icns "$app/Contents/Resources/"
codesign --force ${options[@]+"${options[@]}"} --sign "$identity" "$app"
codesign --verify --strict "$app"

if [ "${1:-}" = "--install" ]; then
    pkill -x Anglais || true
    rm -rf /Applications/Anglais.app
    ditto "$app" /Applications/Anglais.app
    open /Applications/Anglais.app
fi
