# Learn Flutter through Travel Navigator

Use this guide one short source tour at a time. Start with the feature that is visible on screen, then follow the state and data that feed it. Run the unit and Widget tests after each lesson.

## 1. Widget tree, theme and layout

Open `lib/main.dart` and find `MaterialApp`, `ThemeData` and `_home()`. Then open `lib/screens/planning_screen.dart` and trace `Scaffold`, `SafeArea`, `Form`, `TextField`, `Wrap`, `Card` and `FilledButton`.

Learn: widgets describe immutable UI configuration; `build` composes smaller widgets; constraints flow down and sizes flow up; the Material 3 theme centralizes color and component defaults.

Practice: change one spacing or theme color, then run `flutter test test/planning_screen_test.dart`.

## 2. Form input and validation

Follow the controllers and validators in `planning_screen.dart` into `lib/models/travel_request.dart`. `TravelRequest.fromForm` turns editable strings into a typed request or a validation message.

Learn: `TextEditingController` lifecycle, `FormState`, `TextFormField.validator`, nullable results and keeping user input separate from validated domain data.

Practice: add a boundary case to `test/travel_request_test.dart` and render its feedback in a Widget test.

## 3. State and conversations

Open `lib/models/prototype_session.dart` and `lib/controllers/app_controller.dart`. Each `ConversationMessage` stays in one ordered list and carries its role and planning `runId`. The controller updates that model, calls `notifyListeners`, and `ConversationScreen` listens with `AnimatedBuilder`.

Learn: UI state versus domain data, one owner for mutable session state, notifications, async planning states, why retries are explicit, and why a server run ID is safer than assuming that the newest itinerary belongs to the newest prompt.

Practice: add a message to the sample flow and assert user/assistant turn order in `test/prototype_flow_test.dart`.

## 4. Navigation and result tabs

Trace the `Navigator.push` calls in `main.dart` and the result button in `ConversationScreen`. Then inspect `ItineraryScreen` and its `DefaultTabController` / `TabBarView`.

Learn: route stack behavior, passing a session ID or controller to a page, returning to a preserved conversation, and keeping the itinerary, map and AIOS telemetry bound to one session.

Practice: open a session from `HistoryScreen`, then assert its ID and result are the ones shown.

## 5. Future, HttpClient and REST

Read `lib/network/api_client.dart`. Follow an `async` method from URI construction through `HttpClientRequest`, JSON encoding, response status and typed map decoding.

Learn: `Future<T>`, `async` / `await`, transport errors, HTTP status handling and bearer headers. Compare the test's local `HttpServer` with FastAPI route contracts.

Practice: add an API response test for one error status without contacting an external server.

## 6. Stream and SSE

Read `lib/network/sse_parser.dart`, then follow `ApiClient.streamPlan` and `_planWithApi` in the controller. Follow the matching server path through `backend/api/main.py` to `SQLiteStore.save_planning_result`.

Learn: network chunks are not event boundaries; Chinese characters can span byte chunks; incremental UTF-8 decoding and SSE framing must happen before JSON event handling; an event's `run_id` connects progress to its result; and SQLite commits the itinerary and assistant reply atomically before final SSE completion.

Practice: change the chunk size in `test/sse_parser_test.dart` and confirm Chinese text and event order stay intact. Inspect the atomic rollback test in `tests/test_api.py`.

## 7. Native capabilities and permissions

Read `lib/services/speech_input.dart`, `secure_token_store.dart` and `itinerary_export_actions.dart`. Compare the service interfaces with the Android manifest and iOS `Info.plist` purpose strings.

Learn: isolate platform APIs behind small interfaces, handle denied/unavailable states, request capabilities only when used, and keep the transcript editable before sending.

Practice: inject a fake speech service and test the denied state without a microphone.

## 8. Map widgets and lifecycle

Inspect `_PrototypeMapTab` in `lib/screens/itinerary_screen.dart`. Trace how a selected day filters waypoints, `FlutterMap` draws tiles and polylines, and markers update the focused activity.

Learn: composing package widgets, converting domain coordinates into `LatLng`, local widget state, map layer ordering, network failure UI and attribution requirements.

Practice: select an activity in the itinerary and assert the map tab focuses that activity.

## 9. Files, PDF and test seams

Read `lib/services/itinerary_documents.dart` and its document tests. The Markdown path returns the server's `markdown_report`; PDF generation uses a font loader that can be replaced in tests.

Learn: pure document generation versus native save/print effects, byte buffers, async resource loading and dependency injection for platform behavior.

Practice: test a PDF's header and a representative content field, then verify Chinese glyph rendering on a real device with the production font.

## A useful loop

For each lesson: read the source, describe the data flow in your own words, make one small change, write or extend its test, run the narrow test, and compare the visible screen. Start with Lesson 1; only move on once you can explain where a widget gets its data and what makes it rebuild.

## 10. Travel-handbook layout and performance

Compare the Stage 1 screenshots with the Stage 2 screenshots in `docs/android-acceptance/`. Trace how `ConversationScreen` preserves scroll position, how `_ItineraryTab` keeps its route cover and day selector outside the scrolling activity list, and how `ExpansionTile` discloses an activity note only when requested.

Learn: visual hierarchy is implemented through widget composition and constraints; persistent navigation is often a layout boundary; expansion tiles expose secondary content while keeping the main reading path short; and UI changes should be checked at large text scales as well as on a normal phone.

Then build a Profile APK and use Flutter DevTools' Performance view while scrolling a 14-day plan. Learn to distinguish build/raster frame work from network time; a Mock planning timer and public model response measure different things.
