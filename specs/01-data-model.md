# Data Model

All records have id, createdAt, createdBy, updatedAt. Money is whole rupees. Dates use Asia/Kolkata.

| Entity | Fields (* = required) |
|---|---|
| Customer | name*, phone* (unique, warn on duplicate), whatsapp, address, notes, archived |
| Profile | customerId*, name* (self, daughter...). A default profile is created with the customer |
| Measurement | profileId*, templateId*, values {field: short text}, note, photos[], date*, sampleGarmentGiven |
| Template | name*, ordered field names (editable) |
| Garment | name*, default fresh price, default alteration price, templateIds[], countsAsSuit, active |
| Order | number*, customerId*, orderDate*, discount, extraCharges [{label, amount}] |
| Item | orderId*, garmentId*, profileId*, workType* (Fresh/Alteration), price*, deliveryDate*, status*, fabricNotes, defects, trims, embellishments, styleNotes, photos [{type: fabric/defect/inspo/drawing/notebook}], measurementSnapshot |
| Purchase | itemId*, name*, quantity (text), amountCharged, bought (yes/no) |
| Payment | orderId*, amount* (negative = refund), date*, mode* (Cash/UPI), voided |
| CalendarDay | date*, type* (Holiday/Reserved), note |
| MessageTemplate | type, text with {name} {item} {date} {balance} |
| Settings | dailySuitLimit (default 4), reminderTime (default 09:00) |

## Default templates
- Kameez: Length, Chest, Waist, Hip, Chak, Sleeve, Daman, Neck
- Bottom (pant/salwar): Length, Thigh, Mori, Elastic
- **[ASSUMED]** Blouse, lehenga and others: owner adds fields in Settings
