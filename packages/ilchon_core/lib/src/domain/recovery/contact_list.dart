import '../shared/instant.dart';

/// A contact as the list holds it.
final class ListedContact {
  /// A contact with these fields.
  const ListedContact(this.pubkey, this.name, this.createdAt);

  /// Their public key: 64 lowercase hex characters.
  final String pubkey;

  /// My name for them.
  final String name;

  /// When the contact was made, in milliseconds since 1970-01-01 UTC. A copy may carry a fraction.
  final num createdAt;
}

/// A deleted contact as the list holds it.
final class ListedDeletion {
  /// A deletion with these fields.
  const ListedDeletion(this.pubkey, this.deletedAt);

  /// The public key of the deleted contact: 64 lowercase hex characters.
  final String pubkey;

  /// When the contact was deleted, in milliseconds since 1970-01-01 UTC. A copy may carry a fraction.
  final num deletedAt;
}

/// What one copy of my contact list holds.
final class ContactList {
  /// A list with these entries.
  const ContactList({required this.contacts, required this.deleted});

  /// My contacts.
  final List<ListedContact> contacts;

  /// My deleted contacts.
  final List<ListedDeletion> deleted;
}

/// The changes that merging one copy makes to my list.
final class MergePlan {
  /// A plan with these changes.
  const MergePlan({required this.add, required this.revive, required this.remove, required this.tombstones});

  /// Contacts new to my list.
  final List<ListedContact> add;

  /// Deleted contacts that become contacts again.
  final List<ListedContact> revive;

  /// Contacts that the copy deleted at or after the time they were made.
  final List<ListedDeletion> remove;

  /// Deletions to record, or whose time becomes later.
  final List<ListedDeletion> tombstones;
}

/// The digest of a list with no entries.
const String emptyDigest = 'f0516b7dad2fbef711c7e4e74d63664f120214f494ba5889dab847d10c34c674';

/// A contact list that is too big to be written.
final class ListTooBig implements Exception {
  /// A list that does not fit.
  const ListTooBig();

  @override
  String toString() => 'list-too-big';
}

/// The text of [list], padded with spaces to exactly 32,768 UTF-8 bytes, entries sorted by public key.
/// Throws [ListTooBig] when the list does not fit even without padding: no entry is ever left out.
String encodeList(ContactList list) => throw UnimplementedError();

/// Reads one decrypted copy, entries sorted by public key and names trimmed. Null, and the copy is dropped
/// whole, when anything in it is off: among others a wrong size, an entry of the wrong shape, an entry for
/// [myPubkey] or a time more than 10 minutes after [now].
ContactList? decodeList(String payload, String myPubkey, Instant now) => throw UnimplementedError();

/// The SHA-256 hex of the entries: equal for two lists with the same content, whatever their order.
String digest(List<ListedContact> contacts, List<ListedDeletion> deleted) => throw UnimplementedError();

/// What merging [copy] into [local] changes. Per public key the later fact wins, and at the same time the
/// deletion wins; a contact on both sides keeps my name.
MergePlan mergeInto(ContactList local, ContactList copy) => throw UnimplementedError();

/// [local] after the changes of [plan], entries sorted by public key.
ContactList applyPlanTo(ContactList local, MergePlan plan) => throw UnimplementedError();
