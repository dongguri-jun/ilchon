import '../shared/currency.dart';

/// The version of the message shapes this app speaks.
const int wireVersion = 1;

/// The id of a record or an offer: 32 lowercase hex characters. A resend carries the same one.
typedef RecordId = String;

/// Which way an offer trades.
enum Side {
  /// The sender buys bitcoin.
  buy,

  /// The sender sells bitcoin.
  sell,
}

/// A way to pay in bitcoin, in the order a message lists them.
enum PayMethod {
  /// A Lightning invoice.
  lightning,

  /// An on-chain address.
  onchain,
}

/// The methods of an offer: at least one.
typedef MethodSet = Set<PayMethod>;

/// An offer as it travels. The numbers are any finite numbers: whoever receives the offer checks them
/// against the ranges of what they stand for.
final class WireOfferNotice {
  /// An offer with these fields.
  const WireOfferNotice({
    required this.id,
    required this.n,
    required this.side,
    required this.currency,
    required this.amountMinor,
    required this.feePct,
    required this.methods,
    required this.createdAt,
  });

  /// Which offer this is.
  final RecordId id;

  /// The number of this notice about the offer.
  final num n;

  /// Whether the sender buys or sells.
  final Side side;

  /// The fiat currency of the amount.
  final Currency currency;

  /// The amount in minor units of [currency].
  final num amountMinor;

  /// The premium over the market price, in percent.
  final num feePct;

  /// How the sender can pay or be paid.
  final MethodSet methods;

  /// When the offer was made, as the sender says.
  final num createdAt;

  @override
  bool operator ==(Object other) =>
      other is WireOfferNotice &&
      other.id == id &&
      other.n == n &&
      other.side == side &&
      other.currency == currency &&
      other.amountMinor == amountMinor &&
      other.feePct == feePct &&
      _sameMembers(other.methods, methods) &&
      other.createdAt == createdAt;

  @override
  int get hashCode =>
      Object.hash(id, n, side, currency, amountMinor, feePct, Object.hashAllUnordered(methods), createdAt);
}

/// One message between two connected people. Two messages with the same fields are equal.
sealed class WireMessage {
  /// A message.
  const WireMessage();
}

/// Asks to connect, with the one-time code the receiver showed.
final class Hello extends WireMessage {
  /// A request carrying [code].
  const Hello(this.code);

  /// The code being redeemed.
  final String code;

  @override
  bool operator ==(Object other) => other is Hello && other.code == code;

  @override
  int get hashCode => Object.hash(Hello, code);
}

/// The kinds of message the sender's app can read.
final class Reads extends WireMessage {
  /// An announcement of [reads].
  const Reads(this.reads);

  /// The names of the kinds, those this app does not know included.
  final Set<String> reads;

  @override
  bool operator ==(Object other) => other is Reads && _sameMembers(other.reads, reads);

  @override
  int get hashCode => Object.hash(Reads, Object.hashAllUnordered(reads));
}

/// A new offer, or a changed one.
final class OfferMsg extends WireMessage {
  /// A message about [notice].
  const OfferMsg(this.notice);

  /// The offer.
  final WireOfferNotice notice;

  @override
  bool operator ==(Object other) => other is OfferMsg && other.notice == notice;

  @override
  int get hashCode => Object.hash(OfferMsg, notice);
}

/// An offer is gone.
final class Withdraw extends WireMessage {
  /// Takes back the offer [id] with the notice number [n].
  const Withdraw({required this.id, required this.n});

  /// The offer taken back.
  final RecordId id;

  /// The number of this notice about the offer.
  final num n;

  @override
  bool operator ==(Object other) => other is Withdraw && other.id == id && other.n == n;

  @override
  int get hashCode => Object.hash(Withdraw, id, n);
}

/// Text written to the other person.
final class Chat extends WireMessage {
  /// The text [text] of the record [id].
  const Chat({required this.id, required this.text});

  /// The sender's record of this text.
  final RecordId id;

  /// What was written.
  final String text;

  @override
  bool operator ==(Object other) => other is Chat && other.id == id && other.text == text;

  @override
  int get hashCode => Object.hash(Chat, id, text);
}

/// A trade between the two was completed.
final class Done extends WireMessage {
  /// The trade of [amountMinor] in [currency] on the offer [offerId], recorded as [id].
  const Done({required this.id, required this.offerId, required this.amountMinor, required this.currency});

  /// The sender's record of this completion.
  final RecordId id;

  /// The offer that was traded.
  final RecordId offerId;

  /// The traded amount in minor units of [currency].
  final num amountMinor;

  /// The fiat currency of the amount.
  final Currency currency;

  @override
  bool operator ==(Object other) =>
      other is Done &&
      other.id == id &&
      other.offerId == offerId &&
      other.amountMinor == amountMinor &&
      other.currency == currency;

  @override
  int get hashCode => Object.hash(Done, id, offerId, amountMinor, currency);
}

/// A message a newer app sent. Nothing but its kind, and the version of a newer [Hello], is read.
final class UnknownWire extends WireMessage {
  /// A message of the kind [t].
  const UnknownWire(this.t, {this.v});

  /// The kind the sender named.
  final String t;

  /// The version of a newer [Hello], otherwise null.
  final num? v;

  @override
  bool operator ==(Object other) => other is UnknownWire && other.t == t && other.v == v;

  @override
  int get hashCode => Object.hash(UnknownWire, t, v);
}

bool _sameMembers<T>(Set<T> a, Set<T> b) => a.length == b.length && a.containsAll(b);
