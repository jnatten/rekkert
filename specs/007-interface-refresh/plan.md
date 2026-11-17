# Implementation Plan: Interface Refresh

**Branch**: `007-interface-refresh` | **Date**: 2026-11-17 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/007-interface-refresh/spec.md`

## Summary

Rekkert gets a second look, **Glass** (direction A from the
[design canvas](https://claude.ai/artifact/FTqA8pgQe4SGp788XpyP4V), with the owner's four
changes). It is drawn on every surface: phone, iPad, full screen, TV, watch, and the Lock
Screen. The classic look stays exactly as it is, one switch away in Settings.

Reading the code (research R-1 to R-11) shaped the approach:

- **Two view trees, picked at four seams** (D-3). The new look is written beside the classic
  one, in `Refreshed/` folders. `RootView`, `BoardRoot`, `WatchRootView` and the Live
  Activity's root pick a tree from the look. Classic files change only at those seams, in
  Settings, in `DemoLaunch`, and where logic is lifted out of them.
- **Lift, never copy** (D-4). Anything the new look needs that a classic view works out moves
  into `RekkertCore/Presentation`, with tests, and classic is pointed at it. The two looks
  cannot then disagree about anything but drawing. The first instance is the service-box rule,
  moved out of the classic full screen (D-6).
- **The look travels from a phone to its own watch only** (D-2). It rides a new
  `Wire.appearance` message:
  - `FanOutTransport`'s exhaustive scope switch keeps it off shared matches at compile time;
  - only the phone authors it;
  - an older watch drops it.

  It is not a field on `HapticPreferences`, where an older watch could wipe it, nor on
  `DisplayPreferences`, which resets every match (R-3).
- **The Lock Screen learns the look from `LiveScore`** (D-12), as it already learns swapped
  colours. The widget has no other channel (R-5).
- **Board options stay on the device that draws them.** The phone's service boxes sit beside
  blackout, and the watch's serve style and layout beside its sides setting. None of them
  travel (D-7).
- **Glass is the system's own**, on iOS 26 and watchOS 26. Older watches get a solid fill
  behind `#available`. The watch's 10.0 deployment target, already asserted by the gate, makes
  a missing guard a compile error (D-5, D-14).
- **Team shades are numbers with a contrast test** (D-8). Today's orange fails contrast in
  both appearances (R-7). The new look's shades pass by construction, in a package test.
- **Classic stays the default until the new look is whole** (D-10). Every slice ships with
  the new look switchable in Settings, and the last slice flips the default. A phone that
  never chose gets the new look; one that chose classic keeps it.
- **The layout fixes some long-standing inconsistencies** (D-15):
  - the serve side drawn on the TV;
  - a confirmation on everything that ends, leaves or deletes something;
  - Settings and History reachable mid-match;
  - a menu on the courts list;
  - the watch's menu reachable before a round is drawn.

  Behaviour that is the same in both looks is left for follow-ups.

There are no new dependencies, entitlements, Info.plist keys, fonts or targets, and no change to
the match log, events, snapshot, draws or History. The evidence, decisions and alternatives are
in [research.md](research.md).

## Technical Context

**Language/Version**: Swift 6.2 tools, Swift 6 language mode. Default isolation is `MainActor`
in the apps and in `RekkertSync`; `RekkertCore` is nonisolated.

**Primary Dependencies**: Apple frameworks only, all already in use: SwiftUI, Foundation,
ActivityKit and WidgetKit, WatchConnectivity. Liquid Glass is SwiftUI API on iOS 26 and
watchOS 26. Nothing new.

**Storage**:

- `appearance.json` (new) beside `display.json` and `haptics.json`, through `SessionStore`.
- `UserDefaults` keys on the phone: `showsServiceBoxes`. On the watch: `watchServeStyle` and
  `watchBoardLayout`.
- `LiveScore.look` is an optional field in the Live Activity content state.
- Nothing in `active.json`, History, presets or the event log changes.

**Testing**:

- Swift Testing via `swift test --package-path Packages/RekkertKit`, on macOS with no device.
- New core suites: `LookTests`, `AppearancePreferenceTests`, `ServiceBoxesTests` (classic
  parity written first), `TeamShadesContrastTests`. Additions to `LiveScoreTests` (the look
  field, under 4 KB) and `WireCompatibilityTests` (`.appearance` round-trip, unknown look →
  classic).
- New sync suite: `AppearanceSyncTests` on the two-device harness
  ([contracts/appearance-sync.md](contracts/appearance-sync.md)).
- `HelpTests` covers the new folders unchanged (R-6).
- `scripts/verify.sh` is the gate.
- Both looks are checked on simulators through `scripts/shots.sh`, against
  [contracts/feature-inventory.md](contracts/feature-inventory.md), with one real-device
  evening per [quickstart.md](quickstart.md).

