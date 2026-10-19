# Vendored: brotli (pure Dart decoder)

Source: https://pub.dev/packages/brotli — version 0.6.0
Upstream repo: https://github.com/tiagohm/brotli
License: MIT (see `LICENSE`)

## Why vendored

`brotli` 0.6.0 declares `sdk: ">=2.14.0 <3.0.0"`, which excludes the Dart 3
SDK used by this project, and no Dart-3-compatible brotli decoder is published
(`brotli_flutter` and `dart_brotli` have the same upper bound and additionally
ship native libraries). The decoder is pure Dart, so it is vendored here as a
path dependency with only the SDK constraint widened to `<4.0.0`.

## Usage

```dart
import 'package:brotli/brotli.dart';

final raw = const BrotliDecoder().convert(compressedBytes);
```
