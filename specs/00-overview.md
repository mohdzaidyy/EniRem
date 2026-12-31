# EniRem — Boutique Manager: Overview

Android app for ONE tailoring boutique (**EniRem**), replacing a paper notebook.
Read STATE.md first, then your ticket and the files it lists. Items marked **[ASSUMED]** need the owner's confirmation; keep them easy to change.

## Users
Two owners, who take orders and sew. Both have identical, full access.

## Version 1 scope
Login, customers, measurements, orders and items, delivery-date check, holidays and reserved days,
garment and price list, billing and payments, status tracking, reminders, WhatsApp messages, history.

## Not in version 1
Worker accounts and roles, multiple shops, customer-facing app, automatic WhatsApp/SMS, online payments,
GST, profit reports, drawing pad, body/stitching measurement columns, named measurement variants,
ML overload prediction, fingerprint lock, bulk import of notebooks.

## Platform
- Android phone first, usable on tablet. UI in English.
- Works offline and syncs when online.
- **Confirmed:** Flutter + Firebase (Auth, Firestore on Spark free plan). Cloud Storage for Firebase requires the Blaze plan (free quota in `us-central1`/`us-west1`/`us-east1`), so for now no billing account is linked: photos stay on-device in a persistent upload queue until upgraded to Blaze (or another free host is chosen).

## Build order
See IMPLEMENTATION_PLAN.md.
