#!/bin/bash
set -e

echo "Building Swift LocationTool..."

cd swift/LocationTool

# 检查 swift 是否可用
if ! command -v swift &> /dev/null; then
    echo "Error: Swift not found. Please install Swift from https://swift.org"
    exit 1
fi

# 构建 release 版本
swift build -c release

# 检查 binary 是否存在
BUILD_PATH=".build/release/LocationTool"

if [ -f "$BUILD_PATH" ]; then
    mkdir -p ../../bin
    cp "$BUILD_PATH" ../../bin/location-tool
    echo "Swift binary built: ../../bin/location-tool"
else
    echo "Warning: Expected binary not found at $BUILD_PATH"
    echo "Trying alternative architecture-specific path..."
    # Swift 6+ 可能使用不同的路径
    ARCH=$(uname -m)
    ALT_BUILD_PATH=".build/release/${ARCH}-apple-macosx/LocationTool"
    if [ -f "$ALT_BUILD_PATH" ]; then
        mkdir -p ../../bin
        cp "$ALT_BUILD_PATH" ../../bin/location-tool
        echo "Swift binary built: ../../bin/location-tool"
    else
        echo "Error: Could not find built binary. Please check Swift build output."
        exit 1
    fi
fi

cd ../..