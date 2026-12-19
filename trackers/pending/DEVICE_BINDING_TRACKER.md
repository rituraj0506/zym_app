# Device binding (one member account = one phone for self check-in)

**Status:** Pending (planned, not started). Moved out of `../working_on/SELF_SCAN_ATTENDANCE_TRACKER.md` (Phase 3) on 19 Dec 2026.
**Why parked (ritur0506, 19 Dec 2026):** a gym is not a school or college. Attendance isn't mandatory, so there is little reason for someone to mark another member present. Not needed for the market release; to be added in a later release.
**Repos:** app `zym_app` + backend `C:\Users\ritur\zym_backend`. **Process:** `lib/WORKING_WITH_CLAUDE.md`.

**Before starting:** check the self-scan code it builds on (`routes/attendanceRoutes.js` `/self-scan`, `self_scan_page.dart`) is still as described here.

## Plan
**Exit gate:** a member's login used on a second phone cannot mark attendance until the owner approves that phone; the first phone keeps working; the owner can approve or reset from the member's profile.

- **What it stops:** a member logs in on a friend's phone (or shares the login) and the friend checks in for them.
- **Where it applies:** only to self check-in. Login and the rest of the app work on any phone, so a member who changes phones can still see their plan and attendance. Manual marking by the owner is not affected.
- **How a phone is bound:** the **first** self check-in binds that phone (no extra step for members, and existing members bind on their next scan).
- **Device id:** Android `ANDROID_ID` / iOS `identifierForVendor` via `device_info_plus` (already a dependency). It is sent with each self-scan and stored **hashed** (SHA-256), with a readable model name for the owner (e.g. "Samsung SM-A515F").
- **Another phone scans:** the scan is refused with type `new-device` ("This account is linked to another phone. Ask the gym owner to approve this phone.") and a pending request is saved (latest one wins).
- **Owner:** the member's profile shows "Phone: <model>" or "Not linked yet". With a pending request it shows "New phone waiting: <model>" + **Approve** / **Reject**, plus **Reset phone** (the next scan binds again). A count of pending requests shows on the Self Check-in screen, with a list.
- **Known limits:** reinstalling on iPhone (all apps of the vendor) gives a new id, so the owner approves once. Someone who copies the device id can fake it; this raises the bar and doesn't stop a determined attacker (the geofence still applies).

- [ ] **3.1 Backend:** Member fields (`deviceHash`, `deviceName`, `deviceBoundAt`, `pendingDeviceHash`, `pendingDeviceName`, `pendingDeviceAt`). `/self-scan` checks the device (bind on first, refuse + pending on another). Owner APIs: list pending requests, approve, reject, reset (owner's own members only). Tests.
  Signed:
- [ ] **3.2 App, member:** send the device id + model with each self-scan, and show the `new-device` message. Tests for the id helper and the message.
  Signed:
- [ ] **3.3 App, owner:** phone status + Approve / Reject / Reset in the member profile sheet; pending count + list on the Self Check-in screen. Tests.
  Signed:

## Log

- 19 Dec 2026: Created as pending from the self-scan tracker's Phase 3 plan (decision: ritur0506, not needed for the first release).
