# Travel Navigator Mobile Specification

Status: Accepted for implementation
Source backend revision: e433308
Mobile SDK: Flutter 3.44.7, Dart 3.12.2
Audience: private Android beta testers, followed by iOS testers

## Goal and scope

Build a Flutter mobile app that supports the existing Travel Navigator planning flow. App and React Web share the same per-tester conversations. Deliver an interactive, deterministic sample prototype before integrating the existing FastAPI server. Target Chinese portrait Android first, then verify iOS on device. Publish the standalone Flutter app as the MIT-licensed Know4Fun/travel-navigator-mobile repository.

Use Material 3 with the existing warm linen background #FAF9F5, forest green #1F3B2C and lightly bordered cards. New users start on the planning form. After completion they remain in the conversation until opening its result. Results have three equal tabs for itinerary, map and AIOS telemetry.

## Requirements

### R1 · Plan a trip

Provide Chinese text and microphone input, quick themes, destination, trip length, budget and preference filters. The user can edit recognized speech before choosing to send. Do not submit blank text or days outside 1–14 or non-positive budgets. Preserve the existing serial/concurrent execution modes and qwen3-edge and qwen25-7b model presets. A single submit gesture sends at most one request.

### R2 · Continue and reopen conversations

Show user requests and ordered SSE progress in their conversation. Display the generated summary, route, duration, budget and human-verification notices after completion. Keep the completed user in that conversation and provide an action to open its result. Returning from a result keeps the same conversation ready for follow-up. Follow-up planning reuses that conversation ID.

Search and reopen by destination or title, and confirm before deletion. Handle empty results, API errors, stream errors, disconnects and credential expiry. Recover a server-committed result by reloading session details. Never automatically resubmit a failed planning request.

### R3 · Itinerary and map

Default the result to the itinerary tab. Use a scrollable vertical daily timeline and date jump controls. Show server-provided schedule times, activities, place details, costs, notes, weather, budget ledger, summary, tips, provenance and unverified notices. Selecting an itinerary location focuses its map waypoint. Filter the map by day and show a route, ordered category-coded tappable markers, marker details and visible OpenStreetMap attribution.

### R4 · AIOS scheduling

Display actual runtime and execution modes, duration, negotiation and degraded status, cache hits, blackboard partitions, agent timeline, conflict tickets and bidirectional pairs. Allow a serial/concurrent comparison and display its real output. Expose AIOS details from the conversation while a plan is running.

### R5 · Phone capabilities

Chinese speech fills an editable field. The user explicitly submits it. Microphone denial or unavailable recognition keeps text entry usable. Save the exact server-returned markdown_report, generate a readable Chinese PDF and show native printing. Identify the app to OpenStreetMap, display license attribution, cache viewed map tiles, and do not bulk-prefetch tiles or claim offline maps.

### R6 · Private beta identity

App and Web accept the same individually revocable tester code. The API accepts Authorization: Bearer <code>, stores only a one-way hash, and scopes session listing, details, planning, benchmarking and deletion by stable owner ID. Mobile uses platform secure storage. Web keeps the code in page memory and asks again after refresh.

When beta authentication is enabled, missing or invalid credentials return 401, other owners' session IDs return 404, and overlapping same-session planning/deletion returns 409. Persist the itinerary and matching assistant message in one SQLite transaction before emitting SSE itinerary_ready. The same run_id joins the user's saved request snapshot, session_started, telemetry and assistant reply. Reconnect restores messages in database order and can offer an explicit retry of an incomplete request. Authentication stays opt-in for local mock development; public beta uses it and a separate database. Historical rows are migrated in place, stay in a legacy owner scope, and are not assigned to a tester.

## Interfaces

- Retain the existing versioned health, session list/create/detail/delete, POST SSE planning and benchmark contracts.
- Health exposes only service status, runtime status and whether tester authentication is required. It remains the public bootstrap endpoint.
- Add POST /api/v1/auth/validate as the code-entry handshake.
- Add a local backend CLI to issue a code once, issue a replacement for a supplied stable owner ID, and revoke a credential by ID. Store code digest, credential ID, owner ID, issue time and revocation time.
- Upgrade existing SQLite databases without dropping saved conversations or result JSON.
- Statuses: missing/revoked credentials 401, nonexistent or other-owner sessions 404, overlapping session mutations 409, invalid request bodies 422.

## Visual and accessibility contract

- Material 3, Chinese, portrait-first, linen #FAF9F5 and forest #1F3B2C. Use a travel-handbook hierarchy: a clear primary action and destination filters on planning, calm turn-by-turn reading in chat, and a route/budget cover with a persistent day selector in itinerary detail. Keep trip data, costs, dates and provenance visually distinct from secondary notes.
- On a 360 logical pixel screen and 150 percent text scale there is no horizontal overflow, the primary action remains reachable above the keyboard, icon-only actions have semantic labels, and tappable controls are at least 48 logical pixels.
- Text itinerary and conversation remain usable if speech or map tiles fail. Keep OSM attribution visible.
- Conversation messages render in server order. Progress belongs to the matching user turn, event history can be expanded, a completed reply appears once, and scrolling older turns is not interrupted by new progress updates. Opening AIOS while planning continues to receive controller updates.
- Keep itinerary route and budget visible in the cover; keep day navigation reachable while the day's timeline scrolls. Show activity time, place and cost first; disclose weather, notes and source detail at the appropriate content level.

## R7 · Travel-handbook interface and accessibility

Apply the approved visual direction to existing screens without changing the product's core navigation: planning → conversation → itinerary/map/AIOS. Keep the selected destination, days and budget visible on the planning filter entry; provide an actionable empty-history search state; preserve chronological chat turns and reading position; keep itinerary day selection fixed while scrolling activity details. Speech errors and missing map tiles must leave text planning and itinerary available.

## R8 · Performance targets

Measure on the same physical Android device using the same Flutter version, data and interactions. Use a Profile build for scrolling and screen-transition timings. Ten cold starts must have a first-frame median at or below 2 seconds; long chat and itinerary scroll Flutter frame duration p95 must be at or below 16.7 ms at 60 Hz; ten local Mock plans must have a first-visible-progress median at or below 1 second. Record network and public-model planning time separately; it is not a local UI performance score.

## Requirement acceptance

| Requirement | Pass condition |
|---|---|
| R1 | Valid inputs send exactly the visible filters and settings. Invalid input makes no network request and shows a message. |
| R2 | Progress is ordered; completion appears once; history actions work; session survives a follow-up; reconnect does not silently rerun planning. |
| R3 | Itinerary, day selection, budget and map point selection reference the same server result. |
| R4 | UI reflects returned scheduler metrics and benchmark data. |
| R5 | Speech, exact Markdown save, Chinese PDF, system printing and attributed cached on-demand tiles work. |
| R6 | Testers can access only their sessions across App and Web. |
| R7 | The travel-handbook hierarchy and message order are visible in the app; small-screen, 150% text, keyboard and TalkBack checks have no blocking accessibility issue. |
| R8 | The three measured Android performance targets meet the values in this specification, or the gate remains open with raw measurements recorded. |

## Failure and concurrency

Keep context after failures and show distinct loading, empty, error, completed, degraded and cancelled states. A session created before later network failure remains in history. Release a session planning lock after success, failure, disconnect or cancellation. After a disconnect reload server state before offering explicit retry.

## Traceability

PLAN.md contains the retained Stage 1 sequence and Stage 2 implementation gates. TEST-CASES.md maps use cases TC01–TC20 to requirements and records commands, device, expected and observed outcomes.
