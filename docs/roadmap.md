# NVNTRY roadmap

The running plan for NVNTRY. It follows Graham's playbook (grahamdeno/playbook, version 1.5.0): the process, roles,
rules and item format live there and aren't repeated here. This file holds what's specific to NVNTRY: where things
stand, decisions, the backlog and what shipped. The product plan is docs/plan.md.

**To pick up the work:** read "Where things stand", then "Decision log", then "Release scope", in that order.

## Project and chats

- **Claude project:** "App | NVNTRY".
- **Standing chats:** NVNTRY Product (Opus), NVNTRY Build (Sonnet), NVNTRY Review (Fable), NVNTRY Grok.

## Where things stand (10 December 2026)

- First build written in NVNTRY Product on branch `build/first-test-build` (see the 10 December decision below).
  Nothing uploaded. App Store record at 1.0 Prepare for Submission (Apple ID 6840487698).
- Next: CI compiles the PR; Grok adds the TestFlight secrets; Graham gives a test build go-ahead naming the commit.

## Product specifics

- **Standing rules:** see CLAUDE.md, "Rules that must never be missed".
- **Core flow (regression list):** add a thing to a space; set a schedule; get the due notification; tap its tag;
  log the work with cost and photo; next due date resets; cost of ownership updates; the change appears on a second
  device through iCloud.
- **Edge cases always checked in Shape:** "don't know" last-done dates; use-based schedules with no readings yet; a
  thing moved between spaces; a thing sold or given away (archive, never delete); a phone without LiDAR or Apple
  Intelligence; weather triggers off; sharing between two Apple IDs; hundreds of things in one home.
- **Uploads and deploys:** see CLAUDE.md, "Uploads and deploys in this repo".
- **Guard:** `scripts/privacy_guard.py` (to be added with the first code PR) enforces no network beyond CloudKit and
  opt-in WeatherKit, no analytics or third-party SDKs.
- **Device checks:** to be written in `docs/audit/ux-audit.md` at Stage 5.
- **Websites:** app site to come (nvntry.tangomike.app); tangomike.app (grahamdeno/tangomike).
- **Compiled-in dates or values:** bundled category defaults (lifespans, components, schedule intervals), each with a
  source. Opus checks, Graham approves.

## Steps that can't be undone (this product)

- Bundled category defaults ship compiled into the app; changing them needs a new build.
- CloudKit schema deployed to Production can't remove fields or record types; Opus reviews before the first
  production deploy.

## Decision log

Newest first. Refined decisions only, never Graham's own words. Discovery decisions are also in docs/plan.md.

