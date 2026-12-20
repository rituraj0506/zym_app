# Self-scan attendance (gym QR + geofence) + owner manual attendance

**Status:** Phases 0, 1 and 2 code done (self-scan confirmed working on a phone 19 Dec). Phase 3 (device binding) moved to `../pending/`. Backend Phases 0–2 committed and live (2cd6813); the 19 Dec simplification and all app work are not committed yet. Phone checks for all phases happen together at the end (user's decision). Next: release-readiness work (see the 19 Dec log).
**Repos:** app `zym_app` (this repo) · backend `C:\Users\ritur\zym_backend` (`github.com/rituraj0506/zym_app_backend`)
**Process:** `lib/WORKING_WITH_CLAUDE.md`: phases with exit gates → numbered steps → the 10-step flow for each step.

---

## 1. The ask (5W + H)

| | |
|---|---|
| **What** | Members mark their own attendance by scanning a QR fixed at the gym, using the member app. The owner can also mark attendance by hand for a member who came without a phone. The current flow (owner scans the member's QR) stays as a fallback. |
| **Why** | A gym owner said the current flow means keeping the phone on the desk all the time. Self-scan removes that work. Fake attendance has to stay low: a scan counts only at the gym. |
| **Where** | Backend: `routes/attendanceRoutes.js`, `models/attendanceModel.js`, `models/gymProfileModel.js`, `middleware/authMiddleware.js`, `cron/autoCheckoutCron.js`, new routes. App: member home + new scanner screen, owner profile (gym location, gym QR, attendance mode), owner member profile (manual mark), attendance lists. |
| **When** | Phase by phase. No hard date yet. **Open:** target date? |
| **Who** | All gyms (SaaS: every owner and member). Owner of the product (ritur0506) signs off each phase. |
| **How (done)** | A member inside the gym scans and gets a check-in in about a second. A scan from home with a photo of the QR is refused. An owner can mark a member present without the member's phone. The old owner-scan flow still works. All of this is tested on real Android + iOS devices, and the backend tests pass. |

## 2. Decisions

| Date | Who | Decision |
|---|---|---|
| 14 Dec 2026 | ritur0506 | Go with **self-scan**: a gym QR on the wall and a scanner in the member app. |
| 14 Dec 2026 | ritur0506 | A scan counts **only at the gym location** (geofence). |
| 14 Dec 2026 | ritur0506 | **Owner manual attendance** for members who come without a phone. |
| 14 Dec 2026 | Claude (proposed) | Keep the **owner-scan** flow as a fallback. Owner setting "attendance mode": self-scan / owner-scan / both (default both). **Replaced on 19 Dec, see below.** |
| 19 Dec 2026 | ritur0506 | **Only two ways to mark attendance:** (1) the member scans the gym QR with the app (normal), (2) the owner marks by hand from the member's profile. The owner scan of the member's QR, the member's own QR and the "attendance mode" setting are removed: three ways plus a mode was confusing, and the owner scan needs the member's phone anyway (so self-scan covers it) and keeps the owner tied to the desk. The list shows "Manual" (and "Flagged"); self-scan is the normal case with no badge. The owner can also keep the gym QR open on the desk phone: it works the same as a print (geofence still applies). |
| 14 Dec 2026 | Claude (proposed) | A doubtful scan (mock location, poor GPS accuracy) is **flagged, not refused**, and the owner sees the flag. A scan outside the radius **is refused**. |
| 14 Dec 2026 | Claude (proposed) | For privacy, store only **distance in metres, GPS accuracy and the mock flag** on the attendance record, not the member's raw coordinates. |
| 14 Dec 2026 | ritur0506 | **Plan approved**, including the backend test setup (jest + supertest + mongodb-memory-server, dev-only). |
| 14 Dec 2026 | ritur0506 | Environment: the app is **not live**, so all current data is test data. Backend on **Render** (runs in UTC). DB is **MongoDB Atlas free M0 (512 MB)**. Migrations may run on the current data, but still dry-run first and keep a JSON export. |

## 3. Findings (Step 2, read-only, with evidence)

| # | Finding | Evidence | Effect |
|---|---|---|---|
| F1 | Every API call runs 3 DB queries in auth before the route even starts | `zym_backend/middleware/authMiddleware.js:52` `User.findById`, `:85` `Member.findOne`, `:103` `User.findById(owner)` | The largest share of DB load. It grows with every screen and every member. |
| F2 | `attendanceDate` is saved as the **full timestamp**, not the day | `routes/attendanceRoutes.js:483-484` `attendanceDate: new Date()` | The unique index `(member, attendanceDate)` (`models/attendanceModel.js:101`) never blocks a second record on the same day. Two fast scans can make 2 check-ins. |
| F3 | "Today" is worked out in the **server's local timezone** (~35 places) | `setHours(0,0,0,0)` in `routes/*.js`, `cron/*.js` | **Confirmed by test (14 Dec):** Render runs in UTC. A member who checks out at 21:00 IST and scans again at 05:10 IST the next morning gets 400 "already completed" in place of a new check-in. Any scan between 00:00 and 05:30 IST lands on the previous day. |
| F4 | The auto-checkout cron runs at 23:00 IST (OK), but inside it "today" uses the server TZ, and it saves past rows one by one in a loop | `cron/autoCheckoutCron.js:6,70`, loop with `att.save()` | Wrong day on a UTC server. Slow when there are many rows. |
| F5 | The check-in code does find → create → save (3–4 round trips), not one atomic write | `routes/attendanceRoutes.js` `/scan-qr` (~line 310–700) | Slower, and open to races (see F2). |
| F6 | The gym profile has no location, QR secret or attendance settings | `models/gymProfileModel.js` | Geofence needs new fields. |
| F7 | The app has no location permission or location package yet | `AndroidManifest.xml`, `ios/Runner/Info.plist`, `pubspec.yaml` | A new package (`geolocator`) and permission texts are needed. |
| F8 | The backend has **no test suite** | `package.json` (no `test` script, no test folder) | Rule 2 (tests for every change) needs a test setup first. |
| F10 | **Security:** the Firebase service-account private key is committed to the backend git repo | `zym_backend/src/config/serviceAccountKey.json` (tracked) | Anyone with access to the repo can send pushes as the app. Fix (separate task): new key in Firebase, old key revoked, key loaded from a Render env var / secret file, file removed from git. |
| F12 | `/attendance/summary` counted `attendanceDate: <midnight>` (an exact match), but `attendanceDate` is a full timestamp | `routes/attendanceRoutes.js` `/summary` (before step 0.7) | all / present / checked-out were always 0. Not used by the app today. Fixed in 0.7. |
| F11 | Too many overlapping indexes: indexes take 1.32 MB for 0.02 MB of data. `members` has 11, e.g. `{qrToken, owner}` next to unique `{qrToken}`, and several `{owner, …}` prefixes | Step 0.2 read-only check, 14 Dec | Every write updates every index, and on M0 (512 MB) indexes use the space. Review in Phase 4 (4.2). |
| F9 | The 10 PM check-in cut-off is hard-coded | `routes/attendanceRoutes.js` `currentHour >= 22` | The gym profile already has `openingTime` / `closingTime`. Use them later (Phase 4). |

## 4. What am I missing? (Step 4: scope)

| Item | In scope? |
|---|---|
| Member without a phone, or with a broken phone → owner marks by hand | **Yes**: Phase 1 |
| Old app versions still call `POST /attendance/scan-qr` → keep it backward-compatible | **Yes**: every phase |
| Existing attendance rows need the new day field (backfill), and duplicates must be checked before a unique index can be built | **Yes**: Phase 0 |
| Gym without a location set → self-scan is off, with a clear message to the member and a prompt to the owner | **Yes**: Phase 2 |
| Expired, inactive or deleted member scans → refused with the reason | **Yes**: Phase 2 |
| Basement gyms with weak GPS → default radius 150 m, owner can change it | **Yes**: Phase 2 |
| QR photo shared on WhatsApp → geofence stops it; owner can rotate the QR | **Yes**: Phase 2 |
| Login shared with a friend → device binding | Phase 3 |
| API called directly (Postman) → signed QR + geofence + rate limit | Phases 2–3 |
| No network inside the gym → offline queue | Phase 4 |
| Two server instances → cron runs twice, in-memory cache goes stale | Phase 4 (note: in-memory cache in Phase 0 is fine for one instance) |
| Rotating-QR kiosk (premium) | Phase 5, optional |
| Production server TZ, staging DB, deploy process | **Open:** need answers before Phase 0 deploy |

---

## 5. Phases and steps

Each step runs the 10-step flow. Tick a box only when its gate is met. Sign-off format: `Signed: <who> / <date> / <notes>`.

### Phase 0: Foundation (speed + correct dates), no visible change for users
**Exit gate:** the owner-scan flow behaves exactly as before on test data, dates are correct in IST on a UTC server, auth uses at most 1 DB query (0 on a cache hit), and all backend tests pass.

- [x] **0.1 Backend test setup:** jest + supertest + mongodb-memory-server (dev only), `npm test` runs everything, and tests are written for the current `/scan-qr` behaviour **before** any change.
  - `server.js` split: the new `app.js` holds the routes and middleware, and `server.js` loads `.env` first, then DB, crons and listen. Render's start command (`node server.js`) is unchanged.
  - `tests/attendance.scanQr.test.js`: 12 tests of today's behaviour + 2 `test.failing` for F2 and F3 (checked to fail for the right reason). In-memory MongoDB, UTC clock (`tests/globalSetup.js`), Date-only fake clock.
  - `npm test`: **14/14 pass** (14 Dec). Production dependency versions unchanged; 4 transitive patch/minor bumps from the install (`qs`, `hasown`, `object-inspect`, `side-channel`).
  - Deploy note: if Render's build installs dev dependencies, `mongodb-memory-server` downloads MongoDB (~100 MB) on install. Before the next deploy, either set the build command to `npm ci --omit=dev` or set env `MONGOMS_DISABLE_POSTINSTALL=1`.
  Signed: (waiting for ritur0506)
- [x] **0.2 Read-only checks on production:** server TZ, count of same-day duplicate attendance rows, existing indexes. No writes.
  - Ran 14 Dec with a scratchpad script (reads only: `dbStats`, `listIndexes`, `count`, `aggregate`). DB `gymapp`: data 0.02 MB, **indexes 1.32 MB**. 6 attendances, 14 members, 17 users, 2 owners, 1 gym profile.
  - All 6 `attendanceDate` values are full timestamps (F2 confirmed on real data). Same member + same IST day duplicates: **0**. Check-ins between 00:00 and 05:30 IST: 0. Auto-checkout: **5 of 6** (members rarely check out themselves, so check-out must stay optional in self-scan).
  - Server TZ: Render runs in UTC (Render default). F3 is already proven by a test, so it was not checked on the server.
  - New finding F11: too many overlapping indexes (members has 11). See Phase 4.
  Signed: (waiting for ritur0506)
- [x] **0.3 IST day field:** helper `istDay()` → `"YYYY-MM-DD"`, new field `attendanceDay`, backfill script (dry-run first, then a real run after a backup), then the unique index `(member, attendanceDay)`. Rollback: drop the index and the field (old code ignores them).
  - Built 14 Dec: `utils/istDate.js` (`istDay`, `istDayStart`, `istDayRange`, `istHour`; IST has no DST, so plain +05:30 arithmetic). `models/attendanceModel.js`: field `attendanceDay`, filled by a `pre("validate")` hook from `attendanceDate`. The useless unique `{member, attendanceDate}` is replaced by a unique **partial** index `{member, attendanceDay}` (partial, so a record without the day can never collide on null).
  - `scripts/migrateAttendanceDay.js`: dry run by default. `--apply` writes a JSON backup to `backups/` (git-ignored), then backfills with one server-side `updateMany`, creates the new index and drops the old one. It stops with no change if duplicates exist, and it is safe to run twice.
  - Tests: `tests/istDate.test.js`, `tests/migrateAttendanceDay.test.js`, and the F2 test is now a normal test (+2 more). `npm test`: **30/30 pass**.
  - **Dry run on Atlas (14 Dec):** total 6, missing day 6, duplicates 0, old index present, new index absent.
  - **Applied on Atlas (14 Dec), without a backup** (ritur0506: test data only). Added a `--no-backup` flag (+1 test, 31/31 pass). Result: backfilled 6, created `member_1_attendanceDay_1`, dropped `member_1_attendanceDate_1`. Checked afterwards with a dry run: missing 0, duplicates 0, new index present, old index absent.
  - Until the new backend code is deployed on Render: records from the old code have no `attendanceDay` (the partial index ignores them), and a Render restart makes the old code create the old index again (harmless, the same as before). Deploying the new code ends both.
  Signed: (waiting for ritur0506)
- [x] **0.4 Auth cache:** cache user status (role, blocked, member's owner/gym) with a ~60 s TTL, and clear it on block/unblock. `req.user` keeps `id`, `role` and adds `memberId`, `gymId`, `ownerId`. Old tokens still work.
  - Built 14 Dec: `utils/authCache.js` (in-memory Map, 60 s TTL, max 50k entries, oldest dropped first). `middleware/authMiddleware.js` reads the cache first, and DB reads use `.select().lean()`. A missing user or membership is **not** cached, so a member added a moment later works at once.
  - Cache clearing via model hooks (`utils/authCacheHooks.js`, attached in `userModel` / `memberModel`). Every write clears the cache: `save`, `findOneAnd*`, `updateOne` / `deleteOne`, `updateMany` / `deleteMany`, `bulkWrite`, `insertMany`. This covers the block/unblock routes (`UserRoutes.js:201, 680, 779, 883`), the subscription cron (`updateMany`) and member delete, plus any future code, with no route changes.
  - **Behaviour fix:** a DB/server error in auth now returns **500** ("Server error, please try again") in place of 401 "Invalid token". The app showed "Session expired" for a DB hiccup (`lib/network/dio_client.dart:155`). A bad, expired or malformed token still returns 401.
  - Queries per request: owner 1 → **0** when cached; member 3 → **0** when cached.
  - Tests: `tests/auth.test.js` (18). Checked that they matter: with the hooks turned off, **7 fail**. `npm test`: **49/49 pass**.
  - Limit: with more than one server instance, the cache of another instance stays stale for up to 60 s → Redis in step 4.4.
  Signed:
- [x] **0.5 One attendance service:** a single atomic check-in/check-out function (one `findOneAndUpdate` + upsert on `attendanceDay`), used by `/scan-qr`. Response shape unchanged. Fixes F3 for scans (the `test.failing` F3 test becomes a normal test).
  - Built 14 Dec: `services/attendanceService.js` `markAttendance({ member, now })`.
    - **Check-in:** 1 upsert on `{member, attendanceDay}`, then closing a past open record and setting `lastAttendanceDate` run in parallel.
    - **Check-out:** an atomic update on `{_id, checkOutTime: null}`.
    - The rules are unchanged: 5 min cooldown, no new check-in from 22:00 IST, an unclosed past record is closed 1 s before the IST day starts, and all messages stay the same.
    - Two scans at the same moment: the unique index lets one win, and the other retries and finds that record.
  - `/scan-qr` in `routes/attendanceRoutes.js` now does the member lookup with `.select().populate().lean()` and then calls the service. The response keys and their order are unchanged (tested).
  - Queries per scan (owner cached): check-in **5 (4 in sequence)**, check-out **4**. Before: 6–7 plus 3 for auth.
  - `utils/authCacheHooks.js` refined: a query write clears the cache only if it touches auth fields (`role`, `isBlocked` / `user`, `owner`, `gym`, `isDeleted`), so the `lastAttendanceDate` update on each check-in no longer clears the whole cache. Tested.
  - Tests: F3 is now a normal test, plus tests for the IST midnight boundary, two simultaneous check-ins / check-outs, the response shape, the wait wording, query counts and the hook filter. Against the old route, **6 fail**. `npm test`: **66/66**, 3 runs in a row.
  - **Deploy note:** records made by the old code still running on Render have no `attendanceDay`, so on deploy day the new code wouldn't see them. Right after deploying, run `node scripts/migrateAttendanceDay.js --apply --no-backup` once more (safe to repeat).
  Signed:
- [x] **0.7 IST days in read routes:** replace the ~35 `setHours(0,0,0,0)` day ranges (today list, by-date, dashboards, member dashboard) with `istDayRange()` / `attendanceDay`, so an owner opening "today" at 02:00 IST sees today. Tests for each route touched.
  - Scope decided 14 Dec (ritur0506): attendance only. Plan expiry, payments and notifications (~22 places) moved to `../pending/IST_DATES_EXPIRY_PAYMENTS_TRACKER.md`.
  - Built 14 Dec: `/attendance/today`, `/present`, `/checked-out` and `/owner-dashboard/summary` use `istDayRange()`.
    - `/attendance/by-date?date=YYYY-MM-DD` = that IST day. A bad date now gets 400 (it was a 500).
    - `/attendance/summary`: matches the whole IST day, which fixes **F12**. `selectedDate` is the IST day.
    - `/member-dashboard/summary`: today, the month start, the joining day and the Sunday-skipping working days all use the IST calendar. `daysLeft` (expiry) is left for the pending tracker.
    - New helpers in `utils/istDate.js`: `istRangeOfDay`, `parseDayParam`, `istWeekday`, `nextIstDay`.
  - Queries stay on `attendanceDate` ranges (existing indexes), so records without `attendanceDay` are still found.
  - Tests: `tests/attendanceReadRoutes.test.js` (15) at 02:00 IST (the UTC day ≠ the IST day). Against the pre-0.7 routes, **13 fail**. `npm test`: **87/87**.
  Signed:
- [x] **0.6 Cron fix:** use the IST day, and `updateMany` / `bulkWrite` in place of the save loop.
  - Built 14 Dec: the logic moved to `services/autoCheckoutService.js` `runAutoCheckout(now)`. `cron/autoCheckoutCron.js` only schedules it (still 23:00 Asia/Kolkata, same log line).
  - Today = the IST day (`istDayRange`). The past-days failsafe is now **one server-side pipeline `updateMany`** (check-in + 2 h, or `attendanceDate` when there is no check-in), in place of find + a `save()` per record. Total: 2 round trips, whatever the number of records. Mongoose 9 needs `{ updatePipeline: true }` for this.
  - Fixed: on a UTC server, a check-in between 00:00 and 05:30 IST counted as "past" and was closed at check-in + 2 h, not at 23:00.
  - Tests: `tests/autoCheckout.test.js` (6). Against the old logic, **2 fail** (the early-morning IST case and the no-loop case). `npm test`: **72/72**.
  Signed:

**Phase 0 deploy checklist** (ritur0506 commits, pushes and deploys):
1. [ ] `npm test` passes locally (87/87 on 14 Dec).
2. [ ] Commit the backend files (as of 14 Dec, including Phases 1–2): `.gitignore`, `app.js`, `server.js`, `package.json`, `package-lock.json`, `middleware/authMiddleware.js`, `models/{attendance,member,user,gymProfile}Model.js`, `routes/{attendance,gymProfile,ownerDashboard,memberDashboard}Routes.js`, `cron/autoCheckoutCron.js`, `services/`, `utils/{istDate,authCache,authCacheHooks,ttlCache,geo,gymQr,rateLimit,gymConfigCache}.js`, `scripts/migrateAttendanceDay.js`, `tests/`.
3. [ ] Render build: make sure dev dependencies (mongodb-memory-server) don't download MongoDB on deploy. Use the build command `npm ci --omit=dev`, or set env `MONGOMS_DISABLE_POSTINSTALL=1`.
4. [ ] Deploy. Render start command unchanged (`node server.js`).
5. [ ] Right after the deploy: `node scripts/migrateAttendanceDay.js --apply --no-backup` (fills `attendanceDay` on records the old code made since 14 Dec, and drops the old index if the old code rebuilt it on a restart).
6. [ ] On a phone: owner scans a member (check-in, a 2nd scan says wait, after 5 min check-out), and the today list and dashboard counts are right. Block an owner from superadmin and check that the next request is refused.
7. [ ] Sign the Phase 0 exit gate.

### Phase 1: Owner manual attendance
**Exit gate:** on a real phone, the owner marks check-in and then check-out for a member who has no phone. The entry shows as "Manual" in today's list. Rules (active member, cooldown, one per day) match the scan.

- [x] **1.1 API** `POST /api/attendance/manual` `{ memberId }`: owner only, member must belong to the owner's gym, uses the 0.5 service, `source: "manual"`, `markedBy: ownerId`.
  - Built 14 Dec. `models/attendanceModel.js`: `source` (`scan` | `manual` | `self`, default `scan`) and `checkOutSource`. Old records have no `source`, which means scan.
  - **Decision (Claude, 14 Dec):** no separate `markedBy`. Only the gym's owner can mark, and the record already holds `owner`. `checkOutSource` was added instead, so "scan in, manual out" is visible.
  - `services/attendanceService.js` takes `source`. In `routes/attendanceRoutes.js`, `/scan-qr` and `/manual` share `findOwnerMember` + `markAndRespond` + `markError`, so the rules, messages and response are the same for both. The response's `data.attendance` gains `source` (+ `checkOutSource` on check-out), which are extra keys only.
  - `/manual`: 403 for a non-owner, 400 for a missing or invalid `memberId`, 404 for another gym's, unknown or deleted member, 400 for a member who isn't active, the 10 PM rule, and the 5 min wait.
  - Tests: `tests/attendance.manual.test.js` (14), including scan + manual at the same moment → one record. `npm test`: **100/100**.
  Signed:
- [x] **1.2 App:** "Mark check-in / check-out" button in the member profile sheet and in search results, with a confirm dialog.
  - Built 14 Dec: `lib/owner/features/attendance/presentation/widgets/manual_attendance_button.dart`, placed in `member_profile_sheet.dart` (ACTIVITY & ATTENDANCE). Search results open the same sheet (`member_details_page.dart` `_memberListView` → `MemberTile` → `MemberProfileSheet`), so both are covered.
  - Flow: confirm dialog → API → result dialog (a SnackBar would be hidden behind the bottom sheet). Disabled for members who aren't active.
  - It calls `QrScannerApiService.markManual` directly, **not** the shared `ScanQrCubit`, so the scanner page never reacts to a manual mark.
  - `lib/api_serves/qr_scanner_api_service.dart`: scan and manual share one request function. Also: a non-JSON error body (e.g. Render's HTML page while waking up) no longer crashes, and the Dio message (e.g. "No internet connection") is used as the fallback.
  Signed:
- [x] **1.3 App:** source badge (Scan / Self / Manual) in the today and by-date attendance lists.
  - Built 14 Dec: `widgets/attendance_source_badge.dart`. **Decision (Claude, 14 Dec):** owner scan shows no badge (the normal case, to avoid clutter); "Manual" (orange) if check-in or check-out was manual, and "Self" (blue) for self-scan.
  - `source` / `checkOutSource` added to the 4 list models (`today_attendance`, `attendance_by_date`, `today_presentmember`, `today_checkoutmember`), and the badge sits next to the name in `attendance_details_page.dart` and `attendance_by_date.dart`.
  - `flutter analyze` on the changed files: no errors or warnings (13 infos, all from older code). `test/manual_attendance_test.dart`: **11/11**. The old `test/widget_test.dart` (Flutter's counter template) fails as before and is not part of this work (loose end).
  Signed:
- [ ] **Phase 1 exit gate** (after the backend deploy + an app build): on a phone, open a member → Mark Attendance → check-in; after 5 min → check-out. The today list shows "Manual". Try an expired member (button disabled) and a 2nd tap within 5 min ("wait").
  Signed:

### Phase 2: Self-scan with geofence (MVP)
**Exit gate:** on real Android and iOS phones, a scan inside the gym succeeds in about 1 s. A scan from 300 m away with a photo of the QR is refused. A mock-location scan is flagged. A gym without a location shows a clear message. Old owner-scan and manual flows are unchanged.

- [x] **2.1 Gym model:** `location {lat, lng}`, `radiusM` (default 150), `qrSecret`, `qrVersion`, `attendanceMode` (`both` default).
  - Built 14 Dec in `models/gymProfileModel.js`: `radiusM` 30–1000, `qrSecret` with `select: false` (never sent; tested on `/my-profile` too), and `attendanceMode` with these meanings:
    - `both` = owner scan + self-scan
    - `owner` = self-scan off
    - `self` = owner scan off
    - Manual marking always works.
  - `utils/gymConfigCache.js` (5 min TTL), cleared by GymProfile hooks on every write, so a new location, radius or rotated QR applies at once (tested).
  - `services/gymConfigService.js` creates the secret the first time an existing gym is used, and caches owner → gym.
  - Attendance model: `checkInGeo` / `checkOutGeo` `{distanceM, accuracyM, mocked}` and `flagged`. **No coordinates are stored** (tested).
  Signed:
- [x] **2.2 Owner APIs:** set gym location (from the owner's phone GPS), get the gym QR payload (signed with HMAC), rotate the QR, set the mode and radius.
  - Built 14 Dec in `routes/gymProfileRoutes.js`:
    - `GET /api/gym-profile/attendance-settings` → `{ gymId, gymName, location, radiusM, attendanceMode, qrVersion, qr }`
    - `PUT /api/gym-profile/attendance-settings` `{ lat, lng, radiusM, attendanceMode }` (each optional; lat + lng together; validated)
    - `POST /api/gym-profile/attendance-qr/rotate` → new secret, `qrVersion + 1`
  - All three are owner only.
  - QR text `zym:1:<gymId>:<version>:<HMAC-SHA256 sig, 22 chars>` (`utils/gymQr.js`). It is checked in constant time and is also found inside a link, so it can be wrapped in an app link later.
  Signed:
- [x] **2.3 Member API** `POST /api/attendance/self-scan` `{ qr, lat, lng, accuracy, isMocked }`: check the signature, gym match, active member, distance (haversine) ≤ radius; set `source: "self"`, store distance/accuracy, set `flagged` when mock or accuracy is poor; per-member rate limit.
  - Built 14 Dec in `routes/attendanceRoutes.js`. The checks run cheapest first, and the error `type`s the app can show are:

    | Type | When |
    |---|---|
    | `rate-limited` (429) | more than 6 tries a minute |
    | `invalid-qr` | not a gym QR |
    | `other-gym` | another gym's QR |
    | `old-qr` | rotated or forged QR |
    | `self-scan-off` | the gym's mode is `owner` |
    | `gym-location-missing` | the owner hasn't set the location |
    | `location-required` | no usable location from the phone |
    | `too-far` | outside the radius; the response includes `distanceM` and `radiusM` |

    After these it uses the same service as the other sources (wait, 10 PM rule, already-completed, inactive member).
  - Flagged (allowed but marked): mock location, accuracy > 100 m, or no accuracy. A doubtful check-out flags the record too.
  - `/scan-qr` returns 403 `owner-scan-off` when the mode is `self`.
  - Queries per self-scan check-in with warm caches: 5 (no gym or auth lookups), the same as an owner scan.
  - Tests: `tests/selfScan.test.js` (42). Checked that they matter: with the signature check off, 3 fail; with the gym cache hook off, 5 fail. `npm test`: **142/142**.
  Signed:
- [x] **2.4 App, owner:** "Set gym location" screen, "Gym QR" screen (show, share or print as an image), mode and radius settings.
  - Built 14 Dec: `lib/owner/features/selfscan/presentation/pages/gym_attendance_settings_page.dart`, opened from Owner Profile → "Self Check-in (Gym QR)" (`profile_page.dart`). One screen holds:
    - **QR card:** gym name + QR + version, shared as a PNG via share_plus for printing.
    - **New QR**, with a confirm that says old prints stop working.
    - **Set gym location here:** shows the GPS accuracy, and warns when it is weaker than 50 m.
    - **Distance chips:** 50 / 100 / 150 / 200 / 300 / 500 m.
    - **Mode:** Both / Members scan / Owner scans.
    - A banner when the location isn't set.
  - `lib/api_serves/self_attendance_api_service.dart` (settings, update, rotate, self-scan).
  Signed:
- [x] **2.5 App, member:** scanner screen (QR only, no duplicates), location fetched while the camera opens, permission texts (Android + iOS), success/error screen with vibration + voice.
  - Built 14 Dec: `lib/user/features/selfscan/presentation/pages/self_scan_page.dart` + the `SelfScanButton` widget on the member home (above today's status; the dashboard refreshes after a mark).
    - The scanner reads QR codes only (`noDuplicates`). The location is read **in parallel** with the camera starting.
    - A non-gym QR shows a hint without calling the server.
    - Results: a success screen (check-in / check-out + time, haptic), or an error screen with a clear title per server `type`, "Scan Again" where it can help, and "Open Settings" / "Turn on Location" for permission problems.
    - **Decision (Claude, 14 Dec):** haptics only, no voice on the member's phone (the voice was for the owner's desk phone).
  - `lib/utils/location_helper.dart` (geolocator: permission, a 10 s fix, a last known fix < 2 min as fallback, `isMocked`).
  - `lib/user/features/selfscan/self_scan_logic.dart` (QR text check, error texts).
  - Package `geolocator: ^14.0.2` added (new packages only, none upgraded).
  - Permissions: Android `ACCESS_FINE_LOCATION` + `ACCESS_COARSE_LOCATION` (foreground only). iOS `NSLocationWhenInUseUsageDescription` ("…checked only when you scan the gym QR… not stored or tracked").
  Signed:
- [x] **2.6 App, owner:** flagged entries marked in the attendance lists.
  - Built 14 Dec: `flagged` added to the 4 list models. `AttendanceSourceBadge` shows a red "Flagged" chip next to Manual/Self, passed through both attendance pages.
  - Tests: `test/self_scan_test.dart` (12). `flutter test` on the new files: **23/23** (Phases 1+2). `flutter analyze` on the new code: **no issues**.
  Signed:
- [ ] **Phase 2 exit gate** (after the backend deploy + an app build, real Android **and** iOS phones):
  1. Owner: set the location inside the gym → share the QR → print it.
  2. Member inside the gym: scan → check-in in about 1 s; after 5 min → check-out.
  3. Member 300 m+ away (or with a photo of the QR at home) → "You are N m from the gym".
  4. A fake-GPS app on Android → check-in shows "Flagged" in the owner's list.
  5. Location permission denied / GPS off → clear message + a settings button.
  6. Owner taps "New QR" → the old print says "Old QR".
  7. Owner keeps the Gym QR open on the desk phone (centre button) → a member scans it from the phone screen → check-in.
  Signed:

### Phase 3: Device binding (moved to pending)
Parked on 19 Dec 2026 (ritur0506): not needed for the market release, because gym attendance isn't mandatory. The full plan is in `../pending/DEVICE_BINDING_TRACKER.md`.

### Phase 4: Offline + scale
**Exit gate:** a load test shows p95 under 50 ms for self-scan on the production-size server, and a scan made offline syncs correctly.

- [ ] 4.1 Offline queue in the app (scan saved with time + location, synced within 15 min, marked "late sync"). Signed:
- [ ] 4.2 compression, helmet, rate limits, `.lean()` / `.select()` on read routes, pagination. Signed:
- [ ] 4.3 Check-in cut-off from the gym's `closingTime` (F9). Signed:
- [ ] 4.4 Multi-instance readiness: Redis cache, cron in one worker, uploads to S3/R2. Signed:
- [ ] 4.5 Load test (k6 or autocannon) against staging, not production. Signed:

### Phase 5 (optional): Rotating-QR kiosk, premium
- [ ] 5.1 Kiosk screen on a spare phone/tablet with a QR that changes every 30 s. Signed:

---

## 6. Tests (per phase)

| Phase | Automated (backend) | Manual (devices) |
|---|---|---|
| 0 | Current `/scan-qr` behaviour (check-in, cooldown, check-out, already done, inactive member, other gym's member); two scans at the same moment → one record; 00:30 IST counts as the IST day; auth cache clears on block | Owner scan on a phone works as before |
| 1 | Manual: owner only, other gym's member refused, check-in → check-out, cooldown, one per day | Owner marks a member with no phone |
| 2 | Bad signature, old QR version after rotation, other gym's QR, outside the radius, inside the radius, mock → flagged, gym with no location, expired member, rate limit | Inside the gym (Android + iOS), 300 m away, photo of the QR at home, location permission denied, GPS off |

## 7. Production safety and rollback

- Investigation on production is **read-only**. Tests run on mongodb-memory-server / a staging DB, never on real gyms.
- Before the backfill (0.3): a backup of the `attendances` collection; dry-run output checked first.
- New fields are added only (nothing renamed or removed), so old app versions keep working.
- Rollback of each backend step = the previous commit, redeployed. Indexes added in 0.3 can be dropped without any data loss.
- Production: backend on Render (UTC), DB on Atlas M0 (free, 512 MB, no built-in backups). The app is not live and all data is test data. Before any data migration: export the collection to JSON (`mongoexport`) as the backup.

## 8. Loose ends / open questions

- [x] Plan approval + OK for the backend test setup (14 Dec, ritur0506).
- [x] Hosting: Render + Atlas M0, the app is not live (14 Dec). No separate staging DB; tests use in-memory MongoDB.
- [ ] Render build command (does it install dev dependencies?): see the 0.1 deploy note.
- [ ] F10: Firebase key in git. **Kept on purpose until after the release** (ritur0506, 19 Dec: so the full code can be pulled from GitHub on a new laptop). The backend repo is private (GitHub API without login → 404, 19 Dec). At removal time, deleting the file is not enough, because it stays in git history: create a new key in Firebase, revoke the old one, and load the key from a Render env var / secret file.
- [ ] Target date.
- [ ] `test/widget_test.dart` is Flutter's counter template and always fails (the app has no counter). Replace it with a real smoke test or delete it, so `flutter test` can pass in full.
- [ ] `WORK_LOG.md`, the post-commit hook and the project `CLAUDE.md` are not set up yet in either repo (see `lib/WORKING_WITH_CLAUDE.md`, "Starting a new project").
- [ ] `lib/WORKING_WITH_CLAUDE.md` is untracked in git: decide whether to commit it (the guide suggests the repo root).

## 9. Log

- 14 Dec 2026: Tracker created. 5W+H, read-only findings F1–F9, scope and phases written. Owner manual attendance added on the user's request. Waiting for plan approval.
- 14 Dec 2026: Plan approved. Environment noted (not live, Render UTC, Atlas M0). Step 0.1 built in `zym_backend`: `app.js` split out of `server.js`, jest + supertest + mongodb-memory-server, 14 tests passing. F3 confirmed by a test. F10 (Firebase key in git) found. Nothing committed or deployed yet.
- 14 Dec 2026: The user will commit and push themselves; Claude leaves changes uncommitted. Step 0.2 done (read-only Atlas check, F11 found). Step 0.3 built and tested (30/30), dry run on Atlas OK; `--apply` waiting for a yes. Step 0.7 added (IST days in read routes).
- 14 Dec 2026: The user said no backup is needed (dummy data). Step 0.3 migration applied on Atlas with `--no-backup` and verified. 31/31 tests pass. Next: 0.4 auth cache.
- 14 Dec 2026: Step 0.4 built: auth cache + model hooks + a 500 for server errors. 49/49 tests pass (7 fail with the hooks off). Not committed or deployed. Next: 0.5 atomic attendance service (fixes F3 for scans).
- 14 Dec 2026: Step 0.5 built: `services/attendanceService.js`, `/scan-qr` uses it, F3 fixed for scans, auth hooks only clear on auth fields. 66/66 tests pass (6 fail against the old route). Next: 0.6 cron.
- 14 Dec 2026: Step 0.6 built: auto check-out on IST days, 2 server-side updates in place of a loop. 72/72 tests pass (2 fail against the old logic). Next: 0.7 IST days in read routes.
- 14 Dec 2026: Step 0.7 built (attendance read routes + dashboards on IST days, F12 fixed). 87/87 tests pass (13 fail against the old routes). Expiry/payment dates split into `trackers/pending/IST_DATES_EXPIRY_PAYMENTS_TRACKER.md`. **All Phase 0 code is done; the exit gate waits on deploy + a device check.**
- 14 Dec 2026: Phase 1 built (started before the Phase 0 deploy, by the user's choice). Backend `/attendance/manual` + `source` / `checkOutSource` (100/100 tests). App: manual button in the member profile sheet, source badge in the lists, models updated (11/11 new Flutter tests; analyzer clean for the new code). Exit gate waits on deploy + a phone check.
- 14 Dec 2026: Phase 2 backend built (2.1–2.3): gym QR (HMAC), owner settings and rotate APIs, `/attendance/self-scan` with geofence, flags, rate limit and caches. 142/142 tests pass. Next: Phase 2 app (2.4 owner screens, 2.5 member scanner, 2.6 flagged in the lists).
- 14 Dec 2026: Phase 2 app built (2.4–2.6): owner Self Check-in screen (QR share, rotate, location, distance, mode), member Scan Gym QR button + scanner with parallel location, flagged chip. `geolocator` added, location permissions on Android + iOS. Flutter 23/23 (new), analyzer clean. Exit gate waits on deploy + Android/iOS phone checks.
- 14 Dec 2026: `flutter build apk --debug` succeeds with geolocator (350 s; only Java "source value 8 obsolete" warnings from plugins). iOS was not built: this is a Windows machine, so it needs a Mac (`pod install` for geolocator_apple).
- 19 Dec 2026: Simplified to two ways (decision above).
  - **Backend:** removed `/scan-qr` and `attendanceMode` (gym model, config service, settings API, self-scan check). The service accepts only `manual` / `self`. `source` has no default, and the enum keeps `scan` for old records. `tests/attendance.scanQr.test.js` → `tests/attendance.rules.test.js` (same rules, now through `/manual`). Self-scan + manual cross-source tests moved to `selfScan.test.js`, plus a test that `/scan-qr` returns 404. 140/140.
  - **App:** removed the owner QR scanner (tab, page, success page, `ScanQrCubit`, `QrScannerApiService` → `ManualAttendanceApiService`). The centre bottom-bar button now opens the Gym QR screen; tab indexes are 0–3. Removed the member's own QR (home header button + modal, profile QR pass card) and the "QR Token Status" row. The settings screen's mode selector is replaced by a short "How attendance is marked" note. The badge shows Manual + Flagged only. Help text and the home hint are updated. Flutter 23/23, analyzer: no errors.
  - **Left as is:** the old commented-out scan-qr code at the top of `routes/attendanceRoutes.js` (written before this work), `qrToken` on members (unused by the app now, harmless), and `attendanceMode` on any gym docs already saved (ignored).
- 19 Dec 2026: The user couldn't find the scan option in the member app. The home card only shows once the dashboard has loaded and sits inside a scrolling page.
  - Added a centre **Scan** button to the member bottom bar (`lib/user/dashboard_container.dart` + a gap in `user_bottom_navbar.dart`), the same style as the owner's. It is always visible, on every tab, even if the dashboard fails. It refreshes the dashboard after a mark. The home card stays as a second entry point.
  - Analyzer: no issues on the changed files.
  - Reminder: a full stop + `flutter run` is needed (new native plugin `geolocator`; hot reload is not enough), and self-scan only works once the backend with `/attendance/self-scan` is deployed on Render and the owner has set the gym location.
- 19 Dec 2026: ritur0506 reports that member self-scan **works on a phone** ("yes its work") after the rebuild + deploy. Phone OS, check-in vs check-out and timing were not reported. The other Phase 0–2 exit-gate checks are still open.
- 19 Dec 2026: Checked what is live (read-only).
  - Backend commit 2cd6813 (Phases 0–2) is pushed (`origin/main`), so Render auto-deployed it.
  - Live server with no token: `/attendance/self-scan` → 401, `/manual` → 401, `/scan-qr` → 401. All three routes exist, so today's removal of `/scan-qr` / mode (uncommitted) is **not deployed** yet. That is harmless, because the new app no longer calls it.
  - The app on the phone was built from the local folder (`flutter run`), so it doesn't depend on git push.
  - Open: re-run `node scripts/migrateAttendanceDay.js --apply --no-backup` once after that deploy (checklist step 5), unless already done.
- 19 Dec 2026: ritur0506 tested on a phone with location turned off: "working as expected" (Phase 2 exit gate, check 5). Phone OS not reported.
- 19 Dec 2026: Decision (ritur0506): finish building all features first, one by one, and do every phone check (Phases 0–3 exit gates, including the fake-GPS Flagged test) together at the end. Phase 3 plan written, waiting for approval.
- 19 Dec 2026: Phase 3 (device binding) moved to `trackers/pending/DEVICE_BINDING_TRACKER.md` (ritur0506: gym attendance isn't mandatory, so it's not needed for the first release).
- 19 Dec 2026: Release priorities agreed. F10 kept until after the release (see loose ends). IST dates for expiry and payments started now: its tracker moved from `pending/` to `working_on/`.
- 19 Dec 2026: State check (read-only). App committed + pushed as `7359e2f`. Backend changes (19 Dec simplification + IST dates) are **not committed yet**. The live server still runs 2cd6813 (`/scan-qr` → 401). The IST expiry migration has not run (dry run 14/2/14), which is correct: it runs after the backend deploy.
- 19 Dec 2026: Backend committed + pushed by ritur0506 as 9cf3061 (20 files). Render deployed it: live `/scan-qr` now returns 404. The IST expiry migration (`--apply`) is next and waits for a yes.

