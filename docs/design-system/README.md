# NVNTRY design system

Version 0.3, 20 December 2026. Direction: **A · Blueprint** — architectural cobalt on cool paper.
The house drawing stays the home screen. Tokens live in code in `App/NVNTRY/Views/Theme.swift`; this file is the reference.

## Rules (one line each)

- The house is the interface: the home screen is a drawing of the home, colored and labeled by status.
- The home screen fits one screen with no scrolling: the house drawing takes the height that is left, room chips sit under it, and the task card holds the one task and the link to All upkeep. It scrolls only at accessibility text sizes.
- Status is never color alone: every state has a shape and a word (● OK, ▲ Soon or Due, ■ Overdue).
- Actions are words, never icon-only. Every gesture (pinch, swipe) also has a button and a VoiceOver action.
- Bottom bar: Home, Things, Vehicles, Records. The home's name at the top of Home switches homes. Add is the + button. Settings is the gear button. Room scan is not on the bar.
- Text uses Dynamic Type styles and grows without clipping; touch targets are at least 44 by 44 points.
- Contrast meets WCAG AA in light and dark (checked; values below).
- Cobalt marks interactive controls: primary buttons, selected tabs, links, ON toggles. Soon is amber. Overdue is red. Secondary grey is for supporting text only.
- Motion: rooms lift and recolor with a spring (0.6 s); the task card slides; Done draws a check (about 0.5 s) with a success haptic; Later and walk answers play a selection haptic. Reduce Motion: fades only.
- Glass: the task card, the walk offer, the scan capsule and the Undo toast are Liquid Glass over the ground.
- No streaks, badges or guilt mechanics.

## Tokens

### Color (light / dark)

Direction A · Blueprint. Cool paper ground, cobalt interactive accent, amber soon, red overdue.

| Role | Light | Dark | Contrast (light / dark) |
|---|---|---|---|
| Ground | #F5F7FB cool paper | #0E1117 ink | |
| Card and label ground | #FFFFFF | #161B24 raised ink | |
| Text | #0F172A | #F1F5F9 | 16.7 / 17.3 on ground |
| Secondary text | #5B6478 | #94A3B8 | 5.5 / 6.7 on ground |
| Accent (buttons, links, tint, selected tab, ON toggles) | #2563EB cobalt | #5B9BFF | 4.8 / 6.8 on ground |
| Text on accent buttons | #FFFFFF | #0A1222 | 5.2 / 6.8 |
| Highlight / lit room | #F6C453 | #F0B429 | |
| Soon / due icon and chip | #D97706 | #FBBF24 | |
| Soon / due small text | #B16105 | #FBBF24 | 4.6 / 10.3 on card |
| Due fill | #FFFBEB | #3A2E12 | |
| Overdue icon and chip | #DC3B2E | #FF6B63 | |
| Overdue small text | #B42318 | #FF6B63 | 6.6 / 6.2 on card |
| Overdue fill | #FEE2E2 | #3A1A1C | |
| Floor (OK room) | #FFFFFF | #1A2230 | |
| Wall left / right | #C5D4EE / #AFC3E6 | #1B2A44 / #142033 | |
| Walls (outline) | #2563EB | #5B9BFF | |

Soon and overdue keep a shape and a word. Small text uses the darker AA shades; icons and chips may use the brighter base hues.

### Type

System font (SF Pro) through Dynamic Type: Large Title (screen titles), Title 2 bold (the task), Headline (buttons,
space names), Body, Subheadline (details), Footnote semibold (status), Caption semibold (labels on the drawing).
Costs, odometer readings and dates use monospaced digits.

### Spacing and shape

- Spacing on a 4-point grid: 4, 8, 10, 12, 16, 18, 20, 24.
- Radii: task panel 28, space tiles 18, buttons capsule, status pills capsule.
- Motion: snappy spring for zoom; none with Reduce Motion.

## Components

| Component | States | VoiceOver |
|---|---|---|
| House drawing (`DollhouseView`) | extruded rooms with left/right walls; due room lifted with an amber floor; labels hide when they would collide | Each room is its own button: name, status |
| Status label and pill (`StatusLabel`, `StatusPill`) | OK, Soon, Due, Overdue | "Overdue. Truck oil change, 3 days overdue" |
| Task card (`TaskCard`) | a task (Done, Later side by side); all caught up; nothing scheduled | Done and Later are buttons; Later: 1 week, 1, 3 or 6 months |
| Room chip | OK, Soon, Due, Overdue; context menu Open and Rescan | Button, name plus status |
| Lifespan bar (`LifespanBar`) | visible track, cobalt fill, labeled warranty tick | "Lifespan used: 75 percent" |
| Thing page (`ThingDetailView`) | read-first hero, metric strip, specs, photos and manuals; Edit opens a sheet | Copy model and serial |
| Settings sheet (`SettingsView`) | inset grouped form: Appearance, Reminders, Homes & units, Data & backup, About | Gear button named Settings |

## Icon and brand

App icon (20 December 2026): Direction A · Blueprint — an isometric floor plan with one amber room, cobalt outlines, on cool paper (light), ink (dark) and a tinted appearance
(`App/NVNTRY/Assets.xcassets/AppIcon.appiconset/`).
