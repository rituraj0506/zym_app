# Market release: 10 points before launch

**Status:** Phase 1 in progress. Step 1.1 built and tested 27 Dec 2026 and pushed; live and phone checks open. Step 1.2 pushed 27 Dec; phone check open. Step 1.3 pushed 27 Dec; phone check open. Steps 1.4 and 1.4b pushed 27 Dec; phone check open, iOS never built. Step 1.5 pushed 27 Dec; phone check open. Step 1.6 pushed 27 Dec; phone check open. Step 2.1 pushed 27 Dec; phone check open. Step 2.2 pushed 27 Dec; phone check open. Step 2.3 pushed 27 Dec; phone check open. Step 3.1 pushed 27 Dec; phone check open. Step 3.2 pushed 27 Dec, live on Render and script applied; phone check open.
**Repos:** app `zym_app` (this repo) · backend `C:\Users\ritur\zym_backend` · super admin web `zym_super_admin`
**Process:** `lib/WORKING_WITH_CLAUDE.md`. Every step below runs the 10-step flow and ships with tests.
**Builds on:** `../working_on/FULL_FLOW_QA_TRACKER.md` (Phases A–C done, Phase D owner screens rebuilt 20 Dec).

## 1. The ask (5W + H)

| | |
|---|---|
| **What** | 10 points from ritur0506: voice on scan, plan lengths, existing members, a member moving between gyms, raw error messages, repeated notifications, better UI, exact expiry dates, a more engaging member app, and strict separation between gyms. |
| **Why** | Market release of the SaaS app. |
| **Where** | Owner and member app, backend, and the super admin app for expiry dates. |
| **When** | Before release. **Open:** target date. |
| **Who** | All owners and members. ritur0506 signs off each phase. |
| **How (done)** | Each phase's exit gate is met, all automated tests pass, and the flows are seen working on a real phone. |

## 2. Findings (read-only, 27 Dec 2026)

From reading the code. Nothing was run on a phone or against the live server.

| # | Point | Finding | Evidence |
|---|---|---|---|
| R1 | 5 | "Invalid token" is not caused by the sleeping server. The backend sends it only when the login token is expired or bad, and **tokens expire after 7 days**. The app never renews the token or sends the user to login, so Retry keeps failing. (The QA tracker's "365-day tokens" note doesn't match the code.) | backend `UserRoutes.js:381`, `authMiddleware.js`; app `dio_client.dart` lets every status < 500 through as a normal response |
| R2 | 5 | The sleeping server is a second, separate problem: the app gives up after **10 s**, but Render's free server takes 30–60 s to wake (the super admin app already uses 60 s). | `dio_client.dart:59,62` |
| R3 | 5 | "Exception: Exception: …" appears because services wrap an error twice and cubits show `e.toString()` as is. About 20 cubit places do this. | `active_member_api_service.dart:74,80`; `member_cubit.dart:78` |
| R4 | 6 | `FCMService.initialize()` is called from login, the member dashboard and the notifications page. **Each call adds one more listener**, and each listener shows its own banner with a new id, so one message shows 2–3+ times while the app is open. | `login_screen.dart:76`, `dashboard_container.dart:28`, `user_notifications_page.dart:52`, `fcm_service.dart`, `notification_service.dart` |
| R5 | 6 | Real double sends are also possible: a send that passes 10 s shows an error while the server may still finish it; the owner taps again and everyone gets it twice. The server has no duplicate check. | R2 + backend `notificationRoutes.js` `/send` |
| R6 | 8 | Dates are already right: owner and member expiry are both saved as 23:59:59 IST of the chosen day. Members are checked by date on every scan and list. | `utils/istDate.js` `istEndOfDay`; `utils/memberStatus.js` |
| R7 | 8 | Gap: a **logged-in owner** is stopped only when the midnight job sets `isBlocked`. Requests don't check the date. If the server sleeps at midnight, the job runs only at the next start. | `authMiddleware.js` reads only `role isBlocked`; `cron/ownerSubscriptionCron.js` |
| R8 | 8 | Gap: super admin **Edit owner** changes the date but not the block. A blocked owner given a future date stays blocked (Renew does unblock). | `UserRoutes.js` update-owner vs renew-owner-subscription |
| R9 | 3 | Imported members show as **Inactive** at once: the rule is "joined 7+ days ago and never visited". An "inactive" notification would reach all 100. | `memberRoutes.js` `/inactive-members`; `notificationRoutes.js` |
| R10 | 3 | An imported member's home screen counts absences from the 1st of the month, before the gym used the app. | `memberDashboardRoutes.js` attendance start day |
| R11 | 3 | The plan is guessed from joining → expiry. A member since 2023 matches no plan and gets the **shortest** one. | `memberRoutes.js` `guessPlanMonths` + fallback |
| R12 | 3 | If adding a member fails halfway, the cleanup itself crashes (`newUser` is declared inside `try`). The login stays behind, and trying again says "User already exists". | `memberRoutes.js` `/add` |
| R13 | 3 | Each member needs an email and a password, pre-filled **123456**. Login accepts email only, not the mobile number. 100 members = 100 long forms. The CSV import is a developer script, not in the app. | `add_member_page.dart:128`; `/login`; `scripts/bulkImportMembers.js` |
| R14 | 3 | Each imported member adds a ₹0 "New member" row to Payments. Collection totals stay right. | `memberRoutes.js` `/add`; `paymentRoutes.js` list |
| R15 | 4 | Mobile and email are unique across **all** gyms, so gym B gets "User already exists" and is stuck, unless gym A deletes the member. | `memberRoutes.js` `/add` |
| R16 | 4 | The import script does attach a known person to a second gym, but the rest of the backend picks one membership without an order, so the member could land in either gym. | `bulkImportMembers.js`; `authMiddleware.js` `Member.findOne` |
| R17 | 4 | Editing a member also rewrites the shared login's name, mobile and email. With two gyms, gym B could change gym A's member's login. | `memberRoutes.js` `/update/:id` |
| R18 | 2 | The new plan form (20 Dec) already has 1 / 3 / 6 / 12 month buttons **plus** a 1–12 stepper. Length and name are separate, so "Monthly" with 3 months is still possible. | `add_plan__page.dart` |
| R19 | 2 | Edit: price can't change once any member has the plan. A description can't be cleared. Only one active plan per length is allowed (no "3 months + cardio" next to "3 months"). | `planRoutes.js` |
| R20 | 2 | Disable works and leaves members' dates alone, but can't be undone, and nothing stops the owner from disabling the last plan (adding and renewing then stop). | `planRoutes.js` `/disable` |
| R21 | 1 | `flutter_tts` is installed but unused. The server already returns `voiceText` ("<name> check-in successful"). Android 11+ also needs a manifest entry. | `pubspec.yaml`; `attendanceRoutes.js`; `flutter_tts` README |
| R22 | 7 | The theme asks for the **Poppins** font, but it isn't in the app, so phones use their default font. Colours are typed by hand in 289 places outside the theme, and about 25 different text sizes are used. | `app_theme.dart:7`, `pubspec.yaml` |
| R23 | 10 | No leak found in the routes read: members, payments, attendance and plans all filter by the logged-in owner, and a scan checks the QR's gym against the member's gym. Tests cover many of these, but no single test covers **every** route. | `routes/*.js`, `tests/*` |

**Release blockers found on the way**

| # | Finding |
|---|---|
| X1 | App id is `com.example.zymmanagement` (Play Store refuses `com.example`) and release builds are signed with the debug key. The id can't change after publishing, and a new id needs a new Firebase app entry. |
| X2 | The Firebase private key is still in the backend git repo (F10 in the self-scan tracker), and so are 85 old uploaded images. |
| X3 | No "forgot password": the link is commented out and there is no API. |
| X4 | iPhone: notification setup has no iOS settings, and the package throws an error for that before the app opens. Not tried on a device. |
| X5 | The free server sleeps, and the free database (M0) has no backup to restore from. |

## 3. Phases and steps

Order: trust first, then daily use, then onboarding, then looks (so each member screen is built once), then release.

### Phase 1: Trust (points 5, 6, 8, 10)
**Exit gate:** no technical text on any screen; one send = one notification; expiry takes effect at midnight IST even if the server was asleep; the two-gym test passes for every route.