| Date | Decision | Why |
|---|---|---|
| 11 Dec 2026 | Craft build from the fresh Fable design critique (claude/nvntry-design-critique-2026-12-11.md): all quick wins plus items 2, 4, 6, 7 and 8. Items 1, 3, 5, 9 next build; item 10 (widgets) after | Graham: "Go on that next build" |
| 11 Dec 2026 | E10 Homes and vehicles approved: vehicles on their own tab, belonging to a home; more than one home with a switcher; vehicles move between homes | A car isn't a room; a second home needs its own vehicles |
| 11 Dec 2026 | Vehicles are free; a second home and partner sharing are in the one-time unlock | Most owners have a car; extra homes are the power use |
| 11 Dec 2026 | The old "Vehicle" thing in the Garage moves to Owned before; vehicles start fresh | Graham chose to start fresh |
| 11 Dec 2026 | App icon: a gold wrench and a platinum key crossed on a slate background | Replaces the first-build floor plan placeholder |
| 10 Dec 2026 | Second test build: room scan into the floor plan with appliances and a 3D model, first house walk, label scan, all-upkeep list, edit upkeep, Undo, work history, and the fixes from Fable's audit | Graham found build 1001 not useful; Fable's audit set the order |
| 10 Dec 2026 | iCloud sync is not claimed in test builds until the CloudKit Production schema is deployed (needs one development build, then a console deploy) | Fable audit finding 2 |
| 10 Dec 2026 | Build the first test build in NVNTRY Product (Opus), skipping shaped Ready stories, the Sonnet build and a separate code review for this build; the review happens before 1.0 scope freezes | Graham's call, to get the app on his phone sooner |
| 10 Dec 2026 | First test build scope: home drawing (dollhouse) from starter spaces, spaces and things, upkeep with Done and Later, work log and cost, components and parts, "Owned before", local reminders, iCloud sync, CSV export, first-run checklist | The core loop first; the other epics follow in later test builds of the same release |
| 10 Dec 2026 | Design direction: "The house is the home screen" (3D floor plan with status, one task in a glass panel) | Picked over Blueprint, Workshop, Calm Home and Pure Apple |
| 10 Dec 2026 | Room scan is not on the bottom bar: it lives in setup and in each space. Label and receipt scans live in Add | A room scan happens once per home |
| 10 Dec 2026 | Stories added: whole-home 3D model from a room scan (E2/E3); hand off the home with a sealed export, no blockchain (E7) | A blockchain adds cost and permanence without proving records are true |
| 10 Dec 2026 | Playbook moved to 1.5.0 (first-use audit, one-time tips) | Playbook update |
| 28 Nov 2026 | E1 to E9 approved for 1.0, built in milestones as one release: (1) E1, E2, E9; (2) E4, E8, E5; (3) E3, E6, E7 | Full design in 1.0; capture first lowers setup risk |
| 28 Nov 2026 | Bundled category defaults; WeatherKit opt-in; everything in your spaces counts; iOS 26 minimum; Fable re-checks scope at Stage 3 | Recommended answers, approved |
| 28 Nov 2026 | Repo public; App Store record and identifiers created | Stage 0.8 |
| 28 Nov 2026 | Go, name NVNTRY, all of Fable's leans accepted | Stage 0.7 |

## Release scope

- **1.0:** not yet planned. Candidate items: E1 to E9.
- **Purchases approved:** none.
- **Go-aheads:** test build: 1.0 from b77131b, 10 Dec 2026 (Graham: "go ahead and get it in TestFlight"); test build: 1.0 (1002) from 8892303, 10 Dec 2026, after Fable's re-check passed (Graham: "when it's good, get it to TestFlight"); test build: 1.0 (1003) from 597d36a, 11 Dec 2026, new icon and palette (Graham: "get it into TestFlight"); test build: 1.0 (1004) from b1a1f11, 11 Dec 2026, palette across every screen (Graham: "test build"); test build: 1.0 (1005) from 5865bb8, 11 Dec 2026, one-screen home (Graham: "test build"); test build: 1.0 (1006) from 8c672d8, 11 Dec 2026, homes and vehicles (Graham: "Approve the epic. Get it to TestFlight"); test build: 1.0 (1007) from 5086d4b, 12 Dec 2026, craft pass (Graham: "test build"); test build: 1.0 (1008) from 5fc4c7d, 12 Dec 2026, clay house icon (Graham: "get it to TestFlight"); test build: 1.0 (1009) from b4bc32a, 14 Dec 2026, coral porcelain icon (Graham: "test build"); test build: 1.0 (1010) from 56459c2, 14 Dec 2026, taupe house on coral icon (Graham: "Test build").

## Dated checks

- None yet.

## Backlog

Epics in the playbook's item format. Stories are written in Stage 2. Each epic's steps: Opus shapes, Graham approves,
Sonnet builds, Opus reviews.

### E1. Epic: Home structure (approved 28 November 2026)
**Goal:** One model for everything owned: Home, Space, Thing, Component, Part, each carrying ownership, lifecycle,
maintenance and cost.

**Context:** The base for every other epic. Flat by default: components and parts appear only when added. Things in
rooms count (furniture, electronics, bikes), as well as vehicles as their own places.

- Ownership: receipt, warranty, serial number, manual.
- Lifecycle: age against expected life.
- Maintenance: schedules and history.
- Cost and usage: purchase price, spend since, and use.
- Sold or given-away things move to an "Owned before" archive, never deleted.

**Out of scope:** multiple users with roles; inventory of consumables stock levels.

**Open questions:** how a Part differs from a Component in practice (likely: parts are replaceable consumables with a
buy-again note).

