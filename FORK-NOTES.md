# Madeira test build notes

This branch (`nightly-0.2.181`) is Madeira Nightly 0.2.181 (build 181, Nov 29; see
`FORK-SOURCE-INFO.txt` for the build, branch and commits) with one outside patch and this fork's
fixes added, built on GitHub's own macOS runners. It was ported from `nightly-0.2.100` (see "Port to
0.2.181" below), which was ported from `main` (Madeira Nightly 0.2.29; see "Port to 0.2.100"). Madeira is GPL-3.0-or-later with the Madeira Converter Exception; see `LICENSE`,
`LICENSE-EXCEPTION.md`, `LICENSES/` and `THIRD-PARTY-NOTICES.md`.

## Outside patch (kept exactly as supplied)

- `build/ntdll-unix/signal_arm64_ios.c`: written with Gemini, applied unchanged. Repairs
  sign-extended 32-bit addresses (`0xffffffff80000000`..`0xfffffffffffeffff`) that match a
  sub-floor window or a low alias, for data accesses and for jump/call targets at FEX's dispatcher
  (`[sext-lowalias]` log lines). On by default; `env.MADEIRA_SEXT_LOWALIAS = 0` turns it off.
  Untested. Ported by hand onto 0.2.100's file (helpers, the data-fault and dispatcher-RIP
  sites, `ios_subfloor_service`).

## How it differs from the source bundle

Layout:
- `FEX`, `wine`, `dxmt` and `madeira-dock` are ordinary folders (the trees the IPA was built
  from, including its local changes), not submodules: their commits are not all on the public
  repositories. `.gitmodules` is removed and the build no longer runs `git submodule update`
  for them (`.github/workflows/build.yml`, `tools/build/build-runtime-component.sh`).
- The bundle's Linux (WSL) build-script changes are reverted to the macOS originals:
  `build/gnutls-ios/build.sh`, `build/luajit-x64/build.sh`, `build/wineserver/build.sh` (the
  lld-duplicate renames only; 0.2.100's new sock/pipe census and stored-ACL objects are kept),
  `tools/build/build-runtime-component.sh` (submodule updates, and the release builder's
  MoltenVK-from-IPA shim: MoltenVK is built from source here so its patches apply),
  `tools/build/build-wine.sh`, `tools/build/runtime-components.py`. The one in
  `build/win32u-unix/build.sh` is kept (an `rm -f` of the old archive, harmless on macOS).
- `build/fex-patches/apply.sh`: with FEX a folder, `git apply` inside it skipped every patch
  with `diff --git` headers without an error, so they were reported applied without being
  applied. It now applies from the repository root with `--directory=FEX` when FEX has no
  `.git` of its own.

Build:
- `.github/workflows/build.yml`: the bundle's, on the same `xcode-27` runners (GitHub's Xcode 27
  image), with an extra "Select newest Xcode" step and no submodule updates. An earlier build here
  used `macos-26` (Xcode 26.6, iOS 26.5 SDK), which can't compile the iOS 27 TV/AirPlay code in
  `MadeiraApp.swift`.
