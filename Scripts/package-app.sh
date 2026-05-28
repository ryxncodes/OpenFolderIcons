#!/bin/sh
set -eu

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/.build/OpenFolderIcons.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

cd "$ROOT_DIR"
swift build -c release

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$ROOT_DIR/.build/release/OpenFolderIcons" "$MACOS_DIR/OpenFolderIcons"
cp -R "$ROOT_DIR/.build/release/OpenFolderIcons_FolderIconCore.bundle" "$APP_DIR/OpenFolderIcons_FolderIconCore.bundle"

cat > "$CONTENTS_DIR/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "https://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>OpenFolderIcons</string>
  <key>CFBundleIdentifier</key>
  <string>dev.openfoldericons.app</string>
  <key>CFBundleName</key>
  <string>Open Folder Icons</string>
  <key>CFBundleDisplayName</key>
  <string>Open Folder Icons</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>0.1.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSAppleEventsUsageDescription</key>
  <string>Open Folder Icons uses Finder automation to refresh Finder windows after folder icons change.</string>
  <key>NSServices</key>
  <array>
    <dict>
      <key>NSMenuItem</key>
      <dict>
        <key>default</key>
        <string>Apply Folder Icon</string>
      </dict>
      <key>NSMessage</key>
      <string>applyFolderIcon</string>
      <key>NSSendFileTypes</key>
      <array>
        <string>public.folder</string>
      </array>
      <key>NSRequiredContext</key>
      <dict>
        <key>NSTextContent</key>
        <string>FilePath</string>
      </dict>
      <key>NSPortName</key>
      <string>OpenFolderIcons</string>
    </dict>
    <dict>
      <key>NSMenuItem</key>
      <dict>
        <key>default</key>
        <string>Reset Folder Icon</string>
      </dict>
      <key>NSMessage</key>
      <string>resetFolderIcon</string>
      <key>NSSendFileTypes</key>
      <array>
        <string>public.folder</string>
      </array>
      <key>NSRequiredContext</key>
      <dict>
        <key>NSTextContent</key>
        <string>FilePath</string>
      </dict>
      <key>NSPortName</key>
      <string>OpenFolderIcons</string>
    </dict>
    <dict>
      <key>NSMenuItem</key>
      <dict>
        <key>default</key>
        <string>Re-roll Folder Icon</string>
      </dict>
      <key>NSMessage</key>
      <string>rerollFolderIcon</string>
      <key>NSSendFileTypes</key>
      <array>
        <string>public.folder</string>
      </array>
      <key>NSRequiredContext</key>
      <dict>
        <key>NSTextContent</key>
        <string>FilePath</string>
      </dict>
      <key>NSPortName</key>
      <string>OpenFolderIcons</string>
    </dict>
  </array>
  <key>NSHumanReadableCopyright</key>
  <string>Open source folder icon utility.</string>
</dict>
</plist>
PLIST

echo "Created $APP_DIR"
