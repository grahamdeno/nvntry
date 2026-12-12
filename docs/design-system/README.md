# NVNTRY design system

Version 0.2, 10 December 2026. Direction: **"The house is the home screen"**, picked by Graham on 10 December 2026
from the design canvas (artboard "1. The house is the home screen"). Built in Apple's current look: system type,
frosted glass for the task panel and tab bar, the house drawing as the hero. Tokens live in code in
`App/NVNTRY/Views/Theme.swift`; this file is the reference.

## Rules (one line each)

- The house is the interface: the home screen is a drawing of the home, colored and labeled by status.
- The home screen fits one screen with no scrolling: the house drawing takes the height that is left, room chips sit under it, and the task card (raised slate, thin gold edge) holds the one task and the link to All upkeep. It scrolls only at accessibility text sizes.
- Status is never color alone: every state has a shape and a word (● OK, ▲ Soon or Due, ■ Overdue).
- Actions are words, never icon-only. Every gesture (pinch, swipe) also has a button and a VoiceOver action.
- Bottom bar: Home, Things, Vehicles, Records. The home's name at the top switches homes. Add is the + button. Room scan is not on the bar.
- Text uses Dynamic Type styles and grows without clipping; touch targets are at least 44 by 44 points.
- Contrast meets WCAG AA in light and dark (checked; values below).
- Gold marks the one thing on a screen that needs you (the primary action or the due item). Links, chevrons and the app tint are platinum.
- Motion: rooms lift and recolor with a spring (0.6 s); the task card slides; Done draws a check (about 0.5 s) with a success haptic; Later and walk answers play a selection haptic. Reduce Motion: fades only.
- Glass: the task card, the walk offer and the Undo toast are Liquid Glass over the ground.
- No streaks, badges or guilt mechanics.

## Tokens

### Color (light / dark)

Taken from the app icon: slate background, gold wrench, platinum key (11 December 2026). Dark mode uses the icon
colors directly; light mode deepens the gold so text stays readable.

| Role | Light | Dark | Contrast (light / dark) |
|---|---|---|---|
| Ground | #F3F1EC warm paper | #171A23 icon slate | |
| Card and label ground | #FFFFFF | #1F232D raised slate | |
| Text | #17191F | #ECEDEF | 15.6 / 14.8 on ground |
| Secondary text | #4E5360 | #A3A7B0 platinum | 6.8 / 7.2 on ground |
| Accent (buttons, links, tint) | #8A5F14 deep gold | #DAAA62 icon gold | 5.0 / 8.2 on ground |
| Text on accent buttons | #FFFFFF | #171A23 | 5.6 / 8.2 |
| Highlight | #F6E3BF | #F9C059 | |
| Due fill / text | #F6E3BF / #7A4A00 | #3A2E17 / #F2C46E | 5.9 / 8.2 |
| Overdue fill / text | #F7CBC6 / #9B1C14 | #4A1F1C / #FF9B92 | 5.6 / 6.9 |
| Floor (OK room) | #FFFFFF | #262B36 | |
| Floor side (depth) | #C9C4B8 | #0E1016 | |
| Walls | #17191F | #ECEDEF | |

Due now shares the gold family with the brand; Overdue stays red, and every status also has a shape and a word.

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
| House drawing (`DollhouseView`) | room of today's task lifted with a gold edge; rooms recolor with animation | Each room is its own button: name, status |
| Status label and pill (`StatusLabel`, `StatusPill`) | OK, Soon, Due, Overdue | "Overdue. Truck oil change, 3 days overdue" |
| Task card (`TaskCard`) | a task (Done, Later); all caught up (one fact about the home); nothing scheduled | Done and Later are buttons; Later: 1 week, 1, 3 or 6 months |
| Room chip | OK, Soon (outline triangle), Due, Overdue; context menu Open and Rescan | Button, name plus status |
| Lifespan bar (`LifespanBar`) | under life, past life; warranty marker | "Lifespan used: 75 percent" |

## Icon and brand

App icon (11 December 2026): a gold wrench and a platinum key crossed on a slate background
(`App/NVNTRY/Assets.xcassets/AppIcon.appiconset/AppIcon.png`).
