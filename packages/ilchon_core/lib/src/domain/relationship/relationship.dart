/// How two people get connected: the text a connect QR carries and how long a scan of a contact lives.
/// Pure: text and durations go in, values come out.
///
/// ```dart
/// // Show this text as a QR code.
/// final text = encodeConnectPayload(
///   ConnectPayload(pk: myPubkey, code: oneTimeCode, exp: expiresAtMs, kp: myKeyPackageRef),
/// );
///
/// // Read what was scanned or pasted.
/// final scanned = decodeConnectPayload(text);
/// if (scanned == null) return; // not a connect QR of this version
///
/// // A scan of someone already connected is kept this long: 11 minutes for a 5 minute pairing window.
/// final ttl = holderScanTtl(const Duration(minutes: 5));
/// ```
library;

export 'connect.dart';
