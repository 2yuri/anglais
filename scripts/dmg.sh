#!/bin/bash
# Builds a signed disk image to share, dist/anglais-<version>.dmg, for Apple silicon and Intel.
# Needs uv (https://docs.astral.sh/uv) and a Developer ID Application certificate.
#
# To notarize it too, so it opens on other Macs without a warning, pass notarytool's own sign-in options:
#   NOTARY_OPTIONS="--keychain-profile <name>" scripts/dmg.sh
#   NOTARY_OPTIONS="--key <file.p8> --key-id <id> --issuer <id>" scripts/dmg.sh
set -euo pipefail
cd "$(dirname "$0")/.."

identity="$(security find-identity -v -p codesigning | awk '/Developer ID Application/ {print $2; exit}')"
[ -n "$identity" ] || { echo "Sharing the app needs a Developer ID Application certificate." >&2; exit 1; }

UNIVERSAL=1 SIGN_IDENTITY="$identity" scripts/build.sh
version="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Resources/Info.plist)"
dmg="dist/anglais-$version.dmg"

read -ra notary <<< "${NOTARY_OPTIONS:-}"
notarize() { xcrun notarytool submit "$1" "${notary[@]}" --wait --timeout 15m; }

if [ -n "${NOTARY_OPTIONS:-}" ]; then
    # The app gets its own ticket, so it also opens offline after it is copied out of the image.
    ditto -c -k --keepParent dist/Anglais.app dist/Anglais.zip
    notarize dist/Anglais.zip
    rm dist/Anglais.zip
    xcrun stapler staple dist/Anglais.app
fi

rm -f "$dmg"
uvx dmgbuild==2.0.0 -s scripts/dmg-settings.py anglais "$dmg"
codesign --force --timestamp --sign "$identity" "$dmg"

if [ -n "${NOTARY_OPTIONS:-}" ]; then
    notarize "$dmg"
    xcrun stapler staple "$dmg"
fi
echo "$dmg"
