# TileKit

Native macOS window layout toolkit in Swift 6 — a yabai-class tiling engine with native Accessibility quality.

| Artifact | Name |
|----------|------|
| Library | `TileKit` |
| CLI | `tilectl` |
| Daemon | `tilekitd` |
| App | `TileKitApp` (menu bar) |

**Status:** `0.19.0`

## Product in one sentence

TileKit is a **per-Space, opt-in** layout manager: Spaces stay unmanaged until you choose a layout and a management policy (`Unmanaged`, `Once`, or `Dynamic`).

## Requirements

- macOS 14+
- Xcode / Swift 6 toolchain
- **Accessibility** trusted for the app (and Input Monitoring if you use global hotkeys)

No SIP changes. No network, telemetry, or external runtime dependencies.

## Build & test

```bash
swift build
swift test
```

CLI after build:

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

Menu bar app (debug binary):

```bash
swift build --product TileKitApp
open "$(swift build --show-bin-path)/TileKitApp"
```

> Packaging a signed `TileKit.app` bundle is handled in the author’s private tree. Ad-hoc or local signing is enough for Accessibility once the binary’s code directory hash is stable.

## Capabilities

| Area | Status |
|------|--------|
| Discovery (`doctor` / displays / spaces / windows) | Working |
| `preview` / `apply --once` / `undo` | Working |
| Daemon + `apply --dynamic` / `off` | Working |
| Menu bar selector, layout wheel, Settings | Working |

## Limitations (current)

- **Localization** — UI is mostly French; English is partial. Full String Catalogs FR·EN are planned (0.20).
- **Shortcut editing** — catalogue is read-only in Settings; per-binding record / disable comes later (0.21).
- **Window ops hotkeys** — focus / swap / rotate exist on the CLI (`window` via daemon); built-in global chords for them are not wired yet (skhd / Karabiner workarounds).
- **Multi-display recipes** — tiling works per Space/display geometry; remembered per-display desk layouts are not done.
- **Scratchpad / subscribe / URL scheme** — not implemented.
- **App icon** — Dock / template monochrome icon still partial.
- **Packaging** — this public tree builds SPM products; a signed `.app` bundle / notarization pipeline is not shipped here.
- **Private APIs** — Space membership uses soft-fail SkyLight bridges; capability degrades when symbols are unavailable. No SIP disable required.
- **Sandbox / App Store** — not sandboxed; Accessibility (and optionally Input Monitoring) required. Not an App Store build.

## Inspirations

Clean-room Swift — ideas and observable behavior only; **no vendored upstream sources** in this tree.

| Project | License | What TileKit took |
|---------|---------|-------------------|
| [yabai](https://github.com/koekeishiya/yabai) | MIT | BSP / stacking mental model, Space-aware dynamic tiling, CLI/daemon split — **without** SIP or scripting addition |
| [Rectangle](https://github.com/rxhanson/Rectangle) | MIT | AX `setFrame` discipline, coordinate spaces, snap / green-button placement metaphors |
| [HotkeyClash](https://github.com/Wunderlandmedia/HotkeyClash) | GPL-2.0 | UX discipline only (verdict first, abnormal states, panel chrome) — **patterns rewritten**, never copied |
| [Loop](https://github.com/MrKai77/Loop) | GPL-3.0 | Radial / hold-to-choose wheel as interaction model (extended here to multi-window layouts) |
| [AeroSpace](https://github.com/nikitabobko/AeroSpace) | MIT | Proof that serious tiling is possible without disabling SIP; config-as-text ambition |
| [Amethyst](https://github.com/ianyh/Amethyst) | MIT | Keyboard-cycled layouts, zero-config tiling baseline |
| macOS Window Tiling (Sequoia+) | — | Coexistence: TileKit must not fight system halves/quarters; multi-window is the differentiator |

Theme palettes for the layout wheel also draw on common open palettes (**Catppuccin**, **Material Ocean**, **Dracula**), adapted for TileKit’s HUD.

## Engineering stance

- Prefer public APIs; SkyLight / private AX live behind soft-fail runtime bridges.
- All Spaces unmanaged by default; `--once` only touches the current Space.
- Documentation in this mirror stays minimal on purpose (README + changelog + license).

## License

[MIT](LICENSE) — © 2026 Didier Botella \<didierbotella@duck.com\>.

See [CHANGELOG.md](CHANGELOG.md) for release history.
