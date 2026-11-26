# ilchon_testkit

Test helpers for the ilchon packages. A dev dependency only: it never ships in an app.

## Use

```dart
import 'package:ilchon_testkit/ilchon_testkit.dart';

// The same name gives the same bytes on the Dart VM, compiled to JavaScript and compiled to Wasm.
final entropy = SeededEntropy('payment-case-1');
final first = entropy.bytes(16); // the first 16 bytes of the stream
final next = entropy.bytes(16); // the bytes after them: calls share one stream, in order
```

`SeededEntropy` is repeatable, not random: use it only in tests. The vector helpers (`VectorFile` and
its cases) are also exported from this library.
