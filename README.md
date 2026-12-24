<p align="center">
  <img src="SystomText/Resources/AppIcon-1024.png" width="128" height="128" alt="Systom.Text icon" />
</p>

<h1 align="center">Systom.Text</h1>

Native macOS clipboard viewer, structured text formatter, scratchpad, and cheatsheet utility. Part of the **Systom** suite alongside [Systom.IO](https://github.com/Shift2Labs/Systom.IO) (Finder alternative) and [Systom.Shot](https://github.com/Shift2Labs/Systom.Shot).

**Requirements:** macOS 14+, Swift 5.9+ / Xcode 15+.

Bundle ID: `com.shift2labs.systom.text` · Version: **0.1.0**

App Sandbox is **disabled** so Systom.Text can read and write the system clipboard and fit developer workflows.

## Features (v0.1 scaffold)

- **Clipboard** — live pasteboard monitoring with a short history list
- **Scratchpad** — transient staging notes persisted under Application Support
- **Cheatsheets** — reusable reference sheets (starter JSON tips included)
- **Format JSON** — pretty-print / minify with sorted keys from the editor toolbar
- **Copy** — push the editor contents back to the clipboard

The first window is a minimal two-pane shell (sidebar + monospace editor) meant as a foundation for richer formatting, history, and sheet tooling.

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

./scripts/package-dmg.sh    # Release DMG → dist/Systom.Text-0.1.0.dmg
```

Or open `SystomText.xcodeproj` and run the **SystomText** scheme (⌘R).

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
