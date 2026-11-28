import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// The names of the tests `vector_runner_test.dart` registers, run on its own, in no particular order.
const _expectedNames = [
  'runner_full: every function of the file has a port and every port a function',
  'runner_full: every case of the file is read',
  'runner_full.double: 4 cases [corrected 2] [corrected 1]',
  'runner_pending.double: 2 cases',
];

void main() {
  test('vector_runner_test registers exactly the expected tests', () async {
    // The child run is a separate VM, so the names it registers are read from its JSON reporter output.
    final run = await Process.run(Platform.resolvedExecutable, [
      'test',
      'test/vector_runner_test.dart',
      '-r',
      'json',
    ], workingDirectory: 'packages/ilchon_core');
    expect(run.exitCode, 0, reason: 'ERROR the child test run exited ${run.exitCode}: ${run.stderr}');

    final registered = <String>[];
    for (final line in const LineSplitter().convert(run.stdout as String)) {
      final event = jsonDecode(line) as Map<String, Object?>;
      if (event['type'] != 'testStart') continue;
      final info = event['test'] as Map<String, Object?>;
      final name = info['name'] as String;
      if (info['hidden'] == true || name.startsWith('loading ')) continue;
      registered.add(name);
    }

    expect(
      registered,
      unorderedEquals(_expectedNames),
      reason: 'ERROR registered names differ from the expected four: $registered',
    );
  }, timeout: const Timeout(Duration(minutes: 5)));
}