- `tools/build/build-shader-headers.sh`: asks the Metal compiler which form of
  `__metal_atomic_fetch_add_explicit` it accepts (GitHub's Xcode 26.6 defines the flag macro
  but takes four arguments, so the bundle's `#ifdef` picks the wrong form there).

Fixes:
- `build/moltenvk-ios/0001-madeira-evict-pipeline-states.patch`,
  `0002-madeira-drop-shader-libraries.patch` and
  `0003-madeira-null-pipeline-bind.patch`, applied to MoltenVK v1.4.2 by a loop in
  `build/moltenvk-ios/build.sh`. 0001 and 0002 are off unless
  `MADEIRA_MVK_EVICT_PIPELINES=1` / `MADEIRA_MVK_DROP_SHADER_LIBRARIES=1` is set (Detroit:
  Become Human's shader compile). 0003 is always on: a game that binds the null handle of a
  pipeline whose compile failed no longer crashes MoltenVK; those draws are skipped.
- `madeira-d3d12/src/pe/madeira_d3d12.c`: an optional per-call log of the `ID3D12Device`
  methods, off unless `MADEIRA_D3D12_CALL_LOG` is set (1 = failures and each method's first
  call, 2 = every call). For tracing a game's Direct3D 12 setup.

Not in this build: the Get Help key (private), so Get Help does not work. There is no
`en.lproj` in the bundle, so English is not offered in the language picker.

## Prebuilt files

The source bundle leaves out the built files that the Madeira repository keeps in git.
They are restored so the tree has the shape the build expects:
- `app/Madeira/arm64ec-windows/`, `app/Madeira/aarch64-windows/` and
  `app/Madeira/vulkan/arm64ec-windows/{vulkan-1,winevulkan}.dll` come from the matching IPA
  (Madeira Nightly 0.2.100 og). `app/Madeira/i386-windows/` is not restored: the workflow's
  i386 job builds it (`build/wine-i386/build.sh`, which upstream says has not been run on
  macOS yet).
  Left out: `dockhost.exe`, `dock-notices.txt` (built by the dock component) and the
  `*.source` build stamp. The file names in the two runtime folders select which Wine modules
  the build compiles (`build/windows-runtime/targets.py`).
- `app/Madeira/d3d12/libmetalirconverter.dylib` comes from the public Madeira repository
  (8b52c18), carried over from `main` (the pin did not change). The build pins its SHA-256 (`build/madeira-d3d12/deps.sh`); the copy inside an
  IPA has been re-signed and no longer matches.
- The diagnostic test programs under `tests/`, the test shaders in `madeira-d3d12/shaders/`
  and `build/tftrace/tftrace-x64.dll` come from the public Madeira repository (8b52c18).
- Not restored: `app/Madeira/lib{gmp,gnutls,hogweed,nettle}.a` and `app/libdxmt_unix.a`.
  The build compiles these.

## Port to 0.2.181

Commits: the 0.2.181 source bundle imported on top of the 0.2.100 import (so `nightly-0.2.100`
merges three ways), then that branch merged in. The bundle leaves out built files; the 593 that
the 0.2.100 import had (prebuilt Windows DLLs and EXEs, `libmetalirconverter.dylib`, test
programs, metallibs) are kept rather than deleted. `.gitmodules` stays removed.
- Conflicts resolved by hand, keeping both sides: `WineProcessBridge.m` (0.2.181's per-game WCP
  packages, `d3d11-package` / `d3d12-package`, next to the Graphics versions picker: a
  `dxvk-version` / `vkd3d-version` wins, then a WCP package, then the bundle), `virtual_ios.c`,
  `madeira_d3d12.c` (0.2.181's lazy-pipeline failure log with the pipeline memory census),
  `ConfigCatalog.generated.swift`, `build-runtime-component.sh` (no submodule update).
- `build/fex-patches/apply.sh`: 0.2.181's per-patch check, with this fork's folder-safe
  `fex_apply`, and a patch below an applied one taken as applied (the fork's FEX edits change
  the context of 0006 and 0017).
- Patch numbers, after 0.2.181's own: FEX 0025/0026 (Stellar Blade) are 0029/0030; vkd3d-proton
  0006-0014 are 0009-0017 (regenerated on 0.2.181's 0006-0008, no fuzz); KosmicKrisp 0010
  (64-bit atomics) and 0011 (geometry shaders) are 0034/0035, after 0.2.181's 0010-0033. 0035 was
  merged by hand with 0.2.181's 0014/0019, which changed the code the upstream GS work moved
  into `kk_compile_msl()`. Each stack was applied to its real source (Mesa 26.3.1, the
  vkd3d-proton v3.1 pin, the bundle's FEX) to check it.
- Memory work carried over unchanged: MoltenVK 0001-0003 (built from source here), Madeira
  D3D12's idle pipeline eviction and census (`pso-evict-idle`, `pso-evict-headroom-mb`,
  `pso-mem-log`).

## Port to 0.2.100

Commits on this branch: the nightly as released (import), then main's later commits merged
three ways (base `0ef6e036`), then the fixes from main's first commit ported by hand, then the
FEX patches.
- Dropped because 0.2.100 has its own: the LiveContainer wineserver socket retry
  (`build/wineserver/request_ios.c`; 0.2.100's `ws-bind-fallback`), the Vulkan `system32`
  link cleanup in `WineProcessBridge.m` (identical code) and the `check-control-presets.py`
  `editorCanvas(top:)` fix.
- KUSER: 0.2.100 adds FEX patch 0017 (`[kuser-rebase]`, constant-address loads,
  `MADEIRA_FEX_KUSER_REBASE=0` off). `env.MADEIRA_KUSER_REMAP` stays for the register-based
  reads it does not cover; the rebase rewrites the address before the remap's window test,
  so a load is never translated twice.
- Stellar Blade: FEX patches 0005/0006 are 0025/0026 here (0.2.100 uses 0005/0006); the
  null-uniform-buffer skip is called with the new `struct xcontext` (`&context->c.AMD64_Context`).

## Later additions (game config switches, all off by default)
- `env.MADEIRA_SRW_HOLDER`, `env.MADEIRA_SRW_SHARED_WHEN_FREE`, `env.MADEIRA_SRW_DEADLOCK_BREAK`
  (`wine/dlls/ntdll/sync.c`): SRW lock holder diagnostics, Windows-style shared acquire of a
  free lock while a writer waits, and a breaker for two-thread SRW deadlocks (PRAGMATA's job
  threads after its intro movie).
- `pso-mem-log`, `pso-evict-idle`, `pso-evict-headroom-mb` (`madeira-d3d12/src/pe/madeira_d3d12.c`):
  Direct3D 12 pipeline memory census and idle pipeline eviction (692e6ef).
- `env.MADEIRA_KUSER_REMAP` (08472dc, 983c978): KUSER_SHARED_DATA reads from FEX-compiled code
  are handed to FEX once per JIT site, which learns the instruction's 4 KB guest page and
  recompiles every load in it with the address translated inline (page learning since the
  instruction table filled on PRAGMATA) (`build/ntdll-unix/signal_arm64_ios.c`, `FEX/Source/Windows/ARM64EC/`,
  `FEX/FEXCore/Source/Interface/Core/`). Log prefix `[kuser-remap]`.
- `env.MADEIRA_SB_NULL_UB_SKIP` (`wine/dlls/ntdll/signal_arm64ec.c`, `ios_sb_null_ub_skip`):
  Stellar Blade's crashes in Unreal's D3D11 renderer when a shader's uniform-buffer slot is
  empty. In the Nov 24 logs the shader wanted slots 0, 2, 3 with 0, 1, 2 bound, then 0, 4, 5 with
  0-4 bound (every slot after 0 one higher than the game bound). Two sites fault on it: A at
  `SB-Win64-Shipping.exe+0x2e3ec81` (reads 0x18, no null check) and B at `+0x2e6396f` (its
  null check's error path reads an empty names array at slot*8). With `= 1` either fault is
  resumed at its loop's next-slot test before the game's handlers see it, so that draw goes on
  without the missing buffer's textures (visual glitches are possible). The x86 bytes around
  the fault and at the resume point are checked first. Each new shader is logged once
  (`[sb-ub-skip] new shader ... at site A|B`), then a count every 1000 skips; the Unix SEGV
  handler stops repeating its per-fault lines for 8-byte-aligned reads below 0x80 after 8
  (`build/ntdll-unix/signal_arm64_ios.c`). A workaround, not the cause: why the slot is empty
  is still open. The game is launched with `-d3d11` here; its PC requirements list DirectX 12.

## Graphics versions (DXVK / vkd3d-proton picker, like the Android launchers')
- Import and choose another DXVK or vkd3d-proton build without rebuilding the app:
  Settings › Graphics › DXVK version / vkd3d-proton version (every game, madeira.cfg) or
  Game details › Advanced › Graphics versions (one game, its own lines, which win). The game
  page can also set that game's Direct3D 10/11 and 12 routes and the Vulkan driver.
  See [docs/GRAPHICS-VERSIONS.md](docs/GRAPHICS-VERSIONS.md).
- Keys: `dxvk-version`, `vkd3d-version` (a folder name in `Documents/vulkan-versions/dxvk` or
  `.../vkd3d`; unset or `bundled` = Madeira's build). `WineProcessBridge.m`
  (`madeira_vulkan_version_dir`) links that folder's DLLs for the session and logs
  `[vulkan-version]` lines; a missing or 32-bit DLL falls back to the bundle's.
- Import (`app/Madeira/GraphicsVersions.swift`): a folder, .zip, .7z, .rar, .tar(.gz/.xz/.zst)
  or .wcp. Only 64-bit DLLs (x64 or ARM64EC, told apart by the CHPE pointer) are copied.
- `.github/workflows/graphics-versions.yml` (run by hand only) builds a chosen DXVK /
  vkd3d-proton tag with Madeira's patches (`try` skips the ones that no longer apply) into
  artifacts the app imports as downloaded. `build/dxvk/build.sh` takes `DXVK_REF` and
  `DXVK_PATCHES`, `build/vkd3d-proton/build.sh` takes `VKD3D_REF` and `VKD3D_PATCHES`.
- The IPA's own DXVK and vkd3d-proton (runtime component `vulkan-pe`) are unchanged: with
  `DXVK_REF`/`VKD3D_REF` unset the scripts build the pins with every patch, as before.
- Test: `tests/host/check-vulkan-versions.py`.

## Built-in JIT inside LiveContainer
- `app/Madeira/JITBuiltInHost.swift`: the built-in StikJIT helper (pairing file in Madeira, no
  trip to StikDebug) is no longer refused when Madeira runs inside LiveContainer
  (`LC_HOME_PATH`). LiveContainer's per-app "Helper Process Support" (its nightly, from
  2026-11-15; not in release 3.8.0) starts a guest app's own extensions in LiveContainer's
  LiveProcess, so `MadeiraJITHelper.appex` runs there and attaches to Madeira's PID in
  LiveContainer's main process. Untested on a device.
- Setup: LiveContainer nightly with LiveProcess; hold Madeira → Settings → Helper Process
  Support on, Launch with JIT off; in Madeira, Settings → JIT → Built-in and import the pairing
  file; LocalDevVPN on. If the helper does not start inside LiveContainer, the error names these
  steps; the log has `[jit-helper] inside LiveContainer: ...`.
- Test: `tests/host/check-jit-method.py`.

## Close Madeira by itself between games (auto-close)
- Why a restart is needed at all: iOS lets an app start no other process, so Wine runs inside
  Madeira's own process (the Wine server as a thread, ntdll and every DLL, FEX's JIT pool, the
  graphics stack). None of it starts twice in one app run: the Wine server keeps the first
  session's objects and `init_registry` aborts on `\Registry`. Madeira therefore allows one game
  per app run (`MADEIRA_ONE_SESSION_PER_RUN`, on) and asks for a restart.
- `app/Madeira/Library.swift`, `AutoClose`: `env.MADEIRA_AUTO_CLOSE` in madeira.cfg (also in
  Settings › All settings as "Close Madeira by itself between games"), off unless set.
  `1`: Play on a second game keeps it (`NextLibraryGame`) and closes Madeira instead of showing
  Restart Madeira; the next open starts it by itself. `2`: also closes Madeira after a game ends
  with nothing to report (Quit game or a normal exit); a crash report, a JIT, Steam or memory
  notice, or a help screen keeps it open. Both wait until Wine has stopped (40 s at most), so the
  game can save. Log: `[auto-close]`.
- Reopening is still by hand (or an iOS Shortcuts automation "When … is closed › Open …"; under
  LiveContainer the app iOS sees is LiveContainer). Untested on a device.
