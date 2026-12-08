---

description: "Task list for Watch Pages Laid Out by What They Are For"
---

# Tasks: Watch Pages Laid Out by What They Are For

**Input**: Design documents from `specs/009-watch-page-layout/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md),
[data-model.md](data-model.md), [contracts/](contracts/), [quickstart.md](quickstart.md)

**Tests**: Required. Principle III asks for engine tests first. In every phase the test tasks
come first, and each one **must fail for the stated reason before that phase's implementation**
(usually because the type or member does not exist yet, or because today's behaviour differs).
There is no WatchApp test target. Watch views are checked with the quickstart's demo launches
and screenshots.

**Organization**: Tasks follow the spec's user stories in priority order:

- **P1**: US1 (start screen), US2 (match actions), US3 (court settings);
- **P2**: US4 (Me), US5 (scoreboard top line and heart);
- **P3**: US6 (Settings to the right).

Phase 2 holds the return-to-score machinery that US2 and US3 both rely on.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: The user story the task belongs to (US1–US6, as in spec.md)
- Paths are from the repository root. Some are shortened:

  | Short | Full path |
  |---|---|
  | `RekkertCore/` | `Packages/RekkertKit/Sources/RekkertCore/` |
  | `RekkertSync/` | `Packages/RekkertKit/Sources/RekkertSync/` |
  | `CoreTests/` | `Packages/RekkertKit/Tests/RekkertCoreTests/` |
  | `SyncTests/` | `Packages/RekkertKit/Tests/RekkertSyncTests/` |
  | `Refreshed/` | `WatchApp/Sources/Refreshed/` |

- `R-n` and `D-n` are the findings and decisions in research.md. Find code by the type or
  function named, not by line number.
- SwiftPM picks up new files in existing targets, and Tuist globs `WatchApp/Sources/**`, so new
  files need no package or project changes. Re-run `tuist generate` before building in Xcode.
- **The classic look must not move (FR-028).** Do not change `WatchMenuView`,
  `WatchCourtPage`, `WatchMenu.roundActions`, `WatchMenu.endings` or `WatchCourt.notice`. The
  only classic change is that palettes now draw per-court colours (US3).
- **Nothing on the scoreboard animates** (bug shared-guest-half-board). `scripts/verify.sh`
  greps `Refreshed/RefreshedWatchCourtPage.swift` for `.animation`, `.contentTransition` and
  `.transition(`. Keep the scoreboard in that file. If it moves, add the new file to the grep
  in the same task.
- **watchOS 10 floor.** Every API used here is watchOS 10. Do not add newer API without a
  fallback.
- **Presentations go on the page root.** Attach `.sheet` and `.confirmationDialog` to the
  page's outer view, never to a row inside a `ForEach`, or one tap opens one per row (the same
  lesson as bug `pairing-rule-sheet-closes`).
- **Rules live in RekkertCore (Principle I).** Views read `WatchMenu.actions`, `WatchStart`,
  `MeRoster`, `WatchCourt.linkTrouble`, `ScoreboardSnapshot.compactDetail` and
  `DisplayPreferences.isSwapped(court:)`. They never decide what to show themselves.
- Commit after each task or logical group with jj, in the conventional-commit style in the
  history and with no AI trailers.

### Glossary

| Spec (user-facing) | Code |
|---|---|
| start screen | `RefreshedWatchIdlePage` in `Refreshed/RefreshedWatchPages.swift`, fed by `WatchStart` |
| match actions page (swipe down) | `RefreshedWatchMatchActions`, vertical tag −1, fed by `WatchMenu.actions` |
| score | `RefreshedWatchScoreboard`, vertical tag 0 |
| court settings (swipe up) | `RefreshedWatchCourtControls`, vertical tag 1 |
| Settings | `RefreshedWatchSettings` (today's `RefreshedWatchMenu`), horizontal tag `WatchDeck.settings` = 1001 |
| Me | `MeChoice`, `MatchStore.meChoice`, `MeRoster` |
| court status | `ScoreboardSnapshot.detail`, falling back to `compactDetail` |
| link trouble | `WatchCourt.linkTrouble(...)` / `WatchBoard.linkTrouble` |
| a court's own colours | `DisplayPreferences.swappedCourts`, `isSwapped(court:)` |

---

## Phase 1: Setup

**Purpose**: a green baseline, and the tooling the stories are checked with.

- [X] T001 Run `swift test --package-path Packages/RekkertKit` and `scripts/verify.sh` on the
  unchanged tree. Both must pass before any task below. Confirm the simulator "Apple Watch SE
  3 (40mm)" exists with `xcrun simctl list devices available | grep "SE 3 (40mm)"`; if it does
  not, create it in Xcode → Devices and Simulators before Phase 3.
- [X] T002 [P] Add a `--raw` option to `scripts/shots.sh` that sets `PUBLISH=0`, so shots land
  only in `.build/shots/raw/` and nothing in `docs/images/`, `fastlane/screenshots/` or
  `fastlane/creative/` changes. Document it in the usage comment at the top of the script.
  Change the three commands in [quickstart.md](quickstart.md) level 3 to pass `--raw`.
- [X] T003 [P] Add three DEBUG demo flags in `WatchApp/Sources/Views/WatchDemoLaunch.swift`,
  following the file's existing pattern of static properties:
  - `static var me: String?` from `-rekkert-demo-watch-me ⟨player name | a | b⟩`;
  - `static var hosting: (count: Int, limit: Int)?` from `-rekkert-demo-watch-hosting 3/8`;
  - `static var guestOf: String?` from `-rekkert-demo-watch-guest Eve`: the start screen as a
    guest waiting on Eve's sharing.

  Add nothing that reads them yet. The stories wire them up.

---

## Phase 2: Foundational (blocking US2 and US3)

**Purpose**: a court goes back to its score on every trigger in FR-031 except "after an action",
which needs the action pages. Both new pages rely on this.

**⚠️ CRITICAL**: US2 and US3 cannot start until this phase is complete. US1 does not need it.

- [X] T004 In `Refreshed/RefreshedWatchCourtPage.swift`, add a SwiftUI environment entry
  `returnToScore: @MainActor () -> Void` (default: does nothing). In `RefreshedWatchCourtPage`,
  set it on the vertical `TabView`'s content to `{ page = 0 }`. Keep the existing
  `.onChange(of: round) { page = 0 }`.
- [X] T005 In `Refreshed/RefreshedWatchCourtPage.swift`, have `RefreshedWatchCourtPage` read
  `@Environment(\.scenePhase)` and `@Environment(\.isLuminanceReduced)`. Set `page = 0` when
  `scenePhase` changes to anything other than `.active`, and when `isLuminanceReduced`
  becomes `true` (research D-2: wrist down).
- [X] T006 Give `RefreshedWatchCourtPage` a `var isShown = true`, and set `page = 0` when it
  changes to `false`. In `Refreshed/RefreshedWatchRoot.swift`, pass `isShown: selection ==
  ⟨that page's tag⟩` to every `RefreshedWatchCourtPage`:
  - tag 0 for the single-court and friendly decks;
  - `match.courtIndex` for tournament courts.

  Do not rely on `onDisappear`, which watchOS does not call reliably for `TabView` pages.

**Checkpoint**: run `-rekkert-demo traditional -rekkert-demo-points 20 -rekkert-demo-look
refreshed -rekkert-demo-watch-page controls`. Then lock and unlock the simulator (wrist down),
and the score shows. In a two-court Americano, swipe up on court 1, swipe to court 2 and back,
and court 1 shows its score.

---

## Phase 3: User Story 1 - The start screen fits on one screen (Priority: P1) 🎯 MVP

**Goal**: with no match, the start screen shows Share, Start workout and Join a match with no
scrolling. Each slot changes with its state, one-off notices become prompts, and Quick match
moves to Presets (FR-001 to FR-006).

**Independent Test**: on "Apple Watch SE 3 (40mm)" at the default text size, launch with no
match, then with `-rekkert-demo-watch-hosting 3/8`, then with `-rekkert-demo-workout`. In
each, all three slots are visible and nothing scrolls. Swipe right: Quick match is the first
entry in Presets.

### Tests for User Story 1 ⚠️

- [X] T007 [P] [US1] Create `CoreTests/WatchStartTests.swift` (suite "The start screen's
  three buttons") against the `WatchStart` signature in
  [contracts/engine-api.md](contracts/engine-api.md). It must fail to compile until T008.
  Cover:
  - idle: `.share`, `.start`, `.join`, `status == nil`;
  - hosting with `sharingCountLine: "3 of 8"`: `.sharing("3 of 8")`;
  - a guest: `.guest(hostName: "Eve")`, and `.guest(hostName: nil)` when no name is known;
  - `canFollowPhone`: `.getOnPhonesMatch`, which wins over `canJoinAgain`;
  - `canJoinAgain` alone: `.joinAgain`;
  - `workoutTracking`: `.stop`;
  - `workoutAvailable == false`: `workout == nil`;
  - `isPhoneReachable == false`: `status == "iPhone not reachable"`;
  - `cannotReachPhoneForHosting` on a host: `status == "Can't reach your iPhone"`;
  - a guest never gets the hosting status;
  - when both statuses apply, only "iPhone not reachable" is given.

### Implementation for User Story 1

- [X] T008 [P] [US1] Create `RekkertCore/Presentation/WatchStart.swift` with `WatchStart` exactly
  as in [contracts/engine-api.md](contracts/engine-api.md) and [data-model.md](data-model.md).
  - `join` precedence: "getting on the phone's match, then joining again, then joining".
  - `status`: "at most one short line".

  T007 must pass.
- [X] T009 [P] [US1] In `Refreshed/RefreshedWatchWorkout.swift`, move the start and stop logic
  out of `RefreshedWatchWorkoutRows.toggle()` into a small `@MainActor` helper the start slot
  can call: `acknowledgeFailure()`, the start haptic, `start()` / `stop()`. Keep the rows'
  behaviour identical.
- [X] T010 [US1] Rewrite `RefreshedWatchIdlePage` in `Refreshed/RefreshedWatchPages.swift`,
  following [contracts/screens.md](contracts/screens.md) "Start":
  - **Inputs.** Build a `WatchStart` from `model.store.side == .guest`, `model.store.hostName ??
    model.standIn.phonesHostName`, `model.standIn.hosting` (`countLine` when `isSharing`; in
    DEBUG, `WatchDemoLaunch.hosting` overrides it, and `WatchDemoLaunch.guestOf` sets `isGuest`
    and `hostName`), `model.standIn.phonesMatchElsewhere ==
    .canFollow`, `model.standIn.canJoinAgain`, `model.store.isPairReachable`,
    `model.standIn.hostingTrouble == .cannotReachPhone`, `model.workout.isAvailable` and
    `isTracking`.
  - **Layout.** Three `WatchGlassRow`s, centred, in a `VStack`, inside
    `ViewThatFits(in: .vertical) { stack; ScrollView { stack } }`, so it only scrolls when it
    cannot fit (accessibility text sizes). The optional status line sits above the rows, at
    11 pt, in `GlassTheme.secondary`.
  - **Share slot:**
    - `.share` starts hosting and shows `WatchCodeView`;
    - `.sharing` opens a sheet with Code (`WatchCodeView`), Who's on (`WatchGuestsView`) and
      Stop sharing (asks `WatchMenu.stopSharingQuestion`);
    - `.guest` reads "On ⟨host⟩'s sharing", with "Waiting for the next match" under it, and
      asks `WatchMenu.leaveQuestion(host:)` before `model.sharing.leave()`.
  - **Workout slot.** "Start workout", with "Saves to Apple Health" directly under it (spec 002
    FR-007), or "Stop workout" in pink. It calls T009's helper.
  - **Join slot:**
    - `.join` opens `WatchJoinView`;
    - `.getOnPhonesMatch` calls `model.standIn.followThePhone()`;
    - `.joinAgain` calls `model.standIn.joinAgain()`, then opens `WatchJoinView`.
  - **Removed from the page:** the phone's-match banner, the iPhone line, Quick match, Join
    again as its own row, Pause/Resume workout, and `CommitLabel`.
- [X] T011 [US1] In the same view, turn the one-off cards into prompts on the page root:
  - a `.sheet` showing `RefreshedWatchWorkoutFollowCard`'s content while
    `model.follower.stopsAt != nil || model.follower.isAskingToStop`;
  - a `.sheet` for `model.standIn.phoneTurnedAway`, with its title, advice and OK
    (`dismissPhoneTurnedAway()`).

  Keep the between-matches `confirmationDialog` exactly as it is.
- [X] T012 [US1] In `RefreshedWatchPresetsPage` (`Refreshed/RefreshedWatchPages.swift`):
  - Add "Quick match" (`bolt`) as the first row, always, above the presets list or the empty
    note. It uses today's start closure, `configure(.traditional(rules: TraditionalRules(),
    teams: BySide(a: .home, b: .away)))`, through `asksBeforeTakingThePhoneOff`.
  - Keep the "Sharing · N" caption at the top.
  - Put `CommitLabel()` at the foot for now. US6 (T051) moves it to idle Settings.

**Checkpoint**: run the quickstart level 3 rows "SC-001 start screen" on 40 mm and 49 mm.
`swift test` and `scripts/verify.sh` pass.

---

## Phase 4: User Story 2 - Next round and Finish from any court (Priority: P1)

**Goal**: swiping down from any court, or from the warm-up or no-round page, shows the match
actions. They come in the fixed order with absent rows left out, and the watch goes back to
the score after an action (FR-008 to FR-010, FR-031).

**Independent Test**: in a two-court Americano (`-rekkert-demo americano -rekkert-demo-courts
2`), swipe down from each court. It is the same page, with Next round first once the round can
be drawn. Do the same for a friendly, a ladder, winner court and a single match. Each shows
only its own actions, in the fixed order.

### Tests for User Story 2 ⚠️

- [X] T013 [P] [US2] Add a `WatchMenu.actions` test group to `CoreTests/WatchMenuTests.swift`,
  using the fixtures the suite already builds. Each case asserts the exact array. Cover:
  - a single match with points: `[.finish, .discard]`;
  - a single match with none: `[.callOff]`;
  - winner court mid-round: `[.endRound, .finish, .discard]`;
  - a friendly round finished: `[.nextRound(isAnother: false), .finish, .discard]`;
  - a friendly round under way with points: `[.endRound, .finish, .discard]`;
  - a friendly round under way with nothing played: End round is absent;
  - an Americano round done: `[.nextRound(isAnother: false), .finish, .discard]`;
  - an Americano with its plan reached: `[.nextRound(isAnother: true), .finish, .discard]`,
    with `finish` *after* next round, while `roundActions` still lists finish first (the
    classic pin);
  - a ladder with a clock, mid-round: `[.endRound, .pause, .addTime(minutes: 2), …endings]`;
  - a ladder that cannot draw yet: no `.nextRound`;
  - the warm-up: no round actions, and the endings alone;
  - a guest (`canEndSession: false`): `[.leave]`.

  Add one property-style test that walks every fixture and asserts the relative order
  `nextRound < endRound < pause/resume < addTime < finish < discard/callOff/leave`, and that
  `finish` appears at most once. Every existing test in the file stays unchanged and green.

### Implementation for User Story 2

- [X] T014 [US2] In `RekkertCore/Presentation/WatchMenu.swift`, add `WatchMenu.Action` and
  `actions` as in [contracts/engine-api.md](contracts/engine-api.md) and
  [data-model.md](data-model.md): "enabled only, in the fixed order". Build it from the same
  values `init` computes. Store what is needed in new private properties rather than
  recomputing state. Do not change `roundActions`, `endings`, `question(_:)` or
  `roundSettledByNext`. T013 must pass.
- [X] T015 [US2] In `WatchApp/Sources/Views/WatchMenuState.swift`, add:
  - `func tap(_ action: WatchMenu.Action) -> WatchMenu.Confirmation?`, mirroring
    `tap(_ RoundAction)`. Pause, resume and add time act at once and return nil. `.leave`
    returns nil and is handled by the page.
  - `extension WatchMenu.Action { var symbol: String }`, reusing today's symbols:
    - next round: `arrow.right.circle.fill`;
    - end round: `flag.pattern.checkered`;
    - pause: `pause.fill`; resume: `play.fill`;
    - add time: `plus.circle`;
    - finish: `stop.circle`;
    - discard and call off: `trash`;
    - leave: `rectangle.portrait.and.arrow.right`.
- [X] T016 [US2] Create `Refreshed/RefreshedWatchMatchActions.swift` with
  `RefreshedWatchMatchActions`:
  - **Rows.** A `ScrollView` of `WatchGlassRow`s for `WatchMenuState(model:).menu.actions`, in
    order, with no header above the first row (SC-004: three rows visible on 40 mm).
  - **Tints**, as today's `tint(_:)`: end round orange; next round `GlassTheme.accentText`;
    finish, discard and call off `GlassTheme.destructive`.
  - **Confirmations** on the page root: `state.question(_:)` with `confirmLabel`, destructive
    when `endsSession`. On confirm, call `state.perform(_:)` and then
    `@Environment(\.returnToScore)`. Cancel does nothing.
  - **Leave** asks `state.leaveQuestion` and calls `model.sharing.leave()`.
  - **Immediate actions** (pause, resume, add time) call `returnToScore` after the store call.
  - **Empty list.** Show one centred line, "Nothing to do from here", in `GlassTheme.secondary`.
  - **Background.** `.containerBackground(GlassTheme.background, for: .tabView)`.
- [X] T017 [US2] In `Refreshed/RefreshedWatchCourtPage.swift`, make the vertical `TabView` three
  rows: `RefreshedWatchMatchActions().tag(-1)`, then the scoreboard (0), then the court
  controls (1). The order of children is the order on screen. Extend `startPage` so the demo
  page `actions` opens on −1, and `controls` still opens on 1.
- [X] T018 [US2] In `Refreshed/RefreshedWatchMatchActions.swift`, add
  `RefreshedWatchActionsAbove<Content: View>`. It wraps a page in a two-row `.verticalPage`
  `TabView`: actions (−1) above the content (0). It has the same return-to-score rules as
  T004–T006: `returnToScore` in the environment, wrist-down, and `isShown`. In
  `Refreshed/RefreshedWatchRoot.swift`, wrap `RefreshedWatchWarmupPage` and
  `RefreshedWatchNoRoundPage` in it, passing `isShown: selection == 0`.

**Checkpoint**: quickstart level 3 row "SC-004 match actions" on 40 mm. The round rows and
endings are still on today's menu page too, until US6 removes them (FR-027 holds throughout).

---

## Phase 5: User Story 3 - A court's own settings, one swipe below its score (Priority: P1)

**Goal**: court settings offer Swap serve, Swap player, Undo for this court, Swap colours for
this court only, and Fix score. "I'm the … team" is gone, and the watch goes back to the score
after a tap (FR-011 to FR-013, FR-031, FR-032).

**Independent Test**: in a two-court Americano with a point on each court, swipe up on court 1
and use Undo, then Swap colours. Court 1 changes on the watch and on the phone. Court 2 does
not, and the watch is back on court 1's score after each tap.

### Tests for User Story 3 ⚠️

- [X] T019 [P] [US3] Create `CoreTests/CourtColoursTests.swift` (suite "A court's own colours")
  for the `DisplayPreferences` additions in [data-model.md](data-model.md). Cover:
  - `isSwapped(court:) = areColorsSwapped != swappedCourts.contains(court)`, all four
    combinations;
  - `blueSide(court:)` follows it, and `blueSide` equals `blueSide(court: 0)`;
  - `setting(court:swapped:)` keeps `swappedCourts` "sorted, unique, ≥ 0", ignores a negative
    index, and bumps `revision` by one;
  - setting an already-swapped court to swapped changes nothing but `revision`;
  - `isDefault` is false with any court swapped;
  - `reset()` clears the set and bumps `revision`;
  - encoding omits `swappedCourts` when empty ("Encoded only when not empty");
  - decoding JSON without the key gives `[]`;
  - `adopting` takes the higher revision's whole set, and the later `updatedAt` on a tie.
- [X] T020 [P] [US3] In `CoreTests/WireCompatibilityTests.swift`, add the display cases in
  [contracts/wire-and-storage.md](contracts/wire-and-storage.md):
  - a payload from today's build decodes with `swappedCourts == []`;
  - a newer payload decodes in a test-local struct with today's four fields, without
    throwing and with `areColorsSwapped` intact.
- [X] T021 [P] [US3] In `CoreTests/LiveScoreTests.swift`, check two things:
  - `LiveScore` built from a `DisplayPreferences` with `swappedCourts: [1]` carries `[1]`;
  - a `LiveScore` JSON without `swappedCourts` decodes to `[]`.
- [X] T022 [P] [US3] In `SyncTests/SyncTests.swift` ("Watch and phone sync"), add tests next to
  `swappingTheColoursReachesBothDevices` and `aRepeatedFlipInstructionDoesNotUndoItself`:
  - `swappingOneCourtReachesThePhoneAndLeavesTheOthers`: the watch calls
    `toggleCourtColors(1)`, and the phone's `display.isSwapped(court: 1)` becomes true while
    court 0 stays false;
  - `aRepeatedCourtSwapDoesNotUndoItself`;
  - `swappingTheSameCourtOnBothAtOnceSettlesTheSame`: both devices swap court 1 while out of
    contact and then reconnect, and both hold the same `DisplayPreferences`.

### Implementation for User Story 3

- [X] T023 [US3] In `RekkertCore/Persistence/DisplayPreferences.swift`, add:
  - `swappedCourts: [Int]` ("Sorted, unique, ≥ 0. Encoded only when not empty; decoded with
    `decodeIfPresent ?? []`");
  - `isSwapped(court:)` and `blueSide(court:)`, with `blueSide` returning
    `blueSide(court: 0)`;
  - `setting(court:swapped:at:)`.

  Also carry `swappedCourts` through `setting(mirrored:)` and `setting(colorsSwapped:)`, so
  those setters keep the set, and clear it in `reset()`. Update `isDefault`, the `CodingKeys`,
  `init(from:)`, and add `encode(to:)` so an empty set is omitted. T019 and T020 must pass.
- [X] T024 [P] [US3] In `RekkertCore/Presentation/LiveScore.swift`, add `swappedCourts: [Int]`
  (`decodeIfPresent ?? []`). Fill it from `display.swappedCourts` wherever `colorsSwapped` is
  filled from `display.areColorsSwapped`. T021 must pass.
- [X] T025 [US3] In `RekkertSync/MatchStore.swift`, add `setCourtColorsSwapped(_ court: Int, _
  swapped: Bool)`, which does nothing if unchanged and otherwise calls `apply(display.setting(court:
  swapped:), publish: true)`, and `toggleCourtColors(_ court: Int)`. T022 must pass.
- [X] T026 [P] [US3] In `Shared/TeamColors.swift`, give `TeamPalette`:
  - `var swappedCourts: Set<Int> = []`;
  - `init(display: DisplayPreferences)`;
  - a `team(_:)` that uses `(isSwapped != swappedCourts.contains(court))` in place of
    `isSwapped`.

  Do the same for `RefreshedPalette` in `Shared/Refreshed/GlassTheme.swift`. `court(_:)` keeps
  only setting the index.
- [X] T027 [P] [US3] In `Widgets/Sources/LiveScoreViews.swift`, have `palette` pass
  `swappedCourts` into `TeamPalette`. In `Widgets/Sources/Refreshed/RefreshedLiveScoreViews.swift`,
  give `RefreshedLivePalette` the same `swappedCourts` handling as `RefreshedPalette`, and fill
  it from `LiveScore.swappedCourts`.
- [X] T028 [US3] Build both palettes with `init(display: model.store.display)` in
  `App/Sources/Views/RootView.swift`, `App/Sources/Board/BoardScene.swift` and
  `WatchApp/Sources/Views/WatchRootView.swift`. Then audit the code by grepping for
  `TeamPalette(` and `RefreshedPalette(`. No palette for a live match may be built from
  `areColorsSwapped` alone.
- [X] T029 [US3] In `WatchApp/Sources/WatchSidePreferences.swift`:
  - Give `layout(court:display:session:)` a `courtIndex: Int` parameter, and use
    `display.isSwapped(court: courtIndex)` where it reads `display.areColorsSwapped`.
  - Make `nearTeam(display:board:)` fall back to `display.blueSide(court: board.court)`.
  - Update the callers: `WatchBoard.layout` (`WatchApp/Sources/Views/WatchBoard.swift`) passes
    `court`, and `WatchMenuState.layout` passes 0.
- [X] T030 [US3] Rewrite the rows of `RefreshedWatchCourtControls` in
  `Refreshed/RefreshedWatchCourtControls.swift` per [contracts/screens.md](contracts/screens.md)
  "Court settings", in this order:
  1. Swap serve;
  2. Swap player;
  3. Undo (`arrow.uturn.backward`, calls `board.undo()`, `.disabled(!board.canUndo)`);
  4. Swap colours (calls `model.store.toggleCourtColors(board.court)`);
  5. Fix score (unchanged steppers).

  Remove the "I'm the ⟨colour⟩ team" row. Every single-tap row calls
  `@Environment(\.returnToScore)` after its store call. The steppers never do. Leave the
  court label and the phone's-match banner where they are for now; US5 moves the banner.

**Checkpoint**: quickstart level 3 row "Court settings", and level 4 step 3. The classic look,
launched with `-rekkert-demo-look classic`, still has "I'm the … team", and it draws each court
in that court's own colours.

---

## Phase 6: User Story 4 - "Me" for every kind of match (Priority: P2)

**Goal**: Me is offered in every format: players where they are named, teams where not. It
decides the near end and the buzz, names the wearer in Who's on, and is shared with the
wearer's own iPhone. Nothing is asked at match start (FR-020 to FR-026, FR-034).

**Independent Test**: in a friendly with named players (`-rekkert-demo friendly`), set Me to
one player on the menu page. Over three rounds, that player's team is at the near end each
time. In a quick match, set Me to the orange team, and the serve badge is drawn from the
orange end.

### Tests for User Story 4 ⚠️

- [X] T031 [P] [US4] Create `CoreTests/MeRosterTests.swift` (suite "Who the wearer is") against
  `MeChoice` and `MeRoster` in [contracts/engine-api.md](contracts/engine-api.md). Cover:
  - **`options(in:)`:**
    - a tournament lists every player, with "Nobody" first;
    - a friendly lists its players;
    - a quick match with no names lists `Nobody, .side(.a, nil), .side(.b, nil)`, titled with
      the teams' names;
    - a match with both teams named lists the four named players as `.side(side, name)`;
    - one team named and the other not lists the named players, then the unnamed team as
      `.side(side, nil)`.
  - **`side(of:in:round:court:)`:**
    - tournament: the player's side on their court, nil on another court;
    - friendly: the side per round over three rounds where the player changes team, nil while
      sitting out;
    - fixed teams: the side.
  - **A player who left (spec 008):** still listed, and nil on rounds they are not in.
  - **`title`:** "Me: Ada", "Me: Them", "Me: Not set".
  - **`name`:** the player's name, the picked name, and nil for a bare team.
  - **`choice(named:in:)`:** finds a player in a tournament, a friendly and a fixed-team match,
    and gives nil for an unknown name.
  - **`buzzSide`:** a tournament returns nil on another court and while sitting out; a
    friendly follows Me per round and uses the fallback while sitting out; with no Me it
    returns the fallback.
- [X] T032 [P] [US4] In `CoreTests/HapticTests.swift`, add:
  - `mySide` round-trips through JSON;
  - `choosing(side:)` clears `me`, and `choosing(me:)` clears `mySide`;
  - `setting(mode:…)` keeps `mySide`;
  - a new value has `schema == 3`;
  - a schema-2 payload decodes with `mySide == nil`;
  - a schema-3 payload whose `mySide` key is missing, as a schema-2 build re-saving would
    write it, decodes with `schema == 2`;
  - `adopting` prefers the schema-3 copy at equal revisions.
- [X] T033 [P] [US4] In `CoreTests/WireCompatibilityTests.swift`, add the haptics cases in
  [contracts/wire-and-storage.md](contracts/wire-and-storage.md):
  - a schema-3 payload with `mySide` decodes in a test-local struct shaped like today's
    `HapticPreferences`, with `me` optional, without throwing and with every buzz field
    intact;
  - a player Me still encodes under `me` as `{ session, player }`.
- [X] T034 [P] [US4] In `SyncTests/SyncTests.swift`, add:
  - `meAsATeamReachesThePhone`: the watch calls `setMe(.side(.b, name: nil))`, and the phone's
    `meChoice` equals it;
  - `meIsForgottenWhenTheNextMatchStarts`: once a new session starts, `meChoice == nil` on
    both devices;
  - `playingAsOnThePhoneSetsMeInAFriendly`: the phone calls `identify(as: "Eve")` in a
    friendly, and the watch's `meChoice` becomes `.player(eve)`.
- [X] T035 [P] [US4] In `SyncTests/WhoIsOnTests.swift`, add:
  - on a shared friendly, a guest whose store calls `setMe(.player(eve))` is listed as "Eve"
    in the host's Who's on;
  - a guest who sets a bare team Me keeps the name they joined with;
  - on a shared quick match with named players, a guest who picks "Kari" is listed as "Kari".

### Implementation for User Story 4

- [X] T036 [US4] In `RekkertCore/Persistence/HapticPreferences.swift`, add:
  - `MySide` ("`session`, `side`, `name: String?`") and `mySide: MySide?`;
  - `choosing(side:at:)`.

  Make `choosing(me:)` clear `mySide`, and carry `mySide` through `setting(...)` the way `me`
  is carried. Raise `currentSchema` to 3. Always encode the `mySide` key (`null` when unset)
  so its presence marks schema 3. Extend the cap in `init(from:)` to `min(saved,
  contains(.mySide) ? 3 : contains(.workoutOnMatchStart) ? 2 : 1)`. Never nest a side inside
  `me` (research D-6). T032 and T033 must pass.
- [X] T037 [US4] Create `RekkertCore/Presentation/MeRoster.swift` with `MeChoice` and
  `MeRoster` as in [contracts/engine-api.md](contracts/engine-api.md) and
  [data-model.md](data-model.md).
  - Friendly sides come from `rounds[round].teams`.
  - Tournament sides come from `side(of:round:court:)`.
  - Fixed-team formats return the side.
  - "Nobody" always heads the list.
  - `buzzSide` follows the rule in data-model.md.

  T031 must pass.
- [X] T038 [US4] In `RekkertSync/MatchStore.swift`, add:
  - `meChoice` (current session only: `.player` from `haptics.me`, `.side` from
    `haptics.mySide`);
  - `setMe(_ choice: MeChoice?)`, which publishes through `apply(_:publish:)` and then calls
    `identifyAsMe()`.

  Then change three existing members:
  - `setMe(_ player: PlayerID?)` becomes a wrapper over the new one;
  - `identifyAsMe()` renames to `MeRoster.name(…)` in every format, keeps `guard role != .solo`,
    and does nothing for a bare team;
  - `identify(as:)` and `reidentify()` use `MeRoster.choice(named:in:)` in every format.

  T034 and T035 must pass.
- [X] T039 [US4] In `WatchApp/Sources/Views/WatchBoard.swift`, make `playingAs` return
  `model.store.meChoice.flatMap { MeRoster.side(of: $0, in: state, round: round, court: court) }`.
  Keep `nearTeam`'s fallback order: Me's side, then the per-board answer, then
  `blueSide(court:)`.
- [X] T040 [US4] In `WatchApp/Sources/WatchHaptics.swift`, change `me` to `() -> MeChoice?`.
  `heard(_:)` calls `MeRoster.buzzSide(round: point.round, court: point.court, me: me(), in:
  state, fallback: sides?.nearTeam(…) ?? .a)` and returns when it is nil. No other rule stays
  in the watch app (Principle I). In `Shared/AppModel.swift`, wire `haptics.me = { [store] in
  store.meChoice }`. Apply `WatchDemoLaunch.me` in DEBUG, beside the other watch demo setup:
  - a name: `MeRoster.choice(named:in:)`;
  - `a` / `b`: `.side(.a/.b, name: nil)`.
- [X] T041 [US4] In `Refreshed/RefreshedWatchMenu.swift`, replace the tournament-only Me row with
  one row for every state:
  - title `MeRoster.title(model.store.meChoice, in: state)`, symbol `person.crop.circle`;
  - a sheet on the page root listing `MeRoster.options(in: state)`;
  - team options get a `Circle` swatch in `palette.court(0).color(side)`;
  - choosing calls `model.store.setMe(option.choice)`.

  Accessibility hint: "Your end of the court, and your points when the watch buzzes", plus
  " Only your court buzzes." in a tournament. US6 keeps this row when the menu becomes
  Settings.

**Checkpoint**: quickstart level 4 steps 5–7. The phone's tournament "Playing as" still works.

---

## Phase 7: User Story 5 - The scoreboard says how the court stands (Priority: P2)

**Goal**:

- the top line always shows the court status, shortened when space is tight;
- link trouble adds a warning symbol;
- the heart always shows a number or "––";
- the sharing status sits at the top of the menu page (FR-014 to FR-017).

**Independent Test**: `-rekkert-demo americano -rekkert-demo-courts 2
-rekkert-demo-watch-hosting 3/8 -rekkert-demo-workout` on 40 mm. The top line reads "Round … ·
… to play" or its compact form, and the heart shows 148. With `-rekkert-demo-watch-link down`,
the status stays and a yellow triangle appears.

### Tests for User Story 5 ⚠️

- [X] T042 [P] [US5] In `CoreTests/WatchCourtTests.swift`, add `linkTrouble` cases:
  - the trouble text is returned as given;
  - `isPhoneOnAnotherMatch` gives "Your iPhone is on Eve's match", or "…a shared match"
    without a name;
  - nil when in step;
  - **never** "Sharing · …": there is no hosting parameter, and a test asserts that a hosting
    `notice` and `linkTrouble` differ.

  The existing `notice` tests stay unchanged.
- [X] T043 [P] [US5] Create `CoreTests/CourtStatusLineTests.swift` (suite "The court status,
  short"). It asserts `compactDetail` for each `detail` form, matching
  [data-model.md](data-model.md):
  - "R3 · 7 to play"
  - "R3 · Ada & Bob won"
  - "Set 2"
  - "TB 7"
  - "STB 10"
  - "Set 2 · SD"
  - "11 to play"

  Also cover a friendly round stopped ("R2 · stopped"), a ladder deciding point
  ("R3 · deciding point") and a point-count finish ("Us won").

### Implementation for User Story 5

- [X] T044 [US5] In `RekkertCore/Presentation/WatchCourt.swift`, add
  `linkTrouble(linkTrouble:isPhoneOnAnotherMatch:phonesHostName:)` and leave `notice`
  unchanged. In `WatchApp/Sources/Views/WatchBoard.swift`, add `linkTrouble: String?`. It
  calls the new function and keeps the DEBUG `WatchDemoLaunch.link` and
  `phonesMatchElsewhere` overrides that `linkNotice` has. T042 must pass.
- [X] T045 [US5] In `RekkertCore/Presentation/ScoreboardSnapshot.swift`, add `compactDetail:
  String`. Set it beside `detail` in every builder (traditional, friendly, point count,
  winner court, Americano/Mexicano courts, ladder courts), using the forms in T043. Default it
  to `detail` wherever a builder has no shorter form. T043 must pass.
- [X] T046 [US5] Rebuild the header of `RefreshedWatchScoreboard` in
  `Refreshed/RefreshedWatchCourtPage.swift`, per [contracts/screens.md](contracts/screens.md)
  "Score":
  - **Status.** `ViewThatFits(in: .horizontal) { Text(snapshot.detail); Text(snapshot.compactDetail) }`,
    with `lineLimit(1)` and `minimumScaleFactor(0.7)` on the last. It keeps today's
    sudden-death tint and drops the yellow notice text.
  - **Warning.** When `board.linkTrouble != nil`, show `Image(systemName:
    "exclamationmark.triangle.fill")` in yellow after the status, with
    `accessibilityLabel(board.linkTrouble)`.
  - **Heart capsule.** `.fixedSize()` and `.layoutPriority(1)`. It shows
    `Text(beats)` or `Text("––")` whenever the workout is running, and the pause symbol,
    unchanged, when paused.
  - **Clock.** Size it from a hidden `Text("00:00")` with the timer in an overlay, in place of
    `.fixedSize()` on the timer itself, so it cannot claim the width of `.distantFuture`.
    Give it `.layoutPriority(1)`.

  Add no animation. `scripts/verify.sh`'s grep must stay clean.
- [X] T047 [US5] In `Refreshed/RefreshedWatchMenu.swift`, make the top `status` block match
  FR-017, in this order:
  1. "Sharing · \(hosting.countLine)" while hosting and sharing (DEBUG:
     `WatchDemoLaunch.hosting`);
  2. today's iPhone line;
  3. the link statuses;
  4. `RefreshedWatchPhonesMatchBanner()`.

  Remove `RefreshedWatchPhonesMatchBanner()` from `Refreshed/RefreshedWatchCourtControls.swift`.

**Checkpoint**: quickstart level 3 rows "SC-006 header while sharing", "SC-007 heart on the
scoreboard" and "Link trouble", on 40 mm and 49 mm, at the default text size and at the
largest non-accessibility one.

---

## Phase 8: User Story 6 - Settings to the right (Priority: P3)

**Goal**: the menu page becomes Settings and sits right of the last court, before Standings. It
holds only what belongs to neither the match nor a court, and a short Settings exists before
any match (FR-007, FR-017 to FR-019, FR-033).

**Independent Test**: in a match, swipe right past the last court. Settings shows every row in
FR-018 and none of the match actions or court rows, and Standings is one more swipe in a
tournament. With no match, swipe right past Presets. Settings shows iPhone reach, Layout,
Serve, Sides, Buzz and the version.

**Depends on**: US2 (T016–T018) and US3 (T030). This phase removes the menu's round rows,
endings and Undo, which are only safe to remove once they live elsewhere (FR-027).

### Implementation for User Story 6

- [X] T048 [US6] Rename `Refreshed/RefreshedWatchMenu.swift` to
  `Refreshed/RefreshedWatchSettings.swift`, and the type to `RefreshedWatchSettings`. Remove:
  - the title and plan-progress header;
  - `rounds`, except the Me row from T041;
  - the Undo row;
  - `ending`, along with its leave and confirmation dialogs.

  Order the rest as in [contracts/screens.md](contracts/screens.md) "Settings":
  1. status (T047);
  2. sharing rows;
  3. `RefreshedWatchWorkoutRows()`;
  4. Me;
  5. Layout, Serve, Sides, Swap sides, Buzz, Swap phone sides;
  6. Join a match / Join again;
  7. `CommitLabel()`.

  Keep the `menu-sides` scroll anchor and the `code` demo.
- [X] T049 [US6] Give `RefreshedWatchSettings` an idle form for `model.store.state == nil`:
  - the iPhone reach line;
  - Layout, Serve, Sides and Buzz rows, the same rows as in a match;
  - `CommitLabel()`.

  Nothing else: no Me, no Swap sides, no Swap phone sides, no sharing, workout or join rows
  (FR-033).
- [X] T050 [US6] In `Refreshed/RefreshedWatchRoot.swift`:
  - In `WatchDeck`, rename `menu` to `settings` (same value, 1001), and update every reference
    in the refreshed files.
  - Reorder every match deck to: workout, the court page(s) (or the warm-up / no-round
    page), `RefreshedWatchSettings().tag(WatchDeck.settings)`, then `RefreshedWatchStandingsPage`
    in tournaments.
  - Make the idle deck: workout, start, Presets, `RefreshedWatchSettings().tag(WatchDeck.settings)`.
    Add `WatchDeck.settings` to the idle `.task`'s allowed tags.
  - In `openDemoPage()`, map `settings`, `menu`, `menu-sides` and `code` to `WatchDeck.settings`.
- [X] T051 [US6] Remove `CommitLabel()` from the foot of `RefreshedWatchPresetsPage`
  (`Refreshed/RefreshedWatchPages.swift`), where T012 put it. It now lives in Settings.
- [X] T052 [US6] Move the tournament plan's progress line (`plan.progress`), dropped from the
  menu in T048, to the top of `RefreshedWatchStandingsPage` (`Refreshed/RefreshedWatchPages.swift`),
  under "Standings", in `GlassTheme.secondary`.

**Checkpoint**: quickstart level 3 rows "Settings" and "Idle Settings". The FR-027 audit
(T057) passes.

---

## Phase 9: Polish & Cross-Cutting Concerns

- [X] T053 [P] In `RekkertCore/Help/HelpCatalog.swift`, make three changes per
  [contracts/screens.md](contracts/screens.md) "Help and README":
  - `watch.score`'s "Swipe or turn" page gains a "New look:" item: "Down: Next round and
    Finish. Up: this court. Right: settings.";
  - `watch.fixes` gains an Undo item (`arrow.uturn.backward`, "Takes back this court's last
    point.") and notes that Swap colours acts on this court in the new look;
  - `watch.menu`'s Me item says "New look: in Settings, for any match".

  Run `swift test --package-path Packages/RekkertKit --filter HelpTests`. Every symbol the new
  rows use must have a help item, including `exclamationmark.triangle.fill` and `bolt`.
- [X] T054 [P] In `README.md`, describe the new look's watch pages:
  - In "The look" (around lines 302–327) and the workout section: start, Presets, Settings;
    down for match actions, up for court settings; Me in any match; colours per court.
  - In the demo-flag list (around lines 963–977), add `actions`, `settings`,
    `-rekkert-demo-watch-me` and `-rekkert-demo-watch-hosting`, plus the existing flags the
    README omits (research R-9).
- [X] T055 [P] In `scripts/shots.sh`, add two refreshed-look raw shots:
  - `watch-actions.png` (`-rekkert-demo americano -rekkert-demo-courts 2
    -rekkert-demo-watch-page actions`);
  - `watch-score-workout.png` (`"${SCORE[@]}" -rekkert-demo-workout`).

  Do not add them to the docs or store copies.
- [X] T056 Check that `scripts/verify.sh`'s animation grep (around lines 40–45) still lists
  every file that draws the score. Add any file the scoreboard moved into.
- [X] T057 FR-027 audit: walk the "Where today's controls go" table in spec.md row by row in
  the simulator, and confirm each control is reachable where the table says. Record anything
  missing as a new task here before closing the feature.
- [ ] T058 VoiceOver pass (FR-030). Turn VoiceOver on in the watch simulator, or use
  Accessibility Inspector. Walk the start screen, Presets, a court's match actions, score and
  court settings (reach the pages above and below with the three-finger swipe), Settings, and
  Settings before a match. Every row must read its title and state. The warning symbol must
  read the trouble, and the heart must read beats per minute. Fix any unlabelled control in
  the file that draws it.
- [ ] T059 Run the whole of [quickstart.md](quickstart.md):
  - level 1: `swift test`;
  - level 2: `scripts/verify.sh`;
  - level 3: shots with `--raw` on "Apple Watch SE 3 (40mm)" and "Apple Watch Ultra 3
    (49mm)", and `REKKERT_BOARD_WATCH="Apple Watch SE 3 (40mm)" REKKERT_BOARD_LOOK=refreshed
    scripts/board-at-rest.sh`;
  - level 4 on a wrist.

---

## Dependencies & Execution Order

### Phase dependencies

- **Setup (Phase 1)**: none.
- **Foundational (Phase 2)**: after T001. Blocks US2 and US3 only.
- **US1 (Phase 3)**: after Phase 1. It does not need Phase 2.
- **US2 (Phase 4)** and **US3 (Phase 5)**: after Phase 2. They are independent of each other,
  but T017 and T030 both touch court-page files, so land T017 before T030 if both are in
  flight.
- **US4 (Phase 6)**: after Phase 1. It is independent of US1–US3, but T041 edits the menu
  file.
- **US5 (Phase 7)**: after Phase 1. T046 edits `RefreshedWatchCourtPage.swift` after T017.
  T047 edits the menu file after T041.
- **US6 (Phase 8)**: after US2, US3, US4 (T041) and US5 (T047). It rewrites the menu file
  last.
- **Polish (Phase 9)**: after the stories it documents.

### Shared files (do these in order, never in parallel)

| File | Tasks, in order |
|---|---|
| `Refreshed/RefreshedWatchCourtPage.swift` | T004 → T005 → T006 → T017 → T046 |
| `Refreshed/RefreshedWatchRoot.swift` | T006 → T018 → T050 |
| `Refreshed/RefreshedWatchMenu.swift` → `RefreshedWatchSettings.swift` | T041 → T047 → T048 → T049 |
| `Refreshed/RefreshedWatchPages.swift` | T010 → T011 → T012 → T051 → T052 |
| `Refreshed/RefreshedWatchCourtControls.swift` | T030 → T047 |
| `RekkertSync/MatchStore.swift` | T025 → T038 |
| `WatchApp/Sources/Views/WatchBoard.swift` | T029 → T039 → T044 |
| `CoreTests/WireCompatibilityTests.swift` | T020 → T033 |
| `SyncTests/SyncTests.swift` | T022 → T034 |

### Within each story

The tests come first and must fail for the stated reason. Then RekkertCore, then
`MatchStore`, then the watch views, then the checkpoint.

## Parallel Examples

```text
# Phase 1, after T001:
T002 scripts/shots.sh --raw   ‖   T003 WatchDemoLaunch flags

# US1, tests and helpers together:
T007 WatchStartTests   ‖   T008 WatchStart   (T008 after T007 is written)   ‖   T009 workout helper

# US3, all tests at once, then the independent pieces:
T019 CourtColoursTests ‖ T020 WireCompatibility (display) ‖ T021 LiveScoreTests ‖ T022 SyncTests
T024 LiveScore ‖ T026 palettes ‖ T027 widget palettes   (after T023)

# US4, all tests at once:
T031 MeRosterTests ‖ T032 HapticTests ‖ T033 WireCompatibility (haptics) ‖ T034 SyncTests ‖ T035 WhoIsOnTests

# US5, both tests at once:
T042 WatchCourtTests ‖ T043 CourtStatusLineTests

# Polish:
T053 HelpCatalog ‖ T054 README ‖ T055 shots.sh
```

## Implementation Strategy

### MVP first

1. Phase 1, then Phase 3 (US1). The start screen fits and Quick match is in Presets. Ship it
   to TestFlight on its own if wanted. It touches nothing in a match.
2. Phase 2, then US2 and US3: the three-row courts. This is the core of the request.
3. Validate with the quickstart, levels 1–3, on 40 mm.

### Incremental delivery

1. Setup → US1 → TestFlight.
2. Foundational → US2 → US3 → TestFlight. At this point the menu page still holds everything
   too, so nothing is lost.
3. US4 (Me) and US5 (header and heart) → TestFlight.
4. US6 (Settings) → Polish → TestFlight with the full quickstart.

## Notes

- Every story's checkpoint ends with `swift test --package-path Packages/RekkertKit` and
  `scripts/verify.sh` passing.
- Commit per task or logical group with jj (`jj commit -m "feat(look): …"`), following the
  conventional-commit style in the history. No AI attribution trailers.
- If a task finds the code differs from research.md (a moved type, a renamed member), follow
  the code, and note the difference in the task's commit message.

## Phase 10: Convergence

- [X] T060 In `RekkertCore/Presentation/MeRoster.swift`, mark a tournament player who has left (`Tournament.isAway(_:)`) as gone: "Me: Ada · left" in `title(_:in:)`, and "Ada · left" as that player's option title in `options(in:)`, keeping them choosable; add the cases to `CoreTests/MeRosterTests.swift` first per spec Edge Cases ("Me still names them, marked as gone") (partial)
- [ ] T061 Decide whether the classic look's board and buzz may follow Me outside tournaments, now that `WatchBoard.playingAs` and `WatchHaptics.heard` resolve it through `MeRoster` for both looks; either limit that to the new look (`model.look == .refreshed`) in `WatchApp/Sources/Views/WatchBoard.swift` and `WatchApp/Sources/WatchHaptics.swift`, or record that it is accepted in research.md D-6 per FR-028 (contradicts)
- [X] T062 Add `aCourtsOwnColoursOutlastTheRound` to `SyncTests/FriendlySyncTests.swift` (or `SyncTests/SyncTests.swift` with a friendly configured): swap court 0's colours on the watch, end the round and draw the next, and expect `display.isSwapped(court: 0)` still true on both devices per FR-032 and Constitution III (partial)
- [X] T063 Give `watch.score` in `RekkertCore/Help/HelpCatalog.swift` its own "New look" item ("Down: Next round and Finish. Up: this court. Right: settings.") with a `HelpSpot` on the picture, and put "Swipe or turn"'s example back to "Started with the wrong server? Swipe up to Swap serve."; run `HelpTests` per plan D-11 and contracts/screens.md "Help and README" (partial)
- [X] T064 Show `RefreshedWatchPhonesMatchBanner()` at the top of `RefreshedWatchSettings` before a match as well as in one (`Refreshed/RefreshedWatchSettings.swift`), so "Your iPhone can't reach the host" and the phone out of reach are still said somewhere when the wrist cannot follow the phone's match per FR-027 (partial)
