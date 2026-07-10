import 'dart:typed_data';

// -------------------------------------------------------------
// MASKED-BYTES CODEC
// -------------------------------------------------------------
// A small keystream string hider used for the endpoint URL, the
// AppsFlyer dev key, the Firebase project number and the Chrome /
// WebKit UA fragments. Sensitive values are packed as encoded byte
// lists in `stashed_bytes.dart` and unlocked at runtime; the
// plaintext never appears as a literal in the compiled binary.
//
// The transformation is intentionally different from any other
// gray-flow shell we ship:
//   * Jenkins one-at-a-time hash of the pass-phrase seeds a LCG.
//   * The LCG output feeds a pseudo-random tape whose length is a
//     mildly awkward number (37 bytes) so it doesn't align with any
//     common block boundary.
//   * The per-byte formula folds in a rotating salt derived from a
//     second Jenkins pass over the tail of the seed. Same offset =
//     different mask per project, defeating simple diffing.
//
// [FINGERPRINT] Every new build MUST pick a fresh `_saltPhrase`
// AND vary `_tapeLen` by at least a few units. Reusing either value
// across projects lets scanners cluster the emitted byte arrays.
// After changing either constant re-run `tool/pack_stashed.dart` and
// paste the fresh arrays into `lib/cipher/stashed_bytes.dart`.

// [FINGERPRINT] Opaque per-project token — do not reuse anywhere.
const String _saltPhrase = r'jHat#7B2q!MZv3-Kn9';

// [FINGERPRINT] Tape length, pick a value in 24..48 per project.
const int _tapeLen = 37;

int _jenkinsHash(String value) {
  int h = 0;
  for (final int c in value.codeUnits) {
    h = (h + c) & 0xFFFFFFFF;
    h = (h + ((h << 10) & 0xFFFFFFFF)) & 0xFFFFFFFF;
    h ^= (h >> 6);
    h &= 0xFFFFFFFF;
  }
  h = (h + ((h << 3) & 0xFFFFFFFF)) & 0xFFFFFFFF;
  h ^= (h >> 11);
  h = (h + ((h << 15) & 0xFFFFFFFF)) & 0xFFFFFFFF;
  return h & 0xFFFFFFFF;
}

Uint8List _buildTape() {
  final int seed = _jenkinsHash(_saltPhrase);
  final int spice =
      _jenkinsHash(_saltPhrase.length > 6 ? _saltPhrase.substring(3) : '_');

  int state = seed == 0 ? 0xA5A5A5A5 : seed;
  final Uint8List tape = Uint8List(_tapeLen);
  for (int i = 0; i < _tapeLen; i++) {
    // Classic Numerical Recipes LCG parameters — cheap and portable.
    state = (state * 1664525 + 1013904223) & 0xFFFFFFFF;
    final int rot = ((spice >> (i % 24)) | (spice << (32 - (i % 24)))) &
        0xFFFFFFFF;
    tape[i] = ((state ^ rot) >> 13) & 0xFF;
  }
  return tape;
}

final Uint8List _tape = _buildTape();

/// Decodes a packed byte list back to its original string. Empty
/// packed lists round-trip to "" so the template can compile without
/// real credentials.
String reveal(List<int> packed) {
  if (packed.isEmpty) return '';
  final Uint8List out = Uint8List(packed.length);
  final int spice =
      _jenkinsHash(_saltPhrase.length > 6 ? _saltPhrase.substring(3) : '_');
  for (int i = 0; i < packed.length; i++) {
    final int drift = (spice + i * 131) & 0xFF;
    out[i] = (packed[i] ^ _tape[i % _tapeLen] ^ drift) & 0xFF;
  }
  return String.fromCharCodes(out);
}

/// Same routine used to pack. Kept public so a small stand-alone
/// tool can emit the arrays that live in `stashed_bytes.dart`.
Uint8List conceal(String plain) {
  final Uint8List src = Uint8List.fromList(plain.codeUnits);
  final Uint8List out = Uint8List(src.length);
  final int spice =
      _jenkinsHash(_saltPhrase.length > 6 ? _saltPhrase.substring(3) : '_');
  for (int i = 0; i < src.length; i++) {
    final int drift = (spice + i * 131) & 0xFF;
    out[i] = (src[i] ^ _tape[i % _tapeLen] ^ drift) & 0xFF;
  }
  return out;
}
