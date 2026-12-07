# Contributing to TileKit

Thanks for looking. This public tree is a Swift 6 package: library, `tilectl`, `tilekitd`, and `TileKitApp`.

BSP / area helpers include an explicit **MIT port** of yabai geometry (see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)). UX ideas from GPL projects (Loop, HotkeyClash) stay **patterns only** — no vendored GPL sources.

## Before you start

1. Read the [README](README.md) limitations — some gaps are intentional milestones.
2. Prefer a [Discussion](https://github.com/dbotella/TileKit/discussions) for design questions; open an Issue for a concrete bug or proposal.
3. Keep PRs focused. One concern per PR beats a kitchen-sink diff.

## Dev loop

```bash
swift build
swift test
./scripts/make-app.sh
```

Grant **Accessibility** (and Input Monitoring if you touch global hotkeys) to the **`.app`**, then Quit & Relaunch after rebuilds.

## What we welcome

- Bug fixes with a failing test when the logic is pure (geometry, BSP, planners)
- CLI / daemon reliability and clearer `doctor` diagnostics
- Accessibility / localization improvements
- Docs and screenshot updates that match the running UI

## What to avoid

- Vendoring or pasting code from GPL projects (HotkeyClash, Loop, …) — **patterns only**
- Silent global tiling (Spaces must stay opt-in)
- Network, telemetry, or analytics of any kind
- Drive-by refactors unrelated to the change

## Style

- Swift 6, strict concurrency where the surrounding code already does
- Prefer native Apple APIs; private symbols behind soft-fail bridges only
- Match existing naming and file layout; no new frameworks without a clear need

## License

By contributing, you agree your changes are licensed under the MIT License in [`LICENSE`](LICENSE).
