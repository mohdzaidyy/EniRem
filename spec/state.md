# STATE: read this first

Ledger for every agent or developer. Keep it short and true.

## Now
- **Phase:** 0 (not started; specs written, no code yet)
- **Next task:** P0.1
- **In progress:** none
- **Blockers:** none

## Start of session
1. Read this file.
2. Read 00-overview.md, then the spec files relevant to your task, and IMPLEMENTATION_PLAN.md.
3. Check that the code matches this file (git log, run tests). If not, fix this file first.
4. Mark your task `[~]`.

## End of session (also after each finished task)
1. Update task marks and **Now**.
2. Add a session log entry, newest first.
3. Log new decisions. If behaviour changed, update the spec file too.
4. Commit code and this file together.

## Rules
- `[ ]` todo, `[~]` in progress, `[x]` done (check passed), `[!]` blocked (say why).
- Never mark `[x]` on untested work.
- Specs say what to build. Ask the owner before changing scope.

## Tasks

### Phase 0: Setup
- [ ] P0.1 Confirm stack; check Firebase pricing, especially photo storage
- [ ] P0.2 Create Flutter project, lint, test setup, folders (data, domain, ui)
- [ ] P0.3 Create Firebase project (Auth, Firestore, Storage)

### Phase 1: Foundation
- [ ] P1.1 Google sign-in, stays signed in
- [ ] P1.2 Security rules: two allowed accounts only
- [ ] P1.3 Data models and repositories from 01-data-model
- [ ] P1.4 Offline persistence and collision-free order numbers

### Phase 2: Customers and measurements
- [ ] P2.1 Customer add, edit, search, archive, duplicate warning
- [ ] P2.2 Profiles (family members)
- [ ] P2.3 Measurement templates with defaults
- [ ] P2.4 Measurement form, versions, fraction buttons
- [ ] P2.5 Photo capture, offline upload queue

### Phase 3: Orders
- [ ] P3.1 Garment list and prices
- [ ] P3.2 Order with multiple items, design details, photos, purchases
- [ ] P3.3 Measurement snapshot on item
- [ ] P3.4 Item statuses; Pending and History logic
- [ ] P3.5 To-buy list

### Phase 4: Scheduling
- [ ] P4.1 Day's load on date picker, suit limit warning
- [ ] P4.2 Calendar, holidays, reserved days

### Phase 5: Billing
- [ ] P5.1 Total and balance calculation
- [ ] P5.2 Payments, refunds, void
- [ ] P5.3 Receipt as image or PDF, share

### Phase 6: Daily use
- [ ] P6.1 Home: Today, Overdue, Pending
- [ ] P6.2 Local reminders
- [ ] P6.3 WhatsApp message templates

### Phase 7: Release
- [ ] P7.1 Run all acceptance criteria on both phones
- [ ] P7.2 Data backup or export method
- [ ] P7.3 Signed build installed; short walkthrough for owners
- [ ] P7.4 One week alongside the notebook; fix issues

## Open questions (owner to confirm)
| # | Question | Current assumption | Needed by |
|---|---|---|---|
| Q1 | Do only full suits count toward the limit of 4? | Yes | P4.1 |
| Q2 | Flutter + Firebase, including any cost? | Yes | P0.1 |
| Q3 | Same field edited offline on two phones? | Last sync wins | P1.4 |
| Q4 | Fields for blouse, lehenga and others? | Owner adds in Settings | P2.3 |

## Decisions
| Date | Decision |
|---|---|
| 2026-12-31 | Version 1 scope and rules agreed; see 00 to 02 |

## Known issues
None.

## Session log
| Date | Tasks | What changed, what's left, gotchas |
|---|---|---|
| 2026-12-31 | Planning | Specs, plan and ledger created. No code yet. |