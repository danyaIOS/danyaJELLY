hotd0g integration notice

Upstream project: https://github.com/lostfnm/hotd0g
Upstream author: Simon Münch (lostfnm)
Copyright (C) 2026 Simon Münch (lostfnm)

Hotd0gShim.h, Hotd0gShim.m, bookmark.h and bookmark.m are distributed under
GNU GPL version 3 (see the LICENSE file in the repository root).

The shim files were taken from Samae:
- https://github.com/Mikasa-san/Samae (Sources/Access/Hotd0gShim.{h,m}, bookmark.{h,m})
- Samae is released under GPL-3.0. Its shim is based on hotd0g by lostfnm
  ("AirBeep hotd0g shim") and on the blobswap carrier technique.
- The shim keeps the upstream copyright and license headers and adds a
  hardened XPC connection, carrier bookmark handling, grant caching and
  in-place file writes.

Jelly integrates the shim as the low-level file access provider and adds its
own Swift wrapper (Hotd0gCore), carrier folder picker and diagnostics.

The integration does not imply that upstream authors reviewed or endorsed Jelly.
Support is limited to the roots documented by hotd0g: mobile Containers,
Media and Library. Keychain, TCC and live Health data are excluded.
