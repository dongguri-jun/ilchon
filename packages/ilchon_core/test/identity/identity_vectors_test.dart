@Tags(['web', 'zone-pending-vec-identity'])
library;

import 'package:ilchon_core/src/domain/identity/identity.dart';
import 'package:ilchon_testkit/ilchon_testkit.dart';
import 'package:test/test.dart';

import '../support/vector_runner.dart';
import '../vectors/identity.g.dart';

Map<String, Object?> _problemsShape(WordProblems problems) => {'count': problems.count, 'unknown': problems.unknown};

void main() {
  final file = VectorFile.parse(identityVectors);
  final ports = {
    'normalizeWords': Port((a) => normalizeWords(a.text('text'))),
    'wordProblems': Port((a) => _problemsShape(wordProblems(a.text('text')))),
    'validate': Port((a) => validate(a.text('text'))),
    'checksumOk': Port((a) => checksumOk(a.text('text'))),
  };

  tearDownAll(() {
    final excused = ports.values.fold(0, (sum, port) => sum + port.excused);
    // ignore: avoid_print
    print('checked ${file.caseCount} cases, excused $excused');
  });

  checkVectors(identityVectors, ports, pending: true);
}
