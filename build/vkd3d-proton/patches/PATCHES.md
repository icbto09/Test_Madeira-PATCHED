# vkd3d-proton patches

Applied in numeric order by `build/vkd3d-proton/build.sh` (`patch -p1`) to upstream
vkd3d-proton `4522cc1a8b1347f1ab1b0f7b14a23ed9444d95d1` (v3.1; the first three were written against 750061ae2b and apply unchanged). All three come from NutsEmu
0.0.1 build 1382 (Evan Bolton, published corresponding source,
`patches/vkd3d-proton/`), LGPL-2.1-or-later like vkd3d-proton. Each file's header keeps
the origin and the dates NutsEmu gives. Madeira's copies (2026-10-12) change no code;
comments were reworded to leave out application names.

| Patch | First added (NutsEmu) | Summary |
|---|---|---|
| 0001-transform-feedback-and-texel-alignment-optional.patch | 2026-10-05 | No transform feedback or single-texel alignment: a warning instead of a device-creation failure (stream output then unavailable) |
| 0002-no-layered-api-properties.patch | 2026-10-05 | The VK_KHR_maintenance7 layered-API properties chain is not queried (winevulkan faulted converting it back) |
| 0003-kosmickrisp-shader-model-gates.patch | 2026-10-06 | On VK_DRIVER_ID_MESA_KOSMICKRISP only: feature level 12_0 without tiled resources, shader model past 6.0 without float32 denormal control, the compute-derivatives fallback for 6.6; plus one INFO line with the feature-level inputs (every driver) |
| 0004-kosmickrisp-small-occlusion-pool.patch | Madeira, 2026-11-20 | Smaller occlusion query pools (env MADEIRA_KK_OCCLUSION_POOL = 0 turns it off; 64-4096 sets the size) |
| 0005-placed-buffer-offset.patch | Madeira, 2026-11-20 | Placed buffers at the offset the heap needs (env MADEIRA_VKD3D_PLACED_BUFFER_OFFSET = 0 turns it off) |
| 0006-kosmickrisp-bda-64k-align.patch | Madeira 0.2.181 (Playport) | KosmicKrisp: 64 KiB alignment for buffer-device-address allocations (env MADEIRA_VKD3D_KK_BDA_ALIGN = 0 turns it off) |
| 0007-vkd3d-Write-null-descriptors-of-a-type-each-mutable-.patch | Madeira 0.2.181 (from Hadron) | Null descriptors written per type a mutable set can hold, so a null image no longer overruns KosmicKrisp's raw buffer set (MADEIRA_VKD3D_MUTABLE_NULL_TYPE = 0 turns it off) |
| 0008-vkd3d-Clamp-the-typed-companion-of-a-raw-buffer-view.patch | Madeira 0.2.181 (from Hadron) | A raw buffer view's typed companion clamped to maxTexelBufferElements (MADEIRA_VKD3D_RAW_VIEW_CLAMP = 0 turns it off) |
| 0009-madeira-atomic64-caps.patch | Madeira, 2026-11-27 | Off by default: env MADEIRA_VKD3D_ATOMIC64 = 1 reports the 64-bit atomic caps (options11 descriptor-heap, options9 typed and groupshared) the driver lacks, for RE Engine's startup check |
| 0010-fl-override-keeps-tiled-tier.patch | Madeira, 2026-11-27 | VKD3D_FEATURE_LEVEL no longer raises TiledResourcesTier on a driver without sparse binding (reserved resources then crashed on the missing sparse queue) |
| 0011-madeira-architecture-override.patch | Madeira, 2026-11-27 | Off by default: env MADEIRA_VKD3D_UMA = 0 reports ARCHITECTURE(1) UMA and CacheCoherentUMA FALSE (KosmicKrisp makes every memory type host visible), MADEIRA_VKD3D_TILE_BASED = 1 reports TileBasedRenderer TRUE, as Madeira's own D3D12 does; one INFO line at the first query |
| 0012-madeira-caps-log-and-overrides.patch | Madeira, 2026-11-27 | Every CheckFeatureSupport answer logged as a "[vkd3d-caps]" line in the form Madeira's D3D12 uses (MADEIRA_VKD3D_CAPS_LOG = 0 turns it off); off unless set: MADEIRA_VKD3D_CAPS_ZERO = feature numbers whose D3D12_OPTIONS* answer reads all zero, MADEIRA_VKD3D_BINDING_TIER = 1/2/3 |
| 0013-madeira-caps-set-and-refuse.patch | Madeira, 2026-11-27 | Off unless set: MADEIRA_VKD3D_CAPS_SET = "feature:offset=value,..." writes 32-bit values into an answer, MADEIRA_VKD3D_CAPS_REFUSE = feature numbers answered E_INVALIDARG (as Madeira's D3D12 does for what it does not implement) |
| 0014-madeira-resource-log.patch | Madeira, 2026-11-27 | Log only: every committed, placed and reserved resource ("[vkd3d-res]", desc, heap, offset, state, result, object pointer) and every heap ("[vkd3d-heap]"); 800/200 lines at most, MADEIRA_VKD3D_RES_LOG = 0 turns it off |
| 0015-madeira-max-device-and-list.patch | Madeira, 2026-11-27 | Off unless set: MADEIRA_VKD3D_MAX_DEVICE = N refuses ID3D12Device(N+1)-12, MADEIRA_VKD3D_MAX_LIST = N refuses ID3D12GraphicsCommandList(N+1)-9 (Madeira's D3D12 stops at 8 for both); one INFO line per refusal |
| 0016-madeira-int64-atomics-log.patch | Madeira, 2026-11-28 | Log only: names every shader that uses 64-bit atomics ("[vkd3d-i64atomic]") and, once, the driver's own 64-bit atomic features (KosmicKrisp reports none; 0009 claims them). Applies on the v3.1 pin; patches=try skips it on 2.14.1 |
| 0017-madeira-fake-tiled-tier.patch | Madeira, 2026-11-30 | Without sparse binding every reserved resource is a fully backed committed one (UpdateTileMappings/CopyTileMappings ignored), instead of crashing on the missing sparse queue. Off unless set: MADEIRA_VKD3D_FAKE_TILED = N (1-3, other non-zero = 2) reports TiledResourcesTier N when the driver reports none; PRAGMATA needs it (with tier 0 its render thread reads an engine remap table that only reserved buffers fill). Applies on both the pin and 2.14.1 |
| 0018-madeira-memory-totals.patch | Madeira, 2026-12-01 | Log only: running totals of the game's live GPU memory by kind (committed buffers/textures, fully backed reserved resources, heaps, placed) and D3D12 heap type, "[vkd3d-mem]" whenever they move by 128 MiB (at most every 2 s), plus a "[vkd3d-big]" line per resource or heap of 16 MiB or more (first 400); MADEIRA_VKD3D_RES_LOG = 0 turns it off. Written on the v3.1 pin |
| 0019-madeira-sparse-buffers-only.patch | Madeira, 2026-12-01 | With sparse buffers but no sparse images (KosmicKrisp 0041), keep sparse buffers instead of turning both off: D3D12 reserved buffers take memory only where tiles are mapped; reserved textures stay fully backed (0017). Written on the v3.1 pin |

### Copies for another vkd3d-proton version
`patches/<ref>/NNNN-*.patch` replaces patch NNNN when `VKD3D_REF` is exactly `<ref>` (build.sh says
"using the <ref> copy"). For `v2.14.1` (graphics-versions workflow, patches `try`): 0004 has a copy
(only the query-pool failure line differs); 0002, 0005 and 0006 are skipped because 2.14.1 has no
layered-API query, never refuses a placed buffer's offset, and has no padded-BDA workaround to
adjust; 0016 (log only) is skipped. 0001, 0003, 0007-0015 and 0017-0019 apply as they are.
