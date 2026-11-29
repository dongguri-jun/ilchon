/// Getting my data back on another device: the plaintext of the encrypted copy of my contact list, and
/// merging such copies into the list I hold. Pure: values go in and come out; encrypting and sending the
/// list happen outside.
///
/// ```dart
/// // Write my list, to be encrypted and published.
/// final payload = encodeList(mine);
/// if (payload == null) {
///   tellThatTheListIsTooBig();
/// } else if (digest(mine.contacts, mine.deleted) != emptyDigest) {
///   publishEncrypted(payload);
/// }
///
/// // Merge each copy found, one after another.
/// var restored = const ContactList(contacts: [], deleted: []);
/// for (final decrypted in copies) {
///   final copy = decodeList(decrypted, myPubkey, now);
///   if (copy == null) continue; // unreadable: drop it whole
///   restored = applyPlanTo(restored, mergeInto(restored, copy));
/// }
/// ```
library;

export 'contact_list.dart';
