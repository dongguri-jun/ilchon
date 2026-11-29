@Tags(['web', 'zone-pending-vec-offer'])
library;

import 'package:ilchon_core/src/domain/offer/offer.dart';
import 'package:ilchon_core/src/domain/wire/wire.dart';
import 'package:ilchon_testkit/ilchon_testkit.dart';
import 'package:test/test.dart';

import '../support/vector_runner.dart';
import '../vectors/offer.g.dart';

/// Methods as the vector file writes them, in the order they come.
List<String>? _names(Iterable<PayMethod>? methods) =>
    methods == null ? null : [for (final method in methods) method.name];

/// The methods of an offer in the order the case lists them.
MethodSet _methods(Args args, String name) => {for (final method in args.texts(name)) PayMethod.values.byName(method)};

void main() {
  final file = VectorFile.parse(offerVectors);
  final ports = {
    // Excused: the inputs that are no list of text, which the argument type rules out. All are refused.
    'canonicalMethods': Port(
      (a) => _names(canonicalMethods(a.texts('v'))),
      refusals: const [Returned(null)],
      excused: 17,
    ),
    'commonMethods': Port((a) => _names(commonMethods(_methods(a, 'a'), _methods(a, 'b')))),
  };

  tearDownAll(() {
    final excused = ports.values.fold(0, (sum, port) => sum + port.excused);
    // ignore: avoid_print
    print('checked ${file.caseCount} cases, excused $excused');
  });

  checkVectors(offerVectors, ports, pending: true);
}