- [ ] **1.1 Login session** (code done 27 Dec, phone check open)**.** Token lasts 30 days and is renewed automatically while the app is used. A 401 in one shared place clears the login and opens the login page with "Please log in again". A password change signs out other phones.
  *Tests:* renewal; expired token → login page once, even with several requests in flight; old token refused after a password change.
- [ ] **1.2 Clean error messages** (code done 27 Dec, phone check open)**.** One `AppError` helper replaces the ad-hoc handling in all services and cubits: no internet, server starting, server problem, or the server's own message. Raw 500 texts from the backend are replaced too.
  *Tests:* each error type → its exact text; a check that no cubit shows a raw `e.toString()`.
- [ ] **1.3 Sleeping server** (code done 27 Dec, phone check open)**.** 60 s timeout, automatic retry for **reads only** (never for add, renew or send), saved data stays on screen, and "Connecting…" after a few seconds.
  *Tests:* slow server → cached data, no error; a POST is never repeated.
- [ ] **1.4 One notification** (code done 27 Dec, phone check open)**.** Listeners are set up once per app run and removed on logout. The banner id comes from the notification, so a repeat replaces it. Each send carries a request id, and the server ignores a second one.
  *Tests:* 3 × initialize → 1 banner; same request id twice → one push and one inbox row.
- [ ] **1.4b iOS kept ready (D6)** (settings added 27 Dec, never built on a Mac)**.** Add the missing iOS notification settings (X4), and add iOS settings with every new package from now on. Building and testing on iPhone still needs a Mac, an Apple Developer account and an Apple push key.
- [ ] **1.5 Exact expiry** (code done 27 Dec, phone check open)**.** Auth also checks the owner's subscription date. Edit owner with a future date lifts an **expiry** block but not a block by the admin (this needs a stored block reason).
  *Tests:* owner and member at 23:59 (works) and 00:00 IST (stopped) with the job off; edit vs admin block.
- [ ] **1.6 Gym separation** (code done 27 Dec, phone check open)**.** One table-driven test: gyms A and B with members, plans, payments, attendance and notifications. Every route is called with the other gym's token and ids. A new route without an entry fails the test. Any leak found is fixed here. Also on the phone: logout and session end don't clear every screen's memory (gym profile, plans, search, attendance, member fees; active / inactive members and the member's profile were fixed in 1.3), so another user on the same phone may briefly see the last one's data.
  Signed:

### Phase 2: Daily use (points 1, 2)
**Exit gate:** scan speaks on a real phone; plan add, edit, disable and enable work end to end.

- [ ] **2.1 Voice on scan** (code done 27 Dec, phone check open)**.** After a successful scan the member's phone says "Sarthak, check-in successful" / "check-out successful" (first name, Indian English). On/off switch in Profile. If the phone has no voice, the screen works as today.
  *Tests:* text for in / out, switch off, voice failure ignored. *Manual:* real phone, silent mode, long names.
- [ ] **2.2 Plan length (D3)** (code done 27 Dec, phone check open)**.** Adding a plan starts with a fixed choice: **Monthly / 3 Months / 6 Months / 1 Year**. No free length and no typed name: the name comes from the choice. One active plan per length, as today; a length already in use is shown as added. Add member, renew and rejoin list these same plans. Old plans with another length or name keep working for their members.
  *Tests:* each choice → right name and months; a used length can't be added twice; an old 2-month plan still shows and renews.
- [ ] **2.3 Plan edit and disable** (code done 27 Dec, phone check open)**.** Allow a price change for future sales (past payments keep their own amount); keep length locked once used. Allow clearing the description. Add a "Disabled" list with **Enable**, the member count per plan, and a warning before disabling the last plan.
  Enabling is refused while another active plan has the same length.
  *Tests:* old payments unchanged after a price change; disabled plan → existing members unaffected, not offered for add / renew; enable again.
  Signed:

### Phase 3: Onboarding (points 3, 4)
**Exit gate:** a file of 100 test members imports with correct plans and dates, none shows as inactive or absent for days before the import, and a member can move from gym A to gym B.

- [ ] **3.1 Fix today's flow** (code done 27 Dec, phone check open)**.** R9 and R10: count from the later of joining date and the date added to the app. R11: the owner picks the current plan, no guessing. R12: proper cleanup. R14: ₹0 import rows are left out of the Payments list.
  *Plan (27 Dec, approved by ritur0506):*
  - One shared "inactive" rule for the list and the notification: active, 7+ days since joining (or rejoining) **and** since being added to the app (`createdAt`, already stored), and no visit in 7 days. Found while planning: the notification has no joining check at all, so a member who joined today gets the "inactive" message too.
  - Member home: absences count from the later of joining day, the day added and the 1st of the month.
  - Adding an existing member: the owner must pick the current plan; the end date is still typed. No guess, and changing the end date later no longer changes the plan.
  - `/add`: if a later step fails, the new login and member are removed, so trying again works.
  - No ₹0 payment row for a new existing member; rows made earlier are hidden from Payments. A real sale of a ₹0 plan still shows.
  - No migration, no new package.
  *Tests:* added today with joining date 2023 → not inactive, no absences, then inactive after 7 days; a member who joined today gets no inactive message; plan required and kept after an end date change; failure at each step leaves nothing behind and a retry works; Payments list and totals.
- [ ] **3.2 Easy login** (code done 27 Dec, phone check open)**.** Log in with **mobile number or email**; email becomes optional. Each new member gets their own temporary password and sets a new one at first login. The owner shares the login on WhatsApp in one tap.
  *Plan (27 Dec, approved by ritur0506):*
  - **Login:** one field, "Mobile number or email", for owners and members. The older app and the super admin app keep sending `email`, which still works.
  - **Mobile numbers:** saved as 10 digits (+91, spaces and a leading 0 removed) and checked the same way, so one person can't be added twice in two spellings. If old data has one number on two logins, login by that number is refused with "use your email"; a read-only check lists them first.
  - **Wrong passwords:** at most 10 per account in 15 minutes, then a wait; there is no limit today, and mobile numbers are easy to guess. Counted per account, not per network, so a gym's shared Wi-Fi blocks nobody else.
  - **Email optional** for members (owners keep it). The unique index on `users.email` becomes "unique when present". Script with a dry run; running it on Atlas is approved separately. Until it has run, only one login without an email can exist.
  - **Temporary password:** the server makes 8 random digits per new member and shows them once, in the add answer. No password field and no 123456 in the form.
  - **First login:** the member sets a new password before anything opens. The login is kept on the phone only after that, so closing the app means logging in again.
  - **Share:** after adding, "Share login on WhatsApp" opens the member's chat with gym name, mobile number and temporary password; also Copy. Only opens WhatsApp, the owner presses send.
  - **Forgotten by a member:** "New temporary password" in the member's profile (own gym only); it signs out the member's phones. Owners' own "forgot password" stays in 5.3.
  - Existing logins and passwords keep working.
  *Tests:* login by mobile / email / +91 spelling; duplicate number in two spellings; limit and its end; two members without an email; first login; a reset by another gym's owner refused; index script on a copy with test data.
- [x] **3.3 Import from Excel / CSV, in the app.** Template → choose file → preview with an error per row → import. Needs name, mobile, plan and expiry; joining date and email are optional. Importing the same file twice adds nobody twice. The old script is retired.
  *Plan (27 Dec, approved by ritur0506):*
  - **File:** Excel (.xlsx) or CSV, up to 500 rows / 1 MB. The server reads it, so the rules live in one place.
  - **Template:** made by the server for this gym, with its own plans as a dropdown. Columns: Name, Mobile, Plan, End date; optional: Joining date, Email.
  - **Dates:** real Excel dates, or text read day first (15/03/2027, 15-3-27, 2027-03-15). Anything else is an error on that row, never a guess.
  - **Check first:** nothing is saved. Shows "92 ready, 3 already added, 5 with a problem", and the row number and reason for each problem: no name, wrong mobile, number twice in the file, number already has a login, unknown plan, wrong date, end before joining.
  - **Import:** only the ready rows, checked again, in one database transaction: all of them or none. Same rules as "existing member" (3.1): no payment row, not inactive, no absences.
  - **Same file again:** numbers already in this gym are skipped, so a lost answer or a second tap adds nobody twice.
  - **Logins:** an import makes no passwords (100 shown once would get lost). Imported members appear under "Login not shared"; "Share login" makes the temporary password then and opens WhatsApp, one member at a time. Sending to all at once needs WhatsApp's paid service.
  - Until 3.4 a number that already has a login at another gym is a problem row; the text doesn't name the gym.
  - New packages: `file_picker` (app), `exceljs` (backend); checked for known security problems before use. `scripts/bulkImportMembers.js` and its sample file are removed.
  *Tests:* 100 rows, bad dates, repeated numbers, failure halfway, same file twice.