**Steps:** data model and migration plan (Opus); stories (Opus); build (Sonnet); review (Opus).

### E2. Epic: Fast capture (approved 28 November 2026)
**Goal:** Get things into the app in seconds, so setup isn't a project.

**Context:** Answers Fable's biggest risk. All reading happens on the phone.

- Room scan builds a floor plan and proposes things to confirm (RoomPlan, LiDAR iPhones); a room builder for other
  phones.
- Label scan reads make, model and serial (live text).
- Receipts from the share sheet (photo, PDF, email) fill date, price and store and start the warranty clock.
- NFC and QR tags open a thing's page, ready to log.
- Category defaults suggest lifespan, components and schedules.

#### E2.1 Whole-home 3D model (approved 10 December 2026)
As a homeowner with a Pro iPhone, I want to scan my home room by room into one 3D model I can rotate and tap into, so
that I can find any space or thing by where it really is.
- Given a LiDAR iPhone, when I finish scanning rooms, then they join into one model with detected things placed in it.
- Given a phone without LiDAR, then I get the room builder instead.
- Out of scope for 1.0: a photo-real walkthrough.

**Out of scope:** product-specific lookup from a model number (needs a server).

**Open questions:** RoomPlan mapping quality; receipt extraction quality (Sonnet tests).

**Steps:** technical tests (Sonnet); stories and mockups (Opus); build (Sonnet); review (Opus).

### E3. Epic: Spatial navigation (approved 28 November 2026)
**Goal:** Move through the home like the physical place, not a stack of menus.

**Context:** Depends on E1 and E2's floor plan.

- Floor plan of the whole home; pinch to zoom from home to space to thing to component.
- Health status on spaces and things (overdue work, warranty ending, end of life), shown with a word and a shape as
  well as color.
- Long-press a thing for an exploded view of its components, each tappable.

**Out of scope:** 3D models.

**Open questions:** the zoom experience for homes without a scanned plan.

**Steps:** mockups with options (Opus); stories (Opus); build (Sonnet); review (Opus).

### E4. Epic: Logging (approved 28 November 2026)
**Goal:** Logging work takes one gesture, not a form.

**Context:** Every gesture also has a button and a VoiceOver action.

- Swipe to complete; hold to choose how far out the next reminder is (1, 3, 6 or 12 months).
- Before and after photos, with the before shot as an overlay to line up the after shot.
- Voice log through Siri and the Action Button: closes the task, logs cost, saves the part.
- Live Activity with checklist steps and a timer for longer jobs.

**Out of scope:** Apple Watch.

**Open questions:** none yet.

**Steps:** stories and mockups (Opus); build (Sonnet); review (Opus).

### E5. Epic: Usage (approved 28 November 2026)
**Goal:** Schedules and cost that follow how much things are used.

**Context:** The clearest difference from other apps.

- Tap to count uses from a widget or a tag; cost per use updates.
- Photograph an hour meter or odometer to read it; use-based tasks fire when a reading crosses the threshold;
  projected due date from the rate of use.
- Seasonal and weather triggers (for example, first freeze), opt-in, approximate location.

**Out of scope:** energy monitor data.

**Open questions:** meter reading accuracy (Sonnet test); WeatherKit allowance (security review).

**Steps:** technical test (Sonnet); stories (Opus); build (Sonnet); review (Opus); security review (Fable).

### E6. Epic: Cost and lifecycle (approved 28 November 2026)
**Goal:** Show what each thing costs over its life and when to repair or replace it.

**Context:** Builds on E1's cost records.

- Lifespan bar with warranty end and expected end of life; a slider comparing projected repair cost with replacing.
- Repair-or-replace flag when repair spend reaches a set share of the replacement price.
- Home timeline: any past year (purchases, repairs, spend) and five years ahead (likely replacements and rough cost).
- Cost per use: purchase plus upkeep, divided by uses.

**Out of scope:** financing, budgets.

**Open questions:** default share for the repair-or-replace flag.

**Steps:** stories and mockups (Opus); build (Sonnet); review (Opus).

### E7. Epic: Records (approved 28 November 2026)
**Goal:** Records ready when they matter: a claim, a move, a sale.

