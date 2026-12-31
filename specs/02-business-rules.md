# Business Rules

## Orders
- One order has one or more items; one item is one garment or set.
- Status: Booked > Cutting > Stitching > Trial (optional) > Ready > Delivered, or Cancelled.
  Staff may move status back to fix mistakes.
- An order is Pending while any item is not Delivered or Cancelled; otherwise it is in History.
- Customer supplies the fabric. Boutique purchases are recorded per item.

## Measurements
- Saving a changed measurement creates a new dated version; old versions are never overwritten.
- A new item copies the latest version. Later changes do not alter the item unless edited on the item.
- Values accept free text (e.g. "36 1/2", "16/9"). No calculations. Unit: inches.

## Delivery date
- On picking a date, show: number of orders, items and suits due that day, with the list.
- Suits = items due that day whose garment countsAsSuit, excluding Cancelled.
  Delivered items still count.
- If existing + new suits > dailySuitLimit, warn. Saving is allowed.
- Holiday or Reserved date: show the note and warn. Saving is allowed.
- A past date is rejected for new items.
- **[ASSUMED]** Only full suits count toward the limit; blouses, single pieces and alterations are listed but not counted.

## Billing
- Total = non-cancelled item prices + their purchase charges + extra charges - discount.
- Balance = total - non-voided payments. A negative balance shows as "Refund due".
- Advance is optional and is an ordinary payment.
- Cancellation charges are added as an extra charge.
- Changing the price list never changes existing orders.
- Payments are voided, not deleted.
- Delivery with a balance due is allowed after a warning.

## Reminders
- Daily at reminderTime: today's, tomorrow's and overdue items.
- 2 days before delivery: items still Booked or Cutting.
- Overdue = delivery date before today and not Delivered or Cancelled.
- Notifications are local. Refresh them after every change and sync.

## Messages
- "Send on WhatsApp" opens WhatsApp with the filled template. The user presses send.

## Access and sync
- Google sign-in, limited to two allowed accounts, enforced by server security rules. Stay signed in.
- All create and edit actions work offline. Queue photo uploads and retry; show "not yet uploaded".
- **[ASSUMED]** If both phones edit the same field offline, the last sync wins.
- **[ASSUMED]** Order numbers must not collide when two phones are offline (e.g. prefix per user).

## Deleting
- Customers with orders are archived. Orders are cancelled, not deleted.
