#!/usr/bin/env bash
# Fast local/CI checks before packaging.
# Systom.Text is a native Swift app (no package.json); this is the project "audit" gate.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "==> Source presence"
test -f SystomText/SystomTextApp.swift
test -f SystomText.xcodeproj/project.pbxproj
test -x scripts/package-dmg.sh
test -x scripts/build.sh
test -x scripts/ensure-systomsyntax.sh
test -f SystomText/Resources/AppIcon-1024.png
test -f SystomText/Resources/AppIcon.icns
test -f SystomText/Assets.xcassets/AppIcon.appiconset/Contents.json

echo "==> Ensuring SystomSyntax v1.0.0"
SYNTAX_SOURCES=()
while IFS= read -r line; do
  SYNTAX_SOURCES+=("$line")
done < <("${ROOT}/scripts/ensure-systomsyntax.sh")
test "${#SYNTAX_SOURCES[@]}" -gt 0

echo "==> Swift syntax / typecheck compile"
SDK="$(xcrun --show-sdk-path)"
ARCH="$(uname -m)"
OUT="${ROOT}/build/check-systom-text"
mkdir -p "${ROOT}/build"

# Bash 3.2-compatible source collection (macOS /bin/bash).
SOURCES=()
while IFS= read -r line; do
  SOURCES+=("$line")
done < <(find "${ROOT}/SystomText" -name '*.swift' | sort)
test "${#SOURCES[@]}" -gt 0

swiftc -parse-as-library \
  -typecheck \
  -target "${ARCH}-apple-macos14.0" \
  -sdk "$SDK" \
  -framework AppKit \
  -framework SwiftUI \
  -framework Carbon \
  -framework ServiceManagement \
  "${SOURCES[@]}" \
  "${SYNTAX_SOURCES[@]}"
# typecheck produces no binary; touch a stamp for CI clarity
date > "${OUT}.stamp"

echo "==> Workflow action pins (Node 24+)"
# Fail if we regress to known Node-20-only majors.
# Org reusable workflows (Shift2Labs/.github/.github/workflows/*@main) are allowed.
if grep -E 'actions/checkout@v4|actions/upload-artifact@v4|softprops/action-gh-release@v2' \
  .github/workflows/*.yml; then
  echo "error: workflow still pins Node-20-era action majors" >&2
  exit 1
fi

echo "==> Logic tests"
./scripts/test.sh

echo "==> Checks passed"
