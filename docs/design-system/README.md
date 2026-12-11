# NVNTRY design system

Version 0.2, 10 December 2026. Direction: **"The house is the home screen"**, picked by Graham on 10 December 2026
from the design canvas (artboard "1. The house is the home screen"). Built in Apple's current look: system type,
frosted glass for the task panel and tab bar, the house drawing as the hero. Tokens live in code in
`App/NVNTRY/Views/Theme.swift`; this file is the reference.

## Rules (one line each)

- The house is the interface: the home screen is a drawing of the home, colored and labeled by status.
- One task at a time on the home screen, in a glass panel; everything else is one tap away.
- Status is never color alone: every state has a shape and a word (● OK, ▲ Soon or Due, ■ Overdue).
- Actions are words, never icon-only. Every gesture (pinch, swipe) also has a button and a VoiceOver action.
- Bottom bar: Home, Things, Records. Add is the + button. Room scan is not on the bar (setup and each space).
- Text uses Dynamic Type styles and grows without clipping; touch targets are at least 44 by 44 points.
- Contrast meets WCAG AA in light and dark (checked; values below).
- Reduce Motion: no zoom animation; Reduce Transparency: system materials fall back to solid.
- No streaks, badges or guilt mechanics.

## Tokens

### Color (light / dark)

| Role | Light | Dark | Checked against | Contrast (light / dark) |
|---|---|---|---|---|
| Ground | #DCE4EC | #0F1419 | | |
| Text | #12161C | #EEF2F6 | Ground | 14.1 / 16.5 |
| Secondary text | #4A5562 | #A5B0BC | Ground | 5.9 / 8.4 |
| Accent (buttons, links) | #0A64D6 | #4D9BFF | Text on accent: white / #0F1419 | 5.5 / 6.6 |
| Due fill / text | #FCDDB4 / #6E3200 | #4A3415 / #FFC98A | each other | 7.6 / 7.8 |
| Overdue fill / text | #F7CBC6 / #9B1C14 | #4A1F1C / #FF9B92 | each other | 5.6 / 6.9 |
| Floor (OK room) | #F4F7FA | #2A323C | | |
| Floor side (depth) | #A9B5C2 | #11161C | | |
| Walls | #12161C | #DCE4EC | | |
| Label ground | #FFFFFF | #1A2027 | | |

### Type

System font (SF Pro) through Dynamic Type: Large Title (screen titles), Title 2 bold (the task), Headline (buttons,
space names), Body, Subheadline (details), Footnote semibold (status), Caption semibold (labels on the drawing).

### Spacing and shape

- Spacing on a 4-point grid: 4, 8, 10, 12, 16, 18, 20, 24.
- Radii: task panel 30, space tiles 18, buttons capsule, status pills capsule.
- Motion: snappy spring for zoom; none with Reduce Motion.

## Components

| Component | States | VoiceOver |
|---|---|---|
| House drawing (`DollhouseView`) | zoom 1x to 3x, double-tap resets | One element: "Drawing of your home" plus each space and its status |
| Status label and pill (`StatusLabel`, `StatusPill`) | OK, Soon, Due, Overdue | "Overdue. Truck oil change, 3 days overdue" |
| Task panel (`TaskCard`) | a task; nothing due | Done and Later are buttons; Later opens 1 week, 1 month, 3 months |
| Space tile | OK with count; Soon, Due, Overdue | Button, name plus status |
| Lifespan bar (`LifespanBar`) | under life, past life; warranty marker | "Lifespan used: 75 percent" |

## Icon and brand

First-build placeholder: the house drawing in white on accent blue, one room in the due color
(`App/NVNTRY/Assets.xcassets/AppIcon.appiconset/AppIcon.png`). Final icon options come on the design canvas for
Graham to pick.
