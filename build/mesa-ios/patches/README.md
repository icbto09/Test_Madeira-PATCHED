# Mesa patches

Numbered patches (`0001-...` to `0008-...`) are for the OSMesa + Zink build of Mesa 25.0.7
(`build/mesa-ios/build.sh`). Patches named `kosmickrisp-ios-*` are for the KosmicKrisp Vulkan
driver build of Mesa 26.2.4 (`build/mesa-ios/build-kosmickrisp.sh`, `docs/KOSMICKRISP.md`). Each
script applies only its own set. All patches change Mesa code and are offered under Mesa's
licence (MIT).

- `0008-zink-moltenvk-zero-unwritten-fs-inputs.patch`: Metal refuses a fragment input that the
  vertex shader does not output at the same location, component and type. At program link
  (MoltenVK only), the vertex stage first stores zero into every varying component the fragment
  shader reads, and both stages get one variable per slot with the same shape.
  `MADEIRA_ZINK_LINK_FS_INPUTS=0` turns this off, and `=1` turns it on for other drivers.
- `0009-osmesa-allow-compressed-fallback.patch`: Metal on A-series iPhones and iPads has no BC
  texture sampling (`supportsBCTextureCompression = NO`), so MoltenVK and KosmicKrisp report no BC
  formats. Mesa can still expose S3TC (DXT1/3/5), RGTC, LATC and BPTC and decode those uploads to
  RGBA8 on the CPU, but only when `allow_compressed_fallback` is on. The DRI frontends take it from
  driconf, where it defaults to true. OSMesa never reads driconf and left it false, so those
  extensions were missing, a game that uploads DXT data without checking got `GL_INVALID_ENUM`, and
  the incomplete texture sampled as opaque black (Mewgenics, #566). OSMesa now turns the
  option on; a GPU with BC keeps the native formats. `MADEIRA_GL_COMPRESSED_FALLBACK=0` turns it
  off.
- `kosmickrisp-ios-0001-wsi-metal-no-display-sync-on-ios.patch`: the Metal WSI sets
  `CAMetalLayer.displaySyncEnabled`, which iOS does not have. On iOS it is skipped, so an
  immediate-mode swapchain presents with vsync.
- `kosmickrisp-ios-0002-link-system-frameworks.patch`: links Foundation, CoreGraphics and libobjc
  into `libvulkan_kosmickrisp.dylib`. Upstream relies on `-undefined dynamic_lookup` for them. With
  the patch, only the driver's weak, unimplemented entry points are looked up at load time, and
  those resolve to NULL.
- `kosmickrisp-ios-0003-export-get-proc-addr-on-apple.patch`: on Apple platforms the driver also
  exports `vkGetInstanceProcAddr` and `vkGetDeviceProcAddr`. An app can then `dlopen` it and use it
  as its libvulkan without a Vulkan loader, the same way it uses MoltenVK.
- Mesa 26.3.1 (0.2.97): upstream KosmicKrisp now waits for and releases drawables itself, so the
  old 0004 (drawable sync), 0005 (release drawables) and 0006 (present probe) are gone, with their
  switches `MADEIRA_KK_DRAWABLE_SYNC`, `MADEIRA_KK_FEEDBACK_ONCE` and `MADEIRA_KK_PRESENT_PROBE`.
  The 26.2.4 driver stays in the app as `gl/libvulkan_kosmickrisp-26.2.4.dylib`; a game's own
  config can go back to it with `vulkan = gl/libvulkan_kosmickrisp-26.2.4.dylib`.
- `kosmickrisp-ios-0004-timestamp-heap-split.patch`: the old 0007 rebased onto 26.3.1's query code
  (timestamp counter heaps split at 4096 entries). `MADEIRA_KK_TS_HEAP_SPLIT=0` turns it off.
- `kosmickrisp-ios-0005-wsi-layer-residency-on-ios.patch`: upstream adds the `CAMetalLayer`
  residency set only on macOS 26; this enables the same code on iOS 26.
  `MADEIRA_KK_LAYER_RESIDENCY=0` turns it off.
- `kosmickrisp-ios-0006-no-mach-vm-header-on-ios.patch`: a build fix. The iOS SDK refuses
  `<mach/mach_vm.h>`, which 26.3.1's `kk_bo.c` includes; on iOS the same calls go through
  `vm_remap`, `vm_map` and `vm_deallocate` from `<mach/vm_map.h>`.
- `kosmickrisp-ios-0007-disk-shader-cache.patch` (0.2.98): KosmicKrisp creates Mesa's disk shader
  cache, the way Asahi's driver does (upstream frees it but never creates it). On iOS it defaults
  `MESA_SHADER_CACHE_DIR` to `$HOME/Library/Caches` and the cap to 4G, only when unset, and logs
  one `[kk-disk-cache]` line. Needs `-Dshader-cache=enabled` (build-kosmickrisp.sh).
  `MADEIRA_KK_DISK_CACHE=0` turns it off. Metal still compiles the pipelines each run.
- Build (0.2.98, kk-linkedit-align): build-kosmickrisp.sh no longer runs `install_name_tool` or
  `strip` on the driver (LLVM 21's tools wrote the LINKEDIT string table 4 bytes off 8-byte
  alignment and dyld refused 0.2.97's driver); `check-linkedit-align.py` fails the build on such a
  file. Build-only, no runtime switch; fallback per game is
  `vulkan = gl/libvulkan_kosmickrisp-26.2.4.dylib`.
- `0010-zink-moltenvk-int-vertex-attribs.patch`: Metal refuses a pipeline whose vertex shader reads an int or uint input from a float, normalized or scaled vertex format ("Cannot convert attribute from MTLAttributeFormatFloat to int1"), and Zink then skips those draws (Vintage Story). On MoltenVK, such attributes get the same-size SINT/UINT format. `MADEIRA_ZINK_INT_ATTRIBS=0` turns this off, and `=1` turns it on for other drivers.
- `kosmickrisp-ios-0008-compile-timing-probe.patch` (0.2.99, kk-compile-timing): log only. Times
  `kk_compile_shaders` (new pipelines) and `kk_deserialize_shader` (cache hits), the share spent in
  Metal's library/pipeline calls, and how many pipelines are built at once; at most one
  `[kk-compile]` line every 10 s while pipelines are made. Touches only `kk_shader.c`.
  `MADEIRA_KK_COMPILE_TIMING=0` turns it off.
- `kosmickrisp-ios-0009-metal-archive.patch` (0.2.100, kk-metal-archive): opt-in. With
  `MADEIRA_KK_METAL_ARCHIVE=1` each compiling thread captures Apple's compiled pipelines (Metal 4
  pipeline data set serializer) into `$MESA_SHADER_CACHE_DIR/kk-metal-archive/*.mtl4a` and later runs
  pass them as lookup archives; `[kk-archive]` lines. Unset or anything but 1: as upstream.
  Touches only `bridge/mtl_compiler.m`.
- `kosmickrisp-ios-0034-int64-atomic-min-max.patch` (fork, PRAGMATA; was 0010 on 0.2.100): Metal has no fetching
  64-bit atomics, only non-fetching `atomic_max_explicit`/`atomic_min_explicit` on device
  `atomic_ulong`. Before compiling MSL, `tN = atomic_fetch_max|min_explicit((device atomic_ulong*)...)`
  becomes `tN = 0; atomic_max|min_explicit(...)`; a `[kk-i64atomic]` line counts rewrites and those
  whose old value was read (that value is now 0). `MADEIRA_KK_I64_ATOMIC_REWRITE=0` turns it off.
  Touches only `bridge/mtl_compiler.m`.
- `kosmickrisp-ios-0035-geometry-shaders.patch` (fork, PRAGMATA; was 0011 on 0.2.100): backport of upstream Mesa
  MR 44786 (junminlee2004): geometry shaders run as compute through the poly library, adjacency
  topologies, `geometryShader` advertised. 26.3.1 has none, and vkd3d-proton's VS/GS/FS pipelines
  failed to compile. One diff against 26.3.1 + 0001-0034; differs from upstream only where
  Madeira's 0008, 0014 and 0019 changed the same code (see the patch header).
- `kosmickrisp-ios-0036-disk-cache-check-and-mem-census.patch` (fork, PRAGMATA): makes the whole
  disk cache folder path and self-tests the cache at start ("[kk-disk-cache] self-test: ..."),
  since 0007's cache printed "on" but PRAGMATA got no hit in 38000 compiles over three launches;
  and a "[kk-mem]" line (at most every 10 s) with live Metal heaps, live shaders and their MSL
  text, MTLDevice.currentAllocatedSize and what iOS still allows. `MADEIRA_KK_MEM_LOG=0` turns
  the census off.
- `kosmickrisp-ios-0037-device-pipeline-cache-and-vram-cap.patch` (fork, PRAGMATA): KosmicKrisp
  never made the device's pipeline cache, so pipelines made without a VkPipelineCache (vkd3d-proton's
  usual case) never reached the disk cache; it is now made (weak references, as NVK). And
  `MADEIRA_KK_VRAM_MB` = N caps the reported GPU heap and budget at N MiB (default: Metal's
  recommended working set, 8 GB on an A20 Pro iPhone).
