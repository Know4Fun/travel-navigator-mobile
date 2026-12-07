# Travel Navigator Mobile

Flutter companion app for [Travel Navigator AIOS](https://github.com/Know4Fun/travel-navigator-aios). The project targets Android first and includes iOS support. It uses Material 3 and keeps its MIT license in this directory so `mobile/` can become the root of `Know4Fun/travel-navigator-mobile` when the beta release is accepted.

## Current capabilities

- Chinese trip form with validation, structured filters, execution mode and model preset.
- Local sample flow for conversations, follow-up prompts, searchable history and itinerary, map and AIOS result tabs.
- FastAPI REST and SSE integration, saved-session reload, explicit retry, backend telemetry and benchmark requests.
- Optional bearer-code beta login, with the code stored through platform secure storage.
- Editable Chinese speech input, OpenStreetMap route map, Markdown/PDF export and native print entry points.

Stage 1 is accepted. Stage 2's local Mock REST/SSE flow passed on a connected Android phone, including saved-session reload, a follow-up turn and AIOS telemetry; the travel-handbook screens have fresh device screenshots. Local beta-code restart/revocation and two-identity API isolation also passed. Stage 2 remains open: the handset has not yet produced a confirmed Mandarin transcript, live OSM tiles do not render on the tester network, TalkBack and Profile frame measurements are pending, and the release APK is unsigned. Web refresh/logout, cross-client App/Web continuation and concurrency still need end-to-end verification, and no public HTTPS host is configured. The unsigned iOS build also needs an iOS deployment-target decision because Xcode 27.2 requires iOS 15 or newer. See [the implementation plan](PLAN.md) and [test register](TEST-CASES.md) for commands, evidence and remaining gates.

## Requirements

- Flutter 3.44.7 and Dart 3.12.2
- Android Studio / Android SDK for Android builds
- Xcode and an Apple signing account for iOS device distribution
- Python dependencies from the repository root when using the API

## Run the local prototype

From this directory:

```sh
flutter pub get
flutter run
```

Without `API_BASE_URL`, the app uses deterministic local sample data and does not need model credentials or a running backend.

## Connect to the local mock backend

From the repository root, install Python dependencies and start FastAPI with a disposable database:

```sh
python -m pip install -r requirements.txt
AIOS_LLM_PROVIDER=mock SQLITE_DB_PATH=/tmp/travel-navigator-local.db \
  python -m uvicorn backend.api.main:app --host 0.0.0.0 --port 8000
```

Then run the app from `mobile/`. Use `10.0.2.2` for the Android emulator to reach the host machine; use the host's LAN address on a physical device. The development Android manifest permits local cleartext HTTP. Public release builds must use HTTPS.

```sh
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

For iOS Simulator, use `http://127.0.0.1:8000`. The deterministic mock provider may emit progress events before returning its saved result. Beta authentication stays disabled in this local setup.

## Verify

```sh
flutter analyze
flutter test
flutter build apk --debug
```

The integration test expects a running local mock API and a connected Android device. Run it with `flutter test integration_test -d "$ANDROID_DEVICE_ID"` after setting `ANDROID_DEVICE_ID` to the ID shown by `flutter devices`. It is not a substitute for physical-device microphone, map tiles, file picker, printing or signing acceptance. Tile usage must follow the [OpenStreetMap tile policy](https://operations.osmfoundation.org/policies/tiles/): keep attribution visible, identify the app, honor caching headers, cache only on-demand viewed tiles and do not bulk-prefetch.

For a local unsigned release build, run `flutter build apk --release`. Before a beta distribution build, copy `android/key.properties.example` to `android/key.properties`, point `storeFile` to a private upload keystore and provide local passwords. Both files and the keystore are ignored by Git. Release builds remain unsigned when those values are absent; use `apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk` to confirm a distribution APK's signer.

## Beta deployment

The public beta must enable tester codes and use its own persistent SQLite file. Use an API v1 backend that includes `POST /api/v1/auth/validate`, bearer owner scoping, stable `run_id` correlation and atomic itinerary/assistant-message persistence before the final SSE event. The API and React Web app can share one HTTPS origin; see [the public-beta operations guide](../docs/deployment/public-beta.md) and the sample [Caddyfile](../deploy/beta/Caddyfile). Do not put model keys, tester codes, signing credentials or server-specific values in this repository. Before publishing the standalone app repository, pin its documented backend compatibility to a released backend commit.

## Product specification and learning

- [SPEC.md](SPEC.md) defines R1–R8 behavior, accessibility and performance rules.
- [PLAN.md](PLAN.md) records the staged spec-driven implementation.
- [TEST-CASES.md](TEST-CASES.md) maps TC01–TC20 to expected and observed acceptance evidence.
- [Flutter learning guide](docs/LEARNING-GUIDE.md) walks through the implementation in a beginner-friendly sequence.
