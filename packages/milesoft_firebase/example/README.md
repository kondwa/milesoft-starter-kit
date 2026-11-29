# Running the Firebase showcase

Install and build Functions, then start the isolated demo services from
`backend/firebase`.

```powershell
npm --prefix functions ci
npm --prefix functions run build
firebase emulators:start --project demo-milesoft-app-kit --only auth,firestore,functions
```

From `apps/showcase`, copy `.env.example` to `.env` once and launch Flutter.

```powershell
Copy-Item .env.example .env
flutter run --dart-define-from-file=.env
```

The example uses synthetic values. Keep each host's live Firebase options
in local or deployment configuration and keep server credentials out of
client builds. See [the showcase integration](../../../apps/showcase/lib/identity)
for SDK setup and [the quickstart](../../../specs/003-identity-profiles/quickstart.md)
for emulator tests.
