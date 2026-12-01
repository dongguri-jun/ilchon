/// Fills a service worker's list of files to keep, and the version name of that list, from the
/// `precache_manifest.json` that `flutter build web --web-content-hash` writes.
///
///   `dart run tool/sw_manifest.dart --manifest build/web/precache_manifest.json --out build/web/sw.js`
///
/// The `--out` file is a worker that already holds these two marker lines, once each:
///
/// ```js
/// // sw-manifest begin
/// // sw-manifest end
/// ```
///
/// Whatever stands between them is replaced, in place, by one constant:
///
/// ```js
/// const SW_MANIFEST = {
///   "version": "<16 hex digits>",
///   "install": [{ "url": "main.dart.0123abcd.js", "urlHashed": true }],
///   "mdk": [{ "url": "ilchon_mdk_facade.4567cdef.wasm", "urlHashed": true }]
/// };
/// ```
///
/// - `install` is what the worker keeps while installing. `mdk` holds the MDK files (`ilchon_mdk_facade*.wasm`
///   and `.js`), which the worker keeps only when they are first fetched.
/// - `url` is relative to the worker's folder and percent-encoded, ready to fetch.
/// - `version` depends only on the address and content hash of the listed files, so the same build always
///   gets the same name. The worker names its cache `ilchon-<version>`.
/// - Only the app's own public files are listed: files at the top of the build folder that have an extension,
///   files under `assets/`, `canvaskit/` and `icons/`, and the MDK files. The worker script itself, addresses
///   of other origins, addresses with a query or fragment and every other path are left out, one
///   `sw-manifest skipped` line each.
/// - User data lives only in browser storage, never in the build folder, so every build output file in these places is treated as public; there is no filtering by name.
///
/// Exit codes: 0 written, 1 a file is missing or cannot be used (the `--out` file stays as it was), 64 wrong usage.
library;

import 'dart:convert';
import 'dart:io';

const String _beginMarker = '// sw-manifest begin';
const String _endMarker = '// sw-manifest end';
const Set<String> _publicFolders = {'assets', 'canvaskit', 'icons'};
const String _workerFile = 'sw.js';
const String _usage = 'usage: dart run tool/sw_manifest.dart --manifest <precache_manifest.json> --out <sw.js>';

typedef _Entry = ({String path, String hash, bool urlHashed});

List<_Entry> _readManifest(String text) {
  final json = jsonDecode(text);
  if (json case {'version': 1, 'entries': final List<Object?> entries}) {
    return [
      for (final entry in entries)
        if (entry case {'url': final String url, 'hash': final String hash, 'urlHashed': final bool urlHashed})
          (path: url, hash: hash, urlHashed: urlHashed)
        else
          throw FormatException('entry without url, hash and urlHashed: ${jsonEncode(entry)}'),
    ];
  }
  throw const FormatException('expected "version": 1 and a list of "entries"');
}

bool _isMdk(String path) {
  final name = path.split('/').last;
  return name.startsWith('ilchon_mdk_facade') && (name.endsWith('.wasm') || name.endsWith('.js'));
}

bool _isAppFile(String path) {
  // A scheme, a backslash (browsers read it as a slash), a query, a fragment or a control character
  // (browsers drop some) makes the address something other than a file of this build.
  if (path.contains(RegExp(r'[:\\?#\x00-\x1f]'))) return false;
  final segments = path.split('/');
  // Empty segments cover "/path" and "//host/path"; leading dots cover "." and "..".
  if (segments.any((s) => s.isEmpty || s.startsWith('.') || s.trim() != s)) return false;
  if (_isMdk(path)) return true;
  if (segments.length > 1) return _publicFolders.contains(segments.first);
  // Top-level files without an extension are host settings such as `_headers`, which are not served.
  return path.contains('.') && path != _workerFile;
}

/// FNV-1a, 64 bit. It tells builds apart; it does not protect against anyone.
String _fingerprint(List<int> bytes) {
  var hash = 0xcbf29ce484222325;
  for (final byte in bytes) {
    hash = (hash ^ byte) * 0x100000001b3;
  }
  String half(int value) => value.toRadixString(16).padLeft(8, '0');
  return half(hash >>> 32) + half(hash & 0xffffffff);
}

String _declaration(List<_Entry> kept) {
  List<Map<String, Object>> list({required bool mdk}) => [
    for (final entry in kept)
      if (_isMdk(entry.path) == mdk) {'url': Uri.encodeFull(entry.path), 'urlHashed': entry.urlHashed},
  ];
  final value = {
    'version': _fingerprint(
      utf8.encode(
        jsonEncode([
          for (final entry in kept) [entry.path, entry.hash],
        ]),
      ),
    ),
    'install': list(mdk: false),
    'mdk': list(mdk: true),
  };
  return 'const SW_MANIFEST = ${const JsonEncoder.withIndent('  ').convert(value)};';
}

/// [worker] with the lines between the two markers replaced by [declaration].
String _fill(String worker, String declaration) {
  final lines = worker.split('\n');
  List<int> find(String marker) => [
    for (var i = 0; i < lines.length; i++)
      if (lines[i].trim() == marker) i,
  ];
  final begins = find(_beginMarker);
  final ends = find(_endMarker);
  if (begins.length != 1 || ends.length != 1 || begins.single > ends.single) {
    throw const FormatException('expected the line "$_beginMarker" and then the line "$_endMarker", once each');
  }
  lines.replaceRange(begins.single + 1, ends.single, declaration.split('\n'));
  return lines.join('\n');
}

void _fail(String reason, [int code = 1]) {
  stderr.writeln('ERROR ${reason.replaceAll('\n', ' ')}');
  exitCode = code;
}

void main(List<String> args) {
  final options = <String, String>{for (var i = 0; i + 1 < args.length; i += 2) args[i]: args[i + 1]};
  final manifestPath = options['--manifest'];
  final outPath = options['--out'];
  if (args.length != 4 || manifestPath == null || outPath == null) return _fail(_usage, 64);

  final manifest = File(manifestPath);
  if (!manifest.existsSync()) return _fail('sw-manifest missing: no file $manifestPath');
  final out = File(outPath);
  if (!out.existsSync()) return _fail('sw-manifest no worker to fill: no file $outPath');

  final List<_Entry> entries;
  try {
    entries = _readManifest(manifest.readAsStringSync());
  } on FormatException catch (e) {
    return _fail('sw-manifest cannot use $manifestPath: ${e.message}');
  }
  final kept = [
    for (final entry in entries)
      if (_isAppFile(entry.path)) entry,
  ]..sort((a, b) => a.path.compareTo(b.path));

  try {
    out.writeAsStringSync(_fill(out.readAsStringSync(), _declaration(kept)));
  } on FormatException catch (e) {
    return _fail('sw-manifest cannot fill $outPath: ${e.message}');
  }
  for (final entry in entries) {
    if (!_isAppFile(entry.path)) stdout.writeln('sw-manifest skipped ${jsonEncode(entry.path)}');
  }
  final mdk = kept.where((entry) => _isMdk(entry.path)).length;
  stdout.writeln('sw-manifest wrote $outPath: ${kept.length - mdk} install, $mdk mdk');
}