- [x] **3.4 A member in two gyms.** One login, one membership **per gym**.
  - Gym B adds a known mobile number → a new membership on the same login. Gym A's records, payments and attendance stay with gym A.
  - Gym B sees only "This person already uses GymFlow. They keep their current password." It never sees the other gym's name or data.
  - The member app opens the active membership; if two are active, the member chooses, with a gym switcher in Profile.
  - Owners can edit their own gym's record, not the shared login (R17).
  - An owner's or super admin's number can't be added this way. If mobile and email belong to two different people, it is refused.
  *Plan (27 Dec, approved by ritur0506):*
  - **Found in the code:** adding a known number is refused today. The member's home, profile and login take "any" membership of the login, so with two the wrong gym could open. If gym A's subscription ends, the member is locked out of gym B too. Owner screens show the name, mobile and email of the shared login, so gym B would see what gym A typed.
  - **Adding:** the server first answers "This number already uses GymFlow" and saves nothing; the owner confirms, so a mistyped number doesn't add a stranger. The new membership has its own name, plan, dates and QR. The import shows such rows as ready, with a note. An owner's or super admin's number stays refused, and so does an email of another person.
  - **What an owner sees and edits** is their own gym's record. Email becomes part of it too.
  - **Main gym** (new rule, D8): the gym with the oldest membership whose GymFlow subscription is running. Only it can change the login itself: new temporary password, login mobile and email. Otherwise gym B could add any known number, make a new password and log in as gym A's member.
  - **Which gym opens:** the one chosen last, if its plan runs and the gym isn't paused; otherwise a running one. New field `User.currentMember`; old code ignores it. The older app keeps working with the gym the server picks.
  - **Scan:** the QR decides. A scan at gym B counts at gym B and makes it the current gym.
  - **App:** choice of gym after login when two are running, a switch in Profile. Switching empties the saved screens, as a logout does.
  - **Notifications:** the inbox shows the gym's name on each message. Leaving a gym removes its messages.
  - **Database:** one membership per login and gym, as a unique index. Look for doubles on Atlas first (read only, approved separately).
  *Tests:* move after expiry; both active; one gym paused; scan at each gym; delete in A leaves B working; a new password or edit by the second gym leaves the login alone; two adds at once; no name, email or gym of A in any answer to B; added to the 1.6 test.
  Signed:

### Phase 4: Look and member engagement (points 7, 9)
**Exit gate:** ritur0506 approves screenshots, then every screen on a real phone.

- [x] **4.1 Design direction.** 2–3 sample directions for two screens (owner home, member home) as pictures. ritur0506 picks one **before** any screen is changed. **Picked: A "Calm violet", with the milestone badges of C** (D9).
- [x] **4.2 Design system.** Colours, a real bundled font, 6–7 text sizes, spacing, and shared buttons, cards, fields and loading / empty / error states.
  - **Today:** 83 different colour codes written straight into the screens, 26 text sizes (8 to 34), 15 corner sizes. The theme asks for "Poppins", which isn't in the app, so phones show their own font. Several status colours are too pale to read as text on white (green 2.3:1, orange 1.8:1, grey hint 2.5:1; 4.5:1 is the target).
  - **Colours** (`app_colors.dart`): violet `#6A3DE8`, violet tint `#EFEAFD`, ink `#17132B`, muted `#625C78`, ground `#FBFAFE`, line `#E9E6F2`; green `#146C3E`, orange `#A85800`, red `#C02B2B` for text, each with a pale ground. Existing names stay, so screens that use them change by themselves. No gradients.
  - **Font:** Manrope (free licence, OFL), bundled in the app with its licence file, never downloaded on the phone. The rupee sign is checked in it.
  - **Text sizes, 7:** 44 big number, 28 number, 22 page title, 17 section, 15 body and buttons, 13 detail, 12 smallest.
  - **Corners, 3:** 12 fields and buttons, 18 cards, 22 main card. **Gaps:** 4, 8, 12, 16, 20, 24.
  - **Shared parts** (new `lib/widgets/`): main / soft / danger button with a waiting state, card, number tile, section title with "See all", status label, person's initials, list row, message bar (done / failed), confirm dialog, and loading / empty / error with "Try again".
  - **Applied in this step:** the theme and shared parts only. Screens pick up the new font and the named colours at once; their own colour codes, sizes and layout change in 4.3 and 4.4. Until then the app looks half new, so no build goes to a gym between 4.2 and the end of 4.4.
  - **Tests:** contrast of each text colour on its ground; every shared part with long text, at large phone text (1.3x) and on a narrow phone (320 wide); a waiting button can't be pressed twice; "Try again" calls back; the full existing suite. Before / after screenshots of the existing owner screens to find text cut off by the new font.
  - **Not in this step:** dark mode, new screens, backend, app icon.
  - **Rollback:** revert the app commit; no data or backend change.
