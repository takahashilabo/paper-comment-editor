#!/bin/bash
# Macアプリ「論文コメントエディタ.app」をビルドする（Xcode不要。コマンドラインツールのswiftcを使用）
set -e
cd "$(dirname "$0")"
APP="論文コメントエディタ.app"
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O app/main.swift -o "$APP/Contents/MacOS/PaperComment" -framework Cocoa -framework WebKit
pwd > "$APP/Contents/Resources/projectdir.txt"
cat > "$APP/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>論文コメントエディタ</string>
<key>CFBundleDisplayName</key><string>論文コメントエディタ</string>
<key>CFBundleIdentifier</key><string>local.paper-comment-editor</string>
<key>CFBundleExecutable</key><string>PaperComment</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1.0</string>
<key>LSMinimumSystemVersion</key><string>12.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSAppleEventsUsageDescription</key><string>Wordを操作してDOCXをPDFに変換するため</string>
<key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
</dict></plist>
P
codesign --force --sign - "$APP" 2>&1 | tail -1
echo "できました: $PWD/$APP"
