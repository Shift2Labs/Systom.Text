#!/usr/bin/env bash
# Shallow-clone SystomSyntax v1.0.0 into .deps for swiftc / CI builds.
# Status messages go to stderr so stdout is only Swift source paths.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEPS="${ROOT}/.deps"
DEST="${DEPS}/SystomSyntax"
REPO_URL="${SYSTOM_SYNTAX_REPO:-https://github.com/Shift2Labs/SystomSyntax.git}"
TAG="${SYSTOM_SYNTAX_TAG:-v1.0.0}"

mkdir -p "$DEPS"

needs_fetch=1
if [[ -d "${DEST}/.git" ]]; then
  current="$(git -C "$DEST" describe --tags --exact-match 2>/dev/null || true)"
  if [[ "$current" == "$TAG" ]]; then
    needs_fetch=0
  fi
fi

if [[ "$needs_fetch" -eq 1 ]]; then
  echo "==> Fetching SystomSyntax ${TAG}" >&2
  rm -rf "$DEST"
  git clone --depth 1 --branch "$TAG" "$REPO_URL" "$DEST" >&2
fi

SOURCES_DIR="${DEST}/Sources/SystomSyntax"
if [[ ! -d "$SOURCES_DIR" ]]; then
  echo "error: SystomSyntax sources missing at ${SOURCES_DIR}" >&2
  exit 1
fi

# Print source paths (one per line) for callers that collect them.
find "$SOURCES_DIR" -name '*.swift' | sort
