@Tags(['web'])
library;

import 'package:ilchon_testkit/src/seeded_entropy.dart';
import 'package:test/test.dart';

String _hex(List<int> bytes) => [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')].join();

void main() {
  // SHA-256(78 00000000), then SHA-256(78 00000001).
  const x =
      '17c996ae257a995448d8c9c9d138138d6a986fc389087bb1520b65bbdc4aad97'
      '40222fc0c8f0cf114100de961f4e4ba9ddff99a593815a90802ce1fff3a4d556';

  test('EN-1: 64 bytes at once and in parts are the first two blocks of the name', () {
    expect(_hex(SeededEntropy('x').bytes(64)), x);
    final parts = SeededEntropy('x');
    expect(_hex([...parts.bytes(10), ...parts.bytes(0), ...parts.bytes(54)]), x);
  });

  test('EN-1: the stream of "t" is the one the vector export hands out', () {
    // The `hex` of spec/vectors/seeded_entropy.json; a test in a browser cannot read that file.
    expect(
      _hex(SeededEntropy('t').bytes(64)),
      '406a202b87a1b639417da4d2e5d2090b8e4d91be8a64ae09703d7d6a20f7a612'
      '52a52b481111ef298f3d54ecd4b0cba04acc745e8e543acb50df962a866c5abd',
    );
  });

  test('a name is hashed as UTF-8, however many hash blocks it fills', () {
    final digests = {
      '사례 이름이 한 블록보다 긴 경우 — a case name longer than one hash block 🎲':
          '597cec2b2957f56af4478cfc5c739ca23e5c35401b0f569a7889314bf191486f',
      'a' * 51: '4a39c8d929da24583da771b7c04b2f01639a668bb06789c0dbfb22390f0812aa',
      'a' * 52: '013328d3df16b85035f98dd5746261a7826e0b672f788d5f240f9719eb7cfe20',
      'a' * 59: '2e8b257b640ae2a4b0fa05dfe63fbff4cc5af679c25c232bab777ebc878acff0',
      'a' * 60: '35c21aeec7ed363a1540aa11667584f9e397c996a7dbea046cc30d6fa86b5b6c',
    };
    for (final MapEntry(key: name, value: digest) in digests.entries) {
      expect(_hex(SeededEntropy(name).bytes(32)), digest, reason: name);
    }
  });

  test('the block number goes past one byte', () {
    final entropy = SeededEntropy('t')..bytes(256 * 32);
    // SHA-256(74 00000100).
    expect(_hex(entropy.bytes(32)), '77f323b4e116f9e7d079fb11180328b39706f4f53ae614def4773cc131ec62db');
  });
}
