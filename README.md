# TileKit

[![Release](https://img.shields.io/github/v/release/dbotella/TileKit?include_prereleases&sort=semver)](https://github.com/dbotella/TileKit/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black.svg)](https://www.apple.com/macos/)
[![Swift 6](https://img.shields.io/badge/Swift-6-F05138.svg)](https://swift.org)
[![CI](https://github.com/dbotella/TileKit/actions/workflows/ci.yml/badge.svg)](https://github.com/dbotella/TileKit/actions/workflows/ci.yml)

**Tiling that feels like a Mac.**  
**Drag a window to an edge** — the gesture everyone already knows — then go further with a hold-to-choose wheel when you want the whole desk. **SIP left on**, and only on the Spaces you opt in.

This is a **personal project**. I built it because I needed tiling on my Mac without turning SIP off, and I still use it every day. I’m sharing it because I find it cool — not because I claim it is the right way to manage windows, or a product you should switch to.

If it is useful to you, great. If it isn’t, that’s fine too.

> Playfully doing something difficult, whether useful or not, that is hacking.
>
> — [Richard M. Stallman](https://blogs.gnome.org/raywang/2008/12/29/20-great-quotes-from-richard-m-stallman/)

> Most good programmers do programming not because they expect to get paid or get adulation by the public, but because it is fun to program.
>
> — [Linus Torvalds](https://www.goodreads.com/author/quotes/92867.Linus_Torvalds)

I wanted the Windows / Rectangle edge gesture on a Mac that can also *tile* — without those two fighting each other, and without a SIP-off workflow.

## See it

**Start here:** drag any window to a screen edge. A translucent zone preview appears; release to place. Hold **⌘** while dragging to park near an edge without snapping. After a half, **Snap Assist** lists the other windows with a live fill preview — arrows to browse, **1–9** to pick, **Return** to confirm, **Esc** to cancel. On a tiled Space, left / right / top promote that window as main and reflow the rest — the preview shows the real pave, not a floating half.

<p align="center">
  <img src="docs/media/menu.png" alt="Menu bar — desk header, tiling suggestions, and placement for the current window" width="360" />
  &nbsp;
  <img src="docs/media/selector.png" alt="Layout selector — choose a tiling layout for the current Space" width="420" />
  <br />
  <em>Menu bar · Layout selector (⌃⌥T)</em>
</p>

| Gesture / hold | What you get |
|----------------|----------------|
| **Drag to edge** | **Edge snap** — halves, quarters, thirds, maximize (the door everyone already knows) |
| **⌃⌥** | **Layout wheel** — reorganise the whole desk (BSP, main-pane, grid, …) |
| **⌃⌥⇧** | **Placement compass** — park *one* window from the keyboard |
| **⌃⌥T** | Floating layout selector |

Also: `tilectl` CLI · `tilekitd` daemon · menu bar · Settings (French / English / Español / Português). Stop tiling on the current Space is available as **⌃⌥O** (same as `tilectl off` — undo restores the previous snapshot).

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
  <img src="docs/media/shortcuts.png" alt="Settings — Shortcuts catalogue" width="360" />
  <br />
  <em>Wheels & gestures · Shortcuts catalogue</em>
</p>
<p align="center">
  <img src="docs/media/appearance.png" alt="Settings — Appearance, language, keyboard chrome" width="480" />
  <br />
  <em>Appearance / language / keyboard chrome</em>
</p>

Short motion demos should lead with **drag-to-edge**, then the layout wheel / placement compass as the keyboard level-up — still the main presentation gap.

## Install

### Option A — download the app (easiest)

Grab **`TileKit-*-macos.app.zip`** from the [latest Release](https://github.com/dbotella/TileKit/releases/latest).

```bash
# after unzipping, if Gatekeeper quarantines a downloaded copy:
xattr -cr ~/Downloads/TileKit.app
open ~/Downloads/TileKit.app
```

1. Move to `/Applications` or `~/Applications`
2. Open once (right-click → Open if needed — **not notarized** yet)
3. Grant **Accessibility** (+ **Input Monitoring** for global hotkeys)
4. Quit & relaunch so the event tap picks up the trust

### Option B — build a `.app` from source

```bash
git clone https://github.com/dbotella/TileKit.git
cd TileKit
./scripts/make-app.sh release
open ~/Applications/TileKit.app
```

`make-app.sh` produces a real bundle (ad-hoc signed) so Accessibility sticks to **TileKit**, not Terminal. After every rebuild: Quit & Relaunch.

### Option C — SPM products (developers)

```bash
swift build && swift test
TILECTL="$(swift build --show-bin-path)/tilectl"
"$TILECTL" doctor
"$TILECTL" apply grid --once
```

Needs **macOS 14+**. No SIP changes. No network / telemetry in the engine.

| Artifact | Role |
|----------|------|
| `TileKit` | Library / layout engine (reusable without the app UI) |
| `tilectl` | CLI |
| `tilekitd` | Daemon for dynamic tiling |
| `TileKitApp` | Menu bar app |

**Status:** `0.27.14` · package tests on GitHub-hosted `macos-14` / `macos-15` · FR·EN UI. Homebrew / notarization still to come.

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
- Packaging: `.app` zip + `make-app.sh` are early; no App Store / Homebrew yet
- Space membership uses soft-fail SkyLight bridges

## Inspirations & provenance

**No GPL code** in this tree (Loop / HotkeyClash inspired UX patterns only — clean-room for those).

The BSP / area / Space helpers under `Sources/TileKit/YabaiCore/` are an explicit **Swift port** of yabai (MIT) algorithms — a derivative work, not a clean-room rewrite. Required copyright text: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

| Project | License | What TileKit took |
|---------|---------|-------------------|
| [yabai](https://github.com/koekeishiya/yabai) | MIT | **Port** of BSP / area / Space geometry — **without** SIP / scripting addition |
| [Rectangle](https://github.com/rxhanson/Rectangle) | MIT | AX snap metaphors (reimplemented); notice included |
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
