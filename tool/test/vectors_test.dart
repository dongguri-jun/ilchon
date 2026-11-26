import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../vectors.dart';

/// A temporary folder holding the committed copies, removed after the test.
Directory copiedTree() {
  final root = Directory.systemTemp.createTempSync('vectors_test');
  addTearDown(() => root.deleteSync(recursive: true));
  Directory(p.join(root.path, vectorTarget)).createSync(recursive: true);
  for (final f in Directory(vectorTarget).listSync().whereType<File>()) {
    f.copySync(p.join(root.path, f.path));
  }
  return root;
}

/// Runs the tool from the repository root, as the command line does.
Future<ProcessResult> tool(List<String> args) =>
    Process.run(Platform.resolvedExecutable, ['run', 'tool/vectors.dart', ...args]);

void main() {
  test('the vector files the core tests import are fresh copies of spec/vectors', () {
    final expected = renderVectors('.');
    expect(expected, isNotEmpty);
    final committed = {
      for (final f in Directory(vectorTarget).listSync().whereType<File>()) p.relative(f.path): f.readAsStringSync(),
    };
    expect(committed.keys.toSet(), expected.keys.toSet(), reason: 'run: dart run tool/vectors.dart');
    for (final MapEntry(key: path, value: text) in expected.entries) {
      expect(committed[path] == text, isTrue, reason: '$path differs; run: dart run tool/vectors.dart');
    }
  });

  test('the seeded byte stream is not copied into the core tests', () {
    expect(File(p.join(vectorSource, 'seeded_entropy.json')).existsSync(), isTrue);
    expect(renderVectors('.').keys.where((path) => path.contains('seeded_entropy')), isEmpty);
  });

  test('a changed, missing or extra copy is named, one line each', () {
    final root = copiedTree();
    expect(staleCopies('.', root.path), isEmpty);
    final [changed, missing, ...] = renderVectors('.').keys.toList();
    File(p.join(root.path, changed)).writeAsStringSync('//x\n', mode: FileMode.append);
    File(p.join(root.path, missing)).deleteSync();
    final extra = p.join(vectorTarget, 'gone.g.dart');
    File(p.join(root.path, extra)).writeAsBytesSync([0xff]);
    expect(
      staleCopies('.', root.path),
      unorderedEquals(['$changed differs from its vector file', '$missing is missing', '$extra has no vector file']),
    );
  });

  test('--check exits 0 on fresh copies and 1 on a stale one, which it leaves as it is', () async {
    final root = copiedTree();
    final fresh = await tool(['--check', root.path]);
    expect(fresh.exitCode, 0, reason: '${fresh.stderr}');

    final copy = File(p.join(root.path, renderVectors('.').keys.first))..writeAsStringSync('//x\n');
    final stale = await tool(['--check', root.path]);
    expect(stale.exitCode, 1);
    expect(stale.stderr, startsWith('ERROR '));
    expect(copy.readAsStringSync(), '//x\n');
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('an unknown option exits 64 and writes nothing', () async {
    final r = await tool(['--chek']);
    expect(r.exitCode, 64);
    expect(r.stdout, isNot(contains('wrote')));
  }, timeout: const Timeout(Duration(minutes: 1)));
}
