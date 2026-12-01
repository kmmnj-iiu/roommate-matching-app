# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

룸핏 (dorm_mate): a Flutter app for dormitory roommate matching. UI strings, comments and the AI prompt are in Korean — keep new user-facing text in Korean. There are two roles, chosen on `RoleSelectionScreen` in `lib/main.dart`: **student** (register a lifestyle profile, get AI-ranked roommate recommendations, send roommate requests) and **teacher** (an auto-pairing dashboard for students who have not applied).

## Commands

```bash
flutter pub get          # install dependencies
flutter run              # run (pick a device with -d <id>)
flutter run --dart-define=USE_SEED_DATA=true   # test mode: include the 75 sample students as candidates
flutter analyze          # lint (flutter_lints; platform folders and build/ are excluded)
flutter test             # run tests (no test/ directory exists yet)
flutter test test/foo_test.dart --plain-name "name"   # run a single test
```

## Required local config (not in git)

- `lib/student/config.dart` (gitignored) must define a top-level `apiKey` (Google Generative Language / Gemini API key). `ai_matching_service.dart` imports it.
- `lib/config/firebase_config.dart` exports `firebaseOptions` (a `FirebaseOptions`), which `main()` uses. It is listed in `.gitignore`, but it is already tracked.

## Architecture

**Data backend: Firebase (email/password auth + Firestore).** `UserStorageService` (`lib/student/user_storage_service.dart`) is the only data-access layer. Students log in with **학번 + password** on `StudentLoginScreen` (`lib/student/student_login_screen.dart`); the 학번 is mapped to a synthetic email `<학번>@student.roomfit.app`, so the Email/Password provider must be enabled in the Firebase console. `UserStorageService.currentStudentId` reads the 학번 back from the email. Calls that need a user go through `_requireUid()`/`_requireStudentId()`, which throw if not logged in (old anonymous sessions count as logged out). Firestore persistence is turned off in `main()`.

**The 학번 (`student_id`) is the identifier everywhere**; names are display-only. `StudentRef` pairs an id with a name.
- `users/{uid}`: the student's `RegisteredUserProfile` (snake_case JSON keys including `student_id`, plus `uid` and `updatedAt`). `saveMyProfile` always overwrites `student_id` with the logged-in account's 학번.
- `likes/{fromId}_{toId}`: roommate requests (`fromId`/`toId` are 학번; `fromName`/`toName` are for display), toggled by `toggleLikedRoommate`, with `status` set to `pending`, `accepted`, `rejected` or `closed` (a missing status counts as pending). After a successful `confirmMatch`, `closeOtherRequests` sets every other request involving either person to `closed` (`closedReason: 'matched'`); it runs after the transaction because client transactions can't query, and a failure there doesn't undo the confirmation. Received lists hide `rejected`/`closed`. `toggleLikedRoommate` (new request) and accepting a request both reject students who already have a `matches` doc (`isStudentMatched`). "Received requests" are the `likes` docs where `toId` equals my 학번.
- `chats/{pairKey}/messages`: notes between two people. `pairKey` is the two 학번 sorted and joined with `__`. Messages store `senderId` and `senderName`. `RoommateChatScreen` subscribes with `snapshots()`. System messages use `senderId: 'SYSTEM'` (`sendChatMessage(system: true)`).
- `matches/{학번}`: final roommate confirmation (`partnerId`, `partnerName`). `confirmMatch` writes **both** people's docs in one transaction, which rejects a confirmation if either person is already matched with someone else. Profiles are **not** deleted when a match is confirmed; instead, matched 학번 are excluded from `loadAllCandidates` (pass `includeMatched: true` to keep them).

