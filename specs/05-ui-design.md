# UI Design

References are in design-inspirations/. Take their look, never their text, brands or sign-in options.
**Priority: clear, easily readable text.** If style and readability conflict, readability wins.

## Language
Warm, calm, rounded. Amber and ivory from 01; pill controls from 02; large soft cards and
dark pill from 03; spacious login from 04.

## Colors
| Token | Hex | Use |
|---|---|---|
| bg | #F7F2EC | screen background |
| surface | #FFFDFA | cards, inputs, sheets |
| ink | #232323 | all main text, dark cards |
| inkMuted | #55504B | secondary text |
| primary | #A8420F | primary button (white text), active tab |
| apricot | #F6B275 | decoration and highlights, never text |
| line | #D8CFC5 | card borders, dividers |
| control | #857B70 | input and toggle borders |
| success | #2E6B3A | Ready, Delivered, paid |
| warning | #8A5300 | due soon, day full, reserved |
| danger | #B3261E | overdue, errors |

## Typography
One family, bundled in the app: **[ASSUMED]** Inter. Follow the phone's text size setting.
- Screen title 26 bold; section title 20 semibold; body and inputs 17; secondary 15.
- Measurement values and money: 22 semibold, tabular figures.
- Nothing below 14. No thin weights, wide letter spacing or all-caps sentences.

## Layout
- 8-point spacing, 16 screen padding, one column on phones; tablet centers content, max 640.
- Bottom navigation: Home, Customers, Calendar, More. Floating "New order" button on Home.
- Radius: cards 20, inputs 14, buttons and chips fully round. Soft single shadow on cards.

## Components
- Primary button: amber pill, height 52. Secondary: surface pill with control border.
- Input: filled surface, control border, label always visible above (not only a placeholder).
- Card: surface, line border. Order card shows name, garment, date, status chip, balance.
- Status chip: colored dot plus word. Color never carries meaning alone.
- Tabs and segmented control: as in 01 and 02. Toast: check circle plus message.
- Touch targets at least 48.

## Decoration and motion
- A soft apricot circle or warm gradient only on Login and empty states, never behind small text.
- No photos or illustrations behind content. No glass blur on text areas.
- Motion 150 to 250 ms, fade or slide only; respect reduced motion.

## Rules
- Text contrast at least 4.5:1.
- Not taken from references: white text on blurred photos, faint grey text, tiny spaced captions.
- Light theme only in version 1.
