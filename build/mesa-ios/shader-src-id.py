#!/usr/bin/env python3
# GPL-3.0-or-later WITH the Madeira Converter Exception, version 1.
"""Print a C header with a digest of the Mesa sources that can change the
shaders KosmicKrisp generates (kosmickrisp-ios-0049).

KosmicKrisp keys its pipeline and disk shader caches on this digest instead of
the driver's build-id, so a build that only changes runtime code (the queue,
command allocators, memory logs, WSI) keeps every cached shader.

Every file under src/ counts, except RUNTIME_ONLY below: files that never take
part in turning SPIR-V into MSL. When in doubt, a file stays in: hashing one
too many costs a cold cache once; leaving out one that matters can reuse a
shader the new compiler would have made differently.

Usage: shader-src-id.py <mesa source dir>  (header on stdout)
"""
import hashlib
import os
import re
import sys

RUNTIME_ONLY_DIRS = (
    "src/vulkan/wsi/",
)

RUNTIME_ONLY = {
    # Queue, submission, command allocators and memory: runtime only.
    "src/kosmickrisp/vulkan/kk_queue.c",
    "src/kosmickrisp/vulkan/kk_queue.h",
    "src/kosmickrisp/vulkan/kk_cmd_pool.c",
    "src/kosmickrisp/vulkan/kk_cmd_pool.h",
    "src/kosmickrisp/vulkan/kk_cmd_buffer.c",
    "src/kosmickrisp/vulkan/kk_bo.c",
    "src/kosmickrisp/vulkan/kk_bo.h",
    "src/kosmickrisp/vulkan/kk_device_memory.c",
    "src/kosmickrisp/vulkan/kk_device_memory.h",
    "src/kosmickrisp/vulkan/kk_buffer.c",
    "src/kosmickrisp/vulkan/kk_buffer.h",
    "src/kosmickrisp/vulkan/kk_sync.c",
    "src/kosmickrisp/vulkan/kk_sync.h",
    "src/kosmickrisp/vulkan/kk_event.c",
    "src/kosmickrisp/vulkan/kk_event.h",
    "src/kosmickrisp/vulkan/kk_wsi.c",
    "src/kosmickrisp/vulkan/kk_wsi.h",
    "src/kosmickrisp/vulkan/kk_debug.c",
    "src/kosmickrisp/vulkan/kk_instance.c",
    "src/kosmickrisp/vulkan/kk_device.c",
    # Device features, limits and the cache key itself. What the compiler reads
    # from the physical device (struct kk_device_info, the workaround settings)
    # is hashed at run time instead.
    "src/kosmickrisp/vulkan/kk_physical_device.c",
    "src/kosmickrisp/vulkan/kk_physical_device.h",
    # Metal objects the compiler never touches.
    "src/kosmickrisp/bridge/mtl_buffer.h",
    "src/kosmickrisp/bridge/mtl_buffer.m",
    "src/kosmickrisp/bridge/mtl_heap.h",
    "src/kosmickrisp/bridge/mtl_heap.m",
    "src/kosmickrisp/bridge/mtl_command_buffer.h",
    "src/kosmickrisp/bridge/mtl_command_buffer.m",
    "src/kosmickrisp/bridge/mtl_command_queue.h",
    "src/kosmickrisp/bridge/mtl_command_queue.m",
    "src/kosmickrisp/bridge/mtl_residency_set.h",
    "src/kosmickrisp/bridge/mtl_residency_set.m",
    "src/kosmickrisp/bridge/mtl_sync.h",
    "src/kosmickrisp/bridge/mtl_sync.m",
    "src/kosmickrisp/bridge/stubs/mtl_buffer.c",
    "src/kosmickrisp/bridge/stubs/mtl_heap.c",
    "src/kosmickrisp/bridge/stubs/mtl_command_buffer.c",
    "src/kosmickrisp/bridge/stubs/mtl_command_queue.c",
    "src/kosmickrisp/bridge/stubs/mtl_residency_set.c",
    "src/kosmickrisp/bridge/stubs/mtl_sync.c",
    # The header this script writes.
    "src/kosmickrisp/vulkan/kk_shader_src_id.h",
}

SKIP_SUFFIXES = (".orig", ".rej", ".new", ".pyc", "~")

# Lines from one holding MADEIRA-CACHE-NEUTRAL-BEGIN through one holding
# MADEIRA-CACHE-NEUTRAL-END are left out (kosmickrisp-ios-0056): code inside a
# hashed file that does not change what the disk cache holds (MSL), such as the
# options Metal compiles that MSL with. Without the markers a file hashes as
# before, so adding a marked block keeps the cache.
NEUTRAL = re.compile(
    rb"^[^\n]*MADEIRA-CACHE-NEUTRAL-BEGIN.*?MADEIRA-CACHE-NEUTRAL-END[^\n]*\n",
    re.S | re.M)


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    root = os.path.abspath(sys.argv[1])
    if not os.path.isdir(os.path.join(root, "src", "kosmickrisp")):
        sys.exit("no src/kosmickrisp under " + root)
    files = []
    for d, dirs, names in os.walk(os.path.join(root, "src")):
        dirs[:] = sorted(x for x in dirs if x not in ("__pycache__", ".git"))
        for n in names:
            rel = os.path.relpath(os.path.join(d, n), root).replace(os.sep, "/")
            if rel.endswith(SKIP_SUFFIXES) or rel in RUNTIME_ONLY:
                continue
            if rel.startswith(RUNTIME_ONLY_DIRS):
                continue
            files.append(rel)
    files.sort()
    h = hashlib.sha256()
    for rel in files:
        with open(os.path.join(root, rel), "rb") as f:
            data = f.read()
        if b"MADEIRA-CACHE-NEUTRAL-BEGIN" in data:
            data = NEUTRAL.sub(b"", data)
        h.update(rel.encode() + b"\0" + str(len(data)).encode() + b"\0")
        h.update(data)
    digest = h.hexdigest()[:32]
    print("/* Written by build/mesa-ios/shader-src-id.py (kosmickrisp-ios-0049): */")
    print("/* digest of %d Mesa source files that can change shader output. */" % len(files))
    print('#define MADEIRA_KK_SHADER_SRC_ID "%s"' % digest)


if __name__ == "__main__":
    main()
