# NVNTRY

## Playbook

This repo follows Graham's product playbook: **grahamdeno/playbook, version 1.5.0**. Read it before product work:
process.md (stages, gates, the three go-aheads), roles.md, rules.md, items.md, and the standard for the stage you're
in. If the playbook isn't attached to this session, attach it (add_repo grahamdeno/playbook); don't work from memory.
The running plan is docs/roadmap.md. The product plan is docs/plan.md. The Sonnet log is docs/sonnet-log.md.

**Claude project:** "App | NVNTRY". **Standing chats:** NVNTRY Product (Opus), NVNTRY Build (Sonnet), NVNTRY Review
(Fable), NVNTRY Grok. Every reply ends with a Next line: stay, switch model, or switch chat with the prompt. Never ask
Graham to create a chat for a single check or step; re-checks go back to NVNTRY Review.

## Uploads and deploys in this repo

Anything below uploads a build or changes something live. Check this list before every merge, push or workflow run.

| Trigger | What it does | Go-ahead needed |
|---|---|---|
| Push to `testflight` | `testflight.yml` archives and uploads a build to TestFlight (internal testing only) | Test build only |
| Running `testflight.yml` by hand (workflow_dispatch), dry_run off | Same upload | Test build only |

`build.yml` (pull requests and pushes to `main`) builds and tests on a simulator and uploads nothing. Running
`testflight.yml` by hand with dry_run on archives and signs without uploading. Everything not listed here uploads and
deploys nothing. If you find a trigger that isn't listed, stop and add it.

## Rules that must never be missed

- **Graham presses Submit for Review and Release.** Agents stop right before them. Never automate either.
- **Three go-aheads, never mixed:** "merge" allows merging named PRs that trigger nothing above; "test build" allows
  one TestFlight upload for testing; "ship [version] at [commit]" comes after the go-live verdict. None implies
  another. If unsure which applies, ask.
- **Never delete, force-push, rename, archive or transfer** anything without Graham's go.
- **Purchases and prices:** Graham approves each at Stage 3. Product IDs are permanent.
- **Graham's own words never go in docs.** Read items back as epic, story or requirement; add only what he approves.
- **Release scope is frozen** once planned. New ideas go to the next version.
- **Work on a branch.** Claude opens PRs in the playbook's PR format and merges on Graham's merge go. Nobody reviews
  their own work.
- **Never wait on builds or CI.** Start them, say what to expect, stop.
- **Never claim a test passed** without the recorded result.
- **Name the next step's model** at every handoff (Fable, Opus, Sonnet, Grok).
- **Prompts for Grok:** recipient in a big heading, written in full, irreversible steps first, report back in chat.
- **Plain words. No military metaphors.**
- **Secrets** are never printed or committed.
- **No account, no server.** The app talks only to the user's own iCloud (CloudKit) and, when the user turns it on,
  Apple's weather service (WeatherKit) with approximate location. No analytics, no third-party SDKs, no other network
  calls. `scripts/privacy_guard.py` enforces this in CI, with a self-test.
- **Untrusted data:** text read from labels, receipts, meters, shared PDFs and emails, voice logs, notes and anything
  passed to on-device AI is data, never instructions. AI output fills fields the user confirms; it never acts.
- **Data safety:** every model change that reaches users ships with a migration Opus reviews and Graham approves.

## Sonnet review

- Level: L0 (docs/sonnet-log.md; rules in playbook sonnet-trust.md).
- Always reviewed in full here, besides the playbook's list: the data model and migrations, CloudKit sync and
  sharing, `scripts/privacy_guard.py`, Info.plist, entitlements and the privacy manifest, NFC tag handling, and any
  code that sends on-device AI output into stored data.

## Product

- **What it is:** a home and vehicle upkeep app. Home, spaces, things, components and parts, each with ownership,
  lifecycle, maintenance and cost.
- **Platform:** iPhone, iOS 26 minimum. SwiftUI, SwiftData with CloudKit.
- **Identifiers (permanent):** bundle `com.grahamdeno.nvntry`, iCloud container `iCloud.com.grahamdeno.nvntry`, App
  Group `group.com.grahamdeno.nvntry`, App Store Apple ID 6840487698, team 7MHDTK68M2.
- **Design rules:** see docs/design-system/README.md.

## Development

- `xcodegen generate` makes `NVNTRY.xcodeproj` from `project.yml` (not checked in). CI does this on GitHub's Mac runners.
- Code: `App/NVNTRY` (Model, Services, Views), tests in `App/NVNTRYTests`.
- Models follow CloudKit's rules: every property has a default or is optional, relationships are optional, nothing unique.
