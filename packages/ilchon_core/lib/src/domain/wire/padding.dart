import 'messages.dart';

/// The [escapedLen] of a padded [OfferMsg], [Withdraw] or [Done], and of a [Reads] that fits in it.
const int padLen = 384;

/// How many bytes [content] takes as the body of a JSON string, which is how the encryption layer carries
/// it: `"`, `\` and the control characters with a short escape (backspace, form feed, line feed, carriage
/// return, tab) take 2, the other characters below U+0020 take 6, and every other character its UTF-8
/// bytes. [content] holds no unpaired surrogate, as nothing [encodeWire] writes does.
int escapedLen(String content) => throw UnimplementedError();

/// The text to send for [m]: `encodeWire(m)` followed by spaces, so that its [escapedLen] is
/// - [padLen] for [OfferMsg], [Withdraw] and [Done],
/// - the smallest multiple of [padLen] that holds it for [Reads],
/// - the smallest multiple of 1536 that holds it for [Chat].
///
/// A [Hello] is not padded.
String padWire(WireMessage m) => throw UnimplementedError();

/// [encoded], the text of an offer, a withdrawal or a completed trade, followed by spaces until its
/// [escapedLen] is [padLen]. Throws an [ArgumentError] when it is already longer: a notice is never cut
/// short.
String padNotice(String encoded) => throw UnimplementedError();
