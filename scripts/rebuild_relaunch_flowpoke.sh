#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_PATH="$ROOT_DIR/Flowpoke/FlowPoke.xcodeproj"
APP_NAME="FlowPoke.app"
APP_INSTALL_PATH="$HOME/Applications/$APP_NAME"

echo "Building FlowPoke..."
xcodebuild \
  -project "$PROJECT_PATH" \
  -scheme "FlowPoke" \
  -destination "platform=macOS" \
  CODE_SIGNING_ALLOWED=NO \
  build

echo "Locating built app..."
APP_SOURCE_PATH="$(
  find "$HOME/Library/Developer/Xcode/DerivedData" \
    -path "*/Build/Products/Release/$APP_NAME" \
    -type d \
    | head -n 1
)"

if [[ -z "$APP_SOURCE_PATH" ]]; then
  echo "Could not find built app in DerivedData." >&2
  exit 1
fi

echo "Installing to $APP_INSTALL_PATH..."
mkdir -p "$HOME/Applications"
ditto "$APP_SOURCE_PATH" "$APP_INSTALL_PATH"

echo "Applying ad-hoc signature..."
codesign --force --deep --sign - "$APP_INSTALL_PATH"

echo "Relaunching app..."
pkill -x FlowPoke >/dev/null 2>&1 || true
open "$APP_INSTALL_PATH"

echo "Done."
