# Architecture

## Structure
    lib/
      app/        startup, routing, theme
      modules/    auth, customers, orders, scheduling, billing, photos, notifications
      ui/         shared components, then one folder per screen group
    test/         mirrors lib/

## Modules: few, deep, small interfaces
| Module | Owns | Interface (indicative) |
|---|---|---|
| auth | sign-in, allowed accounts | signIn, signOut, currentUser |
| customers | customers, profiles, templates, measurements | search, save, saveMeasurement, latest |
| orders | garments, orders, items, purchases, status | save, setStatus, pending, history, toBuy |
| scheduling | day load, calendar days | loadFor(date), mark(date) |
| billing | totals, payments | billFor(order), addPayment, void |
| photos | capture storage, upload queue | add, urlFor |
| notifications | reminders, message text | refresh, messageFor(item) |

## Rules
- UI calls module interfaces only; it never touches Firebase.
- Each module exports one public file; other files are private.
- Business rules live in modules and have unit tests. No business logic in widgets.
- Lint and tests pass before a ticket is closed.