**Context:** Reports are part of the unlock.

- Insurance report: room by room, with photos, serial numbers and values.
- Hand-off packet when a thing is sold or given away: manual, service history and receipts, then it moves to
  "Owned before".
- Manual and parts drawer per thing, with part numbers and a buy-again note.

#### E7.1 Hand off the home (approved 10 December 2026)
As a seller, I want to hand the whole home's record to the buyer so that they get its history, manuals and receipts.
- Given I choose Hand off home, then NVNTRY makes a readable PDF and an NVNTRY file the buyer can import.
- Each export carries a tamper-evident seal (a fingerprint of the contents made on the phone), so the buyer can see if
  anything changed after export.
- My copy of the home moves to "Owned before".

**Out of scope:** sending reports anywhere on the user's behalf; any blockchain.

**Open questions:** none yet.

**Steps:** stories (Opus); build (Sonnet); review (Opus).

### E8. Epic: Calm by default (approved 28 November 2026)
**Goal:** The app asks for attention rarely and one thing at a time.

**Context:** Value moments are months apart, so each open must count.

- Home screen shows the single most important task; swipe for the next.
- Tasks grouped by space when you open a space or tap a tag there.
- Non-urgent reminders grouped into a monthly house walk instead of scattered notifications.

**Out of scope:** streaks or other guilt mechanics.

**Open questions:** how urgent tasks break through the monthly grouping.

**Steps:** stories and mockups (Opus); build (Sonnet); review (Opus).

### E9. Epic: Setup, sharing and unlock (approved 28 November 2026)
**Goal:** A first due list in under three minutes, a household that shares one home, and a fair one-time price.

**Context:** Carried from Fable's 1.0 scope.

- Starter checklist by home type with default schedules; "don't know" starts the clock today.
- Partner sharing through iCloud (gated on the Sonnet test; ships in 1.1 if it fails).
- CSV export of everything.
- One-time unlock with a 14-day trial (price and Product ID approved at Stage 3).

**Out of scope:** subscriptions, accounts.

**Open questions:** none yet.

**Steps:** technical test (Sonnet); stories (Opus); build (Sonnet); review (Opus).

### E10. Epic: Homes and vehicles (approved 11 December 2026)
**Goal:** Each home is its own place with its own vehicles, and you can switch between homes.

**Context:** A vehicle was a thing in the Garage space, which mixed rooms and cars and failed for a second home.

- Story 1, Vehicles tab: the vehicles at the home being viewed, each with next upkeep and status; new vehicles get typical upkeep by months or miles.
- Story 2, More than one home: add a home and switch from its name at the top; Home, Things, Vehicles and Records follow.
- Story 3, Moving a vehicle: its upkeep and history go with it.

**Out of scope:** switching homes by location; sharing a home (E9).

**Data change:** additive only (new fields with defaults: home id, vehicle link and odometer on things, miles on upkeep). Lightweight migration, nothing removed. Reviewed by Opus; approved by Graham with the epic.

**Steps:** build (Opus, NVNTRY Product, at Graham's request); review (Fable).

### E11. Epic: Craft pass (approved 11 December 2026)
**Goal:** Make the daily loop feel finished: Done is a moment, the house and the task are one object, and every open shows something true.

- Done: the task's room lifts with a gold edge; a check draws, a success haptic plays, the next task slides in.
- All caught up shows one rotating fact from the home's own data.
- The house walk asks one question per thing (or each task separately), with the room shown, and is offered by a card, not opened by surprise; reminders are asked for after the walk.
- Swipe Done and Later on upkeep rows, context menus on rows and room chips, "Add cost" in the Undo toast (now at the bottom, on glass).
- Gold only for the one thing that needs you; links, chevrons and app tint in platinum; Liquid Glass task card.
- Quick wins: haptics, Soon as an outline triangle and faint gold floor, empty states, copy changes, spoken name "Inventory", Later adds 6 months, tab symbols.

**Out of scope here:** things drawn in the house, zoom into rooms, first-run rebuild, thing page redesign (next build); widgets and App Intents (after).

## Small follow-ups

- None.

## Shipped

- Nothing yet.
