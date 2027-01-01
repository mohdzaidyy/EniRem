# STATE: read this first

Ledger for every agent or developer. Keep it short and true.

## Now
- **Stage:** T18 complete (Billing and receipt screens — payments, refunds, voiding, delivery balance warning, WhatsApp receipt sharing; 91/91 tests green)
- **Next ticket:** T19 (Reminders and message data)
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
- [x] T01 Scaffold project
- [x] T02 Theme and shared components
- [x] T03 Sign-in
- [x] T04 Login screen
- [x] T05 Customers data
- [x] T06 Customer screens
- [x] T07 Measurements data
- [x] T08 Measurement screens
- [x] T09 Photos data
- [x] T10 Photo capture
- [x] T11 Orders data
- [x] T12 Garment and price settings
- [x] T13 New and edit order
- [x] T14 Order tracking screens
- [x] T15 Scheduling data
- [x] T16 Calendar and date warnings
- [x] T17 Billing data
- [x] T18 Billing and receipt screens
- [ ] T19 Reminders and message data
- [ ] T20 Reminder and WhatsApp screens
- [ ] T21 Release

## Open questions (owner to confirm)
| # | Question | Decision | Status |
|---|---|---|---|
| Q1 | Do only full suits count toward the limit of 4? | Yes | Confirmed (2027-01-01) |
| Q2 | Flutter + Firebase, including any cost? | Stay free (Spark) for now, upgrade later. Auth + Firestore fit Spark; Firebase Storage requires Blaze (no card = local storage + queue until upgraded) | Confirmed with note (2027-01-01) |
| Q3 | Same field edited offline on two phones? | Last sync wins | Confirmed (2027-01-01) |
| Q4 | Fields for blouse, lehenga and others? | Owner adds in Settings | Confirmed (2027-01-01) |
| Q5 | Amber theme and Inter font? | Yes | Confirmed (2027-01-01) |

## Decisions
| Date | Decision |
|---|---|
| 2027-01-01 | Use **Cloudflare R2** (10 GB/month free, \$0 egress) via a Cloudflare Worker proxy (`R2WorkerPhotoObjectStore`, Firebase ID token auth, URL passed via `--dart-define=R2_WORKER_URL=...`) so no R2 secret keys ever ship in the APK or public repo. |
| 2027-01-01 | Firebase project `enirem-49c0a` (Spark free plan, Firestore native) linked with Google Auth. Two allowed owner accounts: `enirem.reema@gmail.com`, `enirem.uzair@gmail.com`. |
| 2027-01-01 | Boutique and app name is **EniRem**. Finish T02 first, then set up Firebase for T03. |
| 2027-01-01 | Owner confirmed Q1–Q5. Stay on free plan (Spark) with no billing account for now; Firebase Storage deferred until Blaze upgrade (`photos` module uses local storage + upload queue adapter). |
| 2026-12-31 | UI follows 05-ui-design; readability first. Tickets split backend and UI |
| 2026-12-31 | Version 1 scope and rules agreed; see 00 to 02 |

## Known issues
- **CI failing on `main`:** GitHub Actions fails at `Run flutter analyze` (exit code 1) with `Run flutter test` skipped on all 5 commits (checked runs `53035062990` and `53041455119`). Local `flutter analyze --fatal-infos --fatal-warnings` passes with 0 issues on Flutter 3.47.4 / Dart 3.13.3. Raw log needs to be pasted from the Actions UI (API returned 403 without admin auth).
- **T01 real-device check pending:** Verified on Android emulator (`emulator-5554`), not yet tested on a real Android phone.
- **Cross-phone photo sync:** Deferred on Spark free plan (no cloud copy until Blaze upgrade or alternate free object store). Decide before T09; keep paper notebook until then.
- **Decisions pending soon:** (1) Make GitHub repo private (currently public with both owner emails and Firebase config). (2) Rename Android app ID from `com.example.enirem` now before release.

