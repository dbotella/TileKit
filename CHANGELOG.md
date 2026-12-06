# Changelog

All notable changes to TileKit are recorded here.

## [0.19.0] — 2026-12-06 — Design System & Settings

### Added

- **TileKit Design System** (`TileKitTheme`) : accent pétrole, callouts, cartes de section, keycaps, pastilles d’état, empty/error/undo toast — verdict + symbole, jamais la couleur seule.
- **Réglages à barre latérale** (`SettingsRoot` / `NavigationSplitView`) : Général, Apparence, Raccourcis, Roue et gestes, Placement, Tiling, Bureaux, Applications, Permissions, Diagnostics, À propos — recherche dans la sidebar.
- **Raccourcis Settings** : navigation Tous / Globaux / Contextuels + filtre texte, source unique `KeybindingCatalog`.
- **Lancement à l’ouverture** : `SMAppService.mainApp`, opt-in, désactivé par défaut.
- Harmonisation menu bar / sélecteur / composer / cartes (FR cohérent, pastilles d’état).
- Thèmes roue **Catppuccin**, **Material** (Ocean) et **Dracula** — palettes alignées sur Terra.
- **Menu bar** allégé (verdict → changer → bureaux → footer) ; suggestions dédoublonnées par géométrie ; états anormaux seulement.
- **Licence MIT** (`LICENSE`) — © Didier Botella \<didierbotella@duck.com\> ; affichage dans Réglages → À propos.

### Changed

- Ancien `SettingsPane` monolithe remplacé ; contrôles existants redistribués (aucun faux réglage décoratif).
- Keycaps unifiés via `TileKitKeyCap`.
- Signature locale : mot de passe du trousseau codesign dans le trousseau login (plus de défaut en clair pour le flux normal).
- Version **0.19.0**.

### Limitations (suivantes)

- Enregistrement / désactivation individuelle des raccourcis (0.21).
- String Catalogs FR·EN complets (0.20).
- Icône d’app Dock / template monochrome : encore partielle.

### Measured

- `swift test` : voir run de validation 0.19.
- `swift build --product TileKitApp` : OK.

## [0.18.1] — 2026-12-06 — Roue lisible (thèmes)

### Fixed

- Fond roue : `.regularMaterial` (plus `.ultraThinMaterial`) ; opacités pétales **non multipliées**.
- Couleurs fixes vs adaptatives unifiées via `WheelTheme`.

### Added

- 5 préréglages : Système, Sombre opaque, Clair opaque, Contraste élevé, Daltonien.
- Curseurs fond (60–100 %) et aperçu ; respect « Réduire la transparence » / « Augmenter le contraste ».
- Sélection = un seul jeton ; recommandation = ★ (pas une teinte partagée).
- Réglages : sélecteur + aperçu mini-roue en direct.

### Measured

- `swift test` : **249** passed.

## [0.18.0] — 2026-12-06 — Fenêtre principale (pin)

### Added

- **Pin fenêtre** par Space (`MainWindowPin`) + cascade de repli (id → bundle/app récemment frontmost → titre en dernier).
- `tilectl main` / `main clear` / `main --json` (`source`: pin|app|frontmost).
- `tilectl window main` / `promote` (+ `--pin-only`, `--app`, `--id`, `--title`, `--strict`) via `windowOp`.
- BSP : **ne divise jamais la feuille principale** ; `promoteToLargestLeaf` ; tie-break surface puis haut-gauche.
- Undo `kind: windowOp` + `previousMainPin` / `appliedMainPin`.
- ⌃⌥M = pin main ; maximize snap opt-in déplacé sur **⌃⌥Z**.
- Carte « Current » : ligne Principal ; recettes skhd dans `USAGE.md`.

### Docs

- Spec corrigée (verbes unifiés, BSP, ciblage, erreurs exit 5, pin = Space).

### Measured

- `swift test` : **244** passed.

## [0.17.1] — 2026-12-06 — windowOp via daemon

### Fixed

- **`tilectl window …` passe par le daemon** dès qu’un Space est géré : IPC `windowOp` → mutation du `BSPSession` de `tilekitd` → flush AX → entrée Undo. Plus de reconstruction d’arbre locale concurrente.
- **`warp` est un vrai warp** (remove + réinsertion à côté du voisin), distinct de `swap` (échange de listes de feuilles).
- Space non géré / daemon arrêté : refus clair ; `--once` conserve le chemin local ponctuel.
- Layout dynamique hors BSP (colonnes, principal, …) : refus jusqu’à 0.18 (ops sur cases).

