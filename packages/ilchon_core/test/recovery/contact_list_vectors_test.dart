@Tags(['web', 'zone-pending-vec-contact_list'])
library;

import 'dart:convert';

import 'package:ilchon_core/src/domain/recovery/recovery.dart';
import 'package:ilchon_core/src/domain/shared/instant.dart';
import 'package:ilchon_testkit/ilchon_testkit.dart';
import 'package:test/test.dart';

import '../support/vector_runner.dart';
import '../vectors/contact_list.g.dart';

List<ListedContact> _contacts(Object? json) => [
  for (final entry in json! as List<Object?>)
    if (entry case [final String pubkey, final String name, final num createdAt])
      ListedContact(pubkey, name, createdAt)
    else
      throw NotExpressible('$entry is not a contact entry'),
];

List<ListedDeletion> _deletions(Object? json) => [
  for (final entry in json! as List<Object?>)
    if (entry case [final String pubkey, final num deletedAt])
      ListedDeletion(pubkey, deletedAt)
    else
      throw NotExpressible('$entry is not a deletion entry'),
];

ContactList _list(String json) {
  final map = jsonDecode(json) as Map<String, Object?>;
  return ContactList(contacts: _contacts(map['c']), deleted: _deletions(map['d']));
}

MergePlan _plan(String json) {
  final map = jsonDecode(json) as Map<String, Object?>;
  List<Map<String, Object?>> changes(String key) => (map[key]! as List<Object?>).cast<Map<String, Object?>>();
  List<ListedContact> contacts(String key) => [
    for (final c in changes(key)) ListedContact(c['pk']! as String, c['name']! as String, c['createdAt']! as num),
  ];
  List<ListedDeletion> deletions(String key) => [
    for (final c in changes(key)) ListedDeletion(c['pk']! as String, c['at']! as num),
  ];
  return MergePlan(
    add: contacts('add'),
    revive: contacts('revive'),
    remove: deletions('remove'),
    tombstones: deletions('tombs'),
  );
}

Map<String, Object?> _listShape(ContactList list) => {
  'c': [
    for (final c in list.contacts) [c.pubkey, c.name, c.createdAt],
  ],
  'd': [
    for (final d in list.deleted) [d.pubkey, d.deletedAt],
  ],
};

Map<String, Object?> _planShape(MergePlan plan) {
  List<Object?> contacts(List<ListedContact> list) => [
    for (final c in list) {'pk': c.pubkey, 'name': c.name, 'createdAt': c.createdAt},
  ];
  List<Object?> deletions(List<ListedDeletion> list) => [
    for (final d in list) {'pk': d.pubkey, 'at': d.deletedAt},
  ];
  return {
    'add': contacts(plan.add),
    'revive': contacts(plan.revive),
    'remove': deletions(plan.remove),
    'tombs': deletions(plan.tombstones),
  };
}

/// The runner of the other functions compares returned values only, so this one, which also throws, is
/// checked here.
void _checkEncodeList(VectorFunction function) {
  test('contact_list.encodeList: ${function.cases.length} cases', () {
    final failures = <String>[];
    for (final c in function.cases) {
      final list = _list(Args(c.input).text('body'));
      try {
        final payload = encodeList(list);
        if (c.outcome case Returned(:final value) when value == payload) continue;
        failures.add('${c.name}: ${c.outcome is Threw ? 'returned instead of throwing' : 'returned another payload'}');
      } on ListTooBig {
        // The vector file records the class the other implementation threw.
        if (c.outcome != const Threw('Error')) failures.add('${c.name}: threw ListTooBig');
      }
    }
    expect(failures, isEmpty);
  });
}

void main() {
  final file = VectorFile.parse(contactListVectors);
  final ports = {
    'decodeList': Port(
      (a) {
        final copy = decodeList(a.text('payload'), a.text('myPubkey'), Instant(a.whole('nowMs')));
        return copy == null ? null : {'v': 1, ..._listShape(copy)};
      },
      // The payload that is not a string.
      excused: 1,
    ),
    'digest': Port((a) => digest(_contacts(jsonDecode(a.text('c'))), _deletions(jsonDecode(a.text('d'))))),
    'mergeInto': Port((a) => _planShape(mergeInto(_list(a.text('local')), _list(a.text('copy'))))),
    'applyPlanTo': Port((a) => _listShape(applyPlanTo(_list(a.text('local')), _plan(a.text('plan'))))),
  };

  tearDownAll(() {
    final excused = ports.values.fold(0, (sum, port) => sum + port.excused);
    // ignore: avoid_print
    print('checked ${file.caseCount} cases, excused $excused');
  });

  test('contact_list: the digest of a list with no entries is emptyDigest', () {
    expect(digest(const [], const []), emptyDigest);
    expect(emptyDigest, (file.constants! as Map<String, Object?>)['EMPTY_DIGEST']);
  });

  _checkEncodeList(file.functions['encodeList']!);
  checkVectors(contactListVectors, ports, pending: true);
}
