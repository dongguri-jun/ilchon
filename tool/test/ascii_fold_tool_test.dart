import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../ascii_fold.dart';

void main() {
  test('sha256Hex matches the published test vectors', () {
    expect(sha256Hex(const []), 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
    expect(sha256Hex(utf8.encode('abc')), 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
    expect(
      sha256Hex(utf8.encode('abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq')),
      '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
    );
  });

  test('parseTable keeps single non-ASCII code points of Part 1 whose NFKD is ASCII', () {
    const source =
        '@Part0 # x\n'
        '00C0;00C0;0041 0300;00C0;0041 0300; # not Part 1\n'
        '@Part1 # y\n'
        '00A0;00A0;00A0;0020;0020; # no-break space\n'
        '00C0;00C0;0041 0300;00C0;0041 0300; # decomposes to non-ASCII\n'
        '2488;2488;2488;0031 002E;0031 002E; # digit one full stop\n'
        '@Part2 # z\n'
        '2126;2126;2126;03A9;03A9;\n';
    expect(parseTable(source), {0xa0: ' ', 0x2488: '1.'});
  });

  test('sourceBytes drops a front matter and nothing else', () {
    expect(utf8.decode(sourceBytes(utf8.encode('---\ntitle: x\n---\n\nbody\n'))), 'body\n');
    expect(utf8.decode(sourceBytes(utf8.encode('# body\n'))), '# body\n');
  });

  test('a source that is not the pinned file exits 2 and says so', () {
    final dir = Directory.systemTemp.createTempSync('ascii_fold_tool_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File(p.join(dir.path, 'source.txt'))..writeAsStringSync('x');
    final err = StringBuffer();
    expect(run(['verify', '--source', file.path], err: err), 2);
    expect(err.toString(), contains('source sha256 mismatch'));
  });

  test('wrong usage exits 64', () {
    expect(run(['verify'], err: StringBuffer()), 64);
  });

  test('rendering is stable and keeps awkward characters in escaped form', () {
    final text = renderTable({0xa0: ' ', 0xff04: r'$', 0xff07: "'", 0xff3c: r'\'});
    expect(text, contains(r"0xff04: '\$',"));
    expect(text, contains(r"0xff07: '\'',"));
    expect(text, contains(r"0xff3c: '\\',"));
    expect(renderTable({0xa0: ' '}), renderTable({0xa0: ' '}));
  });

  group('with the pinned source', () {
    final source = pinnedSource([
      '${Platform.environment['HOME']}/.cache/ilchon/NormalizationTest-$unicodeVersion.txt',
      '.local/공식문서/standards-flutter-protocol/unicode/NormalizationTest-$unicodeVersion.txt',
    ]);
    final skip = source == null ? 'the pinned NormalizationTest source is not on this machine' : null;

    test('generate writes the table that verify accepts, and verify exits 1 when a byte differs', () {
      final root = Directory.systemTemp.createTempSync('ascii_fold_root');
      addTearDown(() => root.deleteSync(recursive: true));
      expect(
        run(['verify', '--source', source!.path], root: root.path, err: StringBuffer()),
        1,
        reason: 'no table yet',
      );
      expect(run(['generate', '--source', source.path], root: root.path, out: StringBuffer()), 0);
      expect(run(['verify', '--source', source.path], root: root.path, out: StringBuffer()), 0);
      final table = File(p.join(root.path, tablePath));
      table.writeAsStringSync('${table.readAsStringSync()} ');
      final err = StringBuffer();
      expect(run(['verify', '--source', source.path], root: root.path, err: err), 1);
      expect(err.toString(), contains('differs'));
    }, skip: skip);
  });
}

/// A copy of the pinned source on this machine, or null: the sources are not in the repository.
File? pinnedSource(List<String> candidates) {
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) return file;
  }
  return null;
}
