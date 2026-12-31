# STATE: read this first

Ledger for every agent or developer. Keep it short and true.

## Now
- **Stage:** not started; specs and tickets written, no code yet
- **Next ticket:** T01
- **In progress:** none
- **Blockers:** none

## Start of session
1. Read this file.
2. Read 00-overview.md, then your ticket in tickets/ and the files it lists. Pick the lowest unblocked ticket.
3. Check that the code matches this file (git log, run tests). If not, fix this file first.
4. Mark your ticket `[~]`.

## End of session (also after each finished ticket)
1. Update ticket marks and **Now**.
2. Add a session log entry, newest first.
3. Log new decisions. If behaviour changed, update the spec file too.
4. Commit code and this file together.

## Rules
- `[ ]` todo, `[~]` in progress, `[x]` done (check passed), `[!]` blocked (say why).
- Never mark `[x]` on untested work.
- Specs say what to build. Ask the owner before changing scope.

## Tickets
- [ ] T01 Scaffold project
- [ ] T02 Theme and shared components
- [ ] T03 Sign-in
- [ ] T04 Login screen
- [ ] T05 Customers data
- [ ] T06 Customer screens
- [ ] T07 Measurements data
- [ ] T08 Measurement screens
- [ ] T09 Photos data
- [ ] T10 Photo capture
- [ ] T11 Orders data
- [ ] T12 Garment and price settings
- [ ] T13 New and edit order
- [ ] T14 Order tracking screens
- [ ] T15 Scheduling data
- [ ] T16 Calendar and date warnings
- [ ] T17 Billing data
- [ ] T18 Billing and receipt screens
- [ ] T19 Reminders and message data
- [ ] T20 Reminder and WhatsApp screens
- [ ] T21 Release

## Open questions (owner to confirm)
| # | Question | Current assumption | Needed by |
|---|---|---|---|
| Q1 | Do only full suits count toward the limit of 4? | Yes | T15 |
| Q2 | Flutter + Firebase, including any cost? | Yes | T01 |
| Q3 | Same field edited offline on two phones? | Last sync wins | T03 |
| Q4 | Fields for blouse, lehenga and others? | Owner adds in Settings | T07 |
| Q5 | Amber theme and Inter font? | Yes | T02 |

## Decisions
| Date | Decision |
|---|---|
| 2026-12-31 | UI follows 05-ui-design; readability first. Tickets split backend and UI |
| 2026-12-31 | Version 1 scope and rules agreed; see 00 to 02 |

## Known issues
None.

## Session log
| Date | Tasks | What changed, what's left, gotchas |
|---|---|---|
| 2026-12-31 | Tickets and design | Added 05, 06, tickets T01 to T21. No code yet. |
| 2026-12-31 | Planning | Specs, plan and ledger created. No code yet. |
