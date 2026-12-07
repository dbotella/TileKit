# Changelog

All notable changes to the public TileKit tree are recorded here (English).

## [0.28.8] — 2026-12-07 — Placement: arrow keys + Tab target cycle

### Added

- Placement wheel: arrows / WASD with HUD keycaps; **same key** cycles ½→⅔→⅓; **perpendicular** picks a quarter.
- **Tab** cycles the target window (ring frozen at begin); under ⌃⌥⇧, Tab always advances.
- Apply keeps the Tab-chosen target (no re-capture of frontmost).

## [0.28.7] — 2026-12-07 — Wheel: arrows + aim with mouse

### Changed

- Arrow keys win over Carbon snaps **while the HUD is visible** (Holding/Expert); ⌃⌥← snaps still work before the HUD.
- Pointer polling: ignore moves &lt;2 pt; skip HUD updates when the petal is unchanged; keyboard re-anchors origin.
- Controllers: `moved(to:)` no longer writes selection (FSM alone).
- Settings: **Aim with mouse** (off by default) and **Expert mouse flick** (on).

## [0.28.6] — 2026-12-07 — Carbon snaps + BindingRegistry

### Changed

- **CarbonHotKeyCenter** registers ⌃⌥T + enabled placement snaps in **one batch**, then a single `BindingRegistry.publishRegistered`.
- Event tap: exact Carbon matches → Suppressed without consuming; reactivation guard (max 5 / 2 s) with deferred restart (avoids a dead tap).
- `tilectl doctor` + menu badge: Secure Keyboard Entry; Carbon conflicts listed.
- Onboarding tiers use E/F/G (not Rectangle’s D/E set; T opens the panel).

## [0.28.5] — 2026-12-07 — Menu bar: Tile / Main / Place

### Changed

- Menu restructured: header + **Main** (orange badge when inferred) → **Tile this desk** / **Change layout** → **Place “…”** → footer.
- Glyph template icons; **Other layouts… ⌃⌥T** and **Stop tiling ⌃⌥O** in the tiling section.
- Desks section only when recipes exist.

## [0.28.4] — 2026-12-07 — Main window in the menu

### Fixed

- Opening the menu no longer clears `rememberedFrontmostPID`: TileKit itself is ignored, not a reset.
- Main resolution uses the remembered PID parameter, not live menu focus.

### Added

- **Main** / **Would be main** row under the desk header, with `pinned` / `app` / `followed` / `inferred` badges.
- **Change** submenu: eligible windows, checkmark, pin by `windowID`; **Unpin** when pinned.

## [0.28.3] — 2026-12-07 — `main clear` also clears preferred app

### Fixed

- `tilectl main clear` now clears both the pin and the preferred app (session + SpaceConfig).

## [0.28.2] — 2026-12-07 — Main = z-order, not oldest ID

### Fixed

- Without pin / app / usable frontmost, main is the **topmost** window (CGWindowList order), not the oldest `CGWindowID`.
- Source `zorder` in `tilectl main` / labels; TileKit PID never captured as frontmost.

## [0.28.1] — 2026-12-07 — Sticky input + main resolution

### Fixed

- Stop consuming keystrokes outside ⌃⌥ (avoids “typing into the void” then deferred commands).
- Dropped `mouseMoved` from the tap mask; pointer polled by timer on the tap thread during Armed/Holding/Expert.
- `GuardChordReleased` unsticks the FSM when the chord is already released.
- Fuzzy main-app match (“Grok” → “Grok Desktop”); frontmost bootstrap at begin — no silent alphabetical fallback.

## [0.28.0] — 2026-12-07 — Chord input chain (ADR 028)

### Changed

- **One pure FSM** (`ChordFSM`) for both wheels and all ⌃⌥ chords (T / M / O / snaps / hold / expert) — synchronous `feed`, deterministic `consume`, epoch, `PendingApply`.
- **CGEventTap on a dedicated thread** (`TileKit.ChordTap`) with arming delay and 100 ms guard.
- Kind locked at arm / expert (⇧ may change the candidate only while `Armed`).
- Quasimode Holding/Expert consumes any non-modifier key.
- One-shot snaps: `PendingApply` + zone preview (no AX under hold); ½→⅔→⅓ cycle during hold and across chords.
- Wheel begin: no Accessibility prompt / sync refresh mid-gesture.
- Settings (wheels / snaps / side) → `reloadContextFromSettings` on the tap thread.
- Carbon ⌃⌥T remains a fallback when the tap is absent.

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

- **⌘+ / ⌘− text size** in the layout selector: fonts scale via `tkFont` + `\.tkTextScale` instead of `scaleEffect`.

### Added

- `TileKitTheme`: `EnvironmentValues.tkTextScale`, `View.tkFont(_:weight:design:)`.

## [0.20.1] — 2026-12-06 — Menu bar Extra: polish

### Fixed

- No hard-coded menu strings; **⌘+ / ⌘−** text size; Undo / Disable hit targets; desk list capping.

## [0.20.0] — 2026-12-06 — FR·EN localization + colour vision

### Added

- Full Français / English localization (`L10n`).
- Selectable keyboard dispositions; language picker in Appearance.

## [0.19.0] — 2026-12-06 — Design system & Settings

Settings chrome and design tokens for the menu-bar app.
