# tilectl usage

Build and run from the package root:

```bash
swift build
swift test
TILECTL="$(swift build --show-bin-path)/tilectl"
"$TILECTL" version
```

## Commands

| Command | Purpose |
|---------|---------|
| `tilectl version [--json]` | Package version |
| `tilectl doctor [--json]` | Accessibility, SkyLight, displays, spaces, known WMs |
| `tilectl displays [--json]` | Connected displays / visible frames |
| `tilectl spaces [--json]` | Spaces via SkyLight (or `unsupported`) |
| `tilectl windows [--json]` | On-screen windows + eligibility |
| `tilectl status [--json]` | Compact summary |
| `tilectl layouts [--json]` | Unified layout registry |
| `tilectl profiles` | List JSON profiles |
| `tilectl profile show\|apply <name>` | Inspect / apply a profile |
| `tilectl preview <layout> [--ratio] [--gap] [--json]` | Propose frames (never moves windows) |
| `tilectl apply <layout> [--once\|--dynamic]` | Apply to the current Space |
| `tilectl undo` | Restore the previous snapshot for this Space |
| `tilectl off` | Leave the current Space unmanaged |
| `tilectl service start\|stop\|status` | Control `tilekitd` |
| `tilectl main` / `main clear` | Resolve or clear the main-window pin |
| `tilectl window …` | BSP focus / swap / warp / rotate / … via daemon |

Layouts: `bsp`, `grid`, `columns`, `rows`, `main-left`, `main-right`, `main-top`, `main-bottom`, `center-main`, `stack`, `monocle`, `float`, `unmanaged`.

```bash
"$TILECTL" layouts
"$TILECTL" preview main-left --ratio 0.65 --gap 8
"$TILECTL" apply grid --once
"$TILECTL" service start
"$TILECTL" apply bsp --dynamic
"$TILECTL" window focus west
"$TILECTL" undo
"$TILECTL" off
```

Profiles live in `~/Library/Application Support/TileKit/profiles/*.json` (examples seeded on first list).

## Menu-bar app

```bash
swift build --product TileKitApp
open "$(swift build --show-bin-path)/TileKitApp"
```

- Menu bar icon → layout grid (engine-backed thumbnails).
- Click a tile → `apply --dynamic` via `tilekitd` (starts the daemon if needed).
- Hotkey **⌃⌥T** opens the floating selector.
- Hold **⌃⌥** for the layout wheel (when enabled).
- Settings: themes, shortcuts catalogue, wheel, desks, permissions.

## External hotkeys (skhd / Karabiner)

Until more chords are wired in-app, bind externally:

```bash
# skhd — example (~/.skhdrc); point TILECTL at your build or app bundle
ctrl + alt - h : "$TILECTL" window focus west
ctrl + alt - l : "$TILECTL" window focus east
ctrl + alt - k : "$TILECTL" window focus north
ctrl + alt - j : "$TILECTL" window focus south
ctrl + alt + shift - h : "$TILECTL" window swap west
ctrl + alt - r : "$TILECTL" window rotate 90
ctrl + alt - m : "$TILECTL" window main
```

Requires: Accessibility trusted, `tilekitd` running, Space on `bsp --dynamic` (or another managed layout that supports the op).

## Notes

- Every Space starts **Unmanaged**. `--once` and `--dynamic` only touch the **current** Space.
- Preview never moves windows. Partial AX failure triggers rollback.
- Space membership uses soft-fail SkyLight bridges when available.
- No SIP changes. No automatic LaunchAgent install. No network / telemetry.
