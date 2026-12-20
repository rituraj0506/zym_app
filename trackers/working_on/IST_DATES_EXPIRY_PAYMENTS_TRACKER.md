# IST dates in plan expiry, payments and notifications

**Status:** Code done, committed + live (9cf3061, 19 Dec 2026); migration applied on Atlas. Only the phone checks are left (with the end-of-development checks).
**Repo:** backend `C:\Users\ritur\zym_backend`
**Process:** `lib/WORKING_WITH_CLAUDE.md`

## The ask (5W + H)

| | |
|---|---|
| **What** | Joining dates, plan expiry, days-left, payment dates and notification dates are worked out in the server's timezone (`setHours`, `new Date(y, m, d)`, `toLocaleDateString`). Render runs in UTC. |
| **Why** | Example: an expiry set to `setHours(23, 59, 59, 999)` on a UTC server ends at **05:29:59 IST the next day**, so a plan "expiring 14 Dec" still works until early on the 15th. The "days left" figure and the expiry reminders can be off by one day for part of the day. |
| **Where** | See the list below. |
| **When** | Now: before the market release (decided 19 Dec 2026). |
| **Who** | All gyms and members. ritur0506 signs off. |
| **How (done)** | Every date is computed on IST days with `utils/istDate.js`. Tests on a UTC clock cover 00:00–05:30 IST and month ends. Existing `expiryDate` values are checked, and migrated if needed, with a dry run first. |

## Places (read-only list, 14 Dec 2026)

| File:line | What |
|---|---|
| `routes/memberRoutes.js:141, 145` | joining date `setHours(12,0,0,0)` (add member) |
| `routes/memberRoutes.js:169, 211` | expiry `setHours(23,59,59,999)` / `new Date(y, m, d, 23, 59, 59, 999)` (add member) |
| `routes/memberRoutes.js:247, 249` | expiry for a plan length (`setMonth`) |
| `routes/memberRoutes.js:558, 561, 605, 622` | status active/expired from today vs expiry (renew / update) |
| `routes/memberRoutes.js:857, 1327, 1470` | other day calculations (check each) |
| `routes/memberDashboardRoutes.js:175, 178` | `daysLeft` |
| `routes/paymentRoutes.js:208, 218, 294, 466` | payment / renewal dates |
| `routes/notificationRoutes.js:117, 131` | expiring-soon windows |
| `routes/UserRoutes.js:31` | owner subscription expiry (`normalizeSubscriptionExpiryDate`) |

## Findings (Step 2, read-only, 19 Dec 2026)

| # | Finding | Evidence | Effect |
|---|---|---|---|
| D1 | An expiry is saved as the end of the **server's** day (`setHours(23,59,59,999)` / `new Date(y,m,d,23,59,59,999)`). Render runs in UTC. | `memberRoutes.js:166,169,249,561,605,1326,1469`, `UserRoutes.js:27,31` | It ends at 05:29:59 IST the **next** day, so the plan works ~5.5 h too long. The app shows dates in phone time, so a plan ending 14 Jan **shows as 15 Jan**. |
| D2 | Atlas data (read-only): `members.expiryDate` 14/14, `users.subscriptionExpiryDate` 2/2 and `payments.endDate` 14/14 are all `23:59:59.999Z`. `joiningDate` and `payments.startDate` are all `12:00:00Z` (= 17:30 IST, the right day). `paidDate` holds real times. | scratchpad `readonly_dates_check.js` | Only the 3 end-of-day fields need a migration (30 records). Joining and start dates are already the right IST day. |
| D3 | With no joining date given, the joining date is "now" on the server day. | `memberRoutes.js:144-145` | A member added from 00:00 to 05:30 IST gets **yesterday** as the joining date. |
| D4 | Adding months with `setMonth` overflows. | `memberRoutes.js:246,557,1326,1469` | Joining 31 Jan + 1 month → expiry **3 Mar** (2 Mar in a leap year). |
| D5 | "Today" / "next 7 days" in member lists, notifications and the collection reports use server-day ranges. | `memberRoutes.js:680,857,1037,1139`, `notificationRoutes.js:61,117-158`, `paymentRoutes.js:208-310` | Lists and totals are off from 00:00 to 05:30 IST. |
| D6 | Receipt dates are printed without a timezone. | `paymentRoutes.js:464-471` | A payment made from 00:00 to 05:30 IST prints the previous day. |
| D7 | `daysLeft` is computed on server midnights. | `memberDashboardRoutes.js:172-180` | Off by one for part of the day. |
| D8 | The plan-month guess for existing members uses server-time month/day parts. | `memberRoutes.js:210-212` | Can pick a different plan length near midnight. |

## Plan (Step 3, approved 19 Dec 2026)

**One rule:** every date is an **IST calendar day**. The helpers below live in `utils/istDate.js`:

| Kind | Stored as | Helper |
|---|---|---|
| Expiry (member plan, owner subscription, payment end) | end of the IST day = `18:29:59.999Z` | `istEndOfDay(day)` |
| Joining / start | as today (`12:00Z` is the right IST day; new ones are saved at IST noon) | `istNoon(day)` |
| "Today" ranges | `istDayRange()` (already exists) | — |
| Months added | calendar months on IST days, clamped to the month end (31 Jan + 1 → 28/29 Feb) | `addMonthsToDay(day, n)` |
| Days left | the difference between IST days | `istDaysBetween(a, b)` |
| Receipt text | `toLocaleDateString("en-IN", { timeZone: "Asia/Kolkata" })` | `formatIstDate(date)` |

