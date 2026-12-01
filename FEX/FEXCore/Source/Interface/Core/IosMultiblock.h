// SPDX-License-Identifier: MIT
#pragma once

#include <cstdlib>

namespace FEXCore::Frontend {

// Playport (PLA-873): whether the multiblock decoder goes on past a CALL, decoding the bytes after
// it as the return site. Mono ends a method with its exception throws, each a call to a throw
// helper that never returns, and writes the next method right after it: a memcpy, then every call
// patched in place. Past that last call the decoder translates the next method, possibly between
// its memcpy and its patches. A patch that lands before the compile traps the page (another
// thread's compile; the trap comes after decoding) leaves that translation in place, and the
// thread runs an unpatched `call 0` placeholder: Borderlands 2's launcher called 0xfeec7cc0 from
// Wine Mono's code. Upstream stops only once Mono is detected by its DLL's name, which on iOS a
// WoW64 module never has, and Wine Mono's detection is opt-in. On iOS no writable executable range
// (a JIT's code) is decoded past a call; an image's code still is.
inline bool DecodesPastCall(bool RangeWritable, bool MonoHacksActive) {
#ifdef FEX_IOS_HOST
  // Madeira off switch: MADEIRA_FEX_DECODE_PAST_CALL=1 restores the old behaviour (decode past calls).
  static const bool Old = [] { const char* V = getenv("MADEIRA_FEX_DECODE_PAST_CALL"); return V && V[0] == '1'; }();
  if (Old) {
    return !(RangeWritable && MonoHacksActive);
  }
  return !RangeWritable;
#else
  return !(RangeWritable && MonoHacksActive);
#endif
}

} // namespace FEXCore::Frontend
