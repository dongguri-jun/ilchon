/// The rules of an offer to trade bitcoin. Pure: values go in and come out.
///
/// ```dart
/// // The names a stored or typed offer lists. Null: the list is no usable choice of methods.
/// final mine = canonicalMethods(['onchain', 'lightning', 'onchain']); // lightning, onchain
/// final theirs = canonicalMethods(['onchain']);
/// if (mine == null || theirs == null) return;
///
/// // What the screens show for the two offers.
/// final shared = commonMethods(mine, theirs); // [PayMethod.onchain]
/// ```
library;

export 'methods.dart';
