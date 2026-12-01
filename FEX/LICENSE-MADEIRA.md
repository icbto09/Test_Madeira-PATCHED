# Licensing of Madeira's modifications

This repository is a fork of [FEX-Emu](https://github.com/FEX-Emu/FEX). **The upstream licence
is unchanged and continues to apply to all upstream code.** See `LICENSE`.

## What is licensed how

| Code | Licence |
|---|---|
| All upstream FEX-Emu code | as in `LICENSE` (MIT) — unchanged |
| Modifications and new files authored for **Madeira** by Will Faust | **GPL-3.0-or-later** |

Where a file contains both, the file as a whole may only be distributed under
terms compatible with GPL-3.0-or-later, because the GPL-covered contributions
cannot be separated from it. The underlying upstream code remains available
under MIT **from upstream**, and nothing here withdraws that.

## Why

The intent is that derivatives of this work which are *distributed* remain open
source. MIT permits a proprietary derivative; the GPL does not. MIT is
GPL-compatible, so combining them this way is permitted.

Three limits, stated plainly rather than left implied:

- The GPL constrains **distribution**. It does not restrict private
  modification, internal use, or a separate program that merely invokes this
  one.
- **Modifications published earlier, while this repository presented itself as
  MIT, were granted under MIT. That grant cannot be revoked.** Only
  contributions made from 2026-08-28 onward are GPL-only. Anyone who already has a
  copy keeps their MIT rights to it.
- It cannot stop anyone independently reimplementing the same ideas.

## Contributing

Contributions are accepted under **GPL-3.0-or-later**. See `CONTRIBUTING.md`.

## Additional permission for the Apple Metal Shader Converter (adopted 2026-09-24)

The Madeira-authored modifications and new files in this repository (the
commits by Will Faust) are offered under GPL-3.0-or-later **with** the
following additional permission, reproduced here in full so this grant is
self-contained. Upstream code keeps its own licence and notices and needs
no exception. Prepared 2026-09-16; the copyright holder adopted it on
2026-09-24, as recorded in the adoption line of the top-level Madeira
repository's LICENSE-EXCEPTION.md, before any public push.

### Madeira Converter Exception, version 1 (of 2026-09-16; in effect from the adoption recorded in the top-level LICENSE-EXCEPTION.md)

Additional permission under GNU GPL version 3 section 7.

If you modify this Program, or any covered work, by linking or combining it
with the Apple Metal Shader Converter dynamic library
(libmetalirconverter.dylib, in any version) or with Apple's Metal,
Foundation, CoreGraphics, QuartzCore, UIKit, AppKit and related system
frameworks, or with modified versions of those libraries, the licensors of
this Program grant you additional permission to convey the resulting work.
Corresponding Source for a non-source form of such a combination shall
include the source code for the parts of the Program used in the
combination, but need not include the source code of those Apple libraries.
This permission does not extend to those libraries, which remain subject to
Apple's own licence terms. You may remove this additional permission from
copies you convey, as GPL-3.0 section 7 allows.

## Code under AGPL-3.0 (from MetalSharp)

Some Madeira changes in this repository are ported from **MetalSharp**
(FEX patches `fex/0025`, `fex/0026` and `fex/0031`) and **MetalSharp-Wine**,
written by **BOR1NG (Avery Felts, <https://github.com/aaf2tbz>)** and licensed
**AGPL-3.0**. Thank you, BOR1NG. That code stays under AGPL-3.0, not under
GPL-3.0-or-later with the Converter Exception above. GPL-3.0 section 13 and
AGPL-3.0 section 13 let it be combined with the GPL code here, and every build
that contains it must offer its complete corresponding source; Madeira
publishes that source for each release at <https://github.com/camhoc/Madeira>.
The licence text is in the Madeira repository at `LICENSES/AGPL-3.0.txt`.

The parts that carry this code (each is marked in the source with a
"MetalSharp ... AGPL-3.0" comment):

| Feature (off switch) | Files | From |
|---|---|---|
| Section views (`MADEIRA_EC_SECTION_VIEWS = 0`) | `FEXCore/Source/Interface/Core/Core.cpp`, `Source/Windows/ARM64EC/Module.cpp`, `Source/Windows/Common/InvalidationTracker.cpp`, `Source/Windows/Common/InvalidationTracker.h` | MetalSharp `fex/0025`, `fex/0026`, MetalSharp-Wine |
| Intel flag behaviour (`MADEIRA_FEX_INTEL_FLAGS = 1` turns it on; off by default) | `FEXCore/Source/Interface/Core/JIT/ALUOps.cpp`, `FEXCore/Source/Interface/Core/OpcodeDispatcher.cpp`, `FEXCore/Source/Interface/Core/OpcodeDispatcher.h`, `FEXCore/Source/Interface/Core/OpcodeDispatcher/Flags.cpp` | MetalSharp `fex/0031` |

In the Madeira build these come from `build/fex-patches/0005-windows-ios-section-views.patch`
and `build/fex-patches/0010-fexcore-intel-flags.patch`. The Wine side of the same
work (`wine/dlls/ntdll/signal_arm64ec.c`) is listed in Madeira's
THIRD-PARTY-NOTICES.md. Removing these features (or rewriting them from
scratch) removes the AGPL-3.0 code; until then, a build that carries them must
meet AGPL-3.0's terms.

## Third-party contributions

Contributed under `CONTRIBUTING.md` (GPL-3.0-or-later with the Madeira
Converter Exception) and signed off under the DCO; copyright stays with the
author.

- **125hz**, merged 2026-09-29 from pull requests #2, #3 and #4 (32-bit WOW64
  guests on the iOS host): `479da619c`, `d8f9d483c`, `e936d2c6d`,
  `c97be2836`, `b8cd63b23`, `4585944ba`, `da7addf5a`, and their merge
  commits. The two files they add, `Source/Windows/WOW64/IosMonoBridge.cpp`
  and `Source/Windows/WOW64/IosTeb.h`, carry the author's own MIT notice
  (SPDX), which is GPL-compatible.