**Business rules kept as they are:**
- A plan of N months started on day X is valid through day X of the month N later, inclusive (14 Jan + 1 month = valid through 14 Feb).
- "Expired" = the expiry time has passed.

**Steps:**
- [x] 1. Tests of today's behaviour (UTC clock) for: add member (new / existing), update, renew, rejoin, expired / expiring lists, notifications, today and monthly collection, the receipt date helper, `daysLeft`. Known bugs D1, D3, D4, D6, D7 go in as `test.failing`.
- [x] 2. Helpers in `utils/istDate.js` + unit tests (month ends, leap years, the 00:00–05:30 IST window).
- [x] 3. Move each place in D1 and D3–D8 to the helpers; the `test.failing` tests become normal tests.
- [x] 4. Migration `scripts/migrateIstExpiry.js`: `23:59:59.999Z` → `18:29:59.999Z` on the same date, for the 3 fields. Dry run by default, safe to run twice, only touches that exact time of day. Tests. Run on Atlas after the code deploys.
- [x] 5. App: no code change is expected (it already shows dates in phone time; after the fix they match). Check the screens that show expiry and joining dates.
- [ ] 6. Phone checks: these go with the end-of-development checks (ritur0506's decision).

**Risk / rollback:** the backend change is one commit, so it can be reverted. The migration only shifts the 3 end-of-day fields by 5.5 h and can be reversed (the same script with `--revert`). The data is test data (ritur0506: no backup needed).

**Decision (ritur0506, 19 Dec):** plan approved; month end clamps: 31 Jan + 1 month → **28 Feb** (29 in a leap year).

## Log

- 14 Dec 2026: Created as pending, split out of the self-scan tracker (step 0.7). List of places made read-only.
- 19 Dec 2026: Moved from `pending/` to `working_on/`; work started.
- 19 Dec 2026: Read-only investigation (code + Atlas time-of-day check): findings D1–D8. Plan written, waiting for approval and the month-end decision.
- 19 Dec 2026: Built (steps 1–5).
  - **Tests first:** `tests/istCalendarDates.test.js` (21 route tests, UTC clock, mostly in the 00:00–05:30 IST window). Against the old code **16 failed**, each for the expected bug: `23:59:59Z` in place of `18:29:59Z`, 31 Jan → 3 Mar, rejoin expiry at mid-day, collections 0, days left 6 in place of 5, the owner subscription, the expiring-owner window. One test helper bug of mine was fixed (owner/member token mix-up).
  - **Helpers** (`utils/istDate.js`): `istEndOfDay`, `istNoon`, `addMonthsToDay` (clamped), `addDaysToDay`, `istSoonEnd`, `istDaysBetween`, `istMonthStartDay`, `parseCalendarDate` (rejects "2026-02-30" in place of rolling to 2 Mar), `formatIstDate`, `expiryDayOf` (reads both old `23:59:59.999Z` and new values, so the code works before and after the migration). Unit tests: 35.
  - **Fixed places:**
    - `memberRoutes.js` add (joining / custom expiry / plan guess / plan expiry), update (plan change, custom expiry), renew, rejoin, inactive list, expiring-soon list. The plan-month guess is shared as `guessPlanMonths`.
    - `memberDashboardRoutes.js` `daysLeft`.
    - `paymentRoutes.js`: today and month collection, receipt dates.
    - `notificationRoutes.js`: expiring-soon target.
    - `UserRoutes.js`: `normalizeSubscriptionExpiryDate`, expiring-soon owners, dashboard stats.
    - `scripts/bulkImportMembers.js` (IST dates on any machine).
    - "Expired = expiry < now" comparisons needed no change.
  - **Migration** `scripts/migrateIstExpiry.js` (+4 tests): dry run, `--apply`, `--revert`. It only touches values at exactly `23:59:59.999Z`. **Atlas dry run:** members.expiryDate 14, users.subscriptionExpiryDate 2, payments.endDate 14 (matches D2).
  - **App:** no change needed. A new expiry at `18:29:59.999Z` is the same date in UTC and in IST, so the app shows the right date whether a screen converts to local time or not. Joining dates (`12:00Z` old, `06:30Z` new) are also the same date in both.
  - **Order:** deploy the backend first, then run `--apply` (so the old code can't write new `23:59:59.999Z` values afterwards). Either order works for reading, thanks to `expiryDayOf`.
  - **Found, not in scope:** `/members/add` uses `newUser` in its `catch`, but it is declared with `let` inside the `try`, so any error there throws a ReferenceError and leaves a half-made user. Separate small fix.
- 19 Dec 2026: State check (read-only). App committed + pushed as `7359e2f`. Backend changes (19 Dec simplification + IST dates) are **not committed yet**. The live server still runs 2cd6813 (`/scan-qr` → 401). The IST expiry migration has not run (dry run 14/2/14), which is correct: it runs after the backend deploy.
- 19 Dec 2026: Backend committed + pushed by ritur0506 as 9cf3061 (20 files). Render deployed it: live `/scan-qr` now returns 404. The IST expiry migration (`--apply`) is next and waits for a yes.
- 19 Dec 2026: Migration applied on Atlas without a backup (ritur0506: dummy data). Modified: members.expiryDate 14, users.subscriptionExpiryDate 2, payments.endDate 14. Checked with a dry run afterwards: 0 left; all expiry and end dates are now 18:29:59.999Z.

