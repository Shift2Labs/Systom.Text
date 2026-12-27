#!/usr/bin/env bash
# Compile and run lightweight logic tests (no XCTest / Xcode required).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

SDK="$(xcrun --show-sdk-path)"
ARCH="$(uname -m)"
OUT="${ROOT}/build/systom-text-tests"
mkdir -p "${ROOT}/build"

echo "==> Ensuring SystomSyntax v1.0.0"
SYNTAX_SOURCES=()
while IFS= read -r line; do
  SYNTAX_SOURCES+=("$line")
done < <("${ROOT}/scripts/ensure-systomsyntax.sh")

LOGIC_SOURCES=()
while IFS= read -r line; do
  LOGIC_SOURCES+=("$line")
done < <(
  find "${ROOT}/SystomText/Models" "${ROOT}/SystomText/Engines" "${ROOT}/SystomText/Services" \
    -name '*.swift' | sort
)

echo "==> Compiling logic tests"
swiftc \
  -parse-as-library \
  -O \
  -target "${ARCH}-apple-macos14.0" \
  -sdk "$SDK" \
  -framework AppKit \
  -framework SwiftUI \
  -framework Carbon \
  -framework ServiceManagement \
  -o "$OUT" \
  Tests/SystomTextLogicTests.swift \
  Tests/ClipboardHistoryTrayLogicTests.swift \
  Tests/UpdateCheckerLogicTests.swift \
  "${LOGIC_SOURCES[@]}" \
  "${SYNTAX_SOURCES[@]}"

echo "==> Running logic tests"
"$OUT"
echo "==> Tests passed"
