@Tags(['web', 'zone-pending-vec-protection'])
library;

import 'package:ilchon_core/ilchon_core.dart';
import 'package:ilchon_core/src/domain/protection/protection.dart';
import 'package:ilchon_testkit/ilchon_testkit.dart';
import 'package:test/test.dart';

import '../support/vector_runner.dart';
import '../vectors/protection.g.dart';

RelockTimer _timer(Args event) => RelockTimer.values.byName(event.text('timer'));

RelockEvent _event(Args event) => switch (event.text('on')) {
  'hide' => const RelockHide(),
  'show' => const RelockShow(),
  'blur' => const RelockBlur(),
  'focus' => const RelockFocus(),
  'tap' => RelockTap(handsOff: event.flag('handsOff')),
  'touch' => const RelockTouch(),
  'timer' => RelockTimerFired(_timer(event)),
  final other => throw StateError('unknown event $other'),
};

RelockConditions _conditions(Args event) => RelockConditions(
  now: Instant(event.whole('now')),
  armed: event.flag('armed'),
  lockAfter: Duration(minutes: event.whole('minutes')),
  hidden: event.flag('hidden'),
  focused: event.flag('focused'),
  blurCovers: event.flag('blurCovers'),
);

String _call(RelockEffect effect) => switch (effect) {
  RelockLock() => 'lock',
  RelockCover() => 'cover',
  RelockUncover() => 'uncover',
  RelockSetTimer(:final timer, :final after) => 'set ${timer.name} ${after.inMilliseconds}',
  RelockCancelTimer(:final timer) => 'cancel ${timer.name}',
};

/// The calls each event of a case leads to, from the state of a freshly opened app.
List<List<String>> _calls(Args events) {
  var state = const RelockState();
  final calls = <List<String>>[];
  for (var i = 0; events.has('$i'); i++) {
    final event = events.object('$i');
    final step = relockStep(state, _event(event), _conditions(event));
    state = step.state;
    calls.add([for (final effect in step.effects) _call(effect)]);
  }
  return calls;
}

void main() {
  final file = VectorFile.parse(protectionVectors);
  final ports = {
    'checkPin': Port(
      (a) => switch (pinProblem(a.text('pin'))) {
        null => null,
        PinProblem.weak => 'weak-pin',
      },
      excused: 2,
    ),
    'waitAfter': Port((a) => pinWaitAfter(a.whole('failures')).inMilliseconds),
    'handsOffHref': Port((a) => handsOffHref(a.optionalText('href'))),
    'relock': Port((a) => _calls(a.object('events'))),
  };

  tearDownAll(() {
    final excused = ports.values.fold(0, (sum, port) => sum + port.excused);
    // ignore: avoid_print
    print('checked ${file.caseCount} cases, excused $excused');
  });

  checkVectors(protectionVectors, ports, pending: true);

  test('protection.checkPin: PR-V-1 of all six-digit PINs only the 20 listed ones are refused', () {
    final listed = {
      for (final c in file.functions['checkPin']!.cases)
        if (c.name.startsWith('checkPin reject: ')) c.input['pin'],
    };
    expect(listed, hasLength(20));
    final refused = <String>{};
    for (var n = 0; n < 1000000; n++) {
      final pin = '$n'.padLeft(6, '0');
      if (pinProblem(pin) != null) refused.add(pin);
    }
    expect(refused, listed);
  });
}