### Added

- `DaemonRequest.windowOp(WindowOpIPC)` + `DynamicTilingRuntime.performWindowOp`.

### Measured

- `swift test` : **231** passed.

## [0.17.0] — 2026-12-06 — CLI réorganisation BSP

### Added

- **`tilectl window …`** applique réellement les frames (AX), plus un dry-run silencieux :
  - `focus north|east|south|west|next|prev` (+ raise AX)
  - `swap` / `warp` &lt;dir&gt;
  - `rotate 90|180|270` · `balance` · `equalize`
  - `mirror vertical|horizontal` · `zoom` · `ratio <0–1>`
  - `--dry-run` · `--json`
- `WindowOpsService` + `WindowFocusApplicator` (moteur partagé).

### Fixed

- L’ancien chemin yabai `window` mutait un `WindowManager(dryRun: true)` sans flush AX — désormais le sous-commande `window` passe par le service live.

### Measured

- `swift test` : **225** passed.

## [0.16.0] — 2026-12-06 — Consolidation engineering (pas de feature)

### Fixed / Hardened

- **Kill switch** « Suspendre clavier » (Réglages + menu) — coupe tap roue, ⌃⌥T Carbon, bouton vert.
- **Option-typing** (pipe `|`, etc. AZERTY) : règle explicite + tests `KeyboardConsumePolicy` — jamais avalé.
- **Symétrie keyDown/keyUp** : on n’avale un keyUp que si le keyDown correspondant l’a été.
- **mouseMoved retiré du CGEvent tap** (évite timeouts / contention) ; suivi pointeur via NSEvent seulement armé/holding.
- Sleep/wake : taps stoppés à la veille, reconstruits au réveil.
- Snap 1 fenêtre refuse si une opération AppModel est déjà en cours.

### Docs

- `docs/validation/0.16.0-CONSOLIDATION.md`
- PANORAMA / ERGONOMIE : matrice alignée (snaps opt-in, peek overlay, 0.16 = fiabilité).

### Measured

- `swift test` : **222** passed (51 suites).
- Soak 30 min : en cours / log `/tmp/tilekit-soak-30min.log` (script `scripts/soak-30min.sh`).

## [0.15.2] — 2026-12-06 — Gel : collisions ⌃⌥, peek sûr, validation

### Fixed / Changed (pas de nouvelle fonction)

- **Snaps 1 fenêtre off par défaut** — ⌃⌥← repasse (comportement 0.12.3). Opt-in Réglages.
- Plus de **⏎** ni **1/2/3** en snap ; maximize = **M**, tiers = **E/F/G** (si opt-in).
- **Coup d’œil** = aperçu overlay seulement (plus de déplacement AX). Restauration d’orphelins au lancement si ancien snapshot.
- Aperçu **dessin** montre la disposition retenue (`nearestIntent`), pas le tracé libre.
- Détection **Rectangle / WMs** dans Réglages (`WindowManagerProbe`).
- **Journal local** `gesture-usage.json` (compteurs par geste).
- Docs : `validation/CTRL_OPTION_COLLISIONS.md`, `0.15.2-ERGONOMIE.md`, soak script, smoke minimize.

### Next

- **0.16** : opérations clavier BSP (focus / swap / rotate) — trou panorama n°4.

## [0.15.1] — 2026-12-06 — Ordre des fenêtres figé en dynamique

### Fixed

- En mode dynamique, un changement de focus (glisser-déposer, clic) **ne réordonne plus** les cases.
- L’ordre des slots est **sticky** : seules l’apparition / disparition d’une fenêtre (et le pin app principale) modifient l’affectation.
- Le PID frontmost est figé à l’activation du Space, plus relu à chaque reconcile.

## [0.15.0] — 2026-12-06 — Raccourcis Rectangle + coins / jetons / dessin

### Added

- **Raccourcis style Rectangle** (fenêtre au premier plan) :
  - ⌃⌥←→↑↓ moitiés (répéter = ½→⅔→⅓)
  - ⌃⌥⏎ plein écran / restaurer · ⌃⌥C centrer
  - ⌃⌥U/I/J/K quarts · ⌃⌥1/2/3 tiers
- **Glisser vers un coin** (~0,35 s) → roue ancrée ; relâcher applique.
- **Jetons sous le pointeur** pendant Remplir… (`PointerChipLayout`).
- **Dessin souris** : en mode X, glisser ajuste la coupe BSP.

