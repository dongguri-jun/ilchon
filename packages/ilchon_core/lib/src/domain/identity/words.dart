/// Reading the 12 words from text. No function here puts the text or a word into an error.
library;

/// What a restore field reports: how many words there are, and the positions, counted from 1, of the
/// words that are not in the English list.
typedef WordProblems = ({int count, List<int> unknown});

/// [text] as words one space apart, without checking them. A character outside ASCII whose compatibility
/// decomposition is all ASCII (a full-width letter, an ideographic space) is replaced by it; every other
/// character is kept, not decomposed. Letters are lower-cased, and list numbers (`1.`, `2)`, a number on
/// its own) are dropped.
String normalizeWords(String text) => throw UnimplementedError();

/// The word count and the unlisted words of [text] after [normalizeWords].
WordProblems wordProblems(String text) => throw UnimplementedError();

/// Whether [text], after [normalizeWords], is exactly 12 words of the English list with a right checksum.
/// A longer BIP-39 phrase is not accepted.
bool validate(String text) => throw UnimplementedError();

/// False only when [text], after [normalizeWords], is exactly 12 words of the English list whose checksum
/// is wrong. A wrong word count and an unlisted word give true: [wordProblems] reports those.
bool checksumOk(String text) => throw UnimplementedError();