- `kosmickrisp-ios-0038-mem-census-by-use.patch` (fork, PRAGMATA): "[kk-mem] heaps by use": app
  memory, descriptor pools, command buffers, other; and a line per descriptor pool of 16 MiB or more.
- `kosmickrisp-ios-0039-smaller-descriptors.patch` (fork, PRAGMATA): 32-byte sampled-image
  descriptors (VK_EXT_custom_border_color no longer offered; pipeline cache key changes), pool
  sizes of 4096+ descriptors charged at their own stride, and host-only pools in CPU memory.
  `MADEIRA_KK_TIGHT_POOLS=0` turns off the last two.
- `kosmickrisp-ios-0040-graphics-footprint.patch` (fork, PRAGMATA): "[kk-mem] footprint": how much of
  phys_footprint the kernel charges as graphics memory, and how much of that is outside KosmicKrisp's heaps.
- `kosmickrisp-ios-0041-placement-sparse-buffers.patch` (fork, PRAGMATA): sparseBinding and
  sparseResidencyBuffer on Metal 4 placement sparse buffers (64 KiB tiles, vkQueueBindSparse ->
  updateBufferMappings), so vkd3d-proton's reserved buffers are no longer fully backed (needs vkd3d-proton
  0019). `MADEIRA_KK_SPARSE_BUFFERS=0` turns it off.
