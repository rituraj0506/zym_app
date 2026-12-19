# Trackers

One tracker file per feature or task that is bigger than a quick fix: what was asked, the decisions
(who, when), the items with checkboxes, the tests and a dated log. Process: `lib/WORKING_WITH_CLAUDE.md`.

| Folder | What's in it | Moves out when |
|---|---|---|
| `working_on/` | Being built or tested now, or waiting on a test / deploy / an answer | All done and checked live → `completed/`; put on hold → `pending/` |
| `pending/` | Left for later: planned, not started, or parked with items open (and why) | Work starts → `working_on/` |
| `completed/` | Every item done, deployed and seen working; nothing open | Never: a follow-up gets a new tracker that links back |

Rules:
- A new tracker starts in `working_on/` (or `pending/` if it's only a plan).
- Move it the day its state changes, with `git mv`, and add a dated line to its log
  (`- 20 Nov 2026: completed, last item checked live`). Keep the file name the same.
- `completed/` means nothing is open. Leftover nice-to-haves go to a new tracker in `pending/`.
- Don't move a tracker another person or Claude session is writing right now.
- A feature that touches the backend (`zym_backend`) is tracked here, in the app repo, in one file.