**Target Platform**: iPhone and iPad on iOS 26; Apple Watch on watchOS 10.0 and later (glass on
26, a solid fill on 10–11); macOS 26 for package tests.

**Project Type**: mobile app (iOS + watchOS + widget extension) over a local Swift package.

**Performance Goals**:

- A scored point is on screen on the next frame in both looks; no animation delays it (FR-027).
- Opening any screen is no slower than classic.
- Glass is never placed in a view that redraws on every point.

**Constraints**:

- Classic is unchanged apart from the seams (FR-021).
- No text on glass over a team colour.
- Contrast ≥ 4.5:1 for text, ≥ 3:1 for digits, in both appearances.
- `LiveScore` stays under 4 KB for eight courts.
- SF Symbols only, all explained in the help.
- The watch builds and runs on watchOS 10.

**Scale/Scope**:

- About 80 screens and components across four surfaces
  ([contracts/feature-inventory.md](contracts/feature-inventory.md)).
- Today's UI is about 16,500 lines of Swift over 76 files. The new look is expected to be of the
  same order, since it is a second tree, plus a few hundred lines of core and tests.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Status |
|---|---|---|
| **I. Domain logic lives in RekkertCore** | `Look`, `AppearancePreference`, `ServiceBoxes` and `TeamShades` live in RekkertCore; the sync lives in RekkertSync. Views branch on the look and draw; they hold no rules. Logic the new look needs is lifted out of classic views into RekkertCore, never copied (D-4). | Pass |
| **II. Deterministic, convergent state** | Nothing in the reducer, events, snapshot, version vectors, draws or schedules changes. The one wire change is a new personal message, `.appearance`, carried only between a phone and its own watch: `sharedSession` refuses it both ways, enforced by an exhaustive switch and tested. Devices on different looks see the same state (US2-AS3). `LiveScore.look` is presentation, not match state. | Pass, checked explicitly |
| **III. Test the engine, test-first** | `ServiceBoxesTests` pin the classic full screen's behaviour before the rule moves. Appearance sync, `TeamShades` contrast, `LiveScore` size and `Wire` compatibility are tested in the package, on macOS. | Pass |
| **IV. verify.sh is the gate** | It stays the gate for every slice. No new Info.plist key, entitlement or embedding. The watch's watchOS 10.0 floor, already asserted, makes an unguarded glass call fail the watch build. No fonts are bundled, so there is no silent font failure to guard. | Pass, checked explicitly |
| **V. Local-first, private by construction** | The look is a preference that never leaves the phone and its watch. Nothing new is sent off-device; no new capability. | Pass |
| Platforms | iOS 26 and watchOS 10. Glass on the watch is behind `#available(watchOS 26, *)` with a fallback (constitution 1.1.0). | Pass |
| Project generation | New folders fall under the existing source globs in `Project.swift` (`App/Sources/**`, `Shared/**`, `WatchApp/Sources/**`, `Widgets/Sources/**`). No change to the project's configuration. | Pass |
| Dependencies | None added. | Pass |

**Post-design re-check (after Phase 1):**

- Unchanged. The contracts add no event kind or state field.
- `.appearance` is classified `false` for `sharedSession`
  ([contracts/appearance-sync.md](contracts/appearance-sync.md)).
- The only edits to classic files are the seams, the Settings Look section, `DemoLaunch`, and
  pointing the classic full screen at `ServiceBoxes` behind a parity test.

## Project Structure

### Documentation (this feature)

```text
specs/007-interface-refresh/
├── spec.md
├── plan.md                         # This file
├── research.md                     # Phase 0: findings R-1–R-11, decisions D-1–D-15
├── data-model.md                   # Phase 1: Look, AppearancePreference, ServiceBoxes, TeamShades, options
├── quickstart.md                   # Phase 1: validation guide
├── contracts/
│   ├── appearance-sync.md          # The look between a phone and its watch
│   ├── design-language.md          # Glass: tokens, type, components, per surface
│   ├── screens.md                  # Every screen in the new look; what moved, what was added
│   └── feature-inventory.md        # What classic shows and does, screen by screen (the checklist)
├── checklists/requirements.md
└── tasks.md                        # Phase 2 (/speckit-tasks)
```

### Source Code (repository root)