- `kosmickrisp-ios-0042-sparse-census.patch` (fork, PRAGMATA): "[kk-mem] sparse buffers": count, address
  space, Metal's allocatedSize and bytes mapped/unmapped since start. Log only.
- `kosmickrisp-ios-0043-reset-command-allocators.patch` (fork, PRAGMATA): MTL4 command allocators were
  never reset, so every command buffer ever recorded stayed in memory; a command buffer now keeps its
  allocator until its work is done and resets it then. Off by default since 0044
  (`MADEIRA_KK_RESET_ALLOCATORS=1` turns it on): with it PRAGMATA's GPU timed out.
- `kosmickrisp-ios-0044-sparse-dummy-tile.patch` (fork, PRAGMATA): `MADEIRA_KK_SPARSE_DUMMY_TILE=1` points every
  unmapped tile of a sparse buffer at one shared 64 KiB tile (tests whether touching unmapped tiles is
  what costs PRAGMATA 1.4 GB of graphics memory). Off by default.
- `kosmickrisp-ios-0045-sparse-heaps-only-big.patch` (fork, PRAGMATA): only heaps of
  `MADEIRA_KK_SPARSE_HEAP_MIN_MB` (default 8) or more are made able to back sparse tiles; PRAGMATA's
  hundreds of small menu heaps each seemed to cost about 4 MiB more with it.
- `kosmickrisp-ios-0046-allocator-census.patch` (fork, PRAGMATA): "[kk-mem] command allocators hold X MiB
  now": the sum of MTL4CommandAllocator.allocatedSize over every live allocator. Log only.
- `kosmickrisp-ios-0047-retire-big-allocators.patch` (fork, PRAGMATA): allocators holding more than
  `MADEIRA_KK_ALLOCATOR_TRIM_MB` (default 32) are retired and released once every command buffer encoded in
  them is done (PRAGMATA: 1.66 GB in 43 allocators at its menu). `MADEIRA_KK_ALLOCATOR_TRIM_MB=0` turns it off.
