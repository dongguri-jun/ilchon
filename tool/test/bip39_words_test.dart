import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../bip39_words.dart';

void main() {
  test('parseWords accepts 2048 ascending lowercase words and nothing else', () {
    final words = [
      for (var i = 0; i < wordCount; i++) 'w${String.fromCharCodes([97 + i ~/ 676, 97 + i ~/ 26 % 26, 97 + i % 26])}',
    ];
    expect(parseWords(words.join('\n')), words);
    expect(() => parseWords(words.take(10).join('\n')), throwsA(isA<NotAWordList>()));
    expect(() => parseWords(words.reversed.join('\n')), throwsA(isA<NotAWordList>()));
  });

  test('a source that is not the pinned file exits 2 and says so', () {
    final dir = Directory.systemTemp.createTempSync('bip39_words_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File(p.join(dir.path, 'source.txt'))..writeAsStringSync('x');
    final err = StringBuffer();
    expect(run(['verify', '--source', file.path], err: err), 2);
    expect(err.toString(), contains('source sha256 mismatch'));
  });

  test('wrong usage exits 64', () {
    expect(run(['generate'], err: StringBuffer()), 64);
  });

  group('with the pinned source', () {
    final candidates = [
      '${Platform.environment['HOME']}/.cache/ilchon/bip-0039-english.txt',
      '.local/공식문서/standards-flutter-protocol/bitcoin-bips/bip-0039-english.txt',
    ];
    final found = candidates.where((path) => File(path).existsSync()).toList();
    final skip = found.isEmpty ? 'the pinned BIP-39 source is not on this machine' : null;

    test('every archived copy builds the list, with or without front matter, and verify exits 1 on a changed byte', () {
      for (final path in found) {
        final root = Directory.systemTemp.createTempSync('bip39_words_root');
        addTearDown(() => root.deleteSync(recursive: true));
        expect(
          run(['verify', '--source', path], root: root.path, err: StringBuffer()),
          1,
          reason: 'no list yet',
        );
        expect(
          run(['generate', '--source', path], root: root.path, out: StringBuffer()),
          0,
          reason: path,
        );
        expect(
          run(['verify', '--source', path], root: root.path, out: StringBuffer()),
          0,
          reason: path,
        );
        final list = File(p.join(root.path, listPath));
        list.writeAsStringSync('${list.readAsStringSync()} ');
        expect(
          run(['verify', '--source', path], root: root.path, err: StringBuffer()),
          1,
          reason: path,
        );
      }
    }, skip: skip);
  });
}
