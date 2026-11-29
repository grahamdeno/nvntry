# NVNTRY: product plan

## Start here

- **What it is:** an iPhone app that keeps the record of everything in your home and garage on the thing itself: what
  it is, what it needs, when it's due, and what it has cost you. No account, no subscription.
- **Where things stand:** Stage 1 complete (eight epics approved 28 November 2026). Next: Stage 2, shaping E1 and E2.
- **Claude project:** "App | NVNTRY". Chats: NVNTRY Product, Build, Review, Grok.
- **Read next:** Decision log, then docs/roadmap.md.

## Concept

- **Problem:** Something breaks and you can't say how old it is, whether it's under warranty, or when it was last
  serviced. The facts are spread across email, drawers, stickers and memory.
- **Who:** Graham first: a homeowner with a family, a house and vehicles, who thinks about upkeep the way a maintenance
  team does. Then detail-minded owners of older homes, households with several vehicles or engines, and people who
  refuse accounts and subscriptions.
- **Today they:** use notes, photos, email search, memory and the occasional spreadsheet.
- **What exists:** a crowded field of 2025 and 2026 home maintenance apps (Homer, Life Maintenance, HouseIQ, FixLog,
  HomeBase and others), mostly flat appliance lists with reminders, accounts and subscriptions. **This app's
  difference:** the record lives on the thing (tap a tag), schedules follow use as well as time, cost is shown at every
  level, and the data stays the user's: no account, no server, bought once.
- **Core loop:** tap the tag or open the room; see what's due; log the work in one gesture with cost and a photo; the
  next due date resets and the cost of ownership updates.

## User journey

1. **First run to first useful moment (target: under 3 minutes):** pick the home type, tick the big things from a
   starter checklist (HVAC, water heater, fridge, smoke alarms, vehicles), answer "last done?" or "don't know", and
   see a due list. Scanning rooms, labels and receipts can come later.
2. **Everyday loop:** the home screen shows one task. Open a room or tap a tag to see that place's tasks, log work in
   a gesture, count uses, read a meter with the camera.
3. **Coming back after time away:** a monthly house walk gathers what's due; health status on the floor plan shows
   where attention is needed without opening a list.

## 1.0 scope

| In 1.0 | Why |
|---|---|
| E1 Home structure | The model everything else hangs on |
| E2 Fast capture | Lowers the biggest risk, setup effort |
| E3 Spatial navigation | The house is the interface |
| E4 Logging | One gesture, not a form |
| E5 Usage | Schedules that follow use; the clearest difference |
| E6 Cost and lifecycle | The confirmed cost view, plus repair or replace |
| E7 Records | Insurance, hand-off, manuals and parts |
| E8 Calm by default | One task, room batching, monthly house walk |
| E9 Setup, sharing and unlock | Starter checklist, partner sharing, CSV export, one-time unlock with trial |

| Out of 1.0 | Why |
|---|---|
| Product-specific lookup from a model number | Needs a server; category defaults instead |
| Sense energy data | No supported public API |
| AI chat with manuals | Needs a server |
| iPad, Mac, Watch | Phone first |
| Contractor directory | A different job |
| HomeKit room import | Room scan and the room builder cover it |

Scope is not frozen until Stage 3. Fable re-checks it there, since the go was given for a smaller 1.0.

## Platform check

- **Apple features:** SwiftData with CloudKit (private database; CKShare for partner sharing), RoomPlan (LiDAR
  iPhones; a room builder for the rest), VisionKit live text and barcode reading, Vision text recognition (receipts,
  meters), Foundation Models (on-device field extraction from receipts and voice logs; manual entry fallback), Core NFC
  (NDEF reading), App Intents (Siri, Shortcuts, Action Button), WidgetKit, ActivityKit (Live Activities), WeatherKit
  (opt-in freeze and season triggers), PDFKit (reports), local notifications.
