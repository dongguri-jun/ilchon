@Tags(['web', 'zone-pending-vec-connect'])
library;

import 'package:ilchon_core/src/domain/relationship/relationship.dart';
import 'package:ilchon_testkit/ilchon_testkit.dart';
import 'package:test/test.dart';

import '../support/vector_runner.dart';
import '../vectors/connect.g.dart';

ConnectPayload _payload(Args p) =>
    ConnectPayload(pk: p.text('pk'), code: p.text('code'), exp: p.number('exp'), kp: p.text('kp'));

Map<String, Object?>? _fields(ConnectPayload? payload) =>
    payload == null ? null : {'v': 2, 'pk': payload.pk, 'code': payload.code, 'exp': payload.exp, 'kp': payload.kp};

void main() {
  final file = VectorFile.parse(connectVectors);
  final ports = {
    'encodePayload': Port((a) => encodeConnectPayload(_payload(a.object('p')))),
    'decodePayload': Port((a) => _fields(decodeConnectPayload(a.text('text'))), excused: 4),
    'holderScanTtl': Port((a) => holderScanTtl(Duration(milliseconds: a.whole('pairMs'))).inMilliseconds),
  };

  tearDownAll(() {
    final excused = ports.values.fold(0, (sum, port) => sum + port.excused);
    // ignore: avoid_print
    print('checked ${file.caseCount} cases, excused $excused');
  });

  checkVectors(connectVectors, ports, pending: true);
}
