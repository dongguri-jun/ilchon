@Tags(['web'])
library;

import 'dart:convert';

import 'package:crypto/crypto.dart' show sha256;
import 'package:ilchon_core/src/domain/shared/ascii_fold.g.dart';
import 'package:test/test.dart';

String _hex(int value) => value.toRadixString(16).toUpperCase().padLeft(4, '0');

String _canonical() {
  final keys = asciiFold.keys.toList()..sort();
  return [for (final key in keys) '${_hex(key)};${asciiFold[key]!.codeUnits.map(_hex).join(' ')}\n'].join();
}

void main() {
  test('fold table: 1443 entries, keys from 0x80, values ASCII', () {
    expect(asciiFold, hasLength(1443));
    expect(asciiFold.keys.every((key) => key >= 0x80), isTrue);
    expect(asciiFold.values.every((text) => text.isNotEmpty && text.codeUnits.every((unit) => unit < 0x80)), isTrue);
  });

  test('fold table: canonical sha256 is the one written at generation', () {
    expect(sha256.convert(utf8.encode(_canonical())).toString(), kAsciiFoldSha256);
  });

  final present = {
    0x212a: 'K',
    0xff41: 'a',
    0xff20: '@',
    0xff0e: '.',
    0x3000: ' ',
    0x00a0: ' ',
    0x2488: '1.',
    0x33c2: 'a.m.',
    0xfb01: 'fi',
    0x1d400: 'A',
    0x017f: 's',
  };
  for (final MapEntry(key: codePoint, value: ascii) in present.entries) {
    test('N-FOLD-TABLE U+${_hex(codePoint)}', () => expect(asciiFold[codePoint], ascii));
  }
  for (final codePoint in [0x0130, 0x00e9]) {
    test('N-FOLD-TABLE U+${_hex(codePoint)}', () => expect(asciiFold.containsKey(codePoint), isFalse));
  }
}
