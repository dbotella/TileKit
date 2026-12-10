# Changelog

All notable changes to the public TileKit tree are recorded here (English).

## [0.28.21] — 2026-12-09 — Full Snap Assist + honest tiled preview

### Added

- **Snap Assist** after a free-desk half: picker in the free zone, app icons, live fill preview, ↑↓ / Tab, 1–9, ⏎, Esc, hover.

### Fixed

- Tiled desk: corners / bottom no longer arm; left / right / top show the real pave preview (main + stack), matching apply.

### Changed

- README / discovery toast lead with drag-to-edge.
- Version **0.28.21**.

## [0.28.20] — 2026-12-08 — Edge drag-snap + menu rescan

### Added

- **Drag window to edge** (Windows / Rectangle style): translucent preview, halves / quarters / thirds / maximize, ⌘ to suppress, dwell on shared multi-display edges.
- Tiled desk: half / maximize promotes main (no floating window over the pave).
- **Snap Assist** after a half (pick another window for the free zone).
- Menu header **rescan desk** button (next to pause).
- Corner dwell → wheel: off by default (avoids mode conflict with edge snap).

### Note

- ADR 028: identify / frame off the tap callback; zone hit-test only on drag.
- MIT-inspired by Rectangle `SnappingManager` (third-party notice updated).
- Version **0.28.20**.

## [0.28.19] — 2026-12-08 — L10n leftovers

### Changed

- Undo, Space summary, hotkey chips, Carbon conflict, discovery toast, composer duplicate, placement ON/OFF strings.

## [0.28.18] — 2026-12-08 — End of hard-coded UI strings

### Changed

- UI, HUD, menu, toasts, a11y, themes, snaps, advisor reasons → `L10n` (+147 ES/PT keys).
- CLI `tilectl` and internal ids stay English.

## [0.28.17] — 2026-12-08 — Menu submenus restored

### Fixed

- **Other layouts** / **All placements** / Change / New desk open as real `Menu`s again (`DisclosureGroup` did not expand inside `MenuBarExtra`).

## [0.28.16] — 2026-12-08 — Main-side preference + cleaner selector

### Added

- **Main side** preference (Left · Right · Top · Bottom · Auto) in Settings.
- Menu / suggestions show only the preferred side (½ + ⅔ + center). Selector lists that side first.
- Wheel defaults to the preferred side; ⌥←→ flips for this gesture.

### Changed

- Unified labels (`MenuLayoutLabeling`) naming the window across menu, suggestions, and catalogue.
- Selector: localized help, no “Daemon active · Off”, Stop hidden when untiled, lighter footer.

## [0.28.15] — 2026-12-08 — Menu hierarchy without duplicates

### Changed

- One global pause: **⏸ / ▶** in the header; tray glyph reflects pause. “Stop tiling” stays under TILING.
- **Hide icon** moved to Settings (with Spotlight / Finder recovery note).
- **Never tile…** under **Change ▸** (checkmark); ignoring a pinned main unpins first.
- Shared ignored-apps list via Application Support (`ignored-apps.json`).

## [0.28.14] — 2026-12-08 — Explicit half main presets

### Added

- **`half-left` / `half-right`** presets (main at ½), grouped with the ⅔ family.
- Suggestions / menu: “App on the left · ½” (fraction, not an opaque percent).

### Changed

- UI family **Main + stack**: ½ left, ⅔ left, ½ right, ⅔ right, center.
- **Quarters** = true 2×2 grid; dimmed under 4 windows.

## [0.28.13] — 2026-12-08 — Quarters-right mirror

### Added

- **`quarters-right`**: 2-column packing with surplus stacked on the **right**.

## [0.28.12] — 2026-12-08 — Rectangle-style reference submenus

### Added

- **All placements ▸**: fixed catalogue (halves → quarters → thirds → size), current checkmark, shortcuts always visible.
- **Other layouts ▸**: Main / Grids / Dynamic (+ My desks), dimmed when too few windows, “See all… ⌃⌥T”.

## [0.28.11] — 2026-12-08 — Menu bar: ignore app, enable, badge

### Added

- **Ignore app**; master **Enable TileKit** toggle; attention badge on the tray glyph.
- AX-only menu when unauthorized; inline stop-tiling confirm; hide icon + reopen recovery.

## [0.28.10] — 2026-12-08 — L10n ES + PT

### Added

- Full **Español** and **Português** catalogues; language preference: System + FR / EN / ES / PT.

## [0.28.9] — 2026-12-08 — Menu: desk + current window → tiling → placement

### Changed

- Menu restructured around **one current window** (tiling = main, placement = target).
- Header: desk + state · current window with source badge and **Change ▸**.
- **Tiling** / **Placement** sections with ranked suggestions and fixed reference submenus.

## [0.28.8] — 2026-12-07 — Placement: arrow keys + Tab target cycle

### Added

- Placement wheel: arrows / WASD with HUD keycaps; **same key** cycles ½→⅔→⅓; **perpendicular** picks a quarter.
- **Tab** cycles the target window (ring frozen at begin); under ⌃⌥⇧, Tab always advances.
- Apply keeps the Tab-chosen target (no re-capture of frontmost).

## [0.28.7] — 2026-12-07 — Wheel: arrows + aim with mouse

### Changed

- Arrow keys win over Carbon snaps **while the HUD is visible** (Holding/Expert); ⌃⌥← snaps still work before the HUD.
- Settings: **Aim with mouse** (off by default) and **Expert mouse flick** (on).

## [0.28.6] — 2026-12-07 — Carbon snaps + BindingRegistry

### Changed

- **CarbonHotKeyCenter** registers ⌃⌥T + enabled placement snaps in **one batch**, then a single `BindingRegistry.publishRegistered`.
- Event tap: exact Carbon matches → Suppressed without consuming; reactivation guard with deferred restart.

## [0.28.5] — 2026-12-07 — Menu bar: Tile / Main / Place

### Changed

- Menu restructured: header + **Main** → **Tile this desk** / **Change layout** → **Place “…”** → footer.

## [0.28.0] — 2026-12-07 — Chord input chain (ADR 028)

### Changed

- **One pure FSM** (`ChordFSM`) for both wheels and all ⌃⌥ chords.
- **CGEventTap on a dedicated thread** with arming delay and 100 ms guard.

## [0.27.14] — 2026-12-07 — Placement chords + stop-tiling

### Added

- Placement compass wheel; Rectangle-style snaps; usage presets; **⌃⌥O** stops tiling on the current Space.

## [0.20.0] — 2026-12-06 — FR·EN localization + colour vision

### Added

- Full Français / English localization (`L10n`); keyboard dispositions; Appearance language picker.
