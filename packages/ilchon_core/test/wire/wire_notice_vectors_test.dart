@Tags(['web', 'zone-pending-vec-wire'])
library;

import 'package:ilchon_core/src/domain/wire/wire.dart';
import 'package:ilchon_testkit/ilchon_testkit.dart';
import 'package:test/test.dart';

import '../support/vector_runner.dart';
import '../vectors/wire_notice.g.dart';

WireMessage _message(Args args) => switch (args.text('t')) {
  'hello' => Hello(args.text('code')),
  'reads' => Reads(args.texts('reads').toSet()),
  'offer' => OfferMsg(
    WireOfferNotice(
      id: args.text('id'),
      n: args.number('n'),
      side: Side.values.byName(args.text('side')),
      currency: args.currency('currency'),
      amountMinor: args.number('amountMinor'),
      feePct: args.number('feePct'),
      methods: {for (final name in args.texts('methods')) PayMethod.values.byName(name)},
      createdAt: args.number('createdAt'),
    ),
  ),
  'withdraw' => Withdraw(id: args.text('id'), n: args.number('n')),
  'chat' => Chat(id: args.text('id'), text: args.text('text')),
  'done' => Done(
    id: args.text('id'),
    offerId: args.text('offerId'),
    amountMinor: args.number('amountMinor'),
    currency: args.currency('currency'),
  ),
  final t => throw StateError('no message of the kind $t in this file'),
};

/// A decoded message as the file writes it. Sets have no order there: kinds are sorted, methods are listed
/// in the order [PayMethod] declares them.
Object? _asVector(WireMessage? message) => switch (message) {
  null => null,
  Hello(:final code) => {'t': 'hello', 'v': 1, 'code': code},
  Reads(:final reads) => {'t': 'reads', 'reads': reads.toList()..sort()},
  OfferMsg(:final notice) => {
    't': 'offer',
    'id': notice.id,
    'n': notice.n,
    'side': notice.side.name,
    'currency': notice.currency.code,
    'amountMinor': notice.amountMinor,
    'feePct': notice.feePct,
    'methods': [
      for (final method in PayMethod.values)
        if (notice.methods.contains(method)) method.name,
    ],
    'createdAt': notice.createdAt,
  },
  Withdraw(:final id, :final n) => {'t': 'withdraw', 'id': id, 'n': n},
  Chat(:final id, :final text) => {'t': 'chat', 'id': id, 'text': text},
  Done(:final id, :final offerId, :final amountMinor, :final currency) => {
    't': 'done',
    'id': id,
    'offerId': offerId,
    'amountMinor': amountMinor,
    'currency': currency.code,
  },
  UnknownWire(:final t, :final v) => {
    'unknown': {'t': t, 'v': v},
  },
};

void main() {
  final file = VectorFile.parse(wireNoticeVectors);
  final ports = {
    'encodeWire': Port((a) => encodeWire(_message(a.object('message')))),
    'decodeWire': Port((a) => _asVector(decodeWire(a.text('content')))),
    'escapedLen': Port((a) => escapedLen(a.text('content'))),
    'padWire': Port((a) => padWire(_message(a.object('message')))),
  };

  tearDownAll(() {
    final excused = ports.values.fold(0, (sum, port) => sum + port.excused);
    // ignore: avoid_print
    print('checked ${file.caseCount} cases, excused $excused');
  });

  checkVectors(wireNoticeVectors, ports, pending: true);
}
