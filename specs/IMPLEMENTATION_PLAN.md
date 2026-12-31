# Implementation Plan

One file per ticket in tickets/. Status lives only in STATE.md.
Each feature is a vertical slice delivered as a pair: a backend ticket, then its UI ticket. They are never mixed.

| Ticket | Title | Type | Blocked by |
|---|---|---|---|
| T01 | Scaffold project | Scaffold | - |
| T02 | Theme and shared components | UI | T01 |
| T03 | Sign-in | Backend | T01 |
| T04 | Login screen | UI | T02, T03 |
| T05 | Customers data | Backend | T03 |
| T06 | Customer screens | UI | T04, T05 |
| T07 | Measurements data | Backend | T05 |
| T08 | Measurement screens | UI | T06, T07 |
| T09 | Photos data | Backend | T03 |
| T10 | Photo capture | UI | T08, T09 |
| T11 | Orders data | Backend | T07, T09 |
| T12 | Garment and price settings | UI | T06, T11 |
| T13 | New and edit order | UI | T10, T12 |
| T14 | Order tracking screens | UI | T13 |
| T15 | Scheduling data | Backend | T11 |
| T16 | Calendar and date warnings | UI | T13, T15 |
| T17 | Billing data | Backend | T11 |
| T18 | Billing and receipt screens | UI | T14, T17 |
| T19 | Reminders and message data | Backend | T17 |
| T20 | Reminder and WhatsApp screens | UI | T18, T19 |
| T21 | Release | Release | T16, T20 |
