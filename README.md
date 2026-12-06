# TileKit

[![Release](https://img.shields.io/github/v/release/dbotella/TileKit?include_prereleases&sort=semver)](https://github.com/dbotella/TileKit/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black.svg)](https://www.apple.com/macos/)
[![Swift 6](https://img.shields.io/badge/Swift-6-F05138.svg)](https://swift.org)
[![CI](https://github.com/dbotella/TileKit/actions/workflows/ci.yml/badge.svg)](https://github.com/dbotella/TileKit/actions/workflows/ci.yml)

**yabai-class tiling for macOS — without disabling SIP.**

Native Swift 6 toolkit: layout engine, CLI (`tilectl`), daemon (`tilekitd`), and a menu bar app with a layout selector and hold-to-choose wheel.

<p align="center">
  <img src="docs/media/selector.png" alt="TileKit layout selector" width="720" />
</p>

## Why TileKit

| | TileKit | Typical default |
|---|---------|-----------------|
| **SIP** | Stays on | Often disabled (yabai scripting addition) |
| **Scope** | **Per-Space, opt-in** — unmanaged until you choose | Global “tile everything” |
| **Policies** | `Unmanaged` · `Once` · `Dynamic` | One mode for the whole session |
| **UI** | Menu bar selector + ⌃⌥ wheel + Settings | CLI / config only, or snap-only |
| **Stack** | Public Accessibility first; SkyLight soft-fail | Private APIs required for core path |

TileKit is for people who want serious multi-window layouts **and** a Mac that still feels like a Mac.

## Features

- **Layouts:** BSP, grid, columns/rows/thirds, main-pane family, stack, monocle, and more
- **Preview → apply → undo** before you commit
- **Dynamic tiling** via `tilekitd` when you opt a Space in
- **⌃⌥ hold wheel** (Loop-style) with live preview and themes (Catppuccin, Material Ocean, Dracula, …)
- **Colour-vision themes** — deuteranopia, protanopia, tritanopia, achromatopsia (app-wide + wheel)
- **Sidebar Settings** — shortcuts catalogue, wheel, placement, desks, permissions, diagnostics
- **No network, no telemetry, no Homebrew runtime deps** in the engine itself

<p align="center">
  <img src="docs/media/settings.png" alt="TileKit Settings — General" width="360" />
  &nbsp;
  <img src="docs/media/roue-et-gestes.png" alt="TileKit Settings — Wheel" width="360" />
</p>
<p align="center">
  <img src="docs/media/raccourcis.png" alt="TileKit Settings — Shortcuts" width="360" />
  &nbsp;
  <img src="docs/media/apparence.png" alt="TileKit Settings — Appearance" width="360" />
</p>

> UI strings ship in **Français** and **English** (Appearance → Language). Keyboard dispositions cover Auto / AZERTY / QWERTY / QWERTZ.

## Requirements

- macOS 14+
- Xcode / Swift 6 toolchain
- **Accessibility** trusted for the app (and **Input Monitoring** if you use global hotkeys)

No SIP changes. Ad-hoc or local signing is enough for Accessibility once the binary’s code directory hash is stable.

## Quick start

```bash
git clone https://github.com/dbotella/TileKit.git
cd TileKit
swift build
swift test
```

CLI:

```bash
TILECTL="$(swift build --show-bin-path)/tilectl"
"$TILECTL" doctor
"$TILECTL" preview bsp
"$TILECTL" apply grid --once
"$TILECTL" service start
"$TILECTL" apply bsp --dynamic
"$TILECTL" off
"$TILECTL" service stop
```

Menu bar app (debug binary from SPM):

```bash
swift build --product TileKitApp
open "$(swift build --show-bin-path)/TileKitApp"
```

| Artifact | Name |
|----------|------|
| Library | `TileKit` |
| CLI | `tilectl` |
| Daemon | `tilekitd` |
| App | `TileKitApp` (menu bar) |

**Status:** `0.20.2` — FR·EN localization, colour-vision / chrome themes, real ⌘+/⌘− text scaling in selector & menu. A signed `.app` / notarization pipeline is not shipped in this tree yet.

See [docs/USAGE.md](docs/USAGE.md) for `tilectl` examples.

## How it thinks

1. Every Space starts **Unmanaged**.
2. You pick a layout and a policy (`--once` or `--dynamic`) for the **current** Space only.
3. Other Spaces stay untouched — coexistence with Rectangle, Raycast, system tiling, even yabai is intentional.

## Capabilities

| Area | Status |
|------|--------|
| Discovery (`doctor` / displays / spaces / windows) | Working |
| `preview` / `apply --once` / `undo` | Working |
| Daemon + `apply --dynamic` / `off` | Working |
| Menu bar selector, layout wheel, Settings | Working |

## Limitations (honest)

- **Localization** — Français / English (0.20); keyboard dispositions AZERTY / QWERTY.
- **Shortcut editing** — catalogue is read-only; per-binding record / disable later (0.21).
- **Window-ops hotkeys** — focus / swap / rotate exist on the CLI via daemon; built-in global chords not wired yet.
- **Multi-display recipes** — geometry works; remembered per-display desk layouts not done.
- **Scratchpad / subscribe / URL scheme** — not implemented.
- **Packaging** — SPM products here; signed App Store–style bundle not in this mirror.
- **Private APIs** — Space membership uses soft-fail SkyLight bridges; capability degrades when symbols are missing.

## Inspirations (clean-room)

Ideas and observable behavior only — **no vendored upstream sources**.

| Project | License | What TileKit took |
|---------|---------|-------------------|
| [yabai](https://github.com/koekeishiya/yabai) | MIT | BSP / stacking mental model, Space-aware dynamic tiling, CLI/daemon split — **without** SIP |
| [Rectangle](https://github.com/rxhanson/Rectangle) | MIT | AX `setFrame` discipline, snap / green-button metaphors |
| [HotkeyClash](https://github.com/Wunderlandmedia/HotkeyClash) | GPL-2.0 | UX discipline (verdict first, abnormal states) — patterns rewritten |
| [Loop](https://github.com/MrKai77/Loop) | GPL-3.0 | Radial / hold-to-choose wheel as interaction model |
| [AeroSpace](https://github.com/nikitabobko/AeroSpace) | MIT | Proof that serious tiling works with SIP on |
| [Amethyst](https://github.com/ianyh/Amethyst) | MIT | Keyboard-cycled layouts, zero-config baseline |
| macOS Window Tiling (Sequoia+) | — | Coexistence: don’t fight system halves/quarters |

## Community

- [Discussions](https://github.com/dbotella/TileKit/discussions) — questions, setups, ideas
- [Issues](https://github.com/dbotella/TileKit/issues) — bugs and concrete feature requests
- [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [Changelog](CHANGELOG.md)

If TileKit helps your desk, a ⭐ makes the project easier for others to find.

## License

[MIT](LICENSE) — © 2026 Didier Botella \<didierbotella@duck.com\>.
