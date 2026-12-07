# Changelog

All notable changes to the public TileKit tree are recorded here (English).

## [0.27.14] — 2026-12-07 — Placement chords + stop-tiling

### Added

- Placement compass wheel (8 petals + hub + size chips) with a live target-zone overlay.
- Rectangle-style snaps (halves, thirds, quarters, maximize) as opt-in chords.
- Usage presets; native Place / Tile menus.
- **⌃⌥O** stops dynamic tiling on the current Space (`tilectl off` / unmanaged).

### Fixed

- Missing Rectangle chords when at least one was already enabled.
- Hold/apply races, event-tap freezes, and “dead shortcut” after click-apply.

## [0.26.0] — 2026-12-06 — Placement compass

Placement zones as a compass (not only a layout wheel). Top/bottom snaps in CG space.

## [0.25.0] — 2026-12-06 — Placement wheel

Second hold wheel for window placement, tied to usage profile + ⌃⌥⇧.

## [0.24.0] — 2026-12-06 — Finish pass

WCAG contrast on wheel themes; smaller UI polish.

## [0.23.0] — 2026-12-06 — Usage profiles

First-run / settings profiles for how aggressive tiling vs placement should be.

## [0.22.0] — 2026-12-06 — Native Place / Tile menus

Menu-bar actions instead of only the selector.

## [0.21.0] — 2026-12-06 — Placement vs tiling

Explicit switches: tiling (layouts) and positioning (snaps) can be on independently.

## [0.20.2] — 2026-12-06 — Selector ⌃⌥T: real text scaling

### Fixed

- **⌘+ / ⌘− text size** in the layout selector: fonts scale via `tkFont` + `\.tkTextScale` instead of `scaleEffect` (blurry text, grid clipped by the panel). 27 call sites updated in `LayoutSelectorView`, `SuggestedLayoutsList`, `CurrentLayoutCard`.
- Panel width = 560 pt × scale (capped at 90% of the screen); immediate relayout when scale changes while the panel is open (`relayoutIfVisible`).

### Added

- `TileKitTheme`: `EnvironmentValues.tkTextScale`, `View.tkFont(_:weight:design:)`, and `tkFont(size:…)` — style sizes read from AppKit, reusable across surfaces.

## [0.20.1] — 2026-12-06 — Menu bar Extra: polish

### Fixed

- **No hard-coded menu strings**: banners, actions, tooltips, empty states, and “New desk…” go through `L10n` (18 FR/EN keys). Undo toast too.
- **⌘+ / ⌘− text size**: the menu scales fonts and width instead of `scaleEffect` (blurry / clipped content).
- **Undo / Disable** side-by-side on the subtitle row with a 24 pt hit target (replacing stacked icons with no margin).
- **“Save this desk”** no longer overwrites a recipe with the same name (`upsert` by name): appends “(2)”, “(3)”, …
- Desk list capped at 4 with **“All desks…”** beyond that (previously later entries vanished).
- Policy badge: icon + label (never colour alone); keys 1–3 in monospace capsules.

## [0.20.0] — 2026-12-06 — FR·EN localization + colour vision

### Added

- **Full Français / English localization** (`L10n`): Settings, menu, layouts, intents, shortcuts, policies.
- **Selectable keyboard dispositions**: Auto, AZERTY FR/BE, QWERTY US/UK/CA, QWERTZ — with spatial key preview; live TIS in Auto.
- Language picker in Appearance (System / Français / English).

### Changed

- Version **0.20.0**.
- The 0.19 “String Catalogs FR·EN” limitation is met via in-code catalogues (SPM).

## [0.19.0] — 2026-12-06 — Design system & Settings

### Added

- **TileKit Design System** (`TileKitTheme`): petrol accent, callouts, section cards, keycaps, status pills, empty/error/undo toast — verdict + symbol, never colour alone.
- **Sidebar Settings** (`SettingsRoot` / `NavigationSplitView`): General, Appearance, Shortcuts, Wheel & gestures, Placement, Tiling, Desks, Applications, Permissions, Diagnostics, About — searchable sidebar.
- **Shortcuts Settings**: All / Global / Contextual navigation + text filter; single source `KeybindingCatalog`.
- **Launch at login**: `SMAppService.mainApp`, opt-in, off by default.
- Harmonised menu bar / selector / composer / cards (status pills).
- Wheel themes **Catppuccin**, **Material** (Ocean), and **Dracula**.
- Lighter **menu bar** (verdict → change → desks → footer); suggestions deduped by geometry; abnormal states only.
- **MIT license** (`LICENSE`) — © Didier Botella \<didierbotella@duck.com\>; shown in Settings → About.

### Changed