- `settings/application`: `deadline` (Timestamp) for the application period. Missing doc or field = no deadline (open). Students can only read it (`firestore.rules`); it is set in the Firebase console for now. `ensureApplicationOpen()` blocks recommendations, sending/cancelling requests, accepting, confirming and changing the matching preference after the deadline (rejecting and notes still work).
- `users/{uid}.matching_preference`: `choose` (default) or `auto` (wants the dorm's AI auto-matching). `getMyMatchStatus()` combines it with `matches` into `StudentMatchStatus` (`choosing` / `autoRequested` / `matched`); `matched` is never stored, it always comes from `matches`.

**Candidate pool** = every Firestore `users` doc, deduplicated by `student_id` (`loadAllCandidates`). The 75 seed profiles in `assets/roommates.json` (fake ids `seed-001`…`seed-075`) are added **only in test mode** (`flutter run --dart-define=USE_SEED_DATA=true`, read as `UserStorageService.useSeedData`). `Roommate.isSample` marks them; the UI shows a "샘플 학생" badge instead of the request button, and `toggleLikedRoommate`/`confirmMatch` reject sample ids. `users` docs without a `student_id` (from the old anonymous-login era) are skipped.

**Request flow** (`lib/student/roommate_status_screen.dart`): you can send a note to anyone you sent a request to. A received request must be accepted before notes and confirmation become available. Final confirmation requires an **accepted** request between the two (either direction): `confirmMatch` checks both `likes` docs inside its transaction and returns `ConfirmMatchResult.notAccepted` otherwise, and the UI (`canConfirm` on sent cards, `_accepted` in `RoommateChatScreen`) only enables the button then. The screen shows a "register your profile first" view if there is no profile. Once a student is matched, `EntryGate` routes them to `MatchedHomeScreen` (notes with the partner only) instead of the recommendation dashboard, and `UserStorageService.ensureNotMatched()` blocks `findTop5Matches` and `toggleLikedRoommate` on the service side.

**Friend requests** (`lib/student/friend_request_screen.dart`, opened from the dashboard): for students who already have someone in mind. `searchStudents` looks up `users` by exact `student_id` (digits-only input) or exact `name`, excluding yourself; IDs are shown masked. Sending goes through the same `toggleLikedRoommate`, which (for new requests) requires the target to have a `users` doc (`findStudentById`) and the **same `dorm`**; a different `smoking` value is only a warning on screen.

**Matching pipeline** (`AiMatchingService.findTop5Matches`):
1. Hard filter (priority 1): the candidate must have the same `dorm` and `smoking` as the user, and the user is excluded by 학번. Candidates are sent to the model with their `id`, and results are mapped back by that `id`.
2. All remaining candidates go into one Korean prompt to the Gemini REST API (`generativelanguage.googleapis.com/v1beta`), using raw `http`/`IOClient` rather than an SDK. The model returns `pattern_score` (sleep/wake/first class/stay in dorm), `habit_score` (six habits, each scored then averaged with numeric weights from the user's `rank3Priorities` order: `AiMatchingService.rankWeights` = 30/25/20/12/8/5% for rank 1–6, built by `priorityWeights`), `total_score` = 70% pattern + 30% habit, `reason` and `warnings`.
3. Models are discovered from the `/models` endpoint, filtered (gemini/gemma, text-only), sorted flash > pro > other, and cached in a static field. `AiMatchingService.generateJson` tries each model in turn until one succeeds. On 429 it reads the `RetryInfo` delay and, if it is ≤ `maxRateLimitWait` (30s), waits and retries the same model once. Per-day quota errors (the free tier allows only ~20 requests/day **per model**) mark the model in `_exhaustedUntil` (skipped until the reported retry time while the app runs) and, like 503 overload, do not count toward `maxModels`, so it keeps going until a model with quota left answers. If all fail it throws `AiRateLimitException` (429; `isDailyLimit` when every model was out of daily quota) or the last error.
4. Scores are clamped to 40–100, mutated onto the `Roommate` objects (`score` and `aiReason`), sorted, and the top 5 are returned.

`Roommate` (`lib/student/roommate.dart`) holds the matching fields, grouped into priority tiers 1/2/3. `RegisteredUserProfile` is a superset of it (it adds `dailyFirstClasses` and `rank3Priorities`) and converts via `toRoommate()`. If you add a profile field, update `Roommate.fromJson`, `RegisteredUserProfile` (`toJson`/`fromJson`, which has defaults), the seed JSON and the AI prompt together.

**Student UI flow** (`lib/main.dart`, a large single file): `EntryGate` checks login (`StudentLoginScreen` if logged out) and loads the profile → `WelcomeScreen`/`ProfileRegisterScreen` → `RecommendationDashboardScreen` → `ResultScreen` (`lib/student/match_list_screen.dart`). Shared styling (`AppColors`, `WhitePanel`, `ChoiceTiles`, `InfoPill`) lives in `lib/student/clean_ui.dart`.

**Teacher side** (`lib/teacher/`) runs stage 2: auto-matching the students left without a roommate. `TeacherMatchingService` (`teacher_matching_service.dart`) is its data + algorithm layer; it talks to Firestore directly (not through `UserStorageService`'s student-only methods, which require a 학번 login).
- Login (`TeacherLoginPage`): a demo admin code (`TeacherMatchingService.demoAdminCode`), then anonymous Firebase sign-in if nobody is signed in. Not real authentication.
- `loadOverview()`: all `users` docs (+ seed students in test mode, treated as "미신청") minus `matches`, with `matching_preference` and the deadline. Students are grouped by `groupKey` = dorm + smoking.
- `generateMatches()`: **every pair score comes from Gemini — there is no local fallback** (the user asked for AI-only scoring). All pairs of every group are sent via `AiMatchingService.generateJson` (shared with student recommendations) in batches of `aiPairsPerRequest` (150), `aiConcurrency` (1) at a time (the free Gemini key hits 429 per-minute limits quickly, so requests are few and sequential), each request capped at `aiRequestTimeout` (180s) and `aiMaxModels` (3) models; missing or failed pairs are re-requested up to `aiMaxAttempts` (3), except `AiRateLimitException` (429), which stops immediately with a Korean message, and if any pair still has no score the whole run throws and the dashboard shows a retry dialog. The prompt covers every profile item (sleep, wake, per-weekday first class, stay, six habits) plus each student's `priorities` (`rank3_priorities`, default order for seeds); each pair is sent as `[id1, id2, weights]` where `weights` is the two students' rank weights averaged (`AiMatchingService.pairWeights`, in `habitItems` order, sum 100) and the AI must use them as the habit_score weighted average; the AI returns `pattern_score`/`habit_score` and the total is recomputed as 70/30. Then `_bestPairing` maximizes the group's total score: exact bitmask DP for ≤ `exactMaxGroupSize` (20), greedy + 2-opt above that (not guaranteed optimal). Odd groups leave one student; leftovers in the same dorm are paired across smoking groups (also AI-scored) with a warning; the rest are listed for manual assignment.
- `confirmPairs()`: per selected pair, a transaction writes both `matches` docs (`confirmedBy: 'TEACHER'`, `source: 'teacher_ai'`, `score`, `reason`) and skips pairs where someone is already matched; then `UserStorageService.closeOtherRequests` and a SYSTEM chat message. Students see the result through the normal `MatchedHomeScreen`.
- `clearSampleMatches()` (test mode button) deletes seed students' `matches` docs so the demo can be rerun.

State management is plain `StatefulWidget` + `Navigator`. No state-management package is used.
