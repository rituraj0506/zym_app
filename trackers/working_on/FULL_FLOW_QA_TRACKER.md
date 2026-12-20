# Full-flow QA: super admin, owner and member panels (then the UI revamp)

**Status:** Phase D (UI) started 19 Dec 2026 with the dashboard (ritur0506). Phases A–C done in code.
**Repos:** app `zym_app` (this repo) · backend `C:\Users\ritur\zym_backend`
**Process:** `lib/WORKING_WITH_CLAUDE.md`. Each phase: test every feature → bug report with evidence → a step-wise fix plan → fixes only after approval.

## 1. The ask (5W + H)

| | |
|---|---|
| **What** | Test every feature of the three panels end to end and fix the bugs found, panel by panel. Then make the UI look like a professional SaaS product. |
| **Why** | Market release of the SaaS app. Backend hardening waits until the flows are known to be correct. |
| **Where** | Backend routes (`zym_backend/routes/*`) + the app screens and API services that call them. |
| **When** | Now, before backend hardening (ritur0506, 19 Dec 2026). |
| **Who** | ritur0506 signs off each phase. |
| **How (done)** | Every feature has automated API tests (in-memory MongoDB, UTC clock, never Atlas) that pass. App ↔ API contracts are checked by reading the code. Bugs are fixed with failing-before / passing-after tests. Phone checks happen at the end, together with the earlier trackers' checks (user's decision, 19 Dec). |

## 2. Phases