- Monolithic `SettingsPane` replaced; existing controls redistributed (no decorative fake settings).
- Keycaps unified via `TileKitKeyCap`.
- Local signing: codesign keychain password stored in the login keychain (no cleartext default for the normal flow).
- **App-wide theme**: presets colour menu, Settings, selector, and wheel via `AppChromePalette`; picker in Appearance.
- Dark-theme readability: explicit `textPrimary` / `textSecondary` + forced `colorScheme` (MenuBarExtra / NSPanel).
- **Colour vision**: deuteranopia, protanopia, tritanopia, achromatopsia — distinct app + wheel palettes (former “Colour-blind” = deuteranopia).
- Version **0.19.0**.

### Known follow-ups

- Per-binding shortcut record / disable (0.21).
- Dock / monochrome template app icon still partial.

## [0.18.1] — 2026-12-06 — Readable wheel themes

### Fixed

- Wheel background uses `.regularMaterial` (not `.ultraThinMaterial`); petal opacities are **not** multiplied.
- Fixed vs adaptive colours unified through `WheelTheme`.

### Added

- Five presets: System, Dark opaque, Light opaque, High contrast, Colour-blind.
- Background (60–100%) and preview sliders; respect Reduce Transparency / Increase Contrast.
- Selection = a single token; recommendation = ★ (not a shared tint).
- Settings: preset picker + live mini-wheel preview.

## [0.18.0] — 2026-12-06 — Main window pin

### Added

- **Per-Space main-window pin** (`MainWindowPin`) with fallback cascade (id → bundle/recently frontmost app → title last).
- `tilectl main` / `main clear` / `main --json` (`source`: pin|app|frontmost).
- `tilectl window main` / `promote` (+ `--pin-only`, `--app`, `--id`, `--title`, `--strict`) via `windowOp`.
- BSP: **never split the primary leaf**; `promoteToLargestLeaf`; area then top-left tie-break.
- Undo `kind: windowOp` + `previousMainPin` / `appliedMainPin`.
- ⌃⌥M = pin main; maximize snap opt-in moved to **⌃⌥Z**.

## [0.17.1] — 2026-12-06 — windowOp via daemon

### Fixed

- **`tilectl window …` goes through the daemon** when a Space is managed: IPC `windowOp` → mutate `tilekitd`’s `BSPSession` → AX flush → Undo entry. No concurrent local tree rebuild.
- **`warp` is a real warp** (remove + reinsert beside neighbour), distinct from `swap`.
- Clear refusal when Space unmanaged / daemon stopped; `--once` keeps the local one-shot path.

### Added

- `DaemonRequest.windowOp(WindowOpIPC)` + `DynamicTilingRuntime.performWindowOp`.

## [0.17.0] — 2026-12-06 — BSP window CLI

### Added

- Live **`tilectl window …`** AX path: `focus`, `swap`, `warp`, `rotate`, `balance`, `equalize`, `mirror`, `zoom`, `ratio`, plus `--dry-run` / `--json`.
- `WindowOpsService` + `WindowFocusApplicator` shared engine.

## [0.16.0] — 2026-12-06 — Engineering consolidation

### Fixed / Hardened

- Kill switch “Suspend keyboard” (Settings + menu) — cuts wheel tap, ⌃⌥T Carbon, green button.
- Option-typing (e.g. AZERTY `|`) never swallowed (`KeyboardConsumePolicy`).
- keyDown/keyUp symmetry for consume decisions.
- `mouseMoved` removed from CGEvent tap; pointer follow via NSEvent only while armed/holding.
- Sleep/wake: taps stopped on sleep, rebuilt on wake.

## [0.15.2] — 2026-12-06 — Freeze: ⌃⌥ collisions, safe peek

### Fixed / Changed

- Single-window snaps **off by default**; ⌃⌥← restored. Opt-in in Settings.
- Peek is overlay preview only (no AX move); orphan snapshot restore on launch.
- Rectangle / WM detection in Settings; local `gesture-usage.json` journal.

## [0.15.1] – [0.12.0] — 2026-12-06

Sticky dynamic window order; Rectangle-style snaps / corners / sketch / history; wheel refine & desk fill; pass-through ⌃⌥; global shortcuts help. See commit history for full detail.

## [0.11.x] – [0.8.0] — 2026-12-05/06

Layout wheel, workspace composer, desk recipes, green-button maximize, Space-aware menu bar, graphical selector, parametric layouts, main-window designation.

## [0.7.0] – [0.0.0] — 2026-12-05

Native dynamic runtime, Swift yabai-core port, unified layout registry + profiles, BSP apply `--once`, layout preview/engine, system discovery, Phase 0 architecture.