- [x] **4.3 Owner screens** moved to it, 4–5 at a time, with before / after screenshots.
  - **Groups:** (1) owner home with the bottom bar, Members, Attendance (today and past day), Renewals, Payments; (2) Add member, member profile, import, share logins, renew, remove; (3) Plans, Add / Edit plan, gym details, edit and create gym; (4) Profile, change password, help, Send notice, gym QR, and the login, first password, paused and splash screens. Each group is planned, built and pushed on its own.
  - [x] **Group 1**
    - **Owner home:** gym name with the date above it; main card with the big "Inside the gym now", check-ins and money collected today beside it; four number tiles (active, this month, ending in orange, expired in red); Add member as the main action, then Plans and Send notice; Plans ending soon and Recent check-ins as list rows. "Add plan" leaves the home screen (it is on Plans). The profile picture stays top right; the bell of the picture is left out, as owners have no inbox.
    - **Bottom bar:** flat violet, "Dashboard" becomes "Home", the gym QR button stays in the middle.
    - **Members, Attendance, Renewals, Payments:** same content and actions, on the shared parts; status colours that can be read; flat violet money card; names and times no longer cut (a flagged visit's label moves under the name, a payment's time gets its own place).
    - **All five:** one look for loading, empty and "Try again" (three different ones today); messages with `showAppMessage`. The owner's own private copies of card, pill, initials and error view are removed.
    - **Not changed:** what a button does, what is loaded, search, tabs, receipts, WhatsApp texts, the backend.
    - **Tests:** the 45 screen tests of these pages keep passing (only texts changed on purpose are edited, and listed); new: each page at 320 wide and 1.3x text with long names and large amounts, no overflow; the bottom bar opens the right tab. Before / after screenshots of every state, plus the bottom bar.
    - **Rollback:** revert the app commit.
  - [x] **Group 2: Add / Edit member, member profile, import, share logins, renew, remove**
    - **Add member:** three cards in the order the owner works: who (name, mobile number), plan (new or existing member as two choices like Renew / Rejoin, plan, paid by or the dates), more details (email, age, Aadhaar; closed at first, all optional). "Save member" stays at the bottom of the screen. The missing plan or date is shown at its field, not only as a message.
    - **Edit member:** the same form; the locked plan says why ("The plan can be changed for 24 hours after adding. Use Renew after that.").
    - **Member profile:** initials, name, status and "Plan ends in 5 days" on top; Call, WhatsApp and Edit as buttons; then plan, contact, attendance and login. Aadhaar shows only its last 4 digits here; the full number is in Edit.
    - **Remove member:** says the member's name and what is deleted (the member and all attendance; payments stay); the red button waits while it works.
    - **Import, Share logins, the login sheet, Renew:** same steps and texts, on the shared parts.
    - **Shared parts added:** form field, date field, choice card, bottom sheet, detail row.
    - **Not changed:** what is sent to the server, the checks, who may change a plan, import rules, WhatsApp texts, the backend.
    - **Tests:** the existing tests of these screens keep passing (texts changed on purpose are listed); new: what Add and Edit send stays the same for a new member, an existing member and an edit, written against the old form first; each screen at 320 wide with 1.3x text and with the keyboard open; Aadhaar masked; the remove text. Before / after screenshots: there are none yet for five of these screens, so they are taken before the change.
    - **Rollback:** revert the app commit.
  - [x] **Group 3: Plans, Add / Edit plan, gym details, edit gym, create gym**
    - **Plans:** same list on the shared parts: name, price, price per month, active members; Edit and "Stop offering" as now; stopped plans under "Not offered" with "Offer again". "Add plan" stays in view at the bottom. Stopping the only plan still warns in red.
    - **Add / Edit plan:** the four lengths as choices, a length in use says "Added"; price, description, the summary and the question before saving stay. An error shows above the button, not over it.
    - **Gym details:** initials, name, address and hours on top, then About, Address, Opening hours, Owner as detail cards; "Edit" at the top.
    - **Edit gym and Create gym become one form** in three cards (gym, address, opening hours), with the button always in view. Today Create gym is an older, separate page.
    - **Create gym, found while planning:** it says "Tap image to upload your gym profile picture", but photos are off and nothing can be tapped: removed. It takes any pincode, while Edit gym wants 6 digits: Create will want 6 digits too. A missing time says so at its field.
    - **Not changed:** the plan lengths and rules, what a new price means, one gym per owner, which gym fields are needed, the backend.
    - **Tests:** what Create plan, Edit plan, Create gym and Edit gym send is written against the old pages first and must stay the same, except two things in Create gym: spaces around a text are cut off and the time is written as in Edit gym ("05:30 AM", today "5:30 AM"). Existing tests keep passing (changed texts listed); each page at 320 wide with 1.3x text and with the keyboard open. Before / after screenshots; Create gym has none yet, so it is taken before the change.
    - **Rollback:** revert the app commit.
  - [x] **Group 4: Profile, Change password, Help, Send notice, Check-in QR, login, first password, paused, splash**
    - **Profile:** same content on the shared parts: who and which gym, GymFlow subscription with its WhatsApp button, menu, log out. The log out question says "your email and password"; it will say "mobile number or email".
    - **Change password** (owner and member use the same page) **and first password:** one shared password field with show / hide. A mistake shows at its field; today Change password only shows a message at the bottom. The button stays in view.
    - **Help:** the page promises "24/7" and "Instant reply" in one place and "Mon - Sat (9:00 AM - 8:00 PM)" in another: only the hours stay. The answers describe old screens (a "PDF Receipt" icon with "tax" details, plans with a typed length, "Joining Date"): rewritten to match the app today. The version is compared with pubspec by a test, so it cannot go out of date.
    - **Send notice:** called "Send notice" everywhere (today "Announcements" on the page). **Found while planning:** one tap sends to every chosen member at once and cannot be taken back. It will ask first, showing the gym, who gets it, the title and the message. Missing title or message shows at the field. History says "Sent to N phones": the number is the phones it was sent to, not "delivered".
    - **Check-in QR:** called "Check-in QR" everywhere (today "Self Check-in" on the page). "New QR" warns in red, because printed copies stop working.
    - **Login:** same two fields; what is missing shows at its field, a wrong login above the button. Nothing about a forgotten password yet: that is 5.3. The sheet for an expired subscription and the paused page share one look and say "GymFlow support", not "Super Admin".
    - **Splash:** new look. It always waits 2 seconds today; it will wait about 1.
    - **Not changed:** what is sent to the server, who may log in, how a session ends or an account is paused, who gets a notice, the QR code and location rules, the backend.
    - **Tests:** what login, first password, Change password, Send notice and the QR settings send is written against the old pages first and must stay the same. New: nothing is sent before the question is answered, Cancel sends nothing, a double tap sends once, New QR asks. Existing tests keep passing (changed texts listed). Each page at 320 wide with 1.3x text, with the keyboard open where there are fields. Before / after screenshots; pages without one get it before the change.
    - **Rollback:** revert the app commit.
    - **Owner's decision (29 Dec 2026):** support details and "Forgot password" come in the last step (5.3). Until then the phone number, the email and "Mon - Sat, 9 AM - 8 PM" stay as they are.