- **Permissions:** camera (scan rooms, labels, receipts, meters; before and after photos), photos (attach pictures),
  notifications (due work), NFC (tap a tag), location when in use, approximate, only if weather triggers are on.
- **Leaves the phone:** the user's data to their own iCloud; partner sharing through CloudKit; approximate location to
  Apple's weather service when weather triggers are on. Fable runs the security review at Stage 3.
- **Running costs:** $0 at 10, 1,000 and 10,000 users. CloudKit private data counts against each user's iCloud.
  WeatherKit's included monthly allowance covers this scale (to be confirmed in the security review).
- **Review risks:** 4.3 (saturated category: listing must show the distinct value); 3.1.1 (unlock through In-App
  Purchase); 5.1.1 (purpose strings; location only for opt-in weather); 2.5.x (NFC reads only the app's own tags).
- **Open technical questions (small Sonnet tests before the build):** CloudKit sharing of the nested model between
  two Apple IDs; RoomPlan output mapped to spaces and things; meter reading accuracy on seven-segment displays;
  Foundation Models extraction quality on real receipts.

## Copy deck

- **App Store name:** NVNTRY: Home & Vehicle Upkeep
- **Subtitle (draft):** No account. No subscription.
- **Levels:** Home, Space, Thing, Component, Part.
- Full copy is written screen by screen in Stage 2.

## Approved defaults

| Setting | Default | Why |
|---|---|---|
| Model | Free core, one-time unlock, lean $19.99 (price set at Stage 3) | Zero running cost; buyers dislike subscriptions |
| Free | One home, unlimited spaces and things, schedules, logging, tags, notifications, CSV export | The house stays fully usable free; history never locked |
| Unlock | More places (vehicles, a second property), partner sharing, cost roll-ups across places, PDF reports | Gates breadth, not basics |
| Trial | 14 days of everything | Lets people feel the unlock |
| Family Sharing | On | A household app |
| Structure depth | Flat by default; components and parts added when needed | Lowers setup effort |
| If sharing fails its test | Ship 1.0 without it, add in 1.1 | Protects the date |
| Product lookup | Bundled category defaults (lifespan, components, schedules), each with a source and "check your manual" | Keeps "no server" |
| Weather triggers | Off until the user turns them on; approximate location | Privacy |
| Minimum iOS | 26 | On-device AI and current frameworks; manual fallbacks where hardware lacks a feature |

## Decision log

Newest first. Refined decisions only.

| Date | Decision | Why |
|---|---|---|
| 28 Nov 2026 | Eight epics (E1 to E8) plus E9 approved for 1.0; built in milestones (E1, E2, E9; then E4, E8, E5; then E3, E6, E7) as one release | Graham wants the full design in 1.0; capture first lowers setup risk |
| 28 Nov 2026 | Bundled category defaults, no product lookup service; WeatherKit opt-in; 1.0 covers everything in your spaces; iOS 26 minimum; Fable re-checks scope at Stage 3 | Recommended answers, approved |
| 28 Nov 2026 | App Store record, bundle ID, iCloud container and App Group created by Grok | Stage 0.8 |
| 28 Nov 2026 | Public repo grahamdeno/nvntry | No server, no private plans in the repo; free Actions minutes |
| 28 Nov 2026 | Name NVNTRY, store name "NVNTRY: Home & Vehicle Upkeep" | Only name clear of conflicts; subtitle separates it from inventory apps |
| 28 Nov 2026 | Go, with all of Fable's leans | Fable go or no-go review |
| 28 Nov 2026 | Concept: home maintenance first, cost of ownership built in | Discovery |

## Next steps

- [ ] Write the design system's first direction options for Graham to pick (Opus).
- [ ] Shape E1 (data model, words, migrations plan) and E2 (capture flows) into Ready stories (Opus).
- [ ] Sonnet technical tests: CloudKit sharing, RoomPlan mapping, meter reading, receipt extraction (Sonnet).
- [ ] Stage 3: release plan, Fable strategy and security re-check, prices and purchases (Opus, Fable, Graham).
