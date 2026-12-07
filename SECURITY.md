# Security Policy

## Supported versions

| Version | Supported |
|---------|-----------|
| 0.27.x  | Yes |
| 0.20.x–0.26.x | Best-effort |
| < 0.20  | No (pre-public history) |

## What TileKit is allowed to do

TileKit is a **local** window layout tool. It:

- Uses macOS **Accessibility** (and optionally Input Monitoring) to read and move windows
- Runs a local daemon (`tilekitd`) and Unix-domain IPC for `tilectl`
- Does **not** phone home, ship analytics, or require network access for core features

## Reporting a vulnerability

Please **do not** open a public Issue for security-sensitive reports.

Email: **didierbotella@duck.com**

Include:

- TileKit version (`tilectl` / About)
- macOS version
- Steps to reproduce
- Impact (e.g. unexpected IPC exposure, privilege confusion, injection into AX paths)

You should get an acknowledgement within a few days. Fixes for confirmed issues will be credited unless you ask otherwise.

## Scope notes

- Accessibility trust is required by design; that is not itself a vulnerability
- Soft-fail private API bridges (SkyLight) failing closed is expected
- Supply-chain / notarization gaps in this SPM mirror are product limitations, not silent bugs — see the README
