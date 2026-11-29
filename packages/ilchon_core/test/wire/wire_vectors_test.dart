@Tags(['web', 'zone-pending-vec-wire'])
library;

import 'package:ilchon_core/src/domain/wire/wire.dart';
import 'package:ilchon_testkit/ilchon_testkit.dart';
import 'package:test/test.dart';

import '../support/vector_runner.dart';
import '../vectors/wire.g.dart';

const _knownKinds = {'hello', 'reads', 'offer', 'withdraw', 'chat', 'done', 'push'};

/// A decoded message as the other implementation returns it. It has no value for a message of a newer app and
/// returns null there, so those read as null; every other difference stays visible.
Object? _asVector(WireMessage? message) => switch (message) {
  Hello(:final code) => {'t': 'hello', 'v': 1, 'code': code},
  Chat(:final id, :final text) => {'t': 'chat', 'id': id, 'text': text},
  UnknownWire(t: 'hello', :final v?) when v > 1 => null,
  UnknownWire(:final t) when !_knownKinds.contains(t) => null,
  _ => message,
};

WireMessage _message(Args args) => switch (args.text('t')) {
  'hello' => Hello(args.text('code')),
  'chat' => Chat(id: args.text('id'), text: args.text('text')),
  final t => throw StateError('no message of the kind $t in this file'),
};

void main() {
  final file = VectorFile.parse(wireVectors);
  final ports = {
    'parseWireMessage': Port((a) => _asVector(decodeWire(a.text('content')))),
    'encode': Port((a) => encodeWire(_message(a.object('message')))),
  };

  tearDownAll(() {
    final excused = ports.values.fold(0, (sum, port) => sum + port.excused);
    // ignore: avoid_print
    print('checked ${file.caseCount} cases, excused $excused');
  });

  checkVectors(wireVectors, ports, pending: true);
}
