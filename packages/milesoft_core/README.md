# MileSoft Core

Pure Dart utilities and contracts for MileSoft applications. Requires Dart
3.14 or later within Dart 3. There are no third-party runtime dependencies.

- Use `Result<T>`, `Success<T>` and `Failed<T>` for typed outcomes.
- Use `AppConfig` and `FeatureFlags` for validated application settings.
- Use the shared contracts for use cases, validation, pagination, retry,
  clocks, ID generation and logging.

Import the public library from a MileSoft workspace member that declares
`milesoft_core: ^0.1.0`.

```dart
import 'package:milesoft_core/milesoft_core.dart';

Result<String> normalizeDisplayName(String input) =>
    Success(normalizeLabel(input));
```

Run `dart test` from the package directory after resolving the workspace.
See the [changelog](CHANGELOG.md) for package versions.
