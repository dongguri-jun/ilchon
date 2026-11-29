/// The messages two connected people send each other, as the text carried inside an encrypted group
/// message: what each kind holds, how it is written and read, and how it is padded so that its length
/// tells little about it. Pure: values go in and come out.
///
/// ```dart
/// // Send the padded text, never the bare encoding.
/// final content = padWire(Withdraw(id: offerId, n: 2));
///
/// // Read what arrived.
/// switch (decodeWire(content)) {
///   case null:
///     break; // not a message: drop it
///   case UnknownWire():
///     tellThatThePeerIsNewer();
///   case Hello(:final code):
///     redeem(code);
///   case Reads(:final reads):
///     rememberWhatThePeerReads(reads);
///   case OfferMsg(:final notice):
///     receiveOffer(notice);
///   case Withdraw(:final id, :final n):
///     removeOffer(id, n);
///   case Chat(:final id, :final text):
///     showText(id, text);
///   case Done(:final id, :final offerId, :final amountMinor, :final currency):
///     recordTrade(id, offerId, amountMinor, currency);
/// }
/// ```
library;

export 'codec.dart';
export 'messages.dart';
export 'padding.dart';
