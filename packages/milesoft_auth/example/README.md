# Importing MileSoft Auth

From a workspace member that consumes this package, declare
`milesoft_auth: ^0.1.0` in its runtime dependencies and import the public library.

```dart
import 'package:milesoft_auth/milesoft_auth.dart';

Stream<AuthSessionPhase> sessionPhases(AuthRepository repository) =>
    repository.observeSession().map((snapshot) => snapshot.phase);
```

Observe through a host-supplied repository. Each observation starts with
initialization, followed by the current session and subsequent updates.
Cancel the subscription when its host scope ends.
