# TileKit

[![Release](https://img.shields.io/github/v/release/dbotella/TileKit?include_prereleases&sort=semver)](https://github.com/dbotella/TileKit/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black.svg)](https://www.apple.com/macos/)
[![Swift 6](https://img.shields.io/badge/Swift-6-F05138.svg)](https://swift.org)
[![CI](https://github.com/dbotella/TileKit/actions/workflows/ci.yml/badge.svg)](https://github.com/dbotella/TileKit/actions/workflows/ci.yml)

**Tiling that feels like a Mac.**  
Layouts, a hold-to-choose wheel, and Rectangle-style placement — with **SIP left on**, and only on the Spaces you opt in.

This is a **personal project**. I built it because I needed tiling on my Mac without turning SIP off, and I still use it every day. I’m sharing it because I find it cool — not because I claim it is the right way to manage windows, or a product you should switch to.

If it is useful to you, great. If it isn’t, that’s fine too.

> Playfully doing something difficult, whether useful or not, that is hacking.
>
> — [Richard M. Stallman](https://blogs.gnome.org/raywang/2008/12/29/20-great-quotes-from-richard-m-stallman/)

> Most good programmers do programming not because they expect to get paid or get adulation by the public, but because it is fun to program.
>
> — [Linus Torvalds](https://www.goodreads.com/author/quotes/92867.Linus_Torvalds)

I wanted yabai-class layouts without a SIP-off workflow, and snappy placement when I just need a window in a zone — without those two fighting each other.

## See it

<p align="center">
  <img src="docs/media/selector.png" alt="Layout selector — choose a tiling layout for the current Space" width="780" />
  <br />
  <em>Layout selector (⌃⌥T) — pick a layout for this Space only</em>
</p>

| Hold | What you get |
|------|----------------|
| **⌃⌥** | **Layout wheel** — reorganise the whole desk (BSP, main-pane, grid, …) |
| **⌃⌥⇧** | **Placement compass** — park *one* window (halves, thirds, quarters, …) |
| **⌃⌥T** | Floating layout selector |
| **⌃⌥O** | Stop tiling on this Space |

Also: `tilectl` CLI · `tilekitd` daemon · menu bar · Settings (French / English).

<p align="center">
  <img src="docs/media/settings.png" alt="Settings — usage profiles Placement / Tiling / Both" width="360" />
  &nbsp;
  <img src="docs/media/placement.png" alt="Settings — Placement / Rectangle-compatible chords" width="360" />
  <br />
  <em>Usage profiles · Placement chords</em>
</p>
<p align="center">
  <img src="docs/media/wheel.png" alt="Settings — Wheel & gestures" width="360" />
  &nbsp;
  <img src="docs/media/appearance.png" alt="Settings — Appearance, language, keyboard chrome" width="360" />
  <br />
  <em>Wheels & gestures · Appearance / keyboard</em>
</p>

Short motion demos (layout wheel + placement compass) are still on the todo list — static shots first, GIFs next.

## Install

### Option A — build from source (developers)

```bash
git clone https://github.com/dbotella/TileKit.git
cd TileKit
swift build && swift test
```

```bash
TILECTL="$(swift build --show-bin-path)/tilectl"
"$TILECTL" doctor
"$TILECTL" preview bsp
"$TILECTL" apply grid --once
"$TILECTL" service start
"$TILECTL" apply bsp --dynamic
"$TILECTL" off
```

```bash
swift build --product TileKitApp
open "$(swift build --show-bin-path)/TileKitApp"
```

### Option B — download the app (experimental)

Each [GitHub Release](https://github.com/dbotella/TileKit/releases) may include a locally signed `TileKit.app.zip`.

1. Download · unzip · move to `/Applications` (or `~/Applications`)
2. Open once (right-click → Open if Gatekeeper complains — this build is **not** notarized yet)
3. Grant **Accessibility** (and **Input Monitoring** for global hotkeys)
4. Quit & relaunch so the event tap picks up the trust

Needs **macOS 14+**. No SIP changes. No network / telemetry in the engine.

| Artifact | Role |
|----------|------|
| `TileKit` | Library / layout engine (reusable without the app UI) |
| `tilectl` | CLI |
| `tilekitd` | Daemon for dynamic tiling |
| `TileKitApp` | Menu bar app |

**Status:** `0.27.14` — **360** automated tests in the package · CI on Apple Silicon + Intel self-hosted runners · FR·EN UI. Notarization / Homebrew still to come.

More CLI detail → [docs/USAGE.md](docs/USAGE.md)

## How it thinks

1. Every Space starts **Unmanaged**.
2. You choose a layout + policy (`--once` / `--dynamic`) for the **current** Space only.
3. Other Spaces stay untouched — Rectangle, Raycast, system tiling, even yabai can coexist.

## Honest limitations

Spare-time software. It works on my machines (Apple Silicon + Intel). Expect gaps.

- Shortcut catalogue is mostly read-only
- Multi-display *remembered* desk recipes aren’t done
- Scratchpad / URL scheme / subscribe: not implemented
- Packaging: `.app` zip is early; no App Store / Homebrew yet
- Space membership uses soft-fail SkyLight bridges

## Inspirations & provenance

Ideas and observable behavior from other tools — **no GPL sources** in this tree. Some BSP / area geometry helpers are an explicit **Swift port** of yabai MIT algorithms; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for the required copyright text.

| Project | License | What TileKit took |
|---------|---------|-------------------|
| [yabai](https://github.com/koekeishiya/yabai) | MIT | BSP / area geometry port + Spaces mental model — **without** SIP / SA |
| [Rectangle](https://github.com/rxhanson/Rectangle) | MIT | AX snap metaphors (reimplemented) |
| [Loop](https://github.com/MrKai77/Loop) | GPL-3.0 | Hold-to-choose wheel as UX idea only |
| [AeroSpace](https://github.com/nikitabobko/AeroSpace) | MIT | Proof that serious tiling works with SIP on |
| [Amethyst](https://github.com/ianyh/Amethyst) | MIT | Keyboard-cycled layouts |
| macOS Window Tiling (Sequoia+) | — | Don’t fight system halves/quarters |

## Community

No product team. No roadmap you should depend on. If something’s broken or unclear, say so.

- [Discussions](https://github.com/dbotella/TileKit/discussions) · [Issues](https://github.com/dbotella/TileKit/issues)
- [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [Changelog](CHANGELOG.md) · [Third-party notices](THIRD_PARTY_NOTICES.md)

If TileKit makes your desk a little nicer, a ⭐ helps other people stumble on it.

## License

[MIT](LICENSE) — © 2026 Didier Botella \<didierbotella@duck.com\>.

I chose MIT so anyone can take the code, reuse it, fork it, or build on it. If something here helps you — take it.
