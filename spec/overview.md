# Boutique Manager: Overview

Android app for ONE tailoring boutique, replacing a paper notebook.
Read STATE.md first, then files 00 to 04. Items marked **[ASSUMED]** need the owner's confirmation; keep them easy to change.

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
- **[ASSUMED]** Flutter + Firebase (Auth, Firestore, Storage). Check current Firebase pricing for photo storage before starting.

## Build order
1. Login, data model, sync
2. Customers and measurements
3. Garment list, orders, items, photos
4. Delivery-date check, calendar days
5. Billing, payments, receipt
6. Home screen, reminders, WhatsApp