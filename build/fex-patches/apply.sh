#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright 2026 ft7t8drgwf-wq
# Madeira Converter Exception: see LICENSE-EXCEPTION.md
#
# Applies Madeira's own FEX changes (build/fex-patches/*.patch, in order) to the
# FEX checkout before build/fex-arm64ec/build.sh and build/fex-wow64/build.sh
# build it. The FEX submodule and its repository are not changed: the patches
# only touch the working tree, and a patch already applied is skipped, so both
# build scripts can call this. `apply.sh --revert` takes them out again.
# These patches are Madeira's, not FEX-Emu's: see build/fex-patches/README.md.
set -eu
R="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
F="$R/FEX"
shopt -s nullglob
patches=("$R"/build/fex-patches/*.patch)
# Nothing to do without patches (and bash 3.2 under set -u rejects "${patches[@]}" when empty).
[ ${#patches[@]} -gt 0 ] || exit 0
if [ "${1:-}" = --revert ]; then
    for ((i = ${#patches[@]} - 1; i >= 0; i--)); do
        p="${patches[$i]}"
        if git -C "$F" apply --reverse --check "$p" 2>/dev/null; then
            git -C "$F" apply --reverse "$p"
            echo "fex-patches: reverted $(basename "$p")"
        fi
    done
    exit 0
fi
# A later patch can change lines an earlier one touched (0005 is written against the tree with 0001-0004
# applied), so a single earlier patch cannot be tested on its own once a later one is in. ml-er2: each
# patch is still tested, not assumed from its number: the files the patches touch are copied to a scratch
# directory, and from the highest patch down, a patch whose reverse applies there is applied (and is then
# reversed in the scratch copy, so the one below it is tested against the tree as it was written for). A
# patch that is not applied must then apply on the real tree, or the build stops.
S="$(mktemp -d)"
trap 'rm -rf "$S"' EXIT
git -C "$S" init -q
for p in "${patches[@]}"; do
    git -C "$S" apply --numstat "$p" | cut -f3-
done | sort -u | while IFS= read -r f; do
    if [ -f "$F/$f" ]; then mkdir -p "$S/$(dirname "$f")"; cp "$F/$f" "$S/$f"; fi
done
applied=()
for ((i = ${#patches[@]} - 1; i >= 0; i--)); do
    applied[$i]=0
    if git -C "$S" apply --reverse --check "${patches[$i]}" 2>/dev/null; then
        git -C "$S" apply --reverse "${patches[$i]}"
        applied[$i]=1
    fi
done
for ((i = 0; i < ${#patches[@]}; i++)); do
    p="${patches[$i]}"
    if [ "${applied[$i]}" = 1 ]; then
        echo "fex-patches: $(basename "$p") already applied"
    elif git -C "$F" apply --check "$p" 2>/dev/null; then
        git -C "$F" apply "$p"
        echo "fex-patches: applied $(basename "$p")"
    else
        echo "fex-patches: $(basename "$p") is not applied and does not apply on FEX $(git -C "$F" rev-parse --short HEAD 2>/dev/null)" >&2
        exit 1
    fi
done
