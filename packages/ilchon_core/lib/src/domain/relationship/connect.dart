/// The connect QR and the life of a scan.
library;

/// What a connect QR carries. Its version is always 2.
final class ConnectPayload {
  /// The values as given; they are not checked here.
  const ConnectPayload({required this.pk, required this.code, required this.exp, required this.kp});

  /// The public key of the person who shows the QR: 64 lowercase hex characters.
  final String pk;

  /// A code for one use: 32 lowercase hex characters.
  final String code;

  /// Unix milliseconds after which a scanner must not accept the QR. Any finite number is read.
  final num exp;

  /// The KeyPackage reference of the person who shows the QR: 64 lowercase hex characters.
  final String kp;
}

/// The QR text of [payload]: `ilchon:` followed by the unpadded base64url of the JSON object with the keys
/// `v`, `pk`, `code`, `exp` and `kp`, in that order.
String encodeConnectPayload(ConnectPayload payload) => throw UnimplementedError();

/// The payload of a scanned or pasted [text], or null when it is not a connect QR of version 2.
/// Whitespace around the text is ignored. The body after `ilchon:` is 1 to 1024 base64url characters
/// holding a JSON object whose `v` is 2, whose `pk`, `code` and `kp` are lowercase hex of their length
/// and whose `exp` is a finite number. Other keys are ignored. Whether `exp` has passed is not checked.
ConnectPayload? decodeConnectPayload(String text) => throw UnimplementedError();

/// How long a scan of someone already connected lives, for a pairing window of [pairWindow]:
/// twice the window and one minute more.
Duration holderScanTtl(Duration pairWindow) => throw UnimplementedError();
