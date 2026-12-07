# TileKit

[![Release](https://img.shields.io/github/v/release/dbotella/TileKit?include_prereleases&sort=semver)](https://github.com/dbotella/TileKit/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black.svg)](https://www.apple.com/macos/)
[![Swift 6](https://img.shields.io/badge/Swift-6-F05138.svg)](https://swift.org)
[![CI](https://github.com/dbotella/TileKit/actions/workflows/ci.yml/badge.svg)](https://github.com/dbotella/TileKit/actions/workflows/ci.yml)

This is a **personal project**. I built it because I needed tiling on my Mac without turning SIP off, and I still use it every day. I’m sharing it because I find it cool — not because I claim it is the right way to manage windows, or a product you should switch to.

If it is useful to you, great. If it isn’t, that’s fine too.

> Playfully doing something difficult, whether useful or not, that is hacking.
>
> — [Richard M. Stallman](https://blogs.gnome.org/raywang/2008/12/29/20-great-quotes-from-richard-m-stallman/)

> Most good programmers do programming not because they expect to get paid or get adulation by the public, but because it is fun to program.
>
> — [Linus Torvalds](https://www.goodreads.com/author/quotes/92867.Linus_Torvalds)

Native Swift 6: a layout engine, a CLI (`tilectl`), a small daemon (`tilekitd`), and a menu bar app (selector, hold-to-choose wheels, Settings). SIP stays on. Tiling is **per-Space and opt-in**.

<p align="center">
  <img src="docs/media/selector.png" alt="TileKit layout selector" width="720" />
</p>

## What it does (for me)

I wanted yabai-style layouts without a SIP-off workflow, and Rectangle-style snaps when I just want a window in a zone — without those two fighting each other.

- **Layouts** on a Space you choose: BSP, grid, columns/rows/thirds, main-pane family, stack, monocle, …
- **Preview → apply → undo**
- **Dynamic tiling** via `tilekitd` when that Space is opted in
- **⌃⌥ hold wheel** for layouts; a second wheel for **placement** (halves, thirds, quarters, …)
- **Settings** with a sidebar: shortcuts, wheel, placement, desks, permissions, diagnostics
- **French / English** UI strings, keyboard dispositions (Auto / AZERTY / QWERTY / QWERTZ)
- No network, no telemetry in the engine itself

<p align="center">
  <img src="docs/media/settings.png" alt="TileKit Settings — General" width="360" />
  &nbsp;
  <img src="docs/media/placement.png" alt="TileKit Settings — Placement" width="360" />
</p>
<p align="center">
  <img src="docs/media/wheel.png" alt="TileKit Settings — Wheel" width="360" />
  &nbsp;
  <img src="docs/media/shortcuts.png" alt="TileKit Settings — Shortcuts" width="360" />
</p>
<p align="center">
  <img src="docs/media/appearance.png" alt="TileKit Settings — Appearance" width="360" />
</p>

## Requirements

- macOS 14+
- Xcode / Swift 6 toolchain
- **Accessibility** trusted (and **Input Monitoring** if you use global hotkeys)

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

**Status:** `0.27.14` — placement compass wheel, Rectangle-style snaps, FR·EN UI. There is no signed / notarized `.app` in this tree.

See [docs/USAGE.md](docs/USAGE.md) for `tilectl` examples.

## How it thinks

1. Every Space starts **Unmanaged**.
2. You pick a layout and a policy (`--once` or `--dynamic`) for the **current** Space only.
3. Other Spaces stay untouched — coexistence with Rectangle, Raycast, system tiling, even yabai is intentional.

## Honest limitations

This is spare-time software. It works on my machines (Apple Silicon Studio + Intel Macs). It will have gaps.

- Shortcut catalogue is mostly read-only (record / disable per binding is incomplete).
- Multi-display *remembered* desk recipes are not done.
- Scratchpad / URL scheme / subscribe: not implemented.
- Packaging: SPM products here; no App Store bundle.
- Space membership uses soft-fail SkyLight bridges; it degrades when those symbols are missing.

## Inspirations (clean-room)

Ideas and observable behavior only — **no vendored upstream sources**.

| Project | License | What I borrowed as an idea |
|---------|---------|----------------------------|
| [yabai](https://github.com/koekeishiya/yabai) | MIT | BSP / stacking, Space-aware dynamic tiling, CLI/daemon — **without** SIP |
| [Rectangle](https://github.com/rxhanson/Rectangle) | MIT | AX `setFrame` discipline, snap / zone metaphors |
| [Loop](https://github.com/MrKai77/Loop) | GPL-3.0 | Radial / hold-to-choose wheel |
| [AeroSpace](https://github.com/nikitabobko/AeroSpace) | MIT | Serious tiling with SIP on |
| [Amethyst](https://github.com/ianyh/Amethyst) | MIT | Keyboard-cycled layouts |
| macOS Window Tiling (Sequoia+) | — | Don’t fight system halves/quarters |

## Community

No product team, no roadmap you should depend on. Issues and discussions are welcome if something is broken or unclear.

- [Discussions](https://github.com/dbotella/TileKit/discussions)
- [Issues](https://github.com/dbotella/TileKit/issues)
- [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [Changelog](CHANGELOG.md)

## License

[MIT](LICENSE) — © 2026 Didier Botella \<didierbotella@duck.com\>.

I chose MIT so anyone can take the code, reuse it, fork it, or build on it — no drama. If something here helps you, take it.
