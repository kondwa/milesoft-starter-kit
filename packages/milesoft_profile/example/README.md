# Editing a profile

Declare `milesoft_profile: ^0.1.0` and `milesoft_core: ^0.1.0` in the Flutter workspace member.
Use the host's verified session to construct the repository scope.
Observe the public screen wiring in
[the showcase](../../../apps/showcase/lib/identity/identity_page.dart).

```dart
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_profile/milesoft_profile.dart';

Future<Result<Profile>> recoverOrLoad(ProfileUseCases profiles) =>
    profiles.ensure();
```

Use one scope per verified session. Close it on sign-out or account switch.
