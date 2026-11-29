const { FIREBASE_AUTH_EMULATOR_HOST } = process.env;

async function main() {
  if (FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9099') {
    throw new Error('Expected the loopback Auth emulator on port 9099.');
  }
  const url =
    'http://127.0.0.1:9099/emulator/v1/projects/demo-milesoft-app-kit/config';
  const response = await fetch(url, { signal: AbortSignal.timeout(5000) });
  if (!response.ok) {
    throw new Error(`Auth emulator config returned HTTP ${response.status}.`);
  }
  await response.json();
  console.log('Auth emulator served the demo-milesoft-app-kit config.');
}

main().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
