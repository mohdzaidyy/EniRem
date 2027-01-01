# EniRem

An Android app for a two-person tailoring boutique, replacing the paper notebook for customers,
measurements, orders, deliveries and payments.

> **Status:** in testing. Not yet verified on real phones, so keep the paper notebook alongside it.
> Current progress is in [specs/STATE.md](specs/STATE.md).

## Features

- Google sign-in, limited to the two owner accounts
- Customers, with separate measurement profiles for family members
- Measurement templates and dated history
- Orders with several items, each with its own status and delivery date
- Fabric, defect, trim and style notes, photos and purchases
- Delivery calendar with a daily suit limit, holidays and reserved days
- Billing with advances, payments, refunds and shareable receipts
- Reminders, WhatsApp messages, and backup and restore

## Tech stack

- Flutter (tested with 3.47.4), Android `compileSdk` 37
- Firebase Authentication and Cloud Firestore (free Spark plan), with offline support

## Getting started

You need Flutter, Android Studio with Android SDK 37, and an emulator or Android phone.

```bash
git clone https://github.com/mohdzaidyy/EniRem.git
cd EniRem
flutter pub get
flutter run
```

Sign in with an approved owner account. The emulator uses the real database, so test with made-up data.

To use your own Firebase project, run `flutterfire configure`, enable Google sign-in and Firestore,
add your SHA fingerprints, and change the allowed accounts in both the `auth` module and `firestore.rules`.

## Checks

```powershell
.\scripts\check.ps1     # Windows
```

```bash
./scripts/check.sh      # macOS or Linux
```

## Release build

```bash
flutter build apk --release
```

Signing uses `android/key.properties` and your keystore. Neither is committed, so back them up privately.
Without them the build is signed with the debug key. Register the release key's SHA-1 and SHA-256 in Firebase.

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

## Project structure

```
lib/app/       startup and theme
lib/modules/   business logic and data
lib/ui/        screens and shared components
test/          tests
specs/         requirements, design, tickets and progress
```

## Working on the project

Read [specs/STATE.md](specs/STATE.md) first. It lists the current task, known issues and how to hand over
between sessions. Update it when you finish.

## Known limitations

- Photos are not synced between phones and stay on the phone that took them.
- The app ID is still `com.example.enirem`.
