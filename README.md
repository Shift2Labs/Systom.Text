<p align="center">
  <img src="SystomText/Resources/AppIcon-1024.png" width="128" height="128" alt="Systom.Text icon" />
</p>

<h1 align="center">Systom.Text</h1>

Native macOS clipboard viewer, structured text transforms, scratchpad, and cheatsheet utility. Part of the **Systom** suite alongside [Systom.IO](https://github.com/Shift2Labs/Systom.IO) (Finder alternative) and [Systom.Shot](https://github.com/Shift2Labs/Systom.Shot).

**Requirements:** macOS 14+, Swift 5.9+ / Xcode 15+.

Bundle ID: `com.shift2labs.systom.text` · Version: **1.2.3**

App Sandbox is **disabled** so Systom.Text can read and write the system clipboard, register a global hotkey, and fit developer workflows.

Systom.Text checks GitHub Releases for updates on launch and every 3 hours, sending only the app version in the User-Agent; no other data.

## Features (v1.0.0)

- **Clipboard (`⌘1`)** — live pasteboard monitor (~0.5s), privacy filters for concealed/transient pasteboard types + ignored password-manager bundle IDs, searchable pinned history, rich inspector with content badges, stats, [SystomSyntax](https://github.com/Shift2Labs/SystomSyntax) highlighting + language pill, Format & Copy / Stage / Save as Cheatsheet
- **Scratchpad (`⌘2`)** — multi-tab ephemeral buffers with debounced autosave, `⌘T` / `⌘W` / `⌘⇧T`, `⌘⇧V` paste clipboard into a new tab, live syntax highlighting (`NSTextStorage`), per-tab language pill (Auto / override), Format + Compact for shell one-liners (`node -e`, `python3 -c`, …), optional wrap + quick diff
- **Transforms (`⌘K`)** — fuzzy command palette for JSON / Base64 / URL / JWT / XML / lines / case / hashing, smart **Format** / **Compact** (shell unwrap, built-in JS formatter, optional CLI tools) with visible failure toasts
- **Cheatsheets (`⌘3`)** — Markdown `.md` sheets under Application Support (configurable folder), starter sheets on first launch, Edit / Rendered views with one-click **Copy** on every fenced code block
- **Menu bar + global hotkey** — status item quick actions + recent clipboard; default `⌃⌥Space` summon/toggle (Carbon, no Accessibility permission)
- **Settings (`⌘,`)** — General / Clipboard / Editor / **Formatters** (stdin→stdout CLI hooks + auto-detect prettier / jq / swift-format / shfmt / ruff)

## Install

1. Download the latest **DMG** from [Releases](https://github.com/Shift2Labs/Systom.Text/releases) (published on `v*` tags)
2. Open the DMG and drag **Systom.Text** into **Applications**
3. Launch from Applications (or Spotlight)

### Gatekeeper note

Ad-hoc builds may show *“Apple cannot check it for malicious software.”* Right-click → **Open** once to confirm. Signed + notarized tags open cleanly when CI secrets are configured.

## Build from source

```bash
./scripts/check.sh          # typecheck + workflow pin guard + logic tests
./scripts/build.sh Debug    # build Systom.Text.app (xcodebuild, swiftc fallback)
open "$(cat build/last-app-path.txt)"

./scripts/package-dmg.sh    # Release DMG → dist/Systom.Text-1.2.3.dmg
```

Or open `SystomText.xcodeproj` and run the **SystomText** scheme (⌘R). Xcode resolves [SystomSyntax](https://github.com/Shift2Labs/SystomSyntax) `v1.0.0` via SwiftPM; `scripts/build.sh` / `scripts/test.sh` / `scripts/check.sh` shallow-clone the same tag into gitignored `.deps/SystomSyntax` for the `swiftc` path.

> Systom.Text is a native Swift app (no `package.json`). `scripts/check.sh` is the local/CI audit gate.

### App icon

Master asset: `SystomText/Resources/AppIcon-1024.png`.

On macOS, regenerate all sizes + `.icns` from any 1024×1024 PNG:

```bash
swift scripts/generate-icons.swift path/to/master-1024.png
```

## CI

| Workflow | Trigger | Jobs |
| --- | --- | --- |
| [`.github/workflows/ci.yml`](.github/workflows/ci.yml) | Push / PR to `main` | `check` (macOS typecheck + tests), `lint` (SwiftLint `--strict`), `security` (gitleaks `v8.30.1`) |
| [`.github/workflows/package.yml`](.github/workflows/package.yml) | `v*` tags (also `main` / manual) | Build `Systom.Text-<version>.dmg`, attach to GitHub Release on tags |

## Suite

| App | Role |
| --- | --- |
| [Systom](https://github.com/Shift2Labs/Systom) | Developer-oriented Finder alternative |
| **Systom.Text** | Clipboard, formatter, scratchpad, cheatsheets |
| Systom.IO | I/O / transfer companion (suite sibling) |
| [Systom.Shot](https://github.com/Shift2Labs/Systom.Shot) | Screenshot utility |

## License

Copyright © Shift2Labs. All rights reserved unless otherwise noted.
