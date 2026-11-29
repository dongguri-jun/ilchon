/// The rules of the 12 words of an identity: BIP-39 English words, 128 bits. Pure: text in, values out.
///
/// ```dart
/// // What a person typed or pasted into the restore field.
/// const typed = '1. Leader 2. monkey 3. parot';
///
/// final words = normalizeWords(typed); // 'leader monkey parot'
///
/// // How many words there are and which ones are not in the list.
/// final problems = wordProblems(typed); // count 3, unknown [3]
///
/// // Only 12 listed words with a right checksum restore an identity.
/// if (!validate(typed)) {
///   // Say what is wrong: the count and the unlisted words come from `problems`;
///   // a false checksumOk means 12 listed words that do not belong together.
///   final mistyped = !checksumOk(typed);
/// }
/// ```
library;

export 'words.dart';
