import 'messages.dart';

/// Reads the text of a received message.
///
/// Null when it is not a message: not JSON, not an object, without a textual `t`, or of a known kind with
/// a field missing or wrong. A kind this app does not know, and a [Hello] of a version above
/// [wireVersion], give [UnknownWire]. Fields a kind does not have are ignored, and so is white space after
/// the JSON.
WireMessage? decodeWire(String content) => throw UnimplementedError();

/// The text of [m] without padding: JSON without white space, with the keys of each kind in a fixed order.
String encodeWire(WireMessage m) => throw UnimplementedError();
