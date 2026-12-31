# Implementation Plan

Task detail lives here; task status lives only in STATE.md.
Do tasks in order unless STATE.md says otherwise. A task is done only when its check passes.

## Phase 0: Setup
| ID | Task | Done when |
|---|---|---|
| P0.1 | Confirm stack; check Firebase pricing, especially photo storage | Decision logged |
| P0.2 | Create Flutter project, lint, test setup, folders (data, domain, ui) | App runs on an Android phone |
| P0.3 | Create Firebase project (Auth, Firestore, Storage) | App connects; no secrets beyond standard config in repo |

## Phase 1: Foundation
| ID | Task | Done when |
|---|---|---|
| P1.1 | Google sign-in, stays signed in | Both owners can log in |
| P1.2 | Security rules: two allowed accounts only | Rules test: third account cannot read or write |
| P1.3 | Data models and repositories from 01-data-model | Unit tests for serialization pass |
| P1.4 | Offline persistence and collision-free order numbers | Two offline phones sync with no duplicate numbers |

## Phase 2: Customers and measurements
| ID | Task | Done when |
|---|---|---|
| P2.1 | Customer add, edit, search, archive, duplicate warning | Duplicate phone shows existing customer |
| P2.2 | Profiles (family members) | Default profile created; more can be added |
| P2.3 | Measurement templates with defaults | Fields editable in Settings |
| P2.4 | Measurement form, versions, fraction buttons | Old version kept after re-measure |
| P2.5 | Photo capture, offline upload queue | Offline photo uploads after reconnect |

## Phase 3: Orders
| ID | Task | Done when |
|---|---|---|
| P3.1 | Garment list and prices | Owner can add, edit, deactivate |
| P3.2 | Order with multiple items, design details, photos, purchases | Saved and reopened intact |
| P3.3 | Measurement snapshot on item | Re-measuring leaves item unchanged |
| P3.4 | Item statuses; Pending and History logic | Order leaves Pending only when all items closed |
| P3.5 | To-buy list | Ticked purchases disappear |

## Phase 4: Scheduling
| ID | Task | Done when |
|---|---|---|
| P4.1 | Day's load on date picker, suit limit warning | Fifth suit warns, can still save |
| P4.2 | Calendar, holidays, reserved days | Note and warning shown |

## Phase 5: Billing
| ID | Task | Done when |
|---|---|---|
| P5.1 | Total and balance calculation | Examples in 04-acceptance-criteria pass as unit tests |
| P5.2 | Payments, refunds, void | Balance updates correctly |
| P5.3 | Receipt as image or PDF, share | Opens correctly in WhatsApp |

## Phase 6: Daily use
| ID | Task | Done when |
|---|---|---|
| P6.1 | Home: Today, Overdue, Pending | Yesterday's open item is under Overdue |
| P6.2 | Local reminders | Arrive with app closed and after phone restart |
| P6.3 | WhatsApp message templates | Placeholders filled; +91 numbers open correctly |

## Phase 7: Release
| ID | Task | Done when |
|---|---|---|
| P7.1 | Run all acceptance criteria on both phones | All pass |
| P7.2 | Data backup or export method | A restore has been tried |
| P7.3 | Signed build installed; short walkthrough for owners | Owners create a real order |
| P7.4 | One week alongside the notebook; fix issues | Owners agree to switch |