```text
Packages/RekkertKit/
├── Sources/RekkertCore/
│   ├── Presentation/
│   │   ├── Look.swift                    # new
│   │   ├── ServiceBoxes.swift            # new, lifted from FullscreenScoreView
│   │   ├── TeamShades.swift              # new
│   │   └── LiveScore.swift               # + look
│   ├── Persistence/
│   │   ├── AppearancePreference.swift    # new
│   │   └── SessionStore.swift            # + load/save appearance (RekkertSync if it lives there)
│   ├── Help/HelpCatalog.swift            # + any symbol the new look adds
│   └── Sync/Wire.swift                   # + case appearance
├── Sources/RekkertSync/
│   ├── MatchStore.swift                  # + appearance, setAppearance, share, inbound
│   └── FanOutTransport.swift             # sharedSession: .appearance → false
└── Tests/
    ├── RekkertCoreTests/                 # LookTests, AppearancePreferenceTests, ServiceBoxesTests,
    │                                     # TeamShadesContrastTests, + LiveScoreTests, WireCompatibilityTests
    └── RekkertSyncTests/                 # AppearanceSyncTests

Shared/
├── Refreshed/                            # new: tokens, glass helpers, team panel, service boxes,
│                                         # scorecard strip, context capsule (phone + watch)
├── AppModel.swift                        # + shared HomeRoute path (D-9)
└── (classic files unchanged)

App/Sources/
├── Refreshed/                            # new: Home, setup, boards, full screen, tournament,
│   │                                     # result, history, players, workouts, settings, sheets
│   └── Board/                            # new: TV and iPad board in the new look
├── Views/RootView.swift                  # seam
├── Views/SettingsView.swift              # + Look section
├── Views/FullscreenScoreView.swift       # points at ServiceBoxes (behaviour unchanged)
├── Views/DemoLaunch.swift                # + look, service boxes
├── FullscreenPreferences.swift           # + showsServiceBoxes
├── Board/BoardScene.swift / BoardCover   # seam (BoardRoot)
└── Help/HelpPicture.swift                # draws in the look in use

WatchApp/Sources/
├── Refreshed/                            # new: page deck, court page (side by side / stacked),
│                                         # menu with Layout and Serve, other pages
├── Views/WatchRootView.swift             # seam
├── Views/WatchDemoLaunch.swift           # + look, layout, serve, tap anywhere
└── WatchSidePreferences.swift            # + serve style, board layout

Widgets/Sources/
├── Refreshed/                            # new: Lock Screen, island, Smart Stack views
└── ScoreLiveActivity.swift               # seam

scripts/shots.sh                          # + --classic; new-look shots incl. the options
README.md                                 # the look, the switch, the board options
```

**Structure Decision**: The existing four-target layout over `RekkertKit` stays. The new look is
a parallel `Refreshed/` tree in each target's source folder, picked at the roots. Core values
and rules go in `RekkertCore/Presentation` and `Persistence`, and their sync in `RekkertSync`.

## Delivery slices

Each slice leaves `main` shippable, with the new look switchable and classic the default until
slice 8 (D-10). The user stories map to them as follows; US2, the switch, lands in slice 1 and is
re-checked in every slice.

| Slice | Contents | Stories / FRs |
|---|---|---|
| 1. Foundations | `Look`, `AppearancePreference`, `Wire.appearance`, the `MatchStore` plumbing and sync tests. `ServiceBoxes` with classic parity tests, then the classic full screen pointed at it. `TeamShades` and the contrast tests. Seams falling back to classic; the Settings Look section in both looks. `DemoLaunch` arguments; shared `HomeRoute` path. | US2; FR-009, FR-019–FR-023, FR-025, FR-026 |
| 2. Scoreboard | Glass tokens and components. The Match board in portrait (scorecard between) and landscape; the new full screen; service boxes; the menu with Settings and History. Then the Points, Winner court and Friendly boards. | US1; FR-008–FR-011, FR-014–FR-017, FR-019 |
| 3. Home and setup | Home, preset cards, the Edit presets sheet, the setup sheet, the join and share sheets. | US3; FR-005, FR-006 |
| 4. Tournament, ladder, friendly | The courts list, court sheet, standings, rounds, sit-out picker, rounds sheet, warm-up, result. | US4; FR-007 |
| 5. Looking back | History, detail, timeline, edit names, players, player page, workouts, settings, help pictures. | US5; FR-013 |
| 6. Watch | The page deck, the court page side by side and stacked, the serve style, the menu with Layout and Serve, every other page, and the watchOS 10 fallback. | US6; FR-004, FR-018 |
| 7. TV and Lock Screen | The TV board (serve drawn), `LiveScore.look` and the new-look widget views. | US6; FR-002 |
| 8. Flip and finish | The inventory walk in both looks, accessibility passes, screenshots (`--classic` too), README and help, the TestFlight comparison (SC-006, SC-007), then `Look.default = .refreshed`. | SC-001–SC-008 |

## Complexity Tracking

| Violation | Why Needed | Simpler Alternative Rejected Because |
|---|---|---|
| Two view trees, classic and new, maintained side by side | The spec requires classic to keep working unchanged behind a switch (FR-020, FR-021), while the new look may rearrange screens (FR-003). | Branching inside each classic view on the look would put two designs in every file and change every classic file, so classic could no longer be shown to be unchanged (research D-3). |
| A new `Wire` case for a preference | The watch must follow its phone's look (FR-023), and no existing message can carry it safely (R-3). | A field on `HapticPreferences` can be wiped by an older watch; `DisplayPreferences` resets every match (research D-2). |