### Phase A: Super admin
**Exit gate:** every super admin API has tests, every bug found is either fixed (with a test) or written down with a decision.
- [x] A.1 Inventory: routes + app screens/services (read-only). The super admin panel is a separate Flutter web app, `StudioProjects/zym_super_admin` (19 files; it has 2 uncommitted files of the user's, which are left alone). It calls 9 of the 15 `/users` routes (not register, dashboard-stats, recent-owners, change-password).
- [x] A.2 Tests for every route; bug list with evidence. `zym_backend/tests/superAdmin.test.js`: 40 tests (28 that pin what works + 12 `test.failing` for bugs, each checked to fail for the right reason). Two suspected bugs were disproved by tests: email case on update-owner is handled by the schema's `lowercase: true`. Full suite 230/230.
- [x] A.3 Fix plan (approved by ritur0506 19 Dec, incl. A-B12 + A-B16; **product text English only**) → fixes → all tests pass.
  **Plan (proposed by Claude 19 Dec, waiting for approval):**
  - **Step A.3.1, backend** (`routes/UserRoutes.js`, one commit; each `test.failing` becomes a plain test):
    - B1: refuse registration when the secret is unset or doesn't match.
    - B2: check the password first, then the blocked status.
    - B3: separate messages for "subscription expired" and "blocked by admin".
    - B4/B5: a date that isn't real → 400; a past date → 400 (create).
    - B11: renew to a past date → 400.
    - B8: one shared check that turns a malformed `:id` into 400, used on every `/:id` route (users now; owner and member routes in Phases B/C).
    - B9: escape the search text, require at least 3 digits, skip deleted members.
    - B10: cap `limit` at 100.
    - B12: a member of a blocked gym gets 403 at login ("Your gym's account is inactive. Please contact the gym.").
  - **Step A.3.2, super admin app** (`zym_super_admin`):
    - B13: dashboard cards from `/users/dashboard-stats`, with loading and error states.
    - B14: accept only role `superadmin` at login and on splash; otherwise show a message and don't keep the token.
    - B15: timeouts 60 s.
    - B16: a change-password screen.
    - Show the server's own error message in place of "Exception: …".
    - Before editing: the 2 files the user already has uncommitted (`analysis_options.yaml`, `lib/api_end_point.dart`) are left alone.
  - **Decisions for ritur0506:** B12 (block a member's login when the gym is blocked) and B16 (add a change-password screen), both recommended yes.
  Signed:

### Step A.4: Super admin web app redesign + go_router (asked by ritur0506, 19 Dec) — built 19 Dec, waiting for a look in the browser + commit
The super admin app is used on a **laptop** (Flutter web). The current UI isn't good enough for a SaaS product.
**Plan (proposed by Claude 19 Dec, waiting for decisions):**
- **Routing, go_router:** real browser URLs, so refresh, back/forward and bookmarks work.
  - Routes: `/login`, `/dashboard`, `/owners` (tabs: All · Active · Blocked · Expiring · Expired; search; pages), `/owners/new`, `/owners/:id` (details, subscription, members, actions), `/members` (search by mobile), `/settings/password`.
  - One `ShellRoute` gives every page the sidebar + top bar.
  - Login guard in `redirect`: no token → `/login?from=…`; a role other than superadmin → signed out.
- **Design system** (one theme file), laptop first (≥ 1024 px):
  - Colours, type scale, 8-px spacing, Material 3.
  - Shared parts: app shell (sidebar that collapses below 1100 px), page header (title + breadcrumb + actions), stat cards, a data table (sort, status badge, row actions, pagination), a side panel / dialog for renew / edit / block with confirm, empty / error / loading skeletons, toasts.
- **Wire up what is dead or fake today:**
  - A-B18: owner **Edit** does nothing (`onPressed: () {}`).
  - A-B19: **Renew** on Expiring Soon does nothing.
  - A-B20: the member page title is hard-coded "FitZone Gym Members".
- **Backend:** add `GET /users/owners/:id` (owner + gym + member counts), so `/owners/:id` works after a page refresh. Tests.
- **Clean-up:** drop mobile-only packages the web app doesn't use (mobile_scanner, vibration, flutter_tts, firebase…) after checking they are unused, for a smaller, faster web build.
- **Tests:** router redirects, table/pagination logic, forms.
- **Decided (ritur0506, 19 Dec):** **light** theme; brand **GymFlow** everywhere; **no mockup**, build directly in Flutter.
  Signed:

### Phase B: Owner
- [x] B.1 Inventory: 45 owner routes (plans 4, gym profile 6, members 12, attendance 7, payments 6, notifications 7, dashboard 1) + the app's API calls for plans, notifications, search, renew/rejoin.
- [x] B.2 Tests + bug list: `zym_backend/tests/ownerPanel.test.js` (34: 22 that pin what works + 12 `test.failing` for B-B1…B-B8, each checked to fail for the right reason). Attendance and dashboards were already covered (Phase 0–2 + IST tests). Full suite **277/277**.
- [x] B.3 Fix plan → fixes (backend done 19 Dec; not committed).
  **Plan (proposed by Claude 19 Dec, waiting for approval):**
  - **Step B.3.1, backend (one commit):**
    - B1: price ≥ 0 and a whole number of months ≥ 1, else 400.
    - B2: only refuse a plan-in-use edit when price or duration **actually change**.
    - B3: escape the search, max 100 results.
    - B4: one shared `expireLapsedMembers(ownerId)` run by every owner list, the dashboard and the member routes (one indexed `updateMany`), in place of the copies in 4 routes.
    - B5: see the decision below.
    - B6: unknown `targetType` → 400.
    - B7: remove the logs.
    - B8: `router.param` id check on members / plans / payments / notifications.
    - B9: the message says 250 KB.
    - B10: cap page sizes at 100.
    - Each `test.failing` becomes a plain test.
  - **Step B.3.2, owner app:** check the screens that show these errors still read well (plan edit, renew). No app change is expected otherwise.
  - **Decided (ritur0506, 19 Dec):** fix all 10; B-B5 = **count from today** when the old end date + months is still in the past.
  - ~~Decision for ritur0506 (B-B5):~~ when "old end date + plan months" is still in the past, (a) count the plan from **today** (recommended), or (b) refuse with "The plan ended too long ago. Use Rejoin." A short gap keeps today's rule (count from the old end date).
  - **Kept as is (by design):** deleting a member keeps their payments (for the books).
  Signed:

### Phase C: Member
- [x] C.1 Inventory: the member app calls 9 APIs (dashboard, my-profile, self-scan, notifications ×3, FCM save/clear, change-password), plus the login, splash, logout and cubit flows in the app.
- [x] C.2 Tests + bug list: `zym_backend/tests/memberPanel.test.js` (13, **all pass**: profile, dashboard edge cases, FCM token hand-over, inbox privacy, members can't use owner APIs). **No backend bugs found.** The 4 bugs + 1 gap are in the app (C-B1…C-B4, C-F1).
- [x] C.3 Fix plan → fixes (member app, 19 Dec; not committed).
  **Plan (proposed by Claude 19 Dec, waiting for approval):**
  - C-B1: member logout calls `SecureStorageService.clearAll()`, like the owner's.
  - C-B2: remove the token prints.
  - C-B3: reset the notification + dashboard cubits on logout.
  - **Decided (ritur0506, 19 Dec):** fix C-B1…C-B3. C-B4: keep the two cards with a **"Coming soon"** label and an honest sheet. C-F1: **later**, parked in `trackers/pending/MEMBER_PAYMENT_HISTORY_TRACKER.md`.
  - Tests: a widget/unit test that logout clears the secure storage (via a fake) and resets the cubits.
  Signed:

### Phase D: Professional SaaS UI (after A–C)
- [ ] D.1 Design direction (agreed with ritur0506) · [ ] D.2 Design system (colours, type, components) · [ ] D.3 Screen by screen
  Signed:

## 3. Bugs

| # | Panel | Bug | Evidence | Severity | Status |
|---|---|---|---|---|---|
| A-B1 | SA backend | With `SUPERADMIN_SECRET` unset on the server, `/users/register` without a secret passes (`undefined !== undefined`), so anyone could create the super admin (only while none exists). | test A-B1: 200, expected 403 | High (security) | Fixed 19 Dec (committed) |
| A-B2 | SA backend | Login says "blocked / subscription expired" before checking the password, so anyone can learn which emails exist and are blocked. | test A-B2: 403 for a wrong password | Medium (security) | Fixed 19 Dec (committed) |
| A-B3 | SA backend | An owner blocked by the super admin (subscription still valid) is told "Your subscription has expired". | test A-B3 | Low | Fixed 19 Dec (committed) |
| A-B4 | SA backend | Create owner with an invalid date → 500 in place of 400. | test A-B4: 500 | Medium | Fixed 19 Dec (committed) |
| A-B5 | SA backend | Create owner with an expiry in the past is accepted; the owner is blocked at first login. | test A-B5: 201 | Medium | Fixed 19 Dec (committed) |
| A-B8 | SA backend | A malformed `:id` (not an ObjectId) → 500 on the `/:id` routes (block, unblock, renew, update, gym-members; owner/member routes likely too). | test A-B8: 500 | Medium | Fixed 19 Dec (committed) |
| A-B9 | SA backend | Member search puts the text into a regex as is: `(` → 500; no `?mobNo=` → 500; deleted members are found. | tests A-B9a/b/c | Medium | Fixed 19 Dec (committed) |
| A-B10 | SA backend | No cap on `?limit=` (all-owners, recent-owners, gym-members): `limit=100000` loads everything. | test A-B10: 100000 | Low (load) | Fixed 19 Dec (committed) |
| A-B11 | SA backend | Renew to a past date "unblocks" the owner, who is blocked again at the next login. | test A-B11: 200 | Medium | Fixed 19 Dec (committed) |
| A-B12 | SA backend | A member of a blocked gym logs in fine, then every request fails with 403. | test A-B12: 200 | Medium | Fixed 19 Dec (committed) |
| A-B13 | SA app | Dashboard numbers are **hard-coded fake values** (Total Owners 120, Active 95, Members 4200…); `/users/dashboard-stats` exists but isn't called. | `zym_super_admin/lib/super_admin/super_admin_dashboard.dart` ~l.84-127 | High | Fixed 19 Dec (committed) |
| A-B14 | SA app | An owner or member who logs in to the super admin app has their token saved and is sent to `/dashboardContainer`, which isn't a route in that app → crash. | `zym_super_admin/lib/login_screen.dart:166-177`, `main.dart` routes | High | Fixed 19 Dec (committed) |
| A-B15 | SA app | Request timeouts are 10 s; a sleeping Render free server takes 30–60 s to wake, so the first request of the day fails. | `zym_super_admin/lib/dio_client.dart` (receiveTimeout 10 s) | Medium | Fixed 19 Dec (committed) |
| A-B17 | SA app | No log-out button anywhere in the super admin app. | `main_container.dart` sidebar | Medium (missing feature) | Fixed 19 Dec (committed) |
| A-B18 | SA app | Owner list **Edit** button does nothing (`onPressed: () {}`); there is no way to update an owner. | `owner_list_page.dart:413` | High | Fixed 19 Dec in A.4 (committed) |
| A-B19 | SA app | **Renew** on Expiring Soon does nothing (`onPressed: () {}`). | `expiring_soon_owner_page.dart:413` | High | Fixed 19 Dec in A.4 (committed) |
| A-B20 | SA app | Member page title hard-coded "FitZone Gym Members" for every gym. | `zym_member_page.dart:122` | Low | Fixed 19 Dec in A.4 (committed) |
| A-B16 | SA app | No screen to change the super admin password (the API exists). | no call to `/users/change-password` | Low (missing feature) | Fixed 19 Dec (committed) |
| B-B1 | Owner backend | Plan price / duration aren't validated: `"abc"` → 500; a negative price is saved; a fractional duration is accepted. | tests B-B1a/b/c: 500, 201, 500 | Medium | Fixed 19 Dec (not committed) |
| B-B2 | Owner backend + app | The app always sends price + duration when editing a plan. For a plan any member has, even a **rename** with the same price and duration is refused ("already assigned to members"). | test B-B2: 400; `lib/api_serves/plan_api_services.dart:106-112` | High | Fixed 19 Dec (not committed) |
| B-B3 | Owner backend | Member search puts the keyword into a regex as is: `(` → 500; no limit on results. | test B-B3 | Medium | Fixed 19 Dec (not committed) |
| B-B4 | Owner backend | A member whose plan has ended stays "active" in the **Active list** and the **owner dashboard** until the All / Expired screen happens to update statuses (only some routes run the update). | tests B-B4a/b | High | Fixed 19 Dec (not committed) |
| B-B5 | Owner backend | Renewing a member whose plan ended long ago adds the months to the **old** end date: the new end date is still in the past, yet the member is marked active and charged. (The app picks Rejoin after 30 days, but the owner can switch to Renew.) | test B-B5; `renew_member_page.dart:53` | High | Fixed 19 Dec (not committed) |
| B-B6 | Owner backend | An unknown notification `targetType` → 500 (model enum) in place of 400. Nothing is sent. | test B-B6: 500 | Low | Fixed 19 Dec (not committed) |
| B-B7 | Owner backend | Sending a notification writes member names and **FCM device tokens** to the server log. | test B-B7; `notificationRoutes.js` console.log | Medium (privacy) | Fixed 19 Dec (not committed) |
| B-B8 | Owner backend | A malformed `:id` → 500 on member / plan / payment / notification routes. | test B-B8 | Medium | Fixed 19 Dec (not committed) |
| B-B9 | Owner backend | Gym photo limit is 250 KB but the error says "exceeds 200 KB limit". | `gymProfileRoutes.js` create + update | Low | Fixed 19 Dec (not committed) |
| B-B10 | Owner backend | Page sizes are not capped on the owner lists (`?limit=100000`). | members / payments / notifications list routes | Low (load) | Fixed 19 Dec (not committed) |
| C-B1 | Member app | **Logout doesn't remove the login token.** Member logout clears the FCM token and SharedPreferences but not `SecureStorageService` (JWT + role). Splash reads that token, so reopening the app signs the member straight back in (the owner logout does clear it). | `lib/user/features/profile/presentation/pages/user_profile_page.dart:72-84` vs `lib/owner/.../profile_page.dart` (`SecureStorageService.clearAll()`); `lib/splash_screen.dart:47-48` | High | Fixed 19 Dec (not committed) |
| C-B2 | Member app | The FCM device token is printed to the device log (`print("FCM TOKEN => …")`, also in release builds). | `lib/user/api_service/fcm_api_service.dart:12`, `fcm_service.dart:32` | Medium (privacy) | Fixed 19 Dec (not committed) |
| C-B3 | Member app | Logout doesn't reset the notification and dashboard cubits. On a shared phone, the next member briefly sees the previous member's notifications / unread badge until the new list loads. | `user_notification_cubit.dart` (`_notifications` kept), member logout resets the profile cache only | Low | Fixed 19 Dec (not committed) |
| C-B4 | Member app | "Workout Split" and "Diet Plan" quick actions open sheets written as if the features exist ("Your gym trainer can assign workout splits…"); the features aren't built (`lib/user/features/workout/` and `diet/` are empty). | `user_home_page.dart:1077-1108` | Medium (product) | Fixed 19 Dec (not committed) |
| C-F1 | Member (missing) | A member can't see their own payment history or receipts: every `/payment` route is owner-only. | `routes/paymentRoutes.js` (filters on `owner: req.user.id`) | Feature gap | Later → trackers/pending/MEMBER_PAYMENT_HISTORY_TRACKER.md |

## 4. Log

- 19 Dec 2026: Tracker created from ritur0506's request (super admin → owner → member → UI). Phase A started.
- 19 Dec 2026: Phase A investigation + tests done; bugs A-B1…A-B16 logged (A-B6/A-B7 disproved). Fix plan proposed.
- 19 Dec 2026: Phase A fixes done (approved; text English only).
  - **Backend** (`routes/UserRoutes.js` + new `middleware/validateObjectId.js`):
    - register needs a configured, matching secret.
    - Login checks the password first; an unknown email gets the same 400 "Invalid credentials" as a wrong password. "Expired" and "blocked by admin" have separate messages. A member of a blocked gym is refused at login.
    - Expiry dates: invalid → 400; a past date → 400 on create and renew (update allows a past date but not an invalid one).
    - `router.param` → 400 for a malformed `:id` / `:ownerId`.
    - Search: digits only, min 3, deleted members skipped, max 100 results.
    - Page size capped at 100.
    - `tests/superAdmin.test.js`: the 12 bug tests are now plain tests, +5 new. Full suite **235/235**.
  - **Super admin app** (`zym_super_admin`):
    - Dashboard on real `/dashboard-stats` + `/recent-owners` (loading / error / retry; an owner-status bar card replaces "Chart Here").
    - Login and splash accept only `superadmin`.
    - Timeouts 60 s (dio + the login http call).
    - `ApiException` shows the server's message in place of "Exception: Exception: …".
    - Search sends the number as an encoded query parameter.
    - New Change Password page; Log out in the sidebar (A-B17, found while fixing).
    - `test/super_admin_fixes_test.dart` **8/8**; analyzer: no issues in the changed files.
  - Left as is: the user's own uncommitted `analysis_options.yaml`, `lib/api_end_point.dart`, and a `pubspec.lock` change (only Flutter test-package versions, there before these edits). The old `test/widget_test.dart` counter template fails as before.
  - Noted for Phase D: the super admin app is branded "FitLifeGM", while the owner/member app is "GymFlow".
- 19 Dec 2026: Backend Phase A fixes committed + pushed by ritur0506 (a2a5940). The super admin app fixes are not committed yet (the user wants the UI redone first). ritur0506 asked for a professional super admin UI with go_router (a laptop app) → step A.4 planned; dead buttons A-B18/A-B19 and hard-coded title A-B20 found.
- 19 Dec 2026: A.4 decisions: light theme, brand GymFlow, build directly (no mockup). Work started.
- 19 Dec 2026: A.4 built.
  - **Backend** (`routes/UserRoutes.js`):
    - `GET /users/all-owners` gets `?status=active|expiring|blocked|expired` and `?q=` (name / email / mobile, literal) and returns `memberCount` / `activeMemberCount` per owner (2 queries per page).
    - New `GET /users/owners/:id` (owner + gym + member counts).
    - +5 tests, **240/240**.
  - **Super admin web app, rebuilt** (light theme, GymFlow brand, go_router with path URLs):
    - `lib/app/`: theme, session, router (auth redirect + `from`), app shell (sidebar that collapses below 1100 px, top bar with account menu).
    - `lib/data/`: models, `AdminApi` + `HttpAdminApi` (60 s timeouts, 401 → signed out).
    - `lib/widgets/`: page header, panel, status pill, stat card, table + pager, empty / error / loading, confirm, toast.
    - `lib/features/`: login, dashboard (live KPIs, "Needs attention" with Renew, recently added), owners (tabs, search, paging, row actions; state in the URL), owner page (subscription, gym, member counts, members table, Edit / Renew / Block), owner form (create + **edit**, A-B18), renew dialog (+1/3/6/12 months or a date, A-B19), members search, change password.
    - Removed the old screens, models and services, and **17 unused packages** (scanner, firebase, tts…; −86 dependencies in all).
  - Tests: `test/admin_console_test.dart` **14/14** (route guard, IST dates, owner status, URL query, form rules, login / dashboard / owners / renew / log-out flows at 1440×900). They found and fixed two real layout bugs: the shell scrolled around the router's Navigator (pages overflowed during transitions), and the dashboard grid width went negative at the start of a transition. Analyzer: no issues. `flutter build web --release` OK.
  - The old `test/widget_test.dart` (counter template, now not compiling) was removed. `web/index.html` + `manifest.json` rebranded "GymFlow Admin".
  - **Hosting note:** path URLs need an SPA fallback (every unknown path → `index.html`) on whatever hosts the web build, or a refresh on `/owners/123` gives the host's 404.
  - Not touched: the user's own `analysis_options.yaml` and `lib/api_end_point.dart` (reused for the base URL).
- 19 Dec 2026: ritur0506: "On Members, I should be able to see all members of a particular gym." Before this, the Members page only searched by mobile; a gym's members showed only at the bottom of `/owners/:id`.
  - **Members page**, two modes, both in the URL:
    - **By gym**: an autocomplete over gym name, owner name, email and mobile → `/members?gym=OWNER_ID&page=N`. It shows a gym summary (name, owner, total / active / expired, "Change gym", "Open owner") and every member, paged (name, mobile, plan, joined, plan ends + time left, status).
    - **By mobile**: as before; a row now opens that member's gym.
  - **Backend:** owner search `?q=` also matches the gym name (one GymProfile lookup, at most 200). +1 test, **241/241**.
  - App tests **17/17** (+3: URL parsing, the gym members page + paging, the picker's suggestions). Analyzer: no issues.
- 19 Dec 2026: ritur0506: (1) "owners tabs are not showing accurate data"; (2) "a click on an owner/gym should show all its members (the old super admin had this)".
  - **(1) Cause:** the admin app talks to the live Render server, which still runs a2a5940. The new `?status=` / `?q=` filters, member counts and `GET /users/owners/:id` are in uncommitted backend code, so the live server ignores `?status=` and every tab shows all owners (member counts show 0 and the owner page fails there too). **Needs the backend commit + deploy.**
  - **Made the tabs exact as well:** every owner is now in exactly one tab, the same as its badge. Expired (ended, blocked or not) · Blocked (by the admin, still running) · Expiring (not blocked, ends within 7 IST days) · Active (not blocked, ends later or no end date). Before, Active also held Expiring owners and Blocked also held Expired ones.
  - `all-owners` returns `counts` per tab (same search); the tabs show them ("Expired  6"). `dashboard-stats` owner numbers now come from the same tab counts, so the dashboard and the tabs always agree.
  - **(2)** Confirmed: the old app's Owners list had a **View** button that opened that gym's members (`ZymMemberPage`, using the existing `GET /users/gym-members/:ownerId` from a6f4484). Now a **row click opens `/members?gym=ID`** (all of that gym's members); the row menu has "View members" and "Owner details".
  - Backend tests **243/243** (+2; the tab test was updated to the exclusive rule). App tests **18/18**. Analyzer: no issues.
- 19 Dec 2026: ritur0506 checked the new super admin console: "okay its good". Committed and pushed: backend e7a4483, super admin 2254ffc. Live check: `/api/users/owners/x` → 400 (the new backend is deployed). All `Fixed … (not committed)` rows are now committed. Phase A sign-off: ritur0506 / 19 Dec 2026 / "okay its good" (no phone or browser regression list run yet). Next: Phase B (owner panel).
- 19 Dec 2026: Phase B (owner panel) started (ritur0506: yes).
- 19 Dec 2026: Phase B investigation + tests done; bugs B-B1…B-B10 logged.
  - B-B6 is milder than it looked: the Notification enum stops the save, so nothing is sent; it's only a 500 in place of a 400.
  - Also found and fixed a **time-of-day flaky test**: `selfScan.test.js` "rotate" did a check-in on the real clock and failed after 22:00 IST (the gym-closed rule). It is now pinned to 10:00 IST. 277/277.
- 19 Dec 2026: Phase B fixes done (approved: all 10; B-B5 = count from today).
  - New `utils/memberStatus.js`: `expireLapsedMembers(ownerId)` (one indexed updateMany), `effectiveStatus(member)`, `pageParams` (max 100).
  - **B4:** the 4 copied status updates are replaced by the helper, which also runs on the Active list and the owner dashboard. Attendance (manual + self-scan) and the member dashboard use `effectiveStatus`, so an ended plan counts as expired at once, with no extra write.
  - **B1:** price ≥ 0, whole months ≥ 1. **B2:** a plan in use is only refused for a real price/duration change; price 0 can be set.
  - **B3:** search is literal, max 100. **B5:** renew counts from today when the old end + months is past.
  - **B6:** targetType checked (400); custom member ids checked.
  - **B7:** no member/token logs (errors still logged, message only).
  - **B8:** `router.param` id check on members / plans / payments / notifications.
  - **B9:** message says 250 KB. **B10:** page sizes capped.
  - Tests: `tests/ownerPanel.test.js` — the 11 bug tests are plain now, +7 new checks. Full suite **284/284**.
  - Two script slips were caught before commit: a `router.param` placed above its `require` (load error, found by the suite), and the `/send` error log removed together with the token logs (put back as `console.error` with the message only).
  - **B.3.2 (app):** no change needed. The app already shows the server's message, and plan edit now succeeds for renames.
- 19 Dec 2026: Phase C (member panel) started (ritur0506: yes).
- 19 Dec 2026: Phase C investigation done. Backend member APIs: 13 new tests, all pass. App: C-B1 (logout keeps the JWT → auto sign-in on reopen), C-B2 (token prints), C-B3 (cubits not reset), C-B4 (Workout/Diet sheets describe features that don't exist), C-F1 (no payment history for members).
- 19 Dec 2026: Phase C fixes done (approved).
  - **C-B1:** new `lib/user/member_logout.dart` (`MemberLogout.run`): push token on the server first (it needs the login), then SharedPreferences, then `SecureStorageService.clearAll()`. Offline still signs out.
  - **C-B3:** `UserDashboardCubit.reset()` + `UserNotificationCubit.reset()`, called on logout.
  - **C-B2:** the token prints are gone.
  - **C-B4:** Workout Split / Diet Plan cards say "Coming soon", and the sheets say so honestly.
  - **C-F1:** parked in `trackers/pending/MEMBER_PAYMENT_HISTORY_TRACKER.md`.
  - `test/member_logout_test.dart` **4/4** (logout clears the login, order, offline, cubit reset). With the other new app tests: **27/27**. Analyzer: no errors or warnings in `lib/user`.
- 19 Dec 2026: Coverage check (ritur0506: "are all owner and member features tested?"). Every owner/member API route was searched for in the test files: **45 of 46 routes had tests**. `GET /members/inactive-members` had none, so +3 tests were added (window, `?days=`, an ended plan isn't "inactive"): they pass, no bug. Full suite **300/300**.
  - **Not covered by automated tests** (needs the phone checks at the end):
    - the Flutter screens of the owner/member app (only a few widgets have tests);
    - photo uploads (gym, member);
    - the receipt PDF's content (only that it's a PDF);
    - real push delivery (FCM is mocked);
    - the owner-subscription cron;
    - `scripts/bulkImportMembers.js`.
- 19 Dec 2026: Phase D started: "ui from dashboard" (ritur0506). Starting with the owner dashboard.
- 19 Dec 2026: Phase D, owner dashboard: a screenshot harness was added (`test/screens/`, real Roboto + Material icons, phone size; runs only with SCREENSHOT_DIR) and the before-picture was taken. ritur0506 chose the **richer dashboard**: today (inside / check-ins / collected), members (active / ending in 7 days / expired / month money), needs attention, quick actions, recent check-ins, sent by the one dashboard API. Brand colour stays violet (it matches the app logo).

- 19 Dec 2026: Phase D, owner dashboard: **built** (waiting for a look on the phone + commit).
  - Backend `routes/ownerDashboardRoutes.js`: the one dashboard call now also sends `stats.expiringSoon`, `stats.todayCollection`, `stats.monthCollection` (IST day / month), `expiringMembers` (5 soonest, next 7 days) and `recentCheckIns` (5 latest today). +2 tests in `tests/ownerPanel.test.js`; full suite **302/302**.
  - App model `owner_dashboard_response.dart`: the new fields, plus `DashboardMember` / `DashboardCheckIn`. Old cached data without them still parses.
  - App page `owner_dashboard_page.dart` rebuilt:
    - greeting header; the profile avatar opens the Profile tab;
    - a violet Today card (inside now / check-ins / collected), which opens Attendance;
    - 2×2 member tiles: Active → Members tab; Ending in 7 days and Expired → the renewals page (it opens on the right tab via the new `initialTab`); Collected this month → Payments;
    - one quick-actions row (Add member, Add plan, Plans, Send notice);
    - plans ending soon with Renew; recent check-ins with a Manual badge and Inside / Left;
    - empty, error and no-gym states; no emoji; width capped at 720 for tablets.
  - Support: `DashboardScreen.switchTab()` and `ExpiredMemberDetails(initialTab:)`.
  - Tests: new `test/owner_dashboard_test.dart` **6/6**. It caught a title-row overflow with wide text, now fixed. After-screenshots taken. App suite: everything passes except the old template `test/widget_test.dart` (a counter test from the first commit, failing before this work).
- 20 Dec 2026: ritur0506 asked: "do 'collected this month' and 'today collected' work correctly?" Checked.
  - Backend: **correct**. It adds up `amount` by `paidDate` on IST day / IST month, the same as the Payments page APIs (`/api/payment/today-collection`, `/month-collection`). `req.user.id` is an ObjectId on both the fresh and the cached auth path, so the aggregate match works.
  - +4 tests in `tests/ownerPanel.test.js`:
    - exact 00:00 IST edges of the day and the month;
    - late night IST (UTC still the day before);
    - another owner's money never counts (the old "another gym" test had no payments);
    - a real renewal through the API shows up and equals the Payments page totals.
  - Full suite **306/306**.
  - Test note: `paymentModel` uses `default: Date.now`, which ignores jest fake timers, so that test uses the real clock.
  - Gap found in the app: after Renew / Add member / a payment from the dashboard, the numbers stayed old until pull-to-refresh.
    - Fixed: every page the dashboard opens reloads it on return (`refreshQuietly()`, which keeps the numbers on screen if the network fails).
    - +1 widget test; `test/owner_dashboard_test.dart` **7/7**.
- 20 Dec 2026: Phase D, owner **Members** tab rebuilt (ritur0506: "members page ui looks too basic"). Waiting for a look on the phone + commit.
  - Before: only 3 members fit on a screen (tall cards with a big "Call Member" button), a filter button that did nothing, no counts, no Add button, and the status came only from `memberStatus` (a plan that had ended could still say ACTIVE).
  - Now:
    - header with the member count and an **Add member** button;
    - search with a clear button (the tabs hide while searching, with "N results" and a no-match state);
    - a segmented All / Active / Not visiting control with server counts (`total` added to the three list states from `pagination.totalMembers`);
    - Not visiting explains its rule ("no check-in in the last N days") and shows the last visit;
    - compact rows: avatar, name, plan · when it ends (amber within 7 days, red with an Expired pill once ended), Call, WhatsApp and a menu (View profile, Edit member, Share receipt); about 7 rows per screen;
    - skeleton, empty states (with Add member when the gym has none), and an error state with Retry.
  - Bugs fixed:
    - **B-UI1:** while you add or edit a member, the list behind went blank. Those flows share `MemberCubit` (`AddMemberLoading` / `AddMemberSuccess`), which the list didn't draw.
    - **B-UI2:** a failed add or edit (e.g. "Mobile number already exists") replaced the whole list with the error text.
    - **B-UI3:** the receipt share error had Hinglish text, now English.
  - Tests: new `test/owner_members_page_test.dart` **10/10** (labels, counts, Not visiting, search, B-UI1/B-UI2, error Retry, empty gym). Screenshot test `test/screens/members_screen_test.dart`; the helper now also loads the Font Awesome icons. App suite: all pass except the old template `widget_test.dart`.
- 20 Dec 2026: Members row fix (ritur0506: "Ended 52 d... does not look good").
  - The end-date label is measured and always drawn whole; only a long plan name gets "...".
  - Older dates are shorter: "Ended 29 Oct" after 7 days, "Last visit 29 Oct" after 30 days; the year shows only if it is not this year.
  - +1 test (a long name, a long plan, ended 52 days ago, text size 1.3: nothing cut, no overflow). The members tests now use real Roboto widths. `test/owner_members_page_test.dart` **11/11**.
- 20 Dec 2026: Member row redesigned again (ritur0506: one-line "3... Ends 8 Mar 2027, Ongoi... Ended 15 Oct" is not professional). The row has two parts, and nothing is cut:
  - top: avatar, name, the plan on its own line (e.g. "Existing membership" for members added mid-plan), and the menu;
  - bottom strip: a coloured dot with one plain sentence ("Active till 3 Feb 2027", "Ends in 3 days", "Ends today", "Expired on 29 Oct"; on Not visiting: "Last check-in 9 days ago"), then round Call and WhatsApp buttons.
  - The separate Expired pill is gone (the red line says it). An ended date always wins over a stored status that lags.
  - `test/owner_members_page_test.dart` **11/11**; analyzer clean.
- 20 Dec 2026: Phase D, owner **Attendance** tab + the past-day page rebuilt (ritur0506: "make the attendance page UI good"). Waiting for a look on the phone + commit.
  - Before: a big purple header with 3 tile buttons; rows with tiny 8 px "Checked Out" text and only the first letter as the avatar; no pull-to-refresh or search; an error showed only a snackbar over "No data found"; the name came only from the login user, so a member without one showed blank.
  - Today tab:
    - header with today's date and a **Past days** button;
    - search by name or mobile;
    - All / Inside / Left with counts, using the new shared `lib/owner/widgets/segmented_tabs.dart` (the Members tab uses it too);
    - rows: avatar, name with Manual / Flagged, "In 6:05 AM · Out 7:20 AM", an Inside / Left / Auto out pill and how long ("1h 15m", live while inside); latest check-in first;
    - pull-to-refresh; empty states per tab; first-load error with Retry; a failed refresh keeps the list and shows a message.
  - Past-day page: the full date, "7 check-ins · 4 without check-out", Change date (reloads the same page), search, the same rows. On a past day an open visit says "No check-out", not Inside.
  - Shared row: `widgets/attendance_visit_tile.dart` (`AttendanceVisit` for all four API models).
  - Tests: new `test/owner_attendance_page_test.dart` **11/11**; screenshots in `test/screens/attendance_screen_test.dart`. Members tests still 11/11. Analyzer clean.
- 20 Dec 2026: **Photos switched off** (ritur0506: keep server and storage cost low; "comment the photo part so it is easy later").
  - Found:
    - photos were saved on the Render server disk, which is wiped on every deploy (the gym photo of 19 Dec already returned 404);
    - the links were saved as `http://` (no `trust proxy`), which Android release builds block;
    - the 85 test photos (8.9 MB) in `uploads/` are committed to git.
  - Backend:
    - new `middleware/formFields.js` reads the multipart text fields; a file gets 400 "Photo upload is not supported";
    - member and gym create/update use it (the old `upload.single` and photo code are commented, marked `PHOTO (disabled)`);
    - an edit clears an old photo link; the `/uploads` static route is commented; `uploads/*` is git-ignored.
    - +5 tests ("photos are switched off"); suite **310/310**.
  - App:
    - one switch, `lib/utils/photo_config.dart` (`kPhotosEnabled = false`, `showPhoto()`); every screen shows initials;
    - the photo pickers in Add/Edit member and Create/Update gym, sending the file in both cubits, `image_helper.dart`, the `image_picker` / `image_cropper` / `image` packages and the UCrop activity are all commented out;
    - new `test/photos_off_test.dart` **4/4**; all app tests pass (except the old template counter test).
  - Guide to turn photos back on: `PHOTOS.md` (in both repos).
  - Open:
    - deleting the files in `zym_backend/uploads/` (blocked for Claude; ritur0506 to do);
    - a folder-wide `dart format` by mistake reformatted files: the 9 formatting-only ones were restored; 5 changed files (create/update gym page, gym details, profile page, gym profile cubit) keep the new formatting, so their diffs are larger than the real change.
- 20 Dec 2026: Live DB photo cleanup (ritur0506: "yes"): new `zym_backend/scripts/clearPhotoLinks.js` (a dry run by default, `--apply` to write). Dry run: 1 gym link, 0 member links. Applied: cleared 1 of 1; a second dry run shows 0 left. No backup taken (dummy data, as agreed).
- 20 Dec 2026: Phase D, owner **Profile** tab rebuilt (ritur0506: "make the profile page UI better"). Waiting for a look on the phone + commit.
  - Owner card: initials avatar, name, "gym, city" (amber "Gym not set up yet" without a gym), email and mobile with icons.
  - GymFlow subscription card: "120 days left · till 19 Apr 2027", an Active / Ending soon / Ends today / Expired pill, and a WhatsApp button ("Ask about my subscription", or "Renew (early) on WhatsApp" within 7 days or after it ends). The WhatsApp messages are unchanged.
  - Menu in sections with subtitles:
    - GYM: Gym details, Check-in QR, Payments (was "Transaction Settings", which really opens the payments list);
    - ACCOUNT: Change password;
    - HELP: Help & support.
  - Log out now asks first (a dialog; Cancel keeps you logged in); the logout steps are unchanged.
  - Pull-to-refresh; error and setup notices restyled (same logic).
  - Checked: the owner app registers no push token, so logout has none to clear.
  - Tests: new `test/owner_profile_page_test.dart` **7/7**; screenshots in `test/screens/profile_screen_test.dart`. Analyzer clean; all app tests pass except the old template counter test.
- 20 Dec 2026: Phase D, **Gym details** + **Change password** rebuilt (ritur0506: "yes"). Waiting for a look on the phone + commit.
  - Bugs fixed in Gym details:
    - **B-UI4:** the page never loaded the gym itself; it only read whatever state the cubit was in, so while saving an edit or after creating the gym it wrongly showed "Complete Gym Setup". It now loads on open and keeps the last loaded gym.
    - **B-UI5:** a failed save swapped the details for "Connection Error". The gym now stays on screen.
    - After Edit it reloads.
  - Gym details layout:
    - a top card with initials, name, address and hours;
    - sections About (only with a description), Address, Opening hours, Owner; an empty field says "Not added";
    - "On GymFlow since …"; Edit in the app bar; pull-to-refresh; setup / error / loading states.
  - Change password:
    - same checks and API;
    - labelled fields with show / hide;
    - live rules (6+ characters, different from current, both match) that tick as you type;
    - Done on the keyboard submits.
  - Noted for backend hardening: a password change does not log out other devices (the 365-day tokens stay valid).
  - `PHOTOS.md` notes that Gym details no longer has photo code.
  - Tests: new `test/owner_gym_pages_test.dart` **8/8**; screenshots in `test/screens/gym_pages_screen_test.dart`. Analyzer clean; all app tests pass except the old template counter test.
- 20 Dec 2026: Phase D, **Payments** ("Transaction Settings") + **Edit gym** rebuilt (ritur0506). Waiting for a look on the phone + commit.
  - Payments bugs fixed:
    - **B-PAY1 (privacy):** logout's `clearTransaction()` only reset the state; the cached payments and totals stayed in memory and `fetchTransactionDetails()` reused them. A next owner on the same phone could see the previous owner's payments. It now clears everything.
    - **B-PAY2:** the page reused the cache, so new payments (e.g. a renewal) did not show until pull-to-refresh. It now shows the cache, then fetches the latest (`refreshQuietly()`, which keeps the list if that fails).
    - **B-PAY3:** amounts / totals were parsed as int, so a price with paise (499.5) would crash the list. They are now `num`, shown as "₹499.50".
    - **B-PAY4:** times showed in UTC (a 9:40 AM payment said 04:10 AM). They now show local time.
    - **B-PAY5:** raw values on screen ("new_membership", "UPI" in capitals). Now "New member", "Renewal", "Rejoin", and Cash / UPI / Bank.
  - Payments layout:
    - violet summary: collected today, this month (₹ Indian grouping), number of payments;
    - the list grouped by day (Today, Yesterday, "Thu, 17 Dec");
    - rows: initials, name, "Renewal · 1 Month · 9:40 AM", the amount and a mode pill;
    - tap a row for details (receipt no., paid on, type, plan, covers, paid by, transaction ID, notes) and **Share receipt** for that payment (the PDF API is called directly, so the Members page listener is not triggered);
    - the "Receipt ready" share sheet is now shared: `fee/presentation/widgets/receipt_share_sheet.dart` (the Members page uses it too);
    - empty, error with Retry, loading.
  - Edit gym bugs fixed:
    - **B-GYM1:** the page closed on *any* loaded profile, so a background reload could close it with a false "updated successfully". Now only its own save does.
    - **B-GYM2:** opened before the gym was loaded, the fields stayed empty (saving could wipe values). It now loads and fills.
    - **B-GYM3:** a failed save left the form in place but gave no way to see what was wrong; it now keeps the form and shows the server message.
  - Edit gym form:
    - sections Gym / Address / Opening hours with labels above the fields; Description is optional with a 300-character counter;
    - pincode: digits only, must be 6 digits;
    - the time pickers start from the saved time;
    - Save stays off until something changed ("No changes to save");
    - leaving with unsaved changes asks "Discard changes?".
  - Analyzer check fixed: earlier checks grepped for "warning •", but this analyzer prints "warning - ", so they could never match. A full run with the right filter found 0 errors and 2 warnings: my unused test import (fixed) and an old unused variable in `gym_profile_cubit.dart` (was already there). Unused imports in the Members page from moving the share sheet were removed.
  - Tests: new `test/owner_payments_and_edit_gym_test.dart` **15/15**; screenshots in `test/screens/payments_screen_test.dart` and `gym_pages_screen_test.dart`. All app tests pass except the old template counter test.
- 20 Dec 2026: Phase D, **Renewals** (Ending soon / Expired, from the dashboard "Ending in 7 days" card) + the **Renew / Rejoin** sheet rebuilt and checked (ritur0506). Waiting for a look on the phone + commit.
  - Bugs fixed:
    - **B-REN1 (wrong date shown):** the sheet always showed the new period from the old end date, but the server (B-B5, 19 Dec) counts from today when that would still end in the past (e.g. ended 52 days ago + 1 month). The preview now uses `renewalPeriod()`, the same rule as the server, and says why ("Added to the old end date" / "counted from today").
    - **B-REN2:** the sheet listed disabled plans, but the server only accepts active ones ("Plan not found"). Only active plans are shown now.
    - **B-REN3:** names came only from the login user, so a member without one showed blank. Own name / number first now.
    - **B-REN4 (privacy):** logout's `clearMemberShip()` kept both lists in memory, and `fetchAll()` falls back to them when offline, so a next owner could see them. They are now cleared.
    - Error messages lose the "Exception:" prefix.
  - Renewals page:
    - "Ending soon N / Expired N" tabs (shared SegmentedTabs) with a one-line explanation;
    - cards: initials, name, plan · mobile, a menu (Call, Delete member), a status line ("Ends today" / "Ends in 4 days" amber, "Expired on 29 Oct" red);
    - **Remind** (WhatsApp with a ready English message naming the gym and the date) and **Renew**;
    - pull-to-refresh, empty, error with Retry, loading.
  - Renew sheet:
    - Renew / Rejoin choice only for expired members (long gaps start on Rejoin, as before); active plans as radio cards with price; Cash / UPI / Bank;
    - "Active till …" preview; Confirm renewal / rejoin. On success it refreshes the lists and closes; on error it stays open with the message.
  - Checked: Rejoin is refused by the server for active members, so it is only offered on the Expired tab. Delete removes the member, attendance and login for good (payments stay). The Delete sheet itself was not redesigned.
  - Tests: new `test/owner_renewals_test.dart` **20/20** (date rule cases matching the backend tests, labels, reminder, logout, page, sheet: what is sent, success / error). Screenshots in `test/screens/renewals_screen_test.dart`. Analyzer: no new warnings; all app tests pass except the old template counter test.
- 20 Dec 2026: Phase D, **Plans** list + **Add / Edit plan** rebuilt (ritur0506: "go ahead"). Waiting for a look on the phone + commit.
  - Bugs fixed:
    - **B-PLAN1:** after saving, the form did `pushReplacement(PlanDetailsPage)`, so coming from the Plans list left two lists stacked (Back went to the old one). From Add member it added an extra screen. The form now just goes back, and the opener reloads.
    - **B-PLAN2:** the "Inactive" counter was always 0 (the API only returns active plans). Removed.
    - **B-PLAN3:** `price` / `durationInMonths` were parsed `as int?`, so a decimal from the server would crash every plan list. Now parsed from `num`.
    - **B-PLAN4:** the list (and its errors) only updated from the listener, so a load that finished before the page listened was missed. It now also reads the current state.
    - **B-PLAN5:** "Disable" did not explain itself. It is now "Stop offering" and the dialog says members keep their dates and it cannot be undone.
    - The form now warns in edit mode that a plan in use cannot change price or length (the server rule), and only its own save closes it.
  - Plans list:
    - "N active plans", shortest first;
    - cards: a month badge, name, "₹4,000 for 3 months", "₹1,333 / month" in green, description;
    - a menu (Edit plan, Stop offering); "Add plan" floating button; pull-to-refresh; empty (create the first plan), error with Retry, loading.
  - Plan form:
    - length chips (1/3/6/12 months) plus a 1–12 stepper; price (₹, digits only);
    - the name is suggested from the length (Quarterly, Annual…) if left empty; optional description (200 characters);
    - a live summary (with the per-month price); a simpler "Create this plan?" confirm step (kept from the old page on purpose);
    - server errors (same name / same length) stay on screen.
  - Note: the Add plan floating button shows a black ring only in test screenshots (shadows are drawn solid there).
  - Tests: new `test/owner_plans_test.dart` **13/13**; screenshots in `test/screens/plans_screen_test.dart`. Analyzer: no new warnings; all app tests pass except the old template counter test.