## Session log
| Date | Tasks | What changed, what's left, gotchas |
|---|---|---|
| 2027-01-01 | T18 Billing and receipt screens | Added `url_launcher` and built `lib/ui/billing/` (`billing_ui.dart`, `billing_dialogs.dart`, `receipt_formatter.dart`) with payment/refund entry (`Cash`/`UPI`), receipt preview with Clipboard copy + WhatsApp sharing (`https://wa.me/...`). Updated `OrderDetailScreen` with live bill breakdown, payment history + voiding, and balance-due confirmation dialog on `Delivered`. Updated `CustomerDetailScreen` with live customer balance and tappable order list, and wired `BillingRepository` into `lib/app/app.dart`, `HomeScreen`, `HistoryScreen`, `CalendarScreen`, and `CustomersListScreen`. Added `test/ui/billing/billing_ui_test.dart` and updated `app_test.dart` & `login_screen_test.dart`. `scripts/check.ps1` passes (0 issues, 91/91 tests). Ready for T19 (Reminders and message data). |
| 2027-01-01 | T17 Billing data | Implemented `lib/modules/billing/` (`billing.dart`, `billing_models.dart`, `billing_rules.dart`, `in_memory_billing_repository.dart`, `firestore_billing_repository.dart`) with `Payment` (`Cash`/`UPI`, negative = refund, `voided`), `OrderBillSummary` (non-cancelled items + their purchases + extra charges - discount, balance, refund due), `computeCustomerBalance`, and non-blocking offline Firestore writes. Added `test/modules/billing/billing_test.dart`. `scripts/check.ps1` passes (0 issues, 89/89 tests). Ready for T18 (Billing and receipt screens). |
| 2027-01-01 | T16 Calendar and date warnings | Built `lib/ui/scheduling/calendar_screen.dart` & `scheduling_ui.dart` (month view with Holiday/Reserved/load indicators, selected-day load summary, Holiday/Reserved mark/clear dialog, deliveries list, and daily suit limit dialog). Updated `OrderItemEditorScreen` & `NewOrderScreen` to show day load, due items, 5th+ suit warning, and Holiday/Reserved note while allowing save (and blocking past dates for new items). Wired `CalendarScreen`, `SchedulingRepository`, and `Daily suit limit` setting into `lib/app/app.dart`, `home_screen.dart`, and `order_detail_screen.dart`. Added `test/ui/scheduling/calendar_and_date_warnings_test.dart` and updated `app_test.dart` & `login_screen_test.dart`. `scripts/check.ps1` passes (0 issues, 85/85 tests). Ready for T17 (Billing data). |
| 2027-01-01 | T15 Scheduling data | Implemented `lib/modules/scheduling/` (`scheduling.dart`, `scheduling_models.dart`, `scheduling_rules.dart`, `in_memory_scheduling_repository.dart`, `firestore_scheduling_repository.dart`). Computes day load (`orderCount`, `itemCount`, `suitCount` excluding `Cancelled` and non-suit/alteration items while keeping `Delivered` items counted), evaluates delivery dates (warns on 5th+ suit and Holiday/Reserved note while allowing save; rejects past dates for new items), and queues Firestore writes without blocking offline. Added `test/modules/scheduling/scheduling_test.dart`. `scripts/check.ps1` passes (0 issues, 82/82 tests). Ready for T16 (Calendar and date warnings UI). |
| 2027-01-01 | T14 Order tracking | Added `isItemDueToday`, `orderTotal`, `nearestOpenDeliveryDate`, `sortPendingOrdersNearestFirst`, `homeOrderBuckets` to `lib/modules/orders/src/order_rules.dart`, plus `watchOrder` & `watchToBuy` on `OrdersRepository` (Firestore watches `orders`, `items`, and `purchases`). Built `lib/ui/orders/` (`home_screen.dart`, `order_detail_screen.dart`, `to_buy_screen.dart`, `history_screen.dart`). Wired `HomeScreen` into Home tab and `To buy` + `History` into `More` tab in `lib/app/app.dart`. Added `test/ui/orders/order_tracking_test.dart` and `Home buckets & totals` unit tests in `orders_test.dart`; updated `app_test.dart` and `login_screen_test.dart`. `scripts/check.ps1` passes (0 issues, 78/78 tests). Ready for T15 (Scheduling data). |
| 2027-01-01 | T13 New/edit order | Implemented `lib/ui/orders/order_item_editor_screen.dart` and `lib/ui/orders/new_order_screen.dart` (exported via `orders_ui.dart`). Supports customer selection, multiple items with separate delivery dates, garment/work-type auto-pricing, profile picker, immutable measurement snapshot preview, design notes (`fabricNotes`, `defects`, `trims`, `embellishments`, `styleNotes`), item photos (`PhotoAttachmentsSection`), item-level purchases, extra charges, discount, live total, and full edit reopen. Wired Home **New order** FAB in `lib/app/app.dart`. Added `test/ui/orders/new_order_screen_test.dart`. `scripts/check.ps1` passes (0 issues, 76/76 tests). Ready for T14 (Order tracking screens). |
| 2027-01-01 | T12 Garments UI | Implemented `lib/ui/orders/garments_settings_screen.dart` (+ `orders_ui.dart`) with Active / Include inactive filter chips, Fresh/Alteration whole-rupee tabular pricing, linked measurement template chips, `Counts as suit` toggle, and deactivate/reactivate support. Wired `OrdersRepository` (defaulting to `FirestoreOrdersRepository`) and **Garments & prices** card on `More` tab in `lib/app/app.dart`. Added `test/ui/orders/garments_settings_test.dart` (verifies price edits never change existing orders) and updated `app_test.dart` / `login_screen_test.dart`. `scripts/check.ps1` passes (0 issues, 75/75 tests). Ready for T13 (New and edit order UI). |
| 2027-01-01 | T11 Orders data | Implemented `lib/modules/orders/` (`orders.dart`, `order_models.dart`, `order_rules.dart`, `in_memory_orders_repository.dart`, `firestore_orders_repository.dart`). Supports garments, orders, items, purchases, deep-copied immutable measurement snapshots, reversible item statuses (`Booked`/`Cutting`/`Stitching`/`Trial`/`Ready`/`Delivered`/`Cancelled`), Pending-until-all-closed rule, `To buy` list sorted by delivery date, and collision-free per-owner offline order numbers (`RM-0001`, `UZ-0001`). Offline-safe Firestore writes queued via `unawaited` + `onWriteError` (`hide Order` on `cloud_firestore` import). Added `test/modules/orders/orders_test.dart`. `scripts/check.ps1` passes (0 issues, 74/74 tests). Ready for T12 (Garment and price settings UI). |
| 2027-01-01 | T10 Photo capture | Added `image_picker`, `path_provider`, `lib/modules/photos/src/device_photos_repository.dart` (`createDevicePhotosRepository`, `kR2WorkerUrl`), and `AuthRepository.getIdToken()`. Built `lib/ui/photos/` (`photo_capture_models.dart`, `photo_viewer_screen.dart`, `photo_attachments_section.dart`, `photos_ui.dart`) with Camera/Gallery buttons, upload status chips (`Not yet uploaded` / `Uploading...` / `Uploaded`), retry action, and full-screen `InteractiveViewer`. Wired photos through `MeasurementFormScreen`, `MeasurementHistoryScreen`, `CustomerDetailScreen`, `CustomerFormScreen`, `CustomersListScreen`, and `BoutiqueApp`. Added `test/ui/photos/photo_capture_test.dart` and updated `app_test.dart` / `login_screen_test.dart`. `scripts/check.ps1` passes (0 issues, 69/69 tests). Ready for T11 (Orders data). |
| 2027-01-01 | T09 Photos data | Implemented `lib/modules/photos/` (`photos.dart`, `photo_models.dart`, `local_photo_storage.dart`, `r2_photo_object_store.dart`, `photo_upload_service.dart`). Added direct `http` dependency. Photos save locally first (`"Not yet uploaded"`), persist queue metadata in JSON across restarts, upload sequentially with `maxRetries` + `retryFailed()`, and target Cloudflare R2 via an authenticated Worker proxy (`PUT <baseUrl>/photos/<key>`). Added `test/modules/photos/photos_test.dart`. `scripts/check.ps1` passes (0 issues, 67/67 tests). Ready for T10 (Photo capture UI). |
| 2027-01-01 | T06 restored + wired | Restored `lib/ui/customers/` (`customers_list_screen.dart`, `customer_form_screen.dart`, `customer_detail_screen.dart`, `customers_ui.dart`) with direct **Measure** and **History** buttons on every profile card. Wired `CustomersListScreen` into `lib/app/app.dart`. Added `test/ui/customers/customers_ui_test.dart` and updated `app_test.dart` / `login_screen_test.dart`. Verified `scripts/check.ps1` (0 issues, 62/62 tests). Ready to commit & push, then move to T09 (Photos data). |
| 2027-01-01 | T08 Measurement UI | Implemented `lib/ui/measurements/` (`measurement_form_screen.dart`, `measurement_history_screen.dart`, `measurement_templates_screen.dart`, `measurements_ui.dart`). Form includes template chips, tabular-figure measurement inputs, quick `1/4` `1/2` `3/4` fraction buttons, sample garment toggle, note, and pinned offline save bar. History lists dated versions newest first with template filter and `"New version from this"`. Templates screen edits/adds templates (`More` tab → `Measurement templates`). Wired `measurementsRepository` into `lib/app/app.dart` and updated `app_test.dart` / `login_screen_test.dart`. Added `test/ui/measurements/measurements_ui_test.dart`. Verified `scripts/check.ps1` (0 issues, 59/59 tests). Note: discovered `lib/ui/customers/*` is absent from git history on this checkout, so marked T06 `[!]` until restored/rebuilt. |
| 2027-01-01 | T07 Measurements data | Added `measurement_models.dart`, `measurement_rules.dart`, `in_memory_measurements_repository.dart`, `firestore_measurements_repository.dart` to `lib/modules/customers/` (exported via `customers.dart`). Seeds default `Kameez` (8 fields) and `Bottom (pant/salwar)` (4 fields) templates. Saving a measurement always creates a new dated version and preserves free-text values (e.g. `"36 1/2"`, `"16/9"`) with no calculation. Firestore writes are queued without awaiting server confirmation (tested via `MeasurementsFirestoreAdapter` + never-completing Completers). Pinned CI Flutter version to `3.47.4` in `.github/workflows/ci.yml`. `scripts/check.ps1` passes (0 issues, 55/55 tests). Ready for T08 (Measurement screens). |
| 2027-01-01 | Audit fixes + T06 | Fixed offline write hang in `FirestoreCustomersRepository` (`setCustomerDoc`, `createCustomerWithDefaultProfile`, `setProfileDoc` now queued via `unawaited` + `onWriteError` instead of awaiting server ack; cache-first doc reads). Added `CustomersFirestoreAdapter` seam and `test/modules/customers/firestore_customers_repository_test.dart` (3/3 pass with never-completing Completers). Verified `firestore.rules` in Firebase Firestore Emulator (JDK 26, v1.23.0): both verified owners (case-insensitive) allowed; unverified owner, third Google account (`stranger@gmail.com`), and unauthenticated caller all denied (`PERMISSION_DENIED`). Checked GitHub Actions API: `Run flutter analyze` failed (exit code 1) on first and latest runs (`53035062990`, `53041455119`), `Run flutter test` skipped; raw log API returned 403. Completed T06 customer screens (`lib/ui/customers/*`, wired `Customers` tab in `app.dart`, `test/ui/customers/customers_ui_test.dart`, screenshots captured). Fixed `EniRemTextField` `mainAxisSize.min` and `_ProfileDialog` controller disposal. |
| 2027-01-01 | T05 Customers data | Implemented `lib/modules/customers/` (barrel `customers.dart`, `phone_utils.dart`, `customer_models.dart`, `customer_rules.dart`, `in_memory_customers_repository.dart`, `firestore_customers_repository.dart`). Pure-Dart models & shared rules; atomic Firestore `WriteBatch` creates customer + default `"Self"` profile offline under `customers/{id}/profiles/{profileId}`. Phone normalization handles spaces/dashes/`+91`/`0`, duplicate detection includes archived records, customers archive instead of delete. Added `test/modules/customers/customers_test.dart`. `scripts/check.ps1` passes (0 issues, 47/47 tests). Ready for T06 (Customer screens). |
| 2027-01-01 | T04 Login screen | Implemented `lib/ui/auth/login_screen.dart` (spacious warm ivory + edge-to-edge apricot glow, owner card, Google Sign-In pill CTA, clear refusal card for unauthorized accounts, calm error banner, quiet cancel, 2.0x text scale scrollable). Wired auth state gate and `More` tab account card with **Sign out** in `lib/app/app.dart` (injectable `AuthRepository`). Added `test/ui/auth/login_screen_test.dart` and updated `test/app/app_test.dart`. Verified `scripts/check.ps1` (0 issues, 40/40 tests), rebuilt APK, captured and polished `t04-login.png` on Android 17 emulator (moved glow outside `SafeArea`). Ready for T05 (Customers data). |
| 2027-01-01 | T03 Sign-in | Linked Firebase project `enirem-49c0a` via FlutterFire (`com.example.enirem`, app ID `1:74955243368:android:64b3f0847131623f40e0dd`). Added Android debug SHA-1/SHA-256 and refreshed `google-services.json` (with Web client type 3). Deployed `firestore.rules` restricting reads/writes to verified `enirem.reema@gmail.com` and `enirem.uzair@gmail.com`. Added `firebase_core`, `firebase_auth`, `cloud_firestore`, `google_sign_in` (v7.2.0). Implemented `lib/modules/auth/` (`auth.dart`, `allowed_owners.dart`, `auth_models.dart`, `firebase_auth_repository.dart`, `firebase_bootstrap.dart`) with unlimited Firestore offline persistence. Wired `initializeEniRemFirebase()` in `main.dart`. Added `test/modules/auth/auth_test.dart`. Verified `scripts/check.ps1` (0 issues, 35/35 tests) and `flutter build apk --debug`. Ready for T04 (Login screen). |
| 2027-01-01 | T02 Theme & UI | Renamed app to **EniRem** (`AndroidManifest.xml`, `00-overview.md`, `app.dart`). Bundled static `Inter` TTF weights (400–700) in `assets/fonts/`. Implemented `lib/app/theme.dart` tokens, `lib/ui/shared/*` (buttons, inputs, search, cards, dark card, order card, status/filter chips, segmented control, underline tabs, toggle row, toast banner/helper, empty state, responsive 640dp shell), and `lib/ui/preview/component_preview_screen.dart`. Fixed `EniRemContentWidth` `heightFactor: 1` inside bottom nav bar. Added WCAG AA contrast unit tests (17 pairs >= 4.5:1), typography/tabular-figure/reduced-motion tests, and 2.0x text scale + tablet max-width + component tests. `scripts/check.ps1` passes (0 lint issues, 29/29 tests). Verified screenshots on Android 17 emulator against `design-inspirations/`; polished `EniRemOrderCard` footer alignment. Next: set up Firebase for T03. |
| 2027-01-01 | T01 Scaffold | Scaffolded `lib/app`, 7 `lib/modules/*` barrel files, `lib/ui/shared`, mirrored `test/*`. Added strict `analysis_options.yaml`, `scripts/check.ps1`, `scripts/check.sh`, `.github/workflows/ci.yml`, `firebase.json`, `firestore.indexes.json`, deny-all `firestore.rules`. Updated Android label to `Boutique Manager`. Verified `scripts/check.ps1` (analyze 0 issues, 1/1 test), `flutter build apk --debug`, and install on `emulator-5554`. Pending: link real Firebase project & install Firebase/FlutterFire CLI before T03. |
| 2027-01-01 | Decisions Q1–Q5 | Recorded owner answers in STATE.md and updated 00, 01, 02, 05, T01. Checked Firebase Spark vs Blaze pricing for Storage and Firestore. Ready to start T01. |
| 2026-12-31 | Tickets and design | Added 05, 06, tickets T01 to T21. No code yet. |
| 2026-12-31 | Planning | Specs, plan and ledger created. No code yet. |
