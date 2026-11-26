import 'dart:convert';
import 'dart:typed_data';

/// Repeatable bytes for tests: SHA-256(UTF-8 name, then the block number as 32 bits big-endian) for blocks
/// 0, 1, 2, …, joined. The vector export hands out the same bytes for the same name
/// (`scripts/vectors/kit.ts`). Not random: never use it outside tests.
final class SeededEntropy {
  /// The stream of [name], from its first byte.
  SeededEntropy(String name) : _name = utf8.encode(name);

  final Uint8List _name;
  Uint8List _unused = Uint8List(0);
  int _block = 0;

  /// The next [length] bytes of the stream.
  Uint8List bytes(int length) {
    final out = Uint8List(length);
    var filled = 0;
    while (filled < length) {
      if (_unused.isEmpty) _unused = _nextBlock();
      final take = _unused.length < length - filled ? _unused.length : length - filled;
      out.setRange(filled, filled + take, _unused);
      filled += take;
      _unused = Uint8List.sublistView(_unused, take);
    }
    return out;
  }

  Uint8List _nextBlock() {
    final message = Uint8List(_name.length + 4)..setAll(0, _name);
    ByteData.sublistView(message).setUint32(_name.length, _block++);
    return _sha256(message);
  }
}

const List<int> _roundConstants = [
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, //
  0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
  0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
  0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
  0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
  0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

const int _word = 0xffffffff;

int _rotate(int x, int by) => ((x >> by) | (x << (32 - by))) & _word;

// Written here because a test package takes no dependency for it; 32-bit words only, so that the
// result is the same where integers are JavaScript numbers.
Uint8List _sha256(Uint8List message) {
  final padded = Uint8List((message.length + 8) ~/ 64 * 64 + 64)..setAll(0, message);
  padded[message.length] = 0x80;
  final data = ByteData.sublistView(padded);
  final bitLength = message.length * 8;
  data
    ..setUint32(padded.length - 8, bitLength ~/ 0x100000000)
    ..setUint32(padded.length - 4, bitLength % 0x100000000);

  final state = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19];
  final w = List<int>.filled(64, 0);
  for (var chunk = 0; chunk < padded.length; chunk += 64) {
    for (var i = 0; i < 16; i++) {
      w[i] = data.getUint32(chunk + i * 4);
    }
    for (var i = 16; i < 64; i++) {
      final s0 = _rotate(w[i - 15], 7) ^ _rotate(w[i - 15], 18) ^ (w[i - 15] >> 3);
      final s1 = _rotate(w[i - 2], 17) ^ _rotate(w[i - 2], 19) ^ (w[i - 2] >> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & _word;
    }
    var [a, b, c, d, e, f, g, h] = state;
    for (var i = 0; i < 64; i++) {
      final s1 = _rotate(e, 6) ^ _rotate(e, 11) ^ _rotate(e, 25);
      final choose = (e & f) ^ ((~e & _word) & g);
      final t1 = (h + s1 + choose + _roundConstants[i] + w[i]) & _word;
      final s0 = _rotate(a, 2) ^ _rotate(a, 13) ^ _rotate(a, 22);
      final majority = (a & b) ^ (a & c) ^ (b & c);
      h = g;
      g = f;
      f = e;
      e = (d + t1) & _word;
      d = c;
      c = b;
      b = a;
      a = (t1 + s0 + majority) & _word;
    }
    for (final (i, value) in [a, b, c, d, e, f, g, h].indexed) {
      state[i] = (state[i] + value) & _word;
    }
  }

  final digest = ByteData(32);
  for (var i = 0; i < 8; i++) {
    digest.setUint32(i * 4, state[i]);
  }
  return digest.buffer.asUint8List();
}
