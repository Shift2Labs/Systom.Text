#!/usr/bin/env bash
# Local Debug/Release build of Systom.Text.app (swiftc fallback if xcodebuild fails).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CONFIG="${1:-Debug}"
DERIVED="${ROOT}/build/DerivedData"
SWIFTC_OUT="${ROOT}/build/swiftc-app"
APP_NAME="Systom.Text.app"
SCHEME="SystomText"

collect_syntax_sources() {
  local sources=()
  while IFS= read -r line; do
    sources+=("$line")
  done < <("${ROOT}/scripts/ensure-systomsyntax.sh")
  printf '%s\n' "${sources[@]}"
}

build_xcode() {
  if ! xcodebuild \
    -project "${ROOT}/SystomText.xcodeproj" \
    -scheme "$SCHEME" \
    -configuration "$CONFIG" \
    -derivedDataPath "$DERIVED" \
    -destination "platform=macOS" \
    CODE_SIGN_IDENTITY="${CODE_SIGN_IDENTITY:--}" \
    build; then
    return 1
  fi
  local app="${DERIVED}/Build/Products/${CONFIG}/${APP_NAME}"
  [[ -d "$app" ]] || return 1
  echo "$app"
}

build_swiftc() {
  local sdk arch app macos_dir
  sdk="$(xcrun --show-sdk-path)"
  arch="$(uname -m)"
  app="${SWIFTC_OUT}/${APP_NAME}"
  macos_dir="${app}/Contents/MacOS"
  mkdir -p "$macos_dir" "${app}/Contents/Resources"

  local flags=()
  if [[ "$CONFIG" == "Release" ]]; then
    flags+=(-O -whole-module-optimization)
  else
    flags+=(-Onone -g)
  fi

  local sources=()
  while IFS= read -r line; do
    sources+=("$line")
  done < <(find "${ROOT}/SystomText" -name '*.swift' | sort)

  local syntax_sources=()
  while IFS= read -r line; do
    syntax_sources+=("$line")
  done < <(collect_syntax_sources)

  swiftc -parse-as-library \
    "${flags[@]}" \
    -target "${arch}-apple-macos14.0" \
    -sdk "$sdk" \
    -framework AppKit \
    -framework SwiftUI \
    -framework Carbon \
    -framework ServiceManagement \
    -o "${macos_dir}/Systom.Text" \
    "${sources[@]}" \
    "${syntax_sources[@]}"

  cat > "${app}/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleExecutable</key><string>Systom.Text</string>
	<key>CFBundleIdentifier</key><string>com.shift2labs.systom.text</string>
	<key>CFBundleIconFile</key><string>AppIcon</string>
	<key>CFBundleIconName</key><string>AppIcon</string>
	<key>CFBundleName</key><string>Systom.Text</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>1.1.0</string>
	<key>CFBundleVersion</key><string>1</string>
	<key>LSMinimumSystemVersion</key><string>14.0</string>
	<key>NSPrincipalClass</key><string>NSApplication</string>
	<key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
EOF
  printf 'APPL????' > "${app}/Contents/PkgInfo"
  if [[ -f "${ROOT}/SystomText/Resources/AppIcon.icns" ]]; then
    cp "${ROOT}/SystomText/Resources/AppIcon.icns" "${app}/Contents/Resources/AppIcon.icns"
  fi

  codesign --force --deep --sign "${CODE_SIGN_IDENTITY:--}" "$app" >/dev/null 2>&1 || true
  echo "$app"
}

echo "==> Ensuring SystomSyntax v1.0.0"
collect_syntax_sources >/dev/null

echo "==> Building Systom.Text (${CONFIG})"
if APP_PATH="$(build_xcode 2>/tmp/systom-text-build-xcode.log)"; then
  :
else
  echo "warning: xcodebuild failed; falling back to swiftc (see /tmp/systom-text-build-xcode.log)"
  APP_PATH="$(build_swiftc)"
fi

echo "==> App: ${APP_PATH}"
echo "${APP_PATH}" > "${ROOT}/build/last-app-path.txt"