### Changed

- Les chords Rectangle ne passent plus aux autres apps : TileKit les consomme (désactiver Rectangle si les deux tournent).

## [0.14.0] — 2026-12-06 — Ergonomie : coins, coup d’œil, dessin, historique

### Added

- **Coins Fitts** : pointeur dans un coin à l’ouverture → HUD ancrée sur ce coin.
- **Coup d’œil (P / `)** : quasimode — fenêtres réelles bougent, restauration au relâchement (sans undo).
- **Dessiner (X)** : coupes BSP successives sur le mini-bureau ; ⏎ / relâcher applique l’intent le plus proche.
- **⇧ + molette** : parcours de l’historique du Space ; ⏎ restaure la transaction choisie.
- Modules purs : `ScreenCornerZone`, `LayoutSketch`, `WheelHistoryCursor`, `PeekApply`.

### Docs

- `ERGONOMIE.md` / catalogue raccourcis mis à jour (idées 6–9).

## [0.13.0] — 2026-12-06 — Ergonomie : refine, Remplir, texte, aide

### Added

- **Refine hiérarchique** sur la roue : plus loin sur Principal → bords Gauche/Droite/Haut/Bas.
- **Aide hold 1 s** immobile sur la HUD (idée 5).
- **Remplir…** / `DeskFillSession` — parcours Snap Assist lite (cases puis apps).
- **⌘+ / ⌘−** taille de texte panneau (1,0…1,5).
- Toast **Annuler** 5 s après apply.

### Docs

- `ERGONOMIE.md` / `PANORAMA.md` mis à jour (idées 1–5, 7, 10).

## [0.12.4] — 2026-12-06 — Roue : hors suggestion visible

### Added

- Pétale **★** = structure recommandée ; hors reco, titre + sous-ligne « Suggestion : … ».
- Atterrir sur le pétale reco **hérite** bord / ratio / axe de la tip.

## [0.12.3] — 2026-12-06 — Pass-through ⌃⌥ + geste expert

### Fixed

- Avant la roue, **ne plus avaler** ⌃⌥←/→/… (Rectangle et raccourcis macOS repassent).
- Consommation des touches **uniquement** en `holding` ou `expert`.

### Added

- **Geste expert** : flick >40 px ou touche secteur (ZQSD) pendant ⌃⌥ → apply au relâchement sans HUD.
- Haptic léger au changement de pétale / apply expert.
- README ramené à **0.12.3** ; catalogue : A = pétale gauche, **Tab** = app.

## [0.12.2] — 2026-12-06 — Esc ferme toujours la fenêtre

### Fixed

- **Esc** ferme la grille sur tous les layouts (panneau key + moniteur local).
- Esc ferme d’abord une feuille ouverte (raccourcis / composer), puis la fenêtre.

## [0.12.1] — 2026-12-06 — ⌃⌥T n’ouvre plus la roue

### Fixed

- ⌃⌥T (grille) et tout ⌃⌥+touche **contaminent** l’armement : plus de flash de roue.
- Hold propre uniquement (~0,4 s sans autre touche) pour ouvrir la roue.

## [0.12.0] — 2026-12-06 — Aide raccourcis globale

### Added

- `KeybindingCatalog` — source unique de tous les raccourcis (global, roue, grille, app), labels adaptés au layout clavier.
- Aide **Raccourcis** : menu bar, Options, grille (`?` / `⌘/`), premier lancement — keycaps + actions.
- Indices contextuels (sous-titre grille, légende roue) branchés sur le même catalogue.

## [0.11.6] — 2026-12-06 — Wheel key legend + layout-aware labels

### Added

- Wheel HUD shows **keycaps on each petal** and a two-line legend (org + refine/apply).
- Key labels follow the **active keyboard layout** via TIS (AZERTY → ZQSD, QWERTY → WASD).

## [0.11.5] — 2026-12-06 — Option chooses main app (selector)

### Added

- In the full grid (⌃⌥T): layouts with a large / central pane default to **frontmost**.
  **⌥↑/⌥↓** (or ⌥-click) cycles the primary app; menu still lists them. **⌥←/→** keeps edge focus.

## [0.11.4] — 2026-12-06 — Wheel keys AZERTY-friendly

### Fixed

- Arrow keys no longer leak into the menu bar (consume keyDown+keyUp while ⌃⌥ / wheel up).

### Changed

- Org keys are **ZQSD** (physical WASD — same positions on AZERTY) + **Espace** for Suggestion.
- Dropped **0–4** as primary bindings (awkward under ⌃⌥ on AZERTY). **Tab** cycles app; **A** is left petal.

## [0.11.3] — 2026-12-06 — Wheel mouse aim + keyboard

### Fixed

- Mouse sector follows the pointer vs **HUD center** (petals match aim).
- Smaller hub dead-zone, dominant-axis aim (forgives diagonal wobble), angular hysteresis.
- Keyboard petal choice is not immediately overwritten by a stationary mouse.

### Added

- Keyboard while holding ⌃⌥: sector keys, **R** refine, **Tab** app, **scroll** %, **Return** apply, **Esc** cancel.

## [0.11.2] — 2026-12-06 — Wheel: organization types first

### Changed

- Wheel petals are **organization types** first: Suggestion (centre), Principal, Égal, Grille, BSP — not main-edges.
- **R** refines within the type (bord / colonnes-lignes / quarts / suggestion) ; scroll = proportion ; Tab = app.

## [0.11.1] — 2026-12-06 — Wheel: see & cycle main app

### Changed

- Live preview cells show **app icon + name**; primary pane marked **MAIN**.
- **Tab** / **A** (Shift = previous) cycles the main app while the wheel is held; preview and apply follow.

## [0.11.0] — 2026-12-06 — Workspace Composer

### Added

- **Workspace Composer** (SwiftUI): create/edit/duplicate/delete desk recipes, pick `LayoutIntent` alias, gap/ratio/padding, per-cell app assignment (bundle id), empty-cell + overflow policies, geometry preview (no mutation).
- `DeskRecipeAssigner` — deterministic window→cell matching by bundle id then name; overflow / missing apps reported.
- `desk-recipes.json` **schema v2** with migration from legacy payloads.
- `ApplyService.applyExplicitFrames` for composer recall (Space-scoped undo preserved).

### Notes

- Apps are never auto-launched.
- Runtime validate + 155→162 automated tests; 30‑min daemon soak started locally.

## [0.10.6] — 2026-12-06 — Wheel: block clicks + reliable cancel

### Fixed

- Clicks no longer fall through to apps under the wheel (full-screen shield + event tap swallows mouse downs).
- **Esc** and **click** cancel the wheel; release still applies. Hint text updated.

## [0.10.5] — 2026-12-06 — Accessibility grant that actually sticks

### Fixed

- Toggle in System Settings left `AXIsProcessTrusted` false: UI now uses a **live AX probe**, signs **UI + tilekitd under the same bundle id**, strips provenance xattrs, and offers **Quit & Relaunch** (required after enabling).
- Packaging signs UI + `tilekitd` with the **same bundle id + local cert DR** so one Accessibility row covers both. `TILEKIT_FORCE_ADHOC=1` remains available.

## [0.10.4] — 2026-12-06 — Stable signing + daemon on launch

### Fixed

- False “Accessibility required” while System Settings showed TileKit ON: ad-hoc re-sign every package invalidated TCC. Packaging now uses a **persistent local identity** (`TileKit Local Development`).
- Daemon no longer left stopped after Quit/relaunch — **auto-starts** with the menu-bar app.

### Notes

- After this first signed build, toggle TileKit **off → on** once in Accessibility, then Recheck.

## [0.10.3] — 2026-12-06 — Startup Accessibility + clearer wheel

### Added

- Accessibility check at launch (system prompt + poll). Banner / Options → **Open Settings** while denied.

### Changed

- Wheel selection is **relative to the hold point** (Loop-style), HUD stays centered; petals labeled Gauche/Droite/Haut/Bas with a large selection title.

## [0.10.2] — 2026-12-06 — Wheel petals + menubar Quit

### Changed

- Layout wheel is a **DaisyDisk-style sunburst**: colored petals, mini layout glyphs, pointer beam, hub label — selection reads at a glance.
- Menu bar footer: **Options…** (⌘,) and **Quit TileKit** (⌘Q, stops daemon).

## [0.10.1] — 2026-12-06 — Hotkey + wheel coexistence

### Fixed

- ⌃⌥T broken by the wheel’s CGEvent tap: monitor is now **listen-only** (events pass through to Carbon).
- Pressing **T** while ⌃⌥ is held cancels the wheel so release never applies a layout; panel opens as before.
- Wheel arm delay ~280 ms so a quick ⌃⌥T chord never flashes the HUD.

## [0.10.0] — 2026-12-06 — Layout wheel + desk recipes

### Added

- **Hold ⌃⌥ layout wheel** under the pointer: center = advisor suggestion, edges = main panes, release applies, Esc cancels, scroll/`R` cycles proportion.
- **Live translucent preview** of real proposed frames while the wheel is open (`PreviewPlanner` → overlay).
- `LayoutWheelSession` (pure) + HUD + `ModifierHoldMonitor` (Accessibility).
- **Desk recipes** — save/recall named layout + main app + slots (`desk-recipes.json`); menu bar + Settings.
- First-run discovery sheet (⌃⌥ wheel, ⌃⌥T grid, Main pin, Desks).

### Notes

- Composer “fill each cell” UI and BSP focus/swap chrome remain next.
- Wheel requires Accessibility (same as green-button maximize).
- ⌃⌥T still opens the expert grid panel.

## [0.9.6] — 2026-12-06 — Parametric layout choice

### Added

- `LayoutIntent` — structures `main` / `center` / `equal` / `grid` / `bsp` / `focus` / `free` with the 20 `LayoutKind` ids as stable aliases.
- `LayoutEngine.compute(intent:)` — same frames as alias path (bijection tested).
- Advisor suggests intents with readable labels (*« à gauche, ⅔ »*, *« colonnes égales »*).
- Ratio cycle (`R` in the selector) for main/center; `⌥←↑↓→` focuses a main edge.
- Suggested / Current UI shows intent labels instead of raw registry names.

### Notes

- Hold-key radial wheel + live translucent preview still ahead (see `docs/LAYOUT-REGISTRY-PARAMETRIC.md`).
- Grid remains available as discovery / expert.

## [0.9.5] — 2026-12-05 — Designate the main window

### Added

- `MainWindowOrdering` — preferred app (or frontmost) occupies the primary pane for main-* / stack layouts.
- Per-Space `mainApp` in `space-configs.json` (e.g. Cursor, Ghostty).
- Selector **Main:** menu lists eligible apps on the current Space; “Frontmost” clears the pin.
- CLI: `tilectl apply main-left --dynamic --main Cursor` and `preview … --main Ghostty`.
- Profiles with `zone: "main"` assignment drive the primary pane on `--once` apply.

### Changed

- Dynamic daemon sessions store and honor `mainApp` on every reconcile.
- Without a pin, the frontmost app’s window becomes primary (the app that had focus before ⌃⌥T, not TileKit itself).

### Notes

- 140 tests passing.

## [0.9.4] — 2026-12-05 — Async refresh + Space config foundation

### Added

- `SpaceConfigStore` — per-Space gap, ratio, and preferred layout under Application Support (`space-configs.json`).
- Selector seeds focus from the Space’s preferred layout when compatible.
- Space switch refresh runs discovery + daemon status off the MainActor (`refreshAsync`).
- Failed/partial apply transactions record `outcome: failed` and never become undo targets.
- `scripts/runtime-validate.sh` — measured start/stop/restart and preview latency.

### Changed

- `PreviewService.workAreaCG` is MainActor-free once displays are captured.
- Panel open still uses a synchronous refresh so keyboard focus seeds against live data.
- Engine / Workspace split remains in-process: Engine owns async ops + undo; Workspace owns selector + Space prefs.

### Notes

- Display enumeration (`NSScreen`) remains MainActor-bound; IPC/discovery no longer blocks panel chrome during Space switches.
- Native AX minimize/restore and 30-minute soak remain manual.
- Localization and custom layout editor still deferred (0.10.1 / 0.11.0).
- 133 tests passing.

## [0.9.3] — 2026-12-05 — Stable full-height selector grid

### Fixed

- Panel height scales with the active screen (`min(85%, 920)`), not a fixed 640 pt host.
- Layout `ScrollView` uses `minHeight` + flexible max so the grid gets remaining space.
- All 20 layouts stay in fixed category slots (Suggested no longer removes them from the grid).
- Suggestion ranks show as capsules `1`/`2`/`3` on both the compact Suggested row and matching grid tiles.
- Flat 5-column grid with light section labels (no heavy category cards).
- Keyboard ↑↓←→ / hjkl follow the same 5-column row map as the view.

## [0.9.2] — 2026-12-05 — Responsiveness and Space-scoped undo

### Added

- `OperationCoordinator` — exclusive apply/off/undo with phases (`connecting` → `applying` → `verifying` → succeeded/failed), duplicate rejection, and bounded timeouts.
- `AsyncIPC` — Unix socket requests off the cooperative pool so the MainActor stays responsive.
- Space-scoped undo history (`undo-history.json`) with transaction ID, timestamp, Space IDs, previous/applied layout & policy, frames, and outcome.
- CLI: `tilectl undo --list`, `tilectl undo --id <uuid>` (current-Space default still works).
- Selector shows operation phase text and Space-aware undo labels.

### Changed

- Apply / Off / Undo / daemon start-stop no longer block the UI thread on IPC.
- Undo suspends dynamic management, revalidates window/Space membership, and never restores onto an unrelated Space.
- Transactions are recorded only after a successful apply.

### Notes

- Display/window discovery refresh is still MainActor-bound (`DisplayDiscovery` / `PreviewService`); IPC path is the measured freeze risk.
- 30-minute soak and AX minimize remain manual validation items.
- 123 tests passing.

## [0.9.1] — 2026-12-05 — Selector feedback loop

### Fixed

- Panel closes only after a successful apply; failures stay open with a red banner.
- Panel restores the previous frontmost app on dismiss (no stolen keyboard focus).
- Thumbnails use a schematic work area at desk aspect + visible gaps; equal cell contrast (BSP ≠ Thirds).
- Orange border = keyboard focus only; Suggested no longer stars/oranges every row.
- Available layouts render at full opacity; incompatible stay dimmed.
- Undo turns off dynamic management before restoring frames (daemon cannot re-tile over undo).
- Green-button maximize defaults **off** (opt-in).
- Gap/ratio persist in UserDefaults; Settings sliders show values.
- Advisor reasons and errors use plain language; removed debug status (resolution / 2:1).
- Keyboard: hjkl + arrows, 1–3 apply suggestions, focus reseeds on open, ScrollView follows focus.
- Menu bar is glance-only (Current + Suggested + Undo/Off); full grid lives in ⌃⌥T panel.
- Borderless HUD panel; hosting size matches the SwiftUI view.

### Notes

- Async discovery/apply (point 6) still partly synchronous — ProgressView + disabled chrome while `isBusy`.
- Localization strings deferred.
- 114 tests passing.

## [0.9.0] — 2026-12-05 — Green button maximize

### Added

- Rectangle-style **green traffic-light** override: click maximizes into the visible work area; click again restores the previous frame.
- `MaximizeService` + per-window restore history (toggle semantics).
- `GreenButtonInterceptor` CGEvent tap + AX hit-test on `AXFullScreenButton` (modifier chords fall through to native Full Screen / Option-zoom).
- Settings toggle: **Maximize instead of Full Screen** (default on; Accessibility required).

### Notes

- Does not enable Space tiling — only moves the clicked window.
- Space persistence still postponed.
## [0.8.3] — 2026-12-05 — Space-aware menu bar

### Added

- Menu-bar **template glyph** mirrors active layout / unmanaged / daemon-stopped.
- **Current layout** card independent of Suggested (daemon `managedSpaces` only).
- Suggested rows show score + advisor reasons + Current/Available labels.
- Undo last layout, disable tiling, refresh, Settings from the menu window.
- Optional logical Space names (`space-names.json`) — Mission Control untouched.
- Refresh on `NSWorkspace.activeSpaceDidChangeNotification`.
- Visible apply/undo error banner.

### Notes

- Opening the menu never enables an unmanaged Space.
- Active state is never inferred from keyboard focus / last click.
- 107 tests passing.

## [0.8.2] — 2026-12-05 — Selector and runtime consolidation

### Added

- `AdvisorContext` — work-area size, aspect/orientation, soft min sizes, active kind.
- Explainable `LayoutEvaluation` + `LayoutSelectorState` (active / recommended / available / incompatible).
- Selector: policy + daemon + work-area strip, keyboard focus (arrows/hjkl/Return), Esc dismiss.
- Throttled discovery (`refresh` ≥ 750 ms) so SwiftUI cannot spam CGWindowList.
- `DaemonStatusReport.packageVersion` for CLI/daemon compatibility checks.
- Stricter `isTilekitdProcessCommand` before reap (basename `tilekitd` only).
- Hotkey registration failure surfaced in UI status.
- Provenance notes: `docs/PROVENANCE.md`.
- Measured results: `docs/validation/0.8.2-MEASUREMENTS.md`.

### Changed

- Opening the selector only refreshes discovery — never applies or changes topology.
- No new built-in layouts (still 20).

### Measured (this machine)

- `swift test`: 105 passed.
- `apply --dynamic` switches: ~38–116 ms CLI round-trip (no ~7 s insertion reproduced).
- Daemon `packageVersion` 0.8.2 matches `tilectl`.
- Full 30-minute soak and AX minimize/restore: not completed in this pass (documented).

## [0.8.1] — 2026-12-05 — More layouts + HotkeyClash-style selector

### Added

- Layouts: `thirds`, `two-thirds-left/right`, `quarters`, `sidebar-left/right`, `top-banner` (20 built-ins).
- `LayoutCategory` grouping in the selector (Topology / Splits / Main / Grid / Focus / Free).
- Selector chrome inspired by HotkeyClash patterns: callout, bordered section cards, monospaced window badge, icon+headline header (original TileKit theme — no GPL assets).

### Changed

- Glyphs and suggestions still driven by live eligible window count.

## [0.8.0] — 2026-12-05 — Graphical layout selector

### Added

- `TileKitApp` — menu-bar companion (`LSUIElement`) with Rectangle-inspired layout grid.
- Thumbnails from the **real** engine via `LayoutThumbnail` / `LayoutRegistry.previewPlan`.
- Click a layout → `apply --dynamic` over existing Unix-socket IPC (starts `tilekitd` if needed).
- Floating selector panel + global hotkey **⌃⌥T** (Carbon, no TCC).
- Context menu: copy CLI command, off / off all, daemon start/stop.
- Gap / ratio sliders shared by previews and apply.
- `scripts/package-app.sh` → `~/Applications/TileKit.app` (bundles `TileKit` + `tilekitd`).

### Notes

- Previews are schematic (3 windows); live window count still comes from the daemon.
- Settings pane covers daemon status and defaults.
- Selector / menu-bar chrome excluded from tiling (`ownerName` TileKit + floating panel layer).
- Fixed panel crash: `canJoinAllSpaces` + `moveToActiveSpace` are mutually exclusive.
- Selector glyphs use the **live eligible window count** on the current Space; `LayoutAdvisor` highlights suggested layouts for that count.

## [0.7.0] — 2026-12-05 — Native dynamic runtime

### Added

- `tilekitd` daemon with user-owned Unix socket IPC (length-prefixed JSON, protocol v1).
- `tilectl service start|stop|status|restart` (no automatic LaunchAgent install).
- `tilectl apply <layout> --dynamic` and `tilectl off` routed through the daemon.
- Native observers: NSWorkspace, AXObserver, CGDisplay reconfiguration.
- `DynamicTilingRuntime` — per-Space sessions via existing `LayoutRegistry` / `BSPSession.reconcile`.
- Event coalescing, self-generated AX feedback suppression, Space-capability suspend.
- Runtime metrics in `tilectl status --json` / `service status`.

### Live acceptance (bureau 3 / Space 1177)

- BSP insert/remove, layout switching, Space isolation, `off --all`, clean stop verified live.
- Fixed: external drift ignored when comparing only `lastFrames` (now compares live frames).
- Fixed: `service start/stop` hang from `ps` pipe deadlock + abandoned UNIX socket connect.
- Fixed: orphan `tilekitd` processes after partial stops (`reapDaemons`).
- Idle 60s: ~0.0% CPU, RSS ~12.2–12.6 MB; events delta ≈ 1.

### Live note

- Minimize via System Events failed (TCC) — not validated via AppleScript.
- Rectangle was running during acceptance (not stopped).

## [0.6.0] — 2026-12-05 — yabai core rewrite (Swift)

### Added

- `YabaiCore`: `YabaiArea` / direction helpers (exact port of yabai `view.c` area tests).
- Full BSP ops on `BSPSession`: rotate, mirror, swap, equalize, stack, zoom, fence, directional find, leaf walk.
- `SpaceView` / `SpaceManager` — per-Space layout mode (bsp|stack|float), gap, padding, split ratio.
- `WindowManager` — reconcile discovery → Space BSP → optional AX flush.
- `RuleEngine`, `YabaiEventLoop`, `SignalRegistry`.
- yabai-compatible CLI surface: `query` / `config` / `space` / `window` / `rule` / `signal` / `reconcile`.
- Ported yabai `tests/src/area.c` + expanded BSP/runtime suites.

### Not yet

- Persistent daemon / CGEvent + AX observers (event loop is in-process skeleton).
- Full yabai message IPC over Unix socket.
- Mission Control / display-space private API parity.

## [0.5.0] — 2026-12-05 — Unified layout registry + profiles

### Added

- `LayoutRegistry` — single descriptor source for CLI / daemon / future SwiftUI (id, name, params, policies, mutate/topology flags).
- Layouts: `main-bottom`, `float`, `unmanaged` (full built-in set).
- Concepts: `ManagementPolicy` (unmanaged / once / dynamic) separate from layout algorithm.
- Declarative `LayoutProfile` JSON + `tilectl profiles` / `profile show` / `profile apply`.
- Example profiles seeded under `~/Library/Application Support/TileKit/profiles/`.
- Preview geometry for the selector must call `LayoutRegistry.previewPlan` (real engine).

### Not yet

- SwiftUI visual selector (deferred until dynamic tiling is validated).
- `--dynamic` / zone assignments from profiles (schema ready).

## [0.4.0] — 2026-12-05 — BSP core + apply --once

### Architecture correction

- **yabai is the primary tiling reference** (BSP topology, insert/remove, balance, dynamic path).
- Rectangle remains secondary for Swift AX / coordinate conversion / setFrame patterns.

### Added

- `BSPSession`: persistent BSP tree (yabai `window_node` lifecycle) with insert, remove, balance, reconcile.
- Layout kinds: `bsp`, `main-top`, `center-main`, `stack`, `monocle` (plus existing grid/columns/rows/main-*).
- `tilectl apply <layout> --once` with Accessibility setFrame, Space abort, snapshot, partial-failure rollback.
- `tilectl undo` restoring the last snapshot from `~/Library/Application Support/TileKit/last-undo.json`.
- Private `_AXUIElementGetWindow` bridge (runtime `dlsym`).

### Verified on this Mac

- `swift test` — 49 passing
- Live `apply grid --once` on Space `1069`: 5/5 windows ok, geometry matched proposal
- Live `undo`: 5/5 restored
- First apply attempt correctly aborted/rolled back on a Space with only non-tileable ArtCraft chrome

## [0.3.0] — 2026-12-05 — Milestone 3 (layout preview)

### Added

- `tilectl preview <layout> [--ratio] [--gap] [--json]` — proposes frames for eligible current-Space windows.
- Preview never moves or resizes windows (`movedWindows=false`).
- AppKit → CG coordinate conversion (Rectangle `screenFlipped` approach).

### Verified

- `swift test` — 37 passing
- Live `preview grid`, `preview columns`, `preview main-left --ratio 0.65` against real windows

## [0.2.0] — 2026-12-05 — Milestone 2 (layout engine)

### Added

- Pure Swift layout engine: `grid`, `columns`, `rows`, `main-left`, `main-right`.
- Gaps, padding, main ratio, deterministic `orderKey`, minimum-size fail-closed.
- `tilectl layouts`
- Grid sizing follows Rectangle `tileAll` (`ceil(sqrt(n))` columns).

### Tests

- Geometry unit tests including negative display origins and min-size unmatched.

## [0.1.0] — 2026-12-05 — Milestone 1 (system discovery)

### Added

- SwiftPM package: library `TileKit` + executable `tilectl` (Swift 6).
- Commands: `version`, `doctor`, `displays`, `spaces`, `windows`, `status` (human + `--json`).
- Display discovery via `NSScreen` / display UUID (ColorSync, runtime-resolved).
- Space discovery via private SkyLight symbols resolved with `dlopen`/`dlsym` (soft-fail).
- Window discovery via `CGWindowListCopyWindowInfo` + `SLSCopySpacesForWindows`.
- Eligibility classifier (layer, bounds, system owners, Space membership).
- Accessibility trust check and running window-manager probe.
- Swift Testing unit + integration tests (18 passing on this Mac).

### Verified on this Mac

- macOS 27.2.1 (Build 26B131)
- SkyLight Space discovery: **supported**
- Current Space ID observed during validation: `1177`
- Accessibility: trusted for the built `tilectl` binary
- Detected running WMs during validation: yabai, Rectangle

### Not included

- Layout engine, preview, apply/undo
- Daemon / LaunchAgent
- Window move/resize

## [0.0.0] — 2026-12-05 — Phase 0

### Added

- Phase 0 architecture and technical assessment (documentation).
- Product vision, yabai analysis, HotkeyClash reuse notes, API/permission docs.
