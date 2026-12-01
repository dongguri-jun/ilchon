import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const String _fixtures = 'tool/test/fixtures/sw';

Object? _fixture(String name) => jsonDecode(File('$_fixtures/$name').readAsStringSync());

Map<String, Object?> _manifest() => _fixture('precache_manifest.json')! as Map<String, Object?>;

List<Map<String, Object?>> _entries(Map<String, Object?> manifest) =>
    (manifest['entries']! as List<Object?>).cast<Map<String, Object?>>();

Directory _tempDir() {
  final dir = Directory.systemTemp.createTempSync('sw_manifest_test');
  addTearDown(() => dir.deleteSync(recursive: true));
  return dir;
}

Future<ProcessResult> _run(String manifest, String worker) =>
    Process.run(Platform.resolvedExecutable, ['run', 'tool/sw_manifest.dart', '--manifest', manifest, '--out', worker]);

/// Fills a fresh copy of the fixture worker from [manifest] and returns the filled text.
Future<String> _fill(Map<String, Object?> manifest) async {
  final dir = _tempDir();
  final list = File(p.join(dir.path, 'precache_manifest.json'))..writeAsStringSync(jsonEncode(manifest));
  final worker = File('$_fixtures/sw.js').copySync(p.join(dir.path, 'sw.js'));
  final result = await _run(list.path, worker.path);
  expect(result.exitCode, 0, reason: 'ERROR ${result.stderr}');
  return worker.readAsStringSync();
}

Map<String, Object?> _written(String worker) {
  final json = RegExp(
    r'^// sw-manifest begin\nconst SW_MANIFEST = (.*);\n// sw-manifest end$',
    multiLine: true,
    dotAll: true,
  ).firstMatch(worker)!.group(1)!;
  return jsonDecode(json) as Map<String, Object?>;
}

String _version(String worker) => _written(worker)['version']! as String;

List<Object?> _urls(String worker, String list) => [
  for (final file in (_written(worker)[list]! as List<Object?>).cast<Map<String, Object?>>()) file['url'],
];

void main() {
  test('SWM-1 the same build gets the same version name and the same worker, byte for byte', () async {
    final first = await _fill(_manifest());
    final second = await _fill(_manifest());

    expect(utf8.encode(second), utf8.encode(first));
    expect(_version(first), matches(RegExp(r'^[0-9a-f]{16}$')));
  });

  test('SWM-2 a changed hash of any one listed file changes the version name', () async {
    final before = _version(await _fill(_manifest()));

    for (final url in ['index.html', 'ilchon_mdk_facade_bg.b62f18d5.wasm']) {
      final manifest = _manifest();
      _entries(manifest).singleWhere((entry) => entry['url'] == url)['hash'] = 'ffffffff';

      expect(_version(await _fill(manifest)), isNot(before), reason: 'ERROR same version after $url changed');
    }
  });

  test('SWM-3 addresses of other origins and user data paths are not listed', () async {
    final manifest = _manifest();
    final outside = _fixture('outside_entries.json')! as List<Object?>;

    final clean = await _fill(manifest);
    final mixed = await _fill({
      ...manifest,
      'entries': [...outside, ..._entries(manifest)],
    });

    expect(_urls(mixed, 'install'), contains('index.html'));
    expect(_urls(mixed, 'install'), _urls(clean, 'install'));
    expect(_urls(mixed, 'mdk'), _urls(clean, 'mdk'));
    expect(_version(mixed), _version(clean));
  });

  test('MDK files are listed apart from the files kept at install', () async {
    final worker = await _fill(_manifest());

    expect(_urls(worker, 'mdk'), ['ilchon_mdk_facade.4e7a90c3.js', 'ilchon_mdk_facade_bg.b62f18d5.wasm']);
    expect(_urls(worker, 'install'), [
      'assets/AssetManifest.bin.c820842b.json',
      'assets/assets/my%2520image.7ab2525f.png',
      'assets/fonts/MaterialIcons-Regular.f107570d.otf',
      'boot-splash.js',
      'canvaskit/chromium/canvaskit.wasm',
      'flutter_bootstrap.js',
      'icons/Icon-192.png',
      'index.html',
      'install-capture.js',
      'main.dart.19fcd24e.wasm',
      'main.dart.58275bb7.mjs',
      'main.dart.ad0947bb.js',
      'manifest.json',
    ]);
    expect(
      _written(worker)['install'],
      containsAll([
        {'url': 'index.html', 'urlHashed': false},
        {'url': 'main.dart.ad0947bb.js', 'urlHashed': true},
      ]),
    );
  });

  test('filling a filled worker again leaves it as it is', () async {
    final dir = _tempDir();
    final worker = File(p.join(dir.path, 'sw.js'))..writeAsStringSync(await _fill(_manifest()));
    final filled = worker.readAsStringSync();

    final result = await _run('$_fixtures/precache_manifest.json', worker.path);

    expect(result.exitCode, 0, reason: 'ERROR ${result.stderr}');
    expect(worker.readAsStringSync(), filled);
  });

  test('a missing manifest fails with sw-manifest missing', () async {
    final dir = _tempDir();

    final result = await _run(p.join(dir.path, 'none.json'), p.join(dir.path, 'sw.js'));

    expect(result.exitCode, 1);
    expect(result.stderr, contains('sw-manifest missing'));
  });

  test('a manifest without the expected fields fails and leaves the worker as it was', () async {
    final dir = _tempDir();
    final list = File(p.join(dir.path, 'precache_manifest.json'))
      ..writeAsStringSync('{"version": 1, "entries": [{"url": "index.html", "hash": "a1320428"}]}');
    final worker = File('$_fixtures/sw.js').copySync(p.join(dir.path, 'sw.js'));

    final result = await _run(list.path, worker.path);

    expect(result.exitCode, 1);
    expect(result.stderr, startsWith('ERROR '));
    expect(worker.readAsStringSync(), File('$_fixtures/sw.js').readAsStringSync());
  });

  test('a worker without the marker lines fails and stays as it was', () async {
    final dir = _tempDir();
    final worker = File(p.join(dir.path, 'sw.js'))..writeAsStringSync("'use strict';\n");

    final result = await _run('$_fixtures/precache_manifest.json', worker.path);

    expect(result.exitCode, 1);
    expect(result.stderr, startsWith('ERROR '));
    expect(worker.readAsStringSync(), "'use strict';\n");
  });
}
