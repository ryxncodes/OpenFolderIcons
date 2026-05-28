#!/bin/sh
set -eu

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/.build/OpenFolderIcons.app"
ZIP_PATH="$ROOT_DIR/.build/OpenFolderIcons.zip"

: "${DEVELOPER_ID_APPLICATION:?Set DEVELOPER_ID_APPLICATION to your certificate name, for example: Developer ID Application: Your Name (TEAMID)}"
: "${APPLE_NOTARY_PROFILE:?Set APPLE_NOTARY_PROFILE to a notarytool keychain profile name.}"

"$ROOT_DIR/Scripts/package-app.sh"

codesign --force --timestamp --options runtime \
  --sign "$DEVELOPER_ID_APPLICATION" \
  "$APP_DIR/OpenFolderIcons_FolderIconCore.bundle"

codesign --force --timestamp --options runtime \
  --sign "$DEVELOPER_ID_APPLICATION" \
  "$APP_DIR"

codesign --verify --deep --strict --verbose=2 "$APP_DIR"
spctl --assess --type execute --verbose=4 "$APP_DIR" || true

rm -f "$ZIP_PATH"
ditto -c -k --keepParent "$APP_DIR" "$ZIP_PATH"

xcrun notarytool submit "$ZIP_PATH" \
  --keychain-profile "$APPLE_NOTARY_PROFILE" \
  --wait

xcrun stapler staple "$APP_DIR"
xcrun stapler validate "$APP_DIR"

echo "Signed and notarized $APP_DIR"
