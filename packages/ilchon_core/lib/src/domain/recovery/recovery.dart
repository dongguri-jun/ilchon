/// Getting my data back on another device: the plaintext of the encrypted copy of my contact list, and
/// merging such copies into the list I hold. Pure: values go in and come out; encrypting and sending the
/// list happen outside.
///
/// ```dart
/// // Write my list, to be encrypted and published. A list with no entries is never published.
/// if (digest(mine.contacts, mine.deleted) != emptyDigest) {
///   try {
///     publishEncrypted(encodeList(mine));
///   } on ListTooBig {
///     tellThatTheListIsTooBig();
///   }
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
