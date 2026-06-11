#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP="NaturalScrollToggle.app"
BIN_NAME="NaturalScrollToggle"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/Info.plist"

echo "Compiling..."
swiftc -O main.swift \
    -o "$APP/Contents/MacOS/$BIN_NAME" \
    -framework AppKit \
    -framework ServiceManagement

echo "Signing (ad-hoc)..."
codesign --force --sign - "$APP"

echo "Built ./$APP"
