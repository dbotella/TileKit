# Third-party notices

TileKit is original work under the [MIT License](LICENSE), © 2026 Didier Botella.

This is **not** a pure clean-room tree. `Sources/TileKit/YabaiCore/` contains an explicit **Swift port** of yabai (MIT) geometry / Space helpers — a derivative work. The upstream MIT copyright notice is included below as required.

Rectangle-inspired AX snap behavior is reimplemented; its MIT notice is included for transparency. Loop / HotkeyClash contributed UX *ideas* only (GPL — no code).

## yabai

Portions of the BSP / area geometry helpers under `Sources/TileKit/YabaiCore/` and related tests are a Swift port of structures and helpers described in yabai (`area`, directional helpers historically associated with `view.c` / area tests).

```
The MIT License (MIT)

Copyright (c) 2019 Åsmund Vikane

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

Upstream: https://github.com/koekeishiya/yabai

TileKit does **not** disable SIP and does **not** ship yabai’s scripting-addition / SA stack.

## Rectangle

Placement snaps and AX `setFrame` discipline are **reimplemented** from observable behavior and public Accessibility patterns. No Rectangle sources are vendored in this tree.

Edge drag-to-snap (window-only move detection, zone preview, ⌘ suppress, shared-edge dwell) follows the same MIT-licensed approach as Rectangle’s `SnappingManager` — reimplemented; no Rectangle sources are copied.

```
MIT License

Copyright (c) 2019-2026 Ryan Hanson
Based on the Spectacle app, Copyright (c) 2017 Eric Czarny eczarny@gmail.com
```

Upstream: https://github.com/rxhanson/Rectangle

## Loop / HotkeyClash

Hold-to-choose wheel UX and “verdict first” menu patterns were studied as **interaction ideas** only. Those projects are GPL; **no GPL code** is included in this tree.

## What is *not* in this public mirror

Private references checkouts, signing keychains, local configs, and tooling under `.cursor/` / `scripts/` stay out of the GitHub sync allowlist on purpose.
