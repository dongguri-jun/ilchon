import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// Runs `bash tool/pinned.sh [args]` from the repository root with only [env] (plus a bare PATH) set.
Future<ProcessResult> pinned(List<String> args, Map<String, String> env) {
  return Process.run(
    'bash',
    ['tool/pinned.sh', ...args],
    environment: {'HOME': '/nonexistent', 'PATH': '/usr/bin:/bin', ...env},
    includeParentEnvironment: false,
  );
}

/// A folder holding an executable [name] that prints [output], removed after the test.
Directory fakeTool(String name, String output) {
  final dir = Directory.systemTemp.createTempSync('pinned_test');
  addTearDown(() => dir.deleteSync(recursive: true));
  final file = File(p.join(dir.path, name))
    ..createSync(recursive: true)
    ..writeAsStringSync('#!/bin/sh\necho $output\n');
  Process.runSync('chmod', ['+x', file.path]);
  return dir;
}

void main() {
  test('pinned: ILCHON_DART is the Dart that runs', () async {
    final dir = fakeTool('dart', 'fake-dart-ran');
    final r = await pinned(['dart'], {'ILCHON_DART': p.join(dir.path, 'dart')});
    expect(r.exitCode, 0);
    expect(r.stdout, contains('fake-dart-ran'));
  });

  test('pinned: ILCHON_FLUTTER_ROOT supplies flutter and its Dart', () async {
    final dir = fakeTool('bin/flutter', 'fake-flutter-ran');
    final r = await pinned(['flutter', '--version'], {'ILCHON_FLUTTER_ROOT': dir.path});
    expect(r.exitCode, 0);
    expect(r.stdout, contains('fake-flutter-ran'));

    final sdk = fakeTool('bin/cache/dart-sdk/bin/dart', 'fake-sdk-dart-ran');
    final d = await pinned(['dart'], {'ILCHON_FLUTTER_ROOT': sdk.path});
    expect(d.stdout, contains('fake-sdk-dart-ran'));
  });

  test('pinned: a missing Dart exits 127 and says what to install', () async {
    final r = await pinned(['dart', '--version'], {'ILCHON_DART': '/nonexistent/dart'});
    expect(r.exitCode, 127);
    expect(r.stderr, contains('no Dart SDK'));
  });

  test('pinned: a missing Flutter exits 127', () async {
    final r = await pinned(['flutter'], {});
    expect(r.exitCode, 127);
    expect(r.stderr, contains('no Flutter SDK'));
  });

  test('pinned: an unknown tool exits 64', () async {
    final r = await pinned(['nosuchtool'], {});
    expect(r.exitCode, 64);
  });

  test('pinned: chrome --print-path prints ILCHON_CHROME alone', () async {
    final dir = fakeTool('chrome', 'fake-chrome-ran');
    final path = p.join(dir.path, 'chrome');
    final r = await pinned(['chrome', '--print-path'], {'ILCHON_CHROME': path});
    expect(r.exitCode, 0);
    expect(r.stdout, '$path\n');
  });

  test('pinned: no Chrome exits 127', () async {
    final r = await pinned(['chrome', '--print-path'], {'ILCHON_CHROME': '/nonexistent/chrome'});
    if (r.exitCode == 0) return; // a Chrome is installed in a standard place on this machine
    expect(r.exitCode, 127);
    expect(r.stderr, contains('no Chrome'));
  });
}
