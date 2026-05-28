#!/bin/sh
set -eu

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/.build/OpenFolderIcons.app"
DIST_DIR="$ROOT_DIR/.build/dist"
ZIP_PATH="$DIST_DIR/OpenFolderIcons-unsigned.zip"

"$ROOT_DIR/Scripts/package-app.sh"

rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR"
ditto -c -k --keepParent "$APP_DIR" "$ZIP_PATH"

cat > "$DIST_DIR/README-unsigned.txt" <<'TEXT'
Open Folder Icons unsigned build

This build is not signed or notarized with Apple Developer ID.

On first launch, macOS may block it as coming from an unidentified developer.
To open it anyway, Control-click or right-click OpenFolderIcons.app, choose Open,
then confirm the warning.

For maximum trust and convenience, build from source or use a signed/notarized
release if one is available.
TEXT

echo "Created $ZIP_PATH"
