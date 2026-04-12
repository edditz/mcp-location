#!/bin/bash
set -e

echo "Building Swift LocationTool..."

cd swift/LocationTool

# 检查 swift 是否可用
if ! command -v swift &> /dev/null; then
    echo "Error: Swift not found. Please install Swift from https://swift.org"
    exit 1
fi

# 创建输出目录
mkdir -p ../../bin

# 使用 swiftc 直接编译，并嵌入 Info.plist
# -Xlinker -sectcreate 将 Info.plist 嵌入到二进制文件的 __TEXT __info_plist 段
swiftc -O -o ../../bin/location-tool \
    -Xlinker -sectcreate \
    -Xlinker __TEXT \
    -Xlinker __info_plist \
    -Xlinker "$(pwd)/Sources/Info.plist" \
    Sources/main.swift \
    -framework CoreFoundation \
    -framework CoreLocation

echo "Swift binary built: ../../bin/location-tool"

# 创建 .app 包（macOS 定位授权需要通过 .app 包启动）
APP_DIR="../../bin/LocationTool.app"
APP_CONTENTS="$APP_DIR/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"

mkdir -p "$APP_MACOS"
mkdir -p "$APP_CONTENTS/Resources"

# 复制二进制到 .app 包
cp ../../bin/location-tool "$APP_MACOS/location-tool"
chmod +x "$APP_MACOS/location-tool"

# 生成 Info.plist（包含 LSUIElement 使其作为后台应用运行）
cat > "$APP_CONTENTS/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>location-tool</string>
    <key>CFBundleIdentifier</key>
    <string>com.mcp.locationtool3</string>
    <key>CFBundleName</key>
    <string>LocationTool</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSLocationWhenInUseUsageDescription</key>
    <string>MCP Location Server 需要访问您的位置以提供定位服务</string>
</dict>
</plist>
PLIST

echo "App bundle built: $APP_DIR"

cd ../..