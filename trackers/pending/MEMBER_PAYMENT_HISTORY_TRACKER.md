# Member payment history and receipts (C-F1)

**Status:** Pending (a feature for a later release). Found in Phase C of `../working_on/FULL_FLOW_QA_TRACKER.md` on 19 Dec 2026. ritur0506 decided: later, not now.
**Repos:** app `zym_app` (member side) + backend `C:\Users\ritur\zym_backend`. **Process:** `lib/WORKING_WITH_CLAUDE.md`.

## The ask (5W + H)

| | |
|---|---|
| **What** | A member sees their own payments (date, plan, amount, mode, validity) and can download each receipt as a PDF. |
| **Why** | Every `/payment` route is owner-only today, so a member has no record of what they paid. |
| **Where** | Backend: new member-only routes (e.g. `GET /payment/my`, `GET /payment/my/receipt-pdf/:paymentId`, filtered on the member's own membership). App: a "My Payments" screen from the member's profile or "My Membership". |
| **When** | A later release (not needed for the first one). |
| **Who** | Members of every gym. ritur0506 signs off. |
| **How (done)** | Member-only API with tests (a member can never see another member's payments), the screen, and a receipt download checked on a phone. |

## Steps (to plan when started)
- [ ] 1. API + tests (ownership via `req.user.memberId`).
- [ ] 2. Member app screen + receipt download.
- [ ] 3. Phone check.

## Log
- 19 Dec 2026: Created as pending (decision: later).