- `kosmickrisp-ios-0048-frame-log.patch` (fork, PRAGMATA): "[frame]" once a second while presenting: fps,
  average and worst frame time, GPU busy time, commits and process CPU load. `MADEIRA_FRAME_LOG=0` turns it off.
- `kosmickrisp-ios-0049-cache-key-on-shader-sources.patch` (fork, PRAGMATA): the pipeline cache UUID and the
  disk shader cache key on a digest of the Mesa sources that can change shader output
  (`build/mesa-ios/shader-src-id.py`, run by `build-kosmickrisp.sh`, writes `kk_shader_src_id.h`) plus
  `struct kk_device_info`, not on the driver build-id, so a build that changes only runtime code keeps the
  cache (build 181.82 lost it and PRAGMATA needed six launches to get past loading). "[kk-cache-key]" line at
  start. `MADEIRA_KK_CACHE_KEY=build` keys on the driver build again.
- `kosmickrisp-ios-0050-sparse-typed-views-null.patch` (fork, PRAGMATA): a texel-buffer view of a sparse
  buffer gets no Metal texture (null descriptor) instead of an error, so vkd3d-proton writes the rest of the
  D3D12 descriptor; logged as "[kk-sparse] typed view #N on a sparse buffer". Meant with
  `VKD3D_CONFIG=mutable_single_set`. `MADEIRA_KK_SPARSE_TYPED_VIEW=fail` restores the error.
- `kosmickrisp-ios-0051-frame-gpu-breakdown.patch` (fork, PRAGMATA): "[frame-gpu]" after each [frame] line:
  render passes, splits by barriers and by compute inside a pass, compute encoders and commits per frame,
  the attachment traffic of splits, and GPU idle time. Fixes 0048's GPU busy (now the union of command
  buffers' GPU time; one over 2 s is left out). Touches only files outside 0049's shader-cache key.
- `kosmickrisp-ios-0052-split-attribution.patch` (fork, PRAGMATA): "[kk-split]" every 10 s names what split
  render passes: each internal libkk kernel (args size, grid, words found in its MSL) with its splits and
  dispatches, and draws with a geometry shader or tessellation. Runtime files only, like 0051.
- `kosmickrisp-ios-0053-hoist-draw-predicates.patch` (fork, PRAGMATA): indirect-draw predicate kernels
  (indirect count, conditional rendering) recorded inside a render pass run from a side Metal command
  buffer committed before the rest of the pass, instead of splitting the pass for every draw (PRAGMATA: ~250
  splits per frame, 40-66 GB/s of attachment traffic). One split per render encoder that has them.
  `MADEIRA_KK_HOIST_PREDICATES=0` splits per draw again. Runtime files only.
- `kosmickrisp-ios-0054-drop-msl-text.patch` (fork, Stellar Blade): a shader's MSL text, kept only for
  pipeline-cache serialization, is freed once its pipeline is built from the disk cache, or after a new
  shader's first real serialization (disk put or vkGetPipelineCacheData); a shader without it is skipped by
  later serializations (Stellar Blade: 25,405 live shaders held 2,642 MiB of it when iOS killed the game).
  "[kk-msl]" line. `MADEIRA_KK_DROP_MSL=0` keeps the text. kk_device.c only, so 0049's cache key is unchanged.
- 0.2.181's own 0010-0033 are not listed here yet; their headers describe them.
- `kosmickrisp-ios-0055-stall-heartbeat.patch` (fork, PRAGMATA): at every present, calls ntdll's
  `madeira_present_heartbeat()` (dlsym) so the thread sampler in `build/ntdll-unix/server_ios.c` can sample
  every thread when frames stop after steady play ("[stall-sample]", `MADEIRA_STALL_SAMPLE_MS`, default 400,
  0 = off). Runtime file only.
- `kosmickrisp-ios-0056-math-mode-relaxed.patch` (fork, PRAGMATA): shaders compile with Metal's relaxed math
  mode instead of fast, so NaN and infinity are preserved (fast mode folds isnan() to false; a NaN then spread
  through PRAGMATA's TAA as a black cloud). `env.MADEIRA_KK_MATH_MODE = fast | relaxed | safe`. The block is
  marked MADEIRA-CACHE-NEUTRAL, which `shader-src-id.py` leaves out of the shader-cache key.