- [x] **4.4 Member screens** rebuilt with the engagement features:
  - streak and "X days this month", with a weekly goal the member sets;
  - attendance calendar;
  - milestones (10 / 25 / 50 / 100 visits) with a small celebration after the scan;
  - "Plan ends in 5 days" card with "Message gym" on WhatsApp;
  - payment history and receipts (`MEMBER_PAYMENT_HISTORY_TRACKER.md`);
  - "Workout" and "Diet" hidden until they exist.
  - **Plan (29 Dec 2026), in three parts, each built, tested and approved on its own; the backend goes live first:**
  - [x] **Part 1: Backend** (new answers only; the app in use now keeps working)
    - **Visits:** `/member-dashboard/summary` also gives all visits, this week's visits, the weekly goal, weeks in a row, the last milestone and the gym's phone number (the owner's mobile, which every receipt already prints).
    - **Weekly goal:** `PUT /member-dashboard/weekly-goal` (1 to 7), kept with the membership together with the week it counts from. A new goal counts from this week, so past weeks don't change. 3 until the member chooses.
    - **Weeks in a row:** Monday to Sunday (IST), weeks in which the goal was reached. The running week adds when its goal is reached and never breaks the row before it is over. Weeks, not days: a rest day should not break it.
    - **Calendar:** `GET /member-dashboard/attendance?month=YYYY-MM`: the days of one month with check-in and check-out time.
    - **After a scan:** the check-in answer says how many visits it makes. If that count fails, the check-in still counts.
    - **Payments:** `GET /payment/my` and `GET /payment/my/receipt-pdf/:paymentId`: only payments of the member's current gym. The PDF is the owner's receipt, from the same code.
    - **Found while planning:** `/members/my-profile` sends the full Aadhaar number, and the app keeps it on the phone without showing it: no longer sent.
    - **Not changed:** the scan rules, check-out, reports, who may log in. No migration.
    - **Tests:** weeks at Sunday / Monday midnight IST, a goal raised and lowered, a new member, an imported member (visits start at 0), no visit at all; another member's and another gym's payment, receipt and calendar are refused; a member of two gyms gets the numbers of the current one; an owner is refused; wrong month and goal.
  - [x] **Part 2: Home, scan result, calendar, goal**
    - **Home,** top to bottom: greeting, gym and bell; one card with scan and today's status (not in yet, in since, done for today); this week "2 of 3 visits" with weeks in a row; plan card with days left; this month as a small calendar that opens the full one; milestones.
    - **"Plan ends in 5 days"** (from 7 days before, and after the end) with "Message gym", which opens WhatsApp to the gym with a ready text.
    - **After check-in:** "Visit 25" with a badge and a short animation at 10, 25, 50 and 100; otherwise the result as today. The voice stays as it is.
    - **Removed:** "Absent" and "Punctuality" (rest days counted as absent), "Workout" and "Diet" (don't exist yet), "Gym Reception" (it only showed the opening hours; they move to the profile).
    - **Found while planning:** the bell stops updating after Profile was opened, and Home loads again on every change of tab: both tabs stay alive. Checked out is not shown on Home today.
  - [x] **Part 3: Profile, payments, notifications, choose gym, bottom bar**
    - **Profile:** name and gym, membership (plan, from, until, days left), gym (address, hours, Message gym), Payments, scan voice, Change gym, Change password, log out with the same question as the owner.
    - **Payments:** date, plan, amount, mode, valid until; "Share receipt". None yet: says that payments made before the app are not listed.
    - **Notifications, choose gym, bottom bar, "close the app" question:** same content on the shared parts.
    - **After it:** colours and gradients of the old look are removed from the code; screenshots of all screens for approval.
  - **App tests (parts 2 and 3):** every page at 320 wide with 1.3x text and at 390, before / after screenshots, an answer of the old server (new fields missing) still shows Home, nothing of the last gym is left after changing gym, nothing left after logout.
  - **Rollback:** revert the app commit; the backend's new answers can stay.
  - **Decided (29 Dec 2026):** weeks in a row, not days; "Message gym" uses the owner's mobile.
- **Later release:** automatic reminders (expiry, "we miss you"), weight progress, workout and diet plans, referrals, leaderboard.
  Signed:

### Phase 5: Release
**Exit gate:** the store checklist in `WORKING_WITH_CLAUDE.md` is complete and the full flow passes on a real phone.

- [ ] **5.1** Final app id, release key (kept out of git), version number (X1).
- [ ] **5.2** New Firebase key kept on the server, old key revoked, old images removed from git (X2).
- [ ] **5.3** Forgot password (X3), and the support details: the owner sets up a mailbox and says which address to use (now support@gymflow.in in `SupportHelper`), and confirms the support hours. Last step, owner's decision of 29 Dec 2026.
- [ ] **5.4** Always-on server and a database plan with backups (X5): when about 20 demo gyms are ready to buy (D7). Until then: free server + step 1.3, and a regular database export once real gym data is in it.
- [ ] **5.5** Privacy policy, account deletion, store forms.
- [ ] **5.6** Phone checks for everything, including those still open in the other trackers.
  Signed:

## 4. Risks and rollback

| Change | Risk | Safety |
|---|---|---|
| 1.1 session, 1.5 expiry | Users logged out or blocked by mistake | Backend first, still accepts current tokens; one commit per step, so each can be reverted |
| 3.2 optional email | Index change on `users` | Dry run first; the old index can be rebuilt while no member without an email exists |
| 3.4 two gyms | Touches login, auth and every member route | Only after the 1.6 test exists; the current gym is stored as a new field old code ignores |
| 4.x UI | Something stops working while restyling | Looks only, existing tests must pass, small batches |

Backend is deployed before the app each time. Tests use the in-memory database, never Atlas.

## 5. Decisions (ritur0506, 27 Dec 2026)

| # | Question | Answer |
|---|---|---|
| D1 | Plan ending 31 Dec: does 31 Dec still count? | **Yes**, stops at midnight |
| D2 | Price change on a plan in use? | **Yes**, for future sales only |
| D3 | Several plans of the same length? | **No.** Fixed choices when adding a plan: Monthly / 3 Months / 6 Months / 1 Year; the same ones show in Add member |
| D4 | Member in two gyms: one login, one membership per gym? | **Yes** |
| D5 | Member login? | **Mobile number, if the change isn't big; otherwise email.** Claude's proposal: accept both (step 3.2) |
| D6 | First release on Android only? | **Yes**, but keep the iOS setup in the code ready |
| D7 | Paid server and database? | **Later**, when about 20 demo gyms are ready to buy |
| D8 | Member of two gyms who forgot the password: who can make a new one? | **Only the main gym** (the oldest membership whose GymFlow subscription is running) |
| D9 | Design direction | **A "Calm violet"**, with the milestone badges of C |

## 6. Log

- 27 Dec 2026: Plan written from ritur0506's 10 points after a read-only check of the app and backend. No code changed. Waiting for approval and D1–D7.
- 27 Dec 2026: ritur0506 answered D1–D3 and D5–D7. Steps 1.4b, 2.2, 2.3, 5.4 and 5.5 updated.
- 27 Dec 2026: D4 answered: yes. Phase 1 started; tracker moved to `working_on/`.
- 27 Dec 2026: Step 1.1 built.
  - **Backend** (new `utils/loginToken.js`; `authMiddleware.js`, `UserRoutes.js`, `userModel.js`, `authCacheHooks.js`): owner and member tokens last 30 days; a request with a token older than a day gets a new one in the `X-New-Token` header. Super admin stays at 7 days, not renewed. A password change raises `tokenVersion`, so all earlier tokens get 401. Existing tokens keep working; no migration.
  - **App** (new `lib/network/session.dart`, `lib/session_end.dart`; `dio_client.dart`, `main.dart`): saves the renewed token, only over the token the request used, so a late answer can't undo a logout. A 401 clears the phone and opens the login page once with "Please log in again".
  - **Tests:** `tests/loginSession.test.js` 12 (4 fail on the old code, as expected), backend **322/322**. `test/session_test.dart` 7; all app tests pass except the old template counter test. Analyzer: nothing new.
  - **Deploy order:** backend first. **Rollback:** revert the commit; tokens already given out still work, but phones signed out by a password change could use their old token again until it expires.
  - **Known:** after changing the password in the super admin web app, the next click asks for a new login (that app doesn't read the new header).
- 27 Dec 2026: Step 1.1 approved for commit + push by ritur0506 (backend 9840d36 first, then the app). Live check on Render and the phone check are open.
- 27 Dec 2026: Step 1.2 built.
  - **App:** new `lib/network/app_error.dart` (`AppError`, `errorText()`). `DioClient` turns every connection problem, 5xx and non-JSON page into one of four plain texts and drops the server's body; every cubit and page uses `errorText(e)`. 4xx texts from the server are kept.
  - **Backend:** new `middleware/hideServerErrors.js`: a 5xx answer gets a plain text, the real one goes to the server log (without the value of a duplicate key). Invalid JSON → 400 as JSON.
  - **Bugs fixed on the way:** a failed receipt download (404 / 401) was saved as a PDF; a failed notification history looked like an empty one; member lists were printed to the phone's log, also in release builds.
  - **Tests:** `test/app_error_test.dart`: 33 API calls × 5 failures + server texts kept + a check that no file shows a raw `e.toString()`. On the old code most of these fail. All app tests pass except the old template counter test. Backend **326/326** (4 new). Analyzer: nothing new.
  - **Rollback:** revert the commits; no data change. App and backend can be deployed in any order.
- 27 Dec 2026: Step 1.3 built (app only).
  - Timeouts: connect 20 s, answer 60 s (was 10 / 10). The app wakes the server as soon as it opens.
  - New `lib/network/retry.dart`: a GET (and login) is repeated up to 3 times while the host answers 502 / 503 / 504, and once when the network drops. An add, renewal, edit or send is **never** repeated; if its answer doesn't arrive, the user reads "Please check if it was saved before you try again."
  - New `lib/network/connection_status.dart`: a small bar, "Connecting to the server..." after 4 s, "Can't reach the server" when loading failed.
  - Saved or loaded data stays when a refresh fails: owner home, member home, All / Active / Inactive members. Fixed on the way: the member home kept loading forever after a failed refresh.
  - Login goes through `DioClient` like every other call.
  - Not changed: Attendance shows the error with Retry on a failed refresh (old "who is inside" data could mislead).
  - **Tests:** `test/sleeping_server_test.dart` 14; with the old cubits the owner home, member home and All members tests fail. All app tests pass except the old template counter test. Analyzer: nothing new.
  - **Rollback:** revert the app commit.
- 27 Dec 2026: Steps 1.4 and 1.4b built.
  - **App:** `FCMService` listens once per login and stops on logout / session end (session end also drops the device token, since the server can't be told). The banner id comes from the notification, so a repeat replaces it. Each send carries a `requestId`; the same text within 10 minutes of a send without an answer keeps its id, so a send is now safe to repeat.
  - **Backend:** `requestId` on Notification with a unique partial index per owner (built at the next start; old rows have none). The same id again → success, no second push or inbox row. If saving the inbox fails, the send is undone so a retry works. Push carries `notificationId`, an Android tag and an iOS collapse id.
  - **iOS:** notification settings (their absence stops the app at launch), foreground banners, permission macros in the Podfile, remote-notification mode, app name "GymFlow", encryption answer.
  - **iOS still to do on a Mac:** `pod install`; Xcode → Signing & Capabilities → Push Notifications (needs the paid Apple account); the Apple push key in Firebase; a first build.
  - **Tests:** backend **330/330** (4 new); on the old backend the "two at once" test fails, the other 3 guard behaviour that already worked or that the new id could break. App tests were not run against the old app code, `test/notification_once_test.dart` 7. All app tests pass except the old template counter test. Analyzer: nothing new.
  - **Deploy order:** backend first. An older app without `requestId` still works. **Rollback:** revert the commits; the index can stay.
  - **Found, for later:** one push call takes at most 500 devices, so a gym with more members with the app needs the send split into groups.
- 27 Dec 2026: Step 1.5 built.
  - **Backend:** new `utils/ownerAccess.js`. Every request (owner and their members) and the member login compare the owner's end date with the clock, so access stops at 00:00 IST after the last day without waiting for the nightly job. `User.blockReason` stores "expired" or "admin". Edit owner with a future date lifts an "expired" block only; Renew and Unblock work as before.
  - **App:** a refused request with `accountPaused` covers the app with the reason, Try again, Log out and (owner, ended subscription) Renew via WhatsApp. The login is kept, so nobody has to log in again after a renewal. Before, screens kept showing saved data without a reason.
  - **Member's own plan:** already exact; now pinned by a test (active with 0 days left at 23:59:59, expired at 00:00:00). The app stays open to an expired member.
  - **Owners blocked before this step** have no reason stored: an edit doesn't lift their block, Renew or Unblock does.
  - **Tests:** backend **342/342** (12 new; 7 fail on the old code). App: `test/account_pause_test.dart` 5; all pass except the old template counter test. Analyzer: nothing new.
  - **Deploy order:** backend first; older apps still get the same 403. **Rollback:** revert the commits; `blockReason` can stay in the database.
- 27 Dec 2026: Step 1.6 built.
  - **Backend test:** `tests/gymSeparation.test.js` calls all 58 routes as gym A's owner and as gym A's member, with gym B's ids where an id fits. Nothing of gym B may be in an answer, change in the database, or be linked from gym A's records. A route missing from its table fails the test.
  - **Is the test strict?** Each of the 69 owner filters in the gym routes was removed one by one in a throwaway copy: 67 removals fail the test. The other 2 can't leak: `/members/add` counting whether any plan exists, and `/members/update` finding a payment of a member already checked.
  - **Found:** no gym data leaked. One small fix: a custom notification stored the member ids as sent, so another gym's id could be saved (that member never got the message). Now only this gym's members are stored.
  - **App:** `lib/clear_screens.dart` empties all 16 app-wide screens' memory on every logout (7 were missed: gym profile, plans, search, today's attendance, attendance by date, member fees, send notification; the member's profile page was only half cleared). An answer that arrives after a logout is refused, so it can't be shown or saved for the next user.
  - **Tests:** backend **465/465** (123 new). App: `test/gym_data_on_phone_test.dart` 4; all pass except the old template counter test. `session_test.dart`: the late answer after a logout is now an error, on purpose. Analyzer: nothing new.
  - **Deploy order:** any. **Rollback:** revert the commits; no data change.
- 27 Dec 2026: Step 2.1 built (app only).
  - New `scan_voice.dart`: after a successful scan the phone says "<first name>, check-in successful" / "check-out successful" in Indian English, or in the phone's own voice without it. Music gets quieter meanwhile. An error in the voice never touches the scan.
  - Switch "Voice on scan" in the member's Profile, on at first. It is kept on the phone and goes back to on after a logout.
  - Android manifest: entry for the voice engine (needed on Android 11+). iOS needs no setting.
  - The voice uses the media volume, so on Android it also speaks in silent mode if the media volume is up.
  - Only the member's own scan speaks; a check-in marked by the owner by hand doesn't.
  - **Tests:** `test/scan_voice_test.dart` 9, with the real scan page. All pass except the old template counter test. Analyzer: nothing new.
  - **Rollback:** revert the app commit.
  - Android debug build passes with the new manifest entry (27 Dec).
  - **Found, for later (before release):** Flutter warns that Android Gradle Plugin 8.11.1 and Kotlin 2.2.20 will soon be unsupported (wants 9.0.1 / 2.3.20 or newer). Update them in a step of its own.
- 27 Dec 2026: Step 2.2 built.
  - **Backend:** a new plan must be 1, 3, 6 or 12 months; the server names it (Monthly / 3 Months / 6 Months / 1 Year) whatever name is sent. An unused plan moved to a new length follows the same rule. The plans list is sorted shortest first.
  - **App:** Add plan shows the four choices; a length already offered shows "Added". No typed name, no 1-12 stepper. Edit shows the length as fixed text and keeps the plan's own name. Add member shows "Monthly - price"; an older plan also shows its length, "Summer Offer (2 mo)".
  - **Older plans** (another length or name) stay listed and can be edited and renewed. If one has the same name as a new choice, the message says which plan to disable first.
  - **Not changed:** `scripts/bulkImportMembers.js` still creates plans of any length; it is replaced in Phase 3.
  - **Tests:** backend **476/476** (11 new, all fail on the old code). App: `owner_plans_test.dart` updated for the new form, 19; all pass except the old template counter test. Analyzer: nothing new.
  - **Deploy order:** backend first. The older app's form still works for these four lengths. **Rollback:** revert the commits; no data change.
- 27 Dec 2026: Step 2.3 built.
  - **Backend:** the price of a used plan can change; every payment keeps its own amount. The length is locked once a member or a past payment uses the plan (receipts show it). An empty description clears it. New `PUT /plans/enable/:planId`: refused, naming the other plan, while an active plan has the same length or name. `/allplan` also returns `disabledPlans` and a `memberCount` (active members) per plan; `data` is still the active plans only.
  - **App:** Plans shows the active members per plan and a "Not offered" list with "Offer again". Stopping the only plan warns first. The edit form says a new price counts from the next add or renewal. In the owner's member profile "Plan Price" is now "Plan price today", because it is not what the member paid.
  - **Tests:** backend **484/484**; 10 tests fail on the old code. Removing either owner filter in the new route makes a test fail. App: 3 new plan tests; all pass except the old template counter test. Analyzer: nothing new.
  - **Deploy order:** backend first; the older app keeps working. **Rollback:** revert the commits; no data change.
- 27 Dec 2026: ritur0506 put the phone checks of 1.1-2.3 off for later (still needed before release). Debug APK build passes with 2.3. Step 3.1 planned, no code.
- 27 Dec 2026: Step 3.1 built as planned.
  - **Backend:** `inactiveFilter` in `utils/memberStatus.js` is used by the Inactive list and the "inactive" message. `/add` needs a plan for an existing member, stores no payment for them and removes what it made if a later step fails. Payment lists hide the earlier 0 rows by their fixed note.
  - **Added to the plan:** the owner can correct an existing member's plan in Edit until the first renewal (the plan no longer follows the end date, so a wrong pick needs a way back). It changes neither the end date nor any payment.
  - **App:** the plan is picked for existing members too ("Current Plan"); the Members list and the profile show it. A plan no longer offered is shown by name and kept on save.
  - **Tests:** new `tests/existingMembers.test.js` 10, all fail on the old code; backend **494/494**. Older tests changed: existing members now send a plan (`istCalendarDates`, `gymSeparation`), and members with older visits get a matching "added" date (`ownerPanel`, `attendanceReadRoutes`). App: new `add_member_form_test.dart` 3; all pass except the old template counter test. Analyzer: nothing new.
  - **Deploy order:** backend first. With the older app, adding an existing member then says "Please select the member's current plan". **Rollback:** revert the commits; no data change.
  - `scripts/bulkImportMembers.js` still guesses the plan and stores 0 rows; it goes away in 3.3.
- 27 Dec 2026: Step 3.2 built as planned.
  - **Backend:** `utils/loginId.js` (10-digit mobile, clean email), `utils/loginLimit.js` (10 wrong tries per account in 15 minutes, in memory: a server restart clears it), `utils/temporaryPassword.js`, `User.mustChangePassword`, new `PUT /members/new-password/:id`. The login field is still called `email`, so older apps and the super admin app keep working. Super admin logs in by email only. One number on two old logins: the password decides which.
  - **App:** login by mobile or email; new `first_password_page.dart`; `share_login_sheet.dart` after adding a member and after "New temporary password" in the profile. The add form has no password, and the mobile number comes before the optional email.
  - **Script** `scripts/migrateLoginIds.js` (dry run by default): mobile numbers to 10 digits, the old email index out. **Not run on Atlas.** The new index is built by the server itself when the new code starts, beside the old one; no data changes by that. Until the script has run, a second member without an email gets an error.
  - **Tests:** new `tests/easyLogin.test.js` 26; backend **522/522**. They need the new files, so they weren't run on the old code. The script test found that empty emails can only be removed after the old index is gone; fixed. App: new `easy_login_test.dart` 6; all pass except the old template counter test. Analyzer: nothing new.
  - **Order:** backend, then the script (dry run, look, apply), then the app. **Rollback:** the app and backend commits can be reverted while no member without an email exists; after that such members need one first.
  - **For 3.4:** a new temporary password changes the shared login, so an owner must not make one for a member of two gyms without a rule for it. **For 5.4:** add the store link to the shared message.
- 27 Dec 2026: `migrateLoginIds.js` dry run on Atlas, right after the push: every number is 10 digits, no number on two logins, no empty email. Only the index has to be swapped (old one there, new one not yet: the new backend had not started). `--apply` waits for approval and for the new backend to be live.
- 27 Dec 2026: The new backend is live on Render (its login text and its index were seen). `migrateLoginIds.js --apply` run on Atlas with ritur0506's approval: `email_1` dropped, `email_unique_if_present` in place, no records changed. A dry run after it confirms this. Members without an email can now be added.
- 27 Dec 2026: Step 3.3 planned, no code.
- 27 Dec 2026: Backend packages updated, a commit of its own before 3.3.
  - `nodemailer` removed (no code used it), `mongoose` 9.13.6, `multer` 2.5.0, `npm audit fix`. In what runs on the server: 0 high or critical left, 7 moderate (`uuid` inside `firebase-admin`). Three critical ones remain in `mongodb-memory-server`, which only the tests use.
  - `tests/helpers/db.js`: the new MongoDB driver loads `os` in a way Jest refuses, so the tests hand it over. The real server connects without it.
  - **Tests:** backend **522/522** on the package update alone. **Rollback:** revert the commit, no data change.
- 27 Dec 2026: Step 3.3 built as planned.
  - **Backend:** `utils/memberImport.js` (template, reading, checking) and `routes/memberImportRoutes.js`: `GET /members/import/template`, `POST /members/import/check` (saves nothing), `POST /members/import` (reads and checks the same file again, adds the ready rows, all or none). Owner only, 1 MB, 500 rows. Excel (.xlsx) and CSV; dates are read day first. No payment is stored.
  - **Logins:** an imported member has no password until the owner taps "Share login" (`needsLogin` on Member). `/members/all` returns `loginNotShared` and takes `?needsLogin=true`.
  - **A number that already has a GymFlow login** (another gym, a removed member, an owner) is a problem row and is not imported; the text doesn't name the gym. Step 3.4 decides what happens to members of two gyms.
  - **App:** import button in Members, `import_members_page.dart`, `share_logins_page.dart`, a banner while logins wait. The check is repeated while the server wakes up, the import isn't.
  - **Packages:** app `file_picker` 11.0.3; backend `exceljs` 4.4.0 with newer `unzipper` and `uuid` set in `overrides`, because its own versions have known holes.
  - **Removed:** `scripts/bulkImportMembers.js` and its sample file.
  - **Tests:** backend **559/559** (new `tests/memberImport.test.js`, and the three routes in `gymSeparation`). They need the new files, so they weren't run on the old code; taking out any of the three owner filters makes a test fail (the gym one only after a test was added for it). On the real server code with a local database, 100 members took under a second. App: new `member_import_test.dart` 10; all pass except the old template counter test. Analyzer: nothing new. Android debug build passes with `file_picker`.
  - **Not checked:** the file window, sharing and saving on a real phone; the template in Excel and Google Sheets themselves; iOS.
  - **Deploy order:** backend first; the older app keeps working. **Rollback:** revert the commits; imported members stay and get a login with "New temporary password".
- 27 Dec 2026: 3.3 and the package update pushed (backend `53d56f9`, `744511b`; app `ad731f3`). The new backend is live on Render: the import route answers and refuses without a login. Not tried there with a real login, as it would add members to the real database.
- 27 Dec 2026: Step 3.4 planned, no code. D8 is open.
- 28 Dec 2026: Step 3.4 built as planned. D8 answered: only the main gym.
  - **Backend:** `utils/membership.js` (which gym opens, which gym may change the login, what an owner sees), `routes/myGymRoutes.js` (`GET /members/my-gyms`, `PUT /members/my-gyms/:id`), `User.currentMember`, `Member.email`. `/members/add` answers 409 with `knownLogin` until `confirmKnown` is sent. The login answer has `chooseGym`.
  - **App:** confirmation in Add member, note in the import, `choose_gym_page.dart` after the login and from Profile, the gym's name on each message.
  - **Known limits:** the main gym can still make a new password for a member who also trains elsewhere (someone must be able to). After a plan ends or a paused gym is renewed, the app may show the other gym for up to a minute. A push message doesn't name the gym, the inbox does. The super admin's member lists show the login's name, not each gym's.
  - **Tests:** backend **575/575**, new `tests/twoGyms.test.js` 12; 12 rules taken out one by one, each makes a test fail. Changed on purpose: a number of another gym is now a ready import row; the text for a number already in this gym. App: new `two_gyms_test.dart` 9; all pass except the old template counter test. Analyzer: nothing new.
  - **Not checked:** a real phone.
  - **Before the push:** look on Atlas for two memberships of one login in one gym; the new index `one_membership_per_gym` can't be built with them.
  - **Deploy order:** backend first. The older app can't add a known number (it shows the message) but keeps working. **Rollback:** fine until someone is in two gyms; after that the old code opens either gym.
- 28 Dec 2026: Atlas looked at before the push of 3.4 (read only, approved by ritur0506): 15 members, no login twice in one gym, so the new index can be built.
- 28 Dec 2026: 3.4 pushed (backend `9415f93`, app `4cd106b`). Atlas looked at after the push (read only, approved): the index `one_membership_per_gym` is there.
- 28 Dec 2026: Step 4.1: three directions drawn for owner home and member home, no app code changed. https://claude.ai/artifact/G5gRDisV7aZKwHUR1fqhHa (private). A "Calm violet", B "Scoreboard", C "Fresh green". ritur0506 picked A with C's badges.
- 28 Dec 2026: Step 4.2 planned, no code.
- 28 Dec 2026: Step 4.2 built as planned.
  - **App:** colours in `app_colors.dart`, 7 text sizes, corners and gaps in the new `app_text.dart`, the theme, Manrope in `asset/fonts/` (5 weights, about 490 KB, with its licence), shared parts in `lib/widgets/` (one import: `ui.dart`). No screen uses the shared parts yet; that is 4.3 and 4.4.
  - **Found with the before / after screenshots and corrected:** the Today card on owner home grew taller when an amount was wide; the date on Attendance, past day, was cut off (now "Fri, 18 Dec 2026"). The scanner's warning keeps a light orange, as it stands on the dark camera view.
  - **For 4.3:** on Attendance, past day, a flagged member's name is cut; in Payments the time is cut on long rows; the screens' own pale green and orange are still there.
  - **Tests:** new `design_system_test.dart` 18 and one for the Today card (fails on the old code); without its guard the double tap test fails. App 479 pass, only the old template counter test fails. Analyzer: nothing new.
  - **Changed on purpose:** the date text in `owner_attendance_page_test.dart`.
  - **Not checked:** a real phone, an Android build; member screens have no screenshots yet, so the new font wasn't looked at there.
- 28 Dec 2026: 4.2 pushed (app `4c416ed`). Step 4.3 split in four groups; group 1 planned, no code.
- 28 Dec 2026: Step 4.3, group 1 built as planned: owner home and bottom bar, Members, Attendance (today, past day), Renewals, Payments.
  - **App:** the five screens use `lib/widgets/`; new there: `app_page.dart` (page header, search box, small button), main card, tile grid, loading list. Their private copies are removed.
  - **Decided while building:** on Renewals the status is under the plan and "Remind" and "Renew" share a line of their own, the same on every card (next to the status they did not always fit). The payment mode is a grey label, as its colours had no meaning. "Retry" is now "Try again" on these screens; the others follow with their group. The exit question is "Exit the app?".
  - **Tests:** new `owner_screens_look_test.dart`: 15 states at 320 wide with 1.3x text and at 390, long names and large amounts; flagged name, payment time and tab names not cut; the bottom bar opens each tab, Back goes home and asks before closing.
  - **Changed on purpose in old tests:** "Retry" to "Try again" (5), the texts of the home card and header (3), initials of a one-word name (1).
  - **Not checked:** a real phone, an Android build. The other owner screens still have the old layout.
- 28 Dec 2026: 4.3 group 1 pushed (app `925d17b`). Group 2 planned, no code.
- 29 Dec 2026: Step 4.3, group 2 built as planned: Add / Edit member, member profile, import, share logins, login sheet, renew, remove.
  - **App:** new shared parts `app_form.dart` (text field, date field, choice cards), `app_sheet.dart`, `app_info.dart` (note, detail rows, action tile) and `BottomAction` in `app_page.dart`.
  - **Decided while building:** after a failed save the first mistake is scrolled into view, and a wrong email opens the closed part. "Please select a plan" and server errors of Renew and Remove are now on the sheet; before, they were behind it. The profile's top label says the status and the date in one ("Plan ends in 5 days", "Active till 15 Mar 2027").
  - **Found by the tests:** a message from the server covered the fixed "Save member" button; it now shows above it.
  - **Address removed** from Add member (owner's decision, 29 Dec 2026): what was typed there was never sent or saved, and the server has no field for it.
  - **Tests:** `member_form_payload_test.dart` 5, passed on the old form first and then unchanged on the new one (only how the test taps changed); `member_screens_look_test.dart` 45: ten states at 320 wide with 1.3x text, also with the keyboard open, and at 390; Aadhaar masked; remove text; messages. App 564 pass, only the old template counter test fails. Analyzer: nothing new.
  - **Changed on purpose in old tests:** "Save Member" / "Update Member" to "Save member" / "Save changes", "Payment Mode" to "Paid by", "Current Plan" to "Current plan", "Select Expiry Date" to "Select end date", the switch to "Already a member".
  - **Not checked:** a real phone, an Android build.
- 29 Dec 2026: 4.3 group 2 pushed (app `66e7b0e`), with the address field removed. Group 3 planned, no code.
- 29 Dec 2026: Step 4.3, group 3 built as planned: Plans, Add / Edit plan, gym details, edit gym, create gym.
  - **App:** Create gym and Edit gym share `profile/presentation/widgets/gym_form.dart`. New shared parts: a field that opens a choice (date, time), a locked field, "first mistake into view" for every form, a red warning in the question dialog.
  - **Decided while building:** Create gym is called "Set up your gym", as the button that opens it. Going back from it with something typed asks first, as Edit gym did. If the owner has a gym already, it says so and goes back.
  - **Tests:** `plan_and_gym_payload_test.dart` 4, passed on the old pages first; then only the opening time of Create gym changed ("5:30 AM" to "05:30 AM"), as planned. `plan_and_gym_screens_look_test.dart` 35: ten states at 320 wide with 1.3x text, also with the keyboard open, and at 390; Create gym's checks, no second gym. App 603 pass, only the old template counter test fails. Analyzer: 20, was 25.
  - **Changed on purpose in old tests:** "Retry" to "Try again" (2), "ABOUT" / "ADDRESS" to "About" / "Address".
  - **Not checked:** a real phone, an Android build.
- 29 Dec 2026: 4.3 group 3 pushed (app `bb1c6c2`). Group 4 planned, no code.
- 29 Dec 2026: Step 4.3, group 4 built as planned, without support details and "Forgot password" (moved to 5.3, owner's decision).
  - **App:** new shared parts: password field, choice chips, rows in a card, the GymFlow logo with its name (`widgets/brand.dart`). The version shown is in `utils/app_version.dart`; a test fails when it differs from pubspec.
  - **Found while building:** the history of notices showed the server's time (UTC, 5:30 hours early in India); it now shows the phone's time. The login page said "continue managing your gym" to members too. Change password now says that other phones are logged out.
  - **Tests:** `account_payload_test.dart` 8, passed on the old pages first; what is sent is the same. `account_screens_look_test.dart` 59: fifteen states at 320 wide with 1.3x text, also with the keyboard open, and at 390; a notice is asked about first, Go back sends nothing, a double tap sends once; the buttons named in Help exist in the app. App 670 pass, only the old template counter test fails. Analyzer: 13, was 20.
  - **Changed on purpose in old tests:** "Retry" to "Try again", "GYM" / "ACCOUNT" / "HELP" to "Gym" / "Account" / "Help", "Renew via WhatsApp" to "Renew on WhatsApp", the text of an ended subscription, the text for two different passwords.
  - **Not checked:** a real phone, an Android build.
- 29 Dec 2026: 4.3 group 4 pushed (app `3c87b8a`): 4.3 is complete. 4.4 planned in three parts, no code.
- 29 Dec 2026: Step 4.4, part 1 (backend) built as planned.
  - **Backend:** new `utils/visits.js` (weeks, goal, milestones) and `middleware/memberOnly.js`; two new routes in `memberDashboardRoutes.js`, two in `paymentRoutes.js`. The code of the receipt PDF moved into one function, used by owner and member. One new field, `weeklyGoals`, on the membership; no migration.
  - **Decided while building:** Home also gets this month's visit days and the server's day, so it needs no second request for the small calendar. The calendar says when a check-out was made by the server at night, so the app doesn't show it as the time the member left.
  - **Tests:** `memberVisits.test.js` 23, and the four new routes in the gym separation table. Suite: 606 tests, all pass.
  - **Changed on purpose in an old test:** a check-in makes one database query more (the count for the badge, answered from an index).
  - **Not checked:** the live server.
- 29 Dec 2026: 4.4 part 1 pushed (backend `758a7ac`), with the "UNISEX FITNESS GYM & HEALTH CENTER" line removed from every receipt (owner's decision).
  - **Live server checked** (29 Dec 2026, after the push): the new routes answer and ask for a login.
- 29 Dec 2026: Step 4.4, part 2 built as planned: member's Home, all visits, weekly goal, scan result.
  - **App:** Home rewritten (`user_home_page.dart`), new `visits_page.dart`, `month_calendar.dart`, `milestone_badge.dart`, `weekly_goal_sheet.dart`, `visits_api_service.dart`. `self_scan_button.dart` removed; its place is today's card.
  - **Decided while building:** a plan that ends (from 7 days before) moves up under today's card; "Message gym" needs the owner's mobile and is left out without it. Weeks in a row show from 2 on. A visit closed by the server at night shows only the time in. Yesterday's data saved on the phone is not shown as today's visit, and Home loads again when the app comes back on another day.
  - **Found while building and corrected:** a refresh replaced the whole Home with grey cards; it now stays until the new data comes. After Profile was opened, or another gym chosen, new messages no longer updated the bell.
  - **Tests:** new `member_home_look_test.dart` 54: twelve states at 320 wide with 1.3x text and at 390, an older server's answer, nothing left of the last gym. App 723 pass, only the old template counter test fails. Analyzer: 13, nothing new.
  - **Changed on purpose in old tests:** the test of the removed scan button is gone; the scan in `scan_voice_test.dart` moved to `screens/scan_helper.dart`.
  - **Not checked:** a real phone (camera, WhatsApp, the badge's animation), an Android build. Bottom bar, exit question, notifications and profile still have the old layout (part 3).
- 29 Dec 2026: 4.4 part 2 pushed (app `b3b93a1`).
- 29 Dec 2026: Step 4.4, part 3 built as planned: member's Profile, Payments with receipts, notifications, choose gym, bottom bar, exit question. 4.4 is built.
  - **App:** Profile and notifications rewritten; new `my_payments_page.dart`, `my_payments_api_service.dart` and `widgets/app_bottom_bar.dart` (now used by owner and member). The "Receipt ready" sheet uses the shared parts, for the owner too. `user_bottom_navbar.dart` and the old gradients and colours are removed.
  - **Found while building and corrected:** "Exit" removed the last page instead of closing the app; a member could not log out when Profile didn't load; the date of an older notification was the server's (UTC), a day early for messages sent after midnight in India; a failed refresh replaced the notifications with an error. An Aadhaar number saved on the phone by the old app goes away when Profile next loads.
  - **Decided while building:** "Last attendance" is no longer on Profile, as Home's calendar shows it.
  - **Tests:** new `member_account_look_test.dart` 31: nine states at 320 wide with 1.3x text and at 390, logout asks and forgets, Back and Exit, receipt asked for once. App 754 pass, only the old template counter test fails. Analyzer: 13, nothing new.
  - **Not checked:** a real phone (sharing a receipt, WhatsApp, Exit), an Android build. No gym should get a new build before that.
- 29 Dec 2026: 4.4 part 3 pushed (app `c421d82`). Release test APK built from it (53.5 MB, debug key, not for gyms). Phone checks listed in `PHONE_CHECKLIST.md`; none done yet.
