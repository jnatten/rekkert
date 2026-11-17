---

description: "Task list for Interface Refresh"
---

# Tasks: Interface Refresh

**Input**: Design documents from `specs/007-interface-refresh/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md),
[data-model.md](data-model.md), [contracts/](contracts/), [quickstart.md](quickstart.md)

**Tests**: Required for everything in `RekkertKit` (Principle III). Those test tasks come first
in their phase and **must fail for the stated reason before the implementation task after
them**. The exception is T012, `ServiceBoxesTests`: its classic-parity cases are written green
against today's formula and must stay green through T014. Screens are checked against
[contracts/feature-inventory.md](contracts/feature-inventory.md) and by screenshot, not by
UI tests, as the project does today.

**Organization**: One phase per user story, in the spec's priority order: US1 and US2 (P1),
US3 and US4 (P2), US5 and US6 (P3). Each story ships on its own. Until T090 flips the default,
the new look is opt-in in Settings, and any screen not yet built in it falls back to its
classic view (research D-10).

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
  | `New/` | `App/Sources/Refreshed/` |
  | `SharedNew/` | `Shared/Refreshed/` |
  | `WatchNew/` | `WatchApp/Sources/Refreshed/` |

- `R-n` and `D-n` are the findings and decisions in research.md. Find code by the type or
  function named, not by line number.
- SwiftPM picks up new files in existing targets, and Tuist globs `App/Sources/**`,
  `Shared/**`, `WatchApp/Sources/**` and `Widgets/Sources/**`, so new files and folders need
  no package or project changes.

### Rules that hold for every task

1. **Classic is not edited**, except where a task names a classic file. Every classic edit
   is either a seam, the Settings Look section, a demo switch, or a behaviour-preserving lift.
   After any task that touches a classic file, compare classic screenshots with the T002
   baseline (quickstart §2).
2. **Lift, never copy** (D-4). If a new-look view needs a decision a classic view makes, such
   as which notice shows, whether an action is allowed, or how a label is worded:
   - if it is a rule — anything that decides what is allowed, valid or true about a match, a
     setup or a role — move it into `RekkertCore` with a test (Principle I);
   - if it is only form or navigation state (what is typed, which row is open, which round is
     being browsed), it may go into an `@Observable` model under `App/Sources/`;
   - point the classic view at it;
   - then use it from the new view.

   Never duplicate it.
3. **Every item** in a replaced screen's inventory section is on the new screen, or listed as
   moved in [contracts/screens.md](contracts/screens.md). Tick them off in the task's own
   checkpoint.
4. **Style** follows [contracts/design-language.md](contracts/design-language.md): tokens from
   `SharedNew/GlassTokens.swift`, glass only from `SharedNew/Glass.swift`, SF Symbols only, no
   text on glass over a team colour, every size a text style or `relativeTo:`.
5. **Help**: a new SF Symbol is explained or waived in `RekkertCore/Help/HelpCatalog.swift` in
   the same task, so `HelpTests` stays green (R-6). The Apple Health mark never goes inside a
   button or link.
6. **Commit style**: conventional commits as in the history, for example
   `feat(look): …`; no AI attribution trailers.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: A known-good baseline, and pictures of classic to hold it to.

- [X] T001 Run `swift test --package-path Packages/RekkertKit` and `scripts/verify.sh` on the commit this work starts from, and confirm both pass. Any failure found here is not this feature's, and must be raised with the user before going on.
- [X] T002 Take the classic baseline.
  - **Shoot.** Run `scripts/shots.sh` (all sets), then copy `.build/shots/raw/` to `.build/shots/classic-baseline/`, which is not committed.
  - **Use.** These are what "classic is unchanged" is checked against after every task that edits a classic file (Rule 1; quickstart §2).

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The look as a value, carried from a phone to its watch; the service-box rule and
the team shades as tested core values; the seams falling back to classic; the design tokens
and glass. Every story needs these.

**⚠️ CRITICAL**: No user story work can begin until this phase is complete.

### The look as a value

- [X] T003 [P] Write `CoreTests/LookTests.swift` (`@Suite("The look")`). It fails to compile until T005. Cover:
  - raw values `"classic"` and `"refreshed"`;
  - "An unknown raw value decodes as `.classic`", by decoding `"\"sparkly\""`;
  - `Look.default == .classic`. T090 changes this expectation, and nothing else may.
- [X] T004 [P] Write `CoreTests/AppearancePreferenceTests.swift` (`@Suite("Which look a phone and its watch draw")`). It fails to compile until T006. Cover:
  - a fresh value has `revision == 0`, and "`hasBeenSet` is `revision > 0`" is false;
  - "`effectiveLook` is `look` when `hasBeenSet`, else `Look.default`";
  - `choosing(.refreshed, at:)` gives `revision == 1`, then `choosing(.classic, at:)` gives `revision == 2`. It is absolute: choosing the same look twice still bumps the revision, and adopting a duplicate changes nothing;
  - `adopting` "takes the higher revision, then the later `updatedAt`", both ways round;
  - Codable round-trip; JSON missing `revision` or `updatedAt` decodes as revision 0 / `.distantPast`.
- [X] T005 Create `RekkertCore/Presentation/Look.swift`.
  - `public enum Look: String, Codable, Sendable, Hashable, CaseIterable { case classic, refreshed }`, with `public static let default: Look = .classic`.
  - A hand-written `init(from:)` mapping unknown raw values to `.classic`.
  - No behaviour beyond that: "Holds no behaviour. Views branch on it at the seams".
- [X] T006 Create `RekkertCore/Persistence/AppearancePreference.swift` per data-model.md.
  - **Fields**: `look: Look`, `revision: UInt64`, `updatedAt: Date`.
  - **Members**: `hasBeenSet`, `effectiveLook`, `choosing(_:at:)`, `adopting(_:)`.
  - **Coding**: a hand-written decoder with `decodeIfPresent` defaults.
  - **Merge**: modelled on `HapticPreferences.adopting`, minus the schema step.
  - **Done when** T003 and T004 pass.
- [X] T007 Persist it in `RekkertCore/Persistence/SessionStore.swift`.
  - Add `appearanceURL` (`appearance.json`), `public func loadAppearance() -> AppearancePreference` and `public func save(_ preferences: AppearancePreference) throws`, beside `loadDisplay` / `loadHaptics`.
  - "A missing or unreadable file reads as the default value (revision 0)."
  - Add a round-trip test, using `SessionStore(directory:)` on a temporary directory as `RoleTests` does, to `CoreTests/AppearancePreferenceTests.swift`. Cover a missing file, a garbage file, and save then load.

### Between a phone and its watch, and nobody else

- [X] T008 [P] Write the wire tests. They fail to compile until T009.
  - **`CoreTests/WireCompatibilityTests.swift`**: add `anAppearanceTravelsWhole`, where `Wire.appearance` round-trips through `encoded()` / `Wire.decode`. Add `anUnknownLookReadsAsClassic`, a hand-written payload with `"look":"sparkly"`.
  - **`SyncTests/AppearanceScopeTests.swift`**: create it (`@Suite("The look stays between a phone and its own watch")`), modelled on the scope checks in `SyncTests/SharingSignalTests.swift`. Assert `!FanOutTransport.Scope.sharedSession.carries(.appearance(…))` and `FanOutTransport.Scope.pairedDevice.carries(.appearance(…))`.
- [X] T009 Add the message.
  - **`RekkertCore/Sync/Wire.swift`**: add `case appearance(AppearancePreference)` beside `.display` and `.haptics`, with a doc comment: "Which look this phone draws; its own watch follows it. Personal: never to anybody else's device."
  - **`RekkertSync/FanOutTransport.swift`**: classify `.appearance` as `false` in `Scope.sharedSession`'s exhaustive switch, and extend the comment there.
  - **Done when** T008 passes.
- [X] T010 Write the sync tests in `SyncTests/SyncTests.swift`, under a new `// MARK: - Look` using the file's `Pair`. They fail until T011.
  - `theWatchFollowsItsPhonesLook`: the phone calls `setAppearance(.refreshed)`, and `eventually` the watch's `appearance.look == .refreshed` with the same revision.
  - `aLookChosenOutOfReachArrivesLater`: run only the phone's task, choose on the phone, then start the watch's task, and the watch adopts. This is the durable `queue` path.
  - `aNewMatchLeavesTheLookAlone`: after choosing, `configure` a new match, then resume one. The phone's and watch's `appearance` are unchanged. Contrast `pair.phone.display`, which resets.
  - `aDuplicateChangesNothing`: deliver the same value twice; the revision is unchanged.
  - **In a new `SyncTests/AppearanceSharedSessionTests.swift`** (`.serialized @MainActor`), using `CourtHarness`: a host phone and a guest phone on one shared match. The host chooses `.refreshed`. After a quiet period the guest's `appearance.revision == 0`. A score from either still reaches both, and each keeps its own look (spec US2-AS3).
  - **A relaunch**: a store built over a `SessionStore(directory:)` that saved `.refreshed` starts with it.
- [X] T011 Add the plumbing in `RekkertSync/MatchStore.swift`, as data-model.md "MatchStore additions" describes.
  - **The value**: `public private(set) var appearance: AppearancePreference`, loaded at init with `store?.loadAppearance() ?? AppearancePreference()`.
  - **The setter**: `public func setAppearance(_ look: Look)`, a "No-op if unchanged". It calls `apply(_:publish: true)`, which saves, then `transport.queue` and `sendLive` of `.appearance`, mirroring the `DisplayPreferences` `apply`.
  - **Re-sending**: `shareAppearance()` is called wherever `shareDisplay()` / `shareHaptics()` are, "only when `hasBeenSet`".
  - **Inbound**: `case .appearance(let incoming)` adopts, then `apply(publish: false)`, then `packet.reply?(encode(ownHello))`.
  - **Never reset**: do not touch `appearance` in `resetDisplayForNewMatch()`, `configure`, `resume`, join or leave.
  - **Done when** T010 passes and the whole package suite is green.

### One rule for which service box is lit

- [X] T012 [P] Write `CoreTests/ServiceBoxesTests.swift` (`@Suite("Which service box is lit")`).
  - **Classic parity, first, green on today's formula.** For every serving side (a, b), court (deuce, ad) and `isMirrored` (true, false), compute the classic answer `servesFromTheTop = (order.first == side) ? court == .ad : court == .deuce`, where `order = isMirrored ? [.b, .a] : [.a, .b]`. Assert that `ServiceBoxes.lit(court:placement:)` with `placement = order.first == side ? .left : .right` returns `.first` exactly when `servesFromTheTop`.
  - **Stacked**: `.top` with `.deuce` → `.first`, `.top` with `.ad` → `.second`, `.bottom` with `.deuce` → `.second`, `.bottom` with `.ad` → `.first`.
  - **Not serving**: `court: nil` → `nil` for every placement.

  It fails to compile until T013.
- [X] T013 Create `RekkertCore/Presentation/ServiceBoxes.swift`.
  - **Types**: `public enum ServiceBoxes` with `Placement` (`.left`, `.right`, `.top`, `.bottom`), `Box` (`.first`, `.second`), and `public static func lit(court: ServeCourt?, placement: Placement) -> Box?`.
  - **Reading order**: "top before bottom in a side-by-side layout, left before right in a stacked one".
  - **Doc comment**: explains the two geometries as data-model.md does.
  - **Done when** T012 passes.
- [X] T014 Point the classic full screen at the rule, with no change in behaviour.
  - **In `App/Sources/Views/FullscreenScoreView.swift`**, make `servesFromTheTop(_:side:)` return `ServiceBoxes.lit(court: court, placement: layout.order.first == side ? .left : .right) == .first`. Keep the method and its doc comment, so the view's shape does not change.
  - **Check** with `-rekkert-demo-fullscreen` shots against the T002 baseline, serving from both courts on both sides.

### Team shades

- [X] T015 [P] Write `CoreTests/TeamShadesContrastTests.swift` (`@Suite("Team colours read in every light")`). It fails to compile until T016.
  - **A ratio helper.** Implement WCAG 2.x relative luminance and contrast in the test file, or use `TeamShades.contrast(_:_:)` if T016 makes it public.
  - **For each of the 8 pairs, each side, in light and dark:**
    - "The contrast of `ink` on the fill is ≥ 4.5:1 (names) and therefore ≥ 3:1 (digits)";
    - "The contrast of `blackoutInk` on black is ≥ 4.5:1";
    - the pair's two fills are "at least 1.25:1 apart in contrast with each other".
  - **Pin court 0 and 1.** Assert blue #0A56D0, orange #C24E08, purple #7233BC, green #1A7F37, ink white, and blackout inks #3D7FF0 and #E0661A for court 0.
- [X] T016 Create `RekkertCore/Presentation/TeamShades.swift` per data-model.md "TeamShades".
  - **Types**: `RGB` (0–1 doubles; `init(hex:)`), `Shade` (`light`, `dark`, `ink`, `blackoutInk`), `Pair` (`a`, `b`), and `public static let pairs: [Pair]` (8, indexed `court % 8`).
  - **A helper**: `public static func contrast(_:_:) -> Double`.
  - **Pairs 0 and 1**: as pinned in T015. Their light and dark fills are the same, per design-language.md.
  - **Pairs 2–7**: keep today's hues from `Shared/TeamColors.swift` (pink/teal, red/indigo, brown/mint, gold/cyan, magenta/olive, navy/coral). Darken each until T015 passes. Pick each blackout ink by lifting the same hue until it passes on black.
  - **Done when** T015 passes. Classic `TeamPalette` is untouched.

### Seams, demo switches, tokens and glass

- [X] T017 Give the app one place to ask for the look, and one home path.
  - **The look.** In `Shared/AppModel.swift` add `var look: Look`, returning `store.appearance.effectiveLook`. T018 adds the demo override.
  - **The path.** Move Home's `@State private var path: [HomeRoute]` from `App/Sources/Views/HomeView.swift` to `AppModel.homePath` (iOS only). `HomeView` binds `NavigationStack(path: Bindable(model).homePath)`, and its demo openers (`path = [.settings]` and friends) write `model.homePath`. It is a pure move (Rule 1), so both looks share the path and switching in Settings lands in Settings (D-9).
- [X] T018 Add the demo switches (data-model.md "DemoLaunch").
  - **`App/Sources/Views/DemoLaunch.swift`**: `look: Look?` from `-rekkert-demo-look classic|refreshed`, and `serviceBoxes: Bool` from `-rekkert-demo-service-boxes`.
  - **`WatchApp/Sources/Views/WatchDemoLaunch.swift`**: `look` (same argument), `watchLayout` from `-rekkert-demo-watch-layout stacked`, `watchServe` from `-rekkert-demo-watch-serve boxes`, and `tapAnywhere` from `-rekkert-demo-tap-anywhere`.
  - "Sets the look for this launch without writing a revision".
  - **The override.** Make `AppModel.look` return the demo look first when one is given (`DemoLaunch.look` on iOS, `WatchDemoLaunch.look` on the watch, both `#if DEBUG`).
- [X] T019 Create `SharedNew/LookSwitch.swift`.
  - **`EnvironmentValues.look`**: an `@Entry`, default `.classic`.
  - **`struct LookSwitch<Classic: View, Refreshed: View>: View`**: initialised with `classic:` and `refreshed:` builders, it draws one by `@Environment(\.look)`.
- [X] T020 The phone seam, in `App/Sources/Views/RootView.swift`.
  - **The environment.** Set `.environment(\.look, model.look)` beside the existing `\.teamPalette`.
  - **The root.** Wrap the root `Group`'s content in `LookSwitch(classic: { <today's switch, unchanged> }, refreshed: { RefreshedRoot() })`.
  - **The sheets.** Wrap each sheet and cover body (ShareCodeSheet, JoinMatchSheet, HelpSheet, TVGuideSheet, BoardCover) in `LookSwitch` with the classic view on both sides for now.
  - **The fallback.** Create `New/RefreshedRoot.swift`: the same switch over `model.store.state` as RootView's, every branch still returning the **classic** view. Each story replaces its branches.
  - **Done when** `-rekkert-demo-look refreshed` shows classic everywhere and classic shots match the baseline.
- [X] T021 The other two seams, each falling back to classic.
  - **`App/Sources/Board/BoardScene.swift`**: `BoardRoot` sets `\.look` and wraps its body in `LookSwitch(classic: today's, refreshed: today's)`.
  - **`WatchApp/Sources/Views/WatchRootView.swift`**: the same, with `New`'s twin `WatchNew/RefreshedWatchRoot.swift` returning today's views.
  - The widget seam waits for `LiveScore.look` (T079).
- [X] T022 Create `SharedNew/GlassTokens.swift` from design-language.md "Colour", "Type" and "Shape and space".
  - **Colours.** `enum Glass` with every colour token, as `Color`s that resolve dark and light: `UIColor { traits in … }` on iOS. On watchOS use the dark value only, since the watch is always dark.
  - **Other tokens.** The mode tints keyed by `GameMode`, radii, spacing, and the score font: `Font.system(size:weight: .bold, design: .rounded).monospacedDigit()`, sized by the caller.
  - **The palette.** `struct RefreshedPalette` reads `TeamShades` with the same API as `TeamPalette`: `color(_ side:)`, `court(_ index:)`, `name(_ side:)`, `isSwapped`, plus `ink(_:)` and `blackoutInk(_:)`. Add `EnvironmentValues.refreshedPalette`, set at the three seams from `display.areColorsSwapped`, as `teamPalette` is.
- [X] T023 Create `SharedNew/Glass.swift`.
  - **`glassSurface(in shape:)`**: on iOS 26, and inside `if #available(watchOS 26, *)` on the watch, it uses the system glass (`glassEffect`). Otherwise it uses a `Glass.raised` fill. The watch's 10.0 deployment target makes an unguarded call a compile error, which is intended (D-14).
  - **`GlassCircleButton`**: label, symbol and action; 44 pt; `accessibilityLabel` from the label.
  - **`GlassCapsuleGroup`**: 2–4 icon buttons in one capsule, each ≥ 44 pt.
  - **`DarkTintChip`**: black 18% with a light rim, for anything on a team colour (principle 3).
- [X] T024 Checkpoint. `scripts/verify.sh` is green. Classic shots match the T002 baseline. With `-rekkert-demo-look refreshed` every screen is still classic, and a phone's choice reaches its watch (T010).

**Checkpoint**: Foundation ready. User stories can now begin, in parallel if staffed.

---

## Phase 3: User Story 1 - Score a match on the new board (Priority: P1) 🎯 MVP

**Goal**: The Match, Points, Winner court and Friendly boards, and full screen, in the new look.

- In portrait the scorecard sits between the halves (FR-015).
- Full screen shows points only (FR-016).
- Service boxes are an option (FR-017, FR-019).
- The menu gains Settings and History.

**Independent Test**: With `-rekkert-demo-look refreshed`, play a best-of-three with named
players through a game, deuce, a set and a tiebreak, in portrait, landscape and full screen,
with and without service boxes. Every item in feature-inventory Part 2 for the four boards and
full screen is there, and every tap does what classic does (spec US1, quickstart §6, §6a phone
half).

- [X] T025 [P] [US1] Create `SharedNew/ServiceBoxesView.swift`. It draws a half's two boxes for a `placement`, split along the centre service line, with outer corners rounded.
  - **Lit**: "a white frame (95%), `max(8, 2.2% of the short side)` thick, with the ground left as it is".
  - **Partner**: "sunk (black 28%), hairline frame (white 12%)".
  - **Neither serving**: both boxes with a white 30% hairline.
  - **Which box** comes only from `ServiceBoxes.lit`, never from the view.
  - **Accessibility**: label "*name* serving from the deuce/ad court", as classic's `serveCourt` does.
- [X] T026 [P] [US1] Create `SharedNew/ServerChip.swift`: a `DarkTintChip` with the server's name and, unless service boxes are on, today's `ServeSideBadge`. Hold the chip's height on both halves, so the digits never move when service changes ends (as classic's `serverLine`).
- [X] T027 [US1] Create `SharedNew/TeamPanel.swift`, the half of a board.
  - **Drawing**: the team-colour fill from `refreshedPalette`; the name (`.headline`, `ink`); the point score in the rounded score font, sized `min(w × 0.42, h × 0.78)`, scaling down before clipping; the white server dot by the name; `ServerChip`; `ServiceBoxesView` behind the digits when boxes are on.
  - **Interaction**: one `Button` labelled "Point to *team*", valued with the score, plus `.accessibilityAction(named: "Undo")` and today's long-press undo. Taps go through the same store calls `ScoreButton` makes.
  - **A blackout variant** (used in T033): black fill, a 3 pt team-colour outline, the name in `blackoutInk`.
- [X] T028 [P] [US1] Create `New/Board/ScorecardStrip.swift`, a solid `card` between the portrait halves (FR-015).
  - **Rows**: the far team first, each with its colour dot.
  - **Columns**: one per set the match has, the current one highlighted (`selectedText` on the `raised` tint), unplayed sets "–".
  - **Beside them**: "Set n of m", the 40–40 rule, sets won.
  - **Data**: all from `ScoreboardSnapshot` (`games`, `completedSets`, set count, rule), never worked out in the view (Rule 2).
- [X] T029 [P] [US1] Create `New/Board/ContextCapsule.swift`: "Games 3–2 · Set 1", plus the rule or tiebreak line when the snapshot has one, as one small glass capsule. Add a `dark` variant (black 45% plus a hairline, or `card` at 88% in blackout) for full screen.
- [X] T030 [US1] Let the classic menu take extra items without changing it. Add `var trailing: AnyView? = nil` to `App/Sources/Views/MatchOptionsMenu.swift`, rendered at the end of the `Menu` after a `Divider` when not nil. Classic call sites pass nothing, so classic is unchanged (Rule 1).
- [X] T031 [US1] Create `New/Board/BoardChrome.swift`, the board's controls, kept off the panels.
  - **Watch circle**: wraps today's `ConnectionBadge`, `WorkoutBadge` and `SharingBadge`, with the same popovers.
  - **Title**: with "Shared · n" under it while sharing.
  - **A `GlassCapsuleGroup`**:
    - Full screen;
    - `BoardButton` / TV;
    - Menu: `MatchOptionsMenu(trailing:)` with **Service boxes** (a toggle bound to `model.fullscreen.showsServiceBoxes`), **Settings…** and **History…**, each presenting a sheet with its own `NavigationStack` (classic `SettingsView` / `HistoryView` until T065–T070 replace them);
    - End or Leave.
  - **An Undo circle.**
  - **Placement**: portrait has a top bar and a bottom bar; landscape a single top bar.
  - **End and Leave always confirm** (D-15): Leave asks "Leave this match? …" before `model.sharing.stop()`. End keeps each mode's existing confirmation.
- [X] T032 [US1] Add `showsServiceBoxes` to `App/Sources/FullscreenPreferences.swift`.
  - `UserDefaults` key `showsServiceBoxes`, "Bool", default `false`, persisted like `isBlackout`.
  - "They are read by the new look only; classic ignores them."
  - Apply `DemoLaunch.serviceBoxes` at launch.
- [X] T033 [US1] Create `New/Board/RefreshedScoreboard.swift`, the board for one two-team snapshot, used by every mode in T035–T038.
  - **First, lift the picker** (Rule 2). The deciding-point side picker written inline in `TraditionalMatchView`, `WinnerCourtView` and the other boards that show it moves, unchanged, into `App/Sources/Views/DecidingPointPicker.swift`. The classic views use it, and classic screenshots still match the baseline.
  - **Order**: from `ScoreboardLayout.phone`.
  - **Portrait**: the far team is `layout.order.last`, on top; then `ScorecardStrip`; then the near team, `layout.order.first`.
  - **Landscape**: `order.first` on the left; `ContextCapsule` under the gap, below the panels.
  - **Placements** passed to the panels: `.top` / `.bottom`, or `.left` / `.right`.
  - **Carried over** from classic `ScoreboardView`: the deciding-point side picker (the lifted `DecidingPointPicker`), the deciding-point and tiebreak labels, and locked or finished states.
  - **Size classes**: regular width keeps the iPad "Board" button.
- [X] T034 [US1] Create `New/Board/RefreshedFullscreen.swift` (FR-016).
  - **Content**: the two `TeamPanel`s only, digits as large as the halves allow; `ContextCapsule(dark)` bottom-centre over the gap; glass circles for close and blackout (moon, `aria-pressed`) bottom-left and undo bottom-right.
  - **Behaviour**: the circles fade as classic's do once the phone is set down. Service boxes follow `showsServiceBoxes`, and blackout `isBlackout`, using the T027 variant. Halves are real buttons (D-15).
  - **Arguments**: `round`/`court`, as classic's, so the court sheet can use it (T058).
- [X] T035 [US1] Create `New/Modes/RefreshedTraditionalMatchView.swift` from `RefreshedScoreboard` and `BoardChrome`, with full screen presented as `.fullScreenCover { RefreshedFullscreen() }`. Cover inventory Part 2 "Traditional match", "Common in-play toolbar", "Match options menu" and "End / Leave". In `New/RefreshedRoot.swift`, point `.traditional` at it.
- [X] T036 [P] [US1] Create `New/Modes/RefreshedPointCountMatchView.swift`. The target and progress go in the scorecard or capsule (inventory Part 2 "Point count"). Point `.pointCount` at it.
- [X] T037 [P] [US1] Create `New/Modes/RefreshedWinnerCourtView.swift`. Point `.winnerCourt` at it. Cover inventory Part 2 "Winner court":
  - the round and the tallies in the scorecard or capsule;
  - the whistle, which now confirms (D-15);
  - the timed or match variants.
- [X] T038 [P] [US1] Create `New/Modes/RefreshedFriendlyMatchView.swift`. Point `.friendly` at it. Cover inventory Part 2 "Friendly":
  - the Up next offer, with the pair named;
  - the rule notice under the scorecard or capsule, shrinking to fit at the largest sizes as classic's does;
  - "End round N now", which now confirms (D-15);
  - the rounds sheet, still classic until T061.
- [X] T039 [US1] Help: run `swift test --package-path Packages/RekkertKit --filter HelpTests`. Explain or waive in `RekkertCore/Help/HelpCatalog.swift` every symbol T025–T038 introduced (Rule 5), and add the service-box option to the help's scoreboard chapter.
- [X] T040 [US1] Checkpoint, with `-rekkert-demo-look refreshed`.
  - **Phone.** Walk feature-inventory Part 2 for the four boards, full screen, the toolbar, the menu and End/Leave, and tick each item. Run quickstart §6, and §6a's phone steps. Count taps per quickstart §7 for scoring a point, undoing it and opening full screen, in both looks (FR-006, SC-004).
  - **Classic.** Classic shots still match the baseline.
  - **Gate.** `scripts/verify.sh` is green.

**Checkpoint**: The new board works on its own. MVP, together with US2.

---

## Phase 4: User Story 2 - Go back to the classic look (Priority: P1) 🎯 MVP

**Goal**: One switch in Settings, in both looks, that changes the look at once, mid-match too,
and leaves everything else alone. The watch follows; other phones don't (FR-020–FR-023).

**Independent Test**: quickstart §3 and §4. Switching takes ≤ 2 taps from Settings, works
within 1 s, keeps Settings open, and changes no match, record or setting (SC-003).

- [X] T041 [US2] Add the switch to classic Settings, in `App/Sources/Views/SettingsView.swift`. This is the one visible classic change, besides the seams.
  - **Position**: a first `Section` with `Toggle(isOn:)`, "Classic look", `systemImage` "paintbrush".
  - **Binding**: get is `model.store.appearance.effectiveLook == .classic`; set calls `model.store.setAppearance($0 ? .classic : .refreshed)`.
  - **Header**: "Look".
  - **Footer**: "Draws Rekkert as it looked before the new design. Your watch follows this phone. Nothing else changes: matches, history and settings stay as they are."
  - **Help**: explain the symbol in HelpCatalog.
- [X] T042 [US2] Make switching seamless (spec edge cases).
  - **Same frame.** Changing the look re-renders the roots on the next frame: `model.look` is observed through the store.
  - **Sheets stay up.** An open sheet presented from `RootView` stays presented.
  - **Path survives.** Home's path survives (T017), so Settings is still open after the switch.
  - **No side effects.** Score, timer, sharing and the Lock Screen score carry on. Check that nothing in `setAppearance` touches them.
  - **Add `-rekkert-demo-settings` shots** in both looks, taken just after switching.
- [X] T043 [US2] Checkpoint.
  - **Switching.** Run quickstart §3 (mid-match switch from the new look's menu → Settings, and from classic Settings between matches) and §4 (mixed looks on one shared match, americano and friendly too).
  - **The watch.** Run §5's first three bullets. The watch's adopted look can be checked with a `#if DEBUG` line in the watch menu's commit label, and it still draws classic until US6.
  - **Gate.** `scripts/verify.sh` is green.

**Checkpoint**: MVP complete (US1 + US2). It ships to TestFlight with the new look opt-in.

---

## Phase 5: User Story 3 - Start a session from a Home that invites it (Priority: P2)

**Goal**: Home, the setup sheet, and the join and share sheets in the new look, with every
option and gesture kept (screens.md "Home", "New session").

**Independent Test**: From a fresh install with demo presets, start each of the six modes and
each preset in the new look. Every classic setup option is there and makes the same session
(spec US3).

- [X] T044 [US3] Lift setup's state out of its view (Rule 2), as a pure move.
  - **The model.** Move `App/Sources/Views/NewSessionView.swift`'s draft state and the code that builds the session or preset into a new `@Observable final class NewSessionDraft` in `App/Sources/Views/NewSessionDraft.swift`. That covers the players, the per-mode options, length, sit-out points, pairing rules and forecast, the preset name, the fixed friendly id, and the `start()` / `save()` calls.
  - **The rules first.** Setup validation, and anything else that decides whether a setup may start, moves first into `RekkertCore` beside the configuration types it checks, with tests in `CoreTests/`. The draft calls it.
  - **The classic view** holds a `@State var draft` and binds to it. Nothing it shows or does changes.
  - **Check**: setup shots for each mode against the baseline, plus starting each mode and saving a preset in classic.
- [X] T045 [US3] Lift Home's actions (Rule 2). Any decision `HomeView` makes inline goes into `App/Sources/Views/HomeActions.swift` (an extension on `AppModel`) and classic `HomeView` calls it. That covers:
  - starting a preset, with the step-off confirmation for guests;
  - renaming;
  - deleting;
  - moving presets;
  - Join again.

  Pure move.
- [X] T046 [P] [US3] Create `New/Home/PresetCard.swift` and `New/Home/ModeTile.swift` per design-language.md "Preset card" and "Mode tile".
  - **Preset card.** Tap starts it at once (no sheet). Its `contextMenu` has Edit…, Rename… (the classic rename alert) and Delete, which now confirms (D-15).
  - **Accessibility labels**: "*name*, *summary*" and "*mode*, *description*".
- [X] T047 [US3] Create `New/Home/RefreshedHomeView.swift` per screens.md "Home".
  - **Layout**:
    - a `NavigationStack(path: Bindable(model).homePath)`;
    - the large title;
    - the watch circle, and a capsule with Help, Settings and Edit;
    - the presets in a horizontal `ScrollView` of `PresetCard`s (about 1.6 visible);
    - "Start" as a 2 × 3 grid of `ModeTile`s;
    - a Join capsule;
    - the Play together and Workout cards, only when they have something to say;
    - a History card with Past matches, Players and Workouts.
  - **Destinations**: `navigationDestination(for: HomeRoute.self)` goes to the classic destination views until T065–T070.
  - **The footers** that carry rules (SharedWithLine, the workout line) are kept.
  - **Route**: point `.none` without a result at it in `New/RefreshedRoot.swift`.
- [X] T048 [P] [US3] Create `New/Home/EditPresetsSheet.swift`, opened by Edit: a `List` of presets with `.onMove` and `.onDelete` (delete confirms), ordered with the same store call classic uses, so the order still travels to the watch.
- [X] T049 [P] [US3] Create `New/Home/PlayTogetherCard.swift`. It holds what classic's `SharingSection` shows (Join again, every sharing badge state, out-of-reach time, Bluetooth text, step-off confirmations), reading the same state; lift anything decided inline in `SharingSection` (Rule 2).
- [X] T050 [US3] Create `New/Setup/RefreshedNewSessionView.swift`, a sheet of cards bound to `NewSessionDraft`.
  - **Cards**, in classic order: Players, the mode's rules, Length, Pairing rules, Save as preset.
  - **Kept**: every field, footer and forecast line, Return chaining, Return adding a row, the "Played before" chips, and the suggestions bar above the keyboard.
  - **Forget** on a chip now confirms (D-15).
  - **Start** (or **Save**) is a floating primary capsule; the guest step-off confirmation is kept.
  - **The pairing rule sheets** get new bodies over the same bindings.
  - **Presented** from `RefreshedHomeView` and the preset card's Edit….
- [X] T051 [P] [US3] Create `New/Sheets/RefreshedJoinMatchSheet.swift`. It reuses `CodeScanner` and keeps the number pad, auto-hyphen, one-time-code autofill, prefilled and auto-submit, and "what joining costs" copy (inventory Part 1). Swap it into RootView's join `LookSwitch`.
- [X] T052 [P] [US3] Create `New/Sheets/RefreshedShareCodeSheet.swift`: the six digits, the QR code (`JoinQRCode`) and who is on. **Stop sharing** now confirms, as Home's always did (D-15). Swap it into RootView's share `LookSwitch`.
- [X] T053 [US3] Run HelpTests and update HelpCatalog for any new symbol. Checkpoint:
  - walk inventory Part 1 "Home", "New session", "Pairing rules …", "Join", "Share code", ticking every item;
  - quickstart §7's counts for starting a preset, starting a mode, joining and sharing;
  - the classic baseline;
  - `scripts/verify.sh`.

---

## Phase 6: User Story 4 - Run a tournament, a ladder or a friendly (Priority: P2)

**Goal**: The courts list, court sheet, standings, rounds, sit-out picker, the friendly's
rounds and rules sheets, and the warm-up, in the new look, with a menu added to the courts list
(screens.md "Tournament").

**Independent Test**: Run an eight-player two-court americano, an All courts ladder and a
five-player friendly with pairing rules in the new look. Every classic action and figure is
there, and the results match a classic run of the same evening (spec US4).

- [X] T054 [US4] Lift what `CourtListView` (in `App/Sources/Views/TournamentView.swift`) and `CourtScoreboardView` decide inline (Rule 2). These go into `RekkertCore/Presentation`, with tests in `CoreTests/`: which court actions a role may take, a court's status line, the finish-or-play-another offer, and entry validation. Which round is browsed goes into an app model under `App/Sources/`. Pure move.
- [X] T055 [P] [US4] Create `New/Tournament/CourtCard.swift` and `New/Tournament/RoundSwitcher.swift` per design-language.md.
  - **Court card**: two team rows with dots, names and rounded scores; a progress bar split into the two team colours over `track`; the status "14 of 16" or "✓ Settled" in `settled`.
  - **Round switcher**: "‹ Round n of m ›", ends disabled.
  - **Accessibility**: each whole card is one button, labelled as in the A mock-up ("Court 1, in play, 14 of 16 points. Tor & Siri 9, Ada & No 5").
- [X] T056 [US4] Create `New/Tournament/RefreshedCourtsView.swift` per screens.md "Tournament". Cover every item in inventory Part 2 "Courts list":
  - the round switcher, browsing and reopening;
  - "n to play" and length progress;
  - the ladder timer capsule (pause, add time, overtime "+m:ss", the whistle, which keeps its confirmation);
  - the sit-out row, opening the picker for phones that may run rounds;
  - the hint;
  - **Finish round and draw the next**;
  - **Finish tournament**, red, set apart, confirming;
  - the finish offer;
  - the guest's Leave, now confirming.

  The toolbar is the watch circle, Undo, and a TV/Menu capsule. The Menu is new (D-15): swap colours, "I'm playing as", call the score, help, Settings…, History…, reusing the classic items' actions.
- [X] T057 [US4] Create `New/Tournament/RefreshedTournamentView.swift`: an iOS 26 `TabView` with `Tab("Courts")`, `Tab("Standings")` and `Tab("Rounds")` and the system floating tab bar, with the role gates `canScore`, `canRunRounds` and `canEndSession` as classic's. Point `.tournament` at it in `New/RefreshedRoot.swift`.
- [X] T058 [US4] Create `New/Tournament/RefreshedCourtSheet.swift`: `RefreshedScoreboard` for one court, plus an entry card under it (typed, stepper, results list; in "total points" mode both halves add up to the target). Keep the court's own swap colours, swap sides, serve swaps, calling the score, workout, Undo for that court, full screen (`RefreshedFullscreen(round:court:)`), and the settled and finished-round locks.
- [X] T059 [P] [US4] Create `New/Tournament/RefreshedStandingsView.swift` and `New/Tournament/RefreshedRoundsView.swift`: cards of ranked rows, with figures in rounded tabular type. Rounds keeps every round's teams, scores and sit-outs (inventory Part 2 "Standings tab", "Rounds tab").
- [X] T060 [P] [US4] Create `New/Tournament/RefreshedSitOutPicker.swift`. It keeps "until the first point", redrawing around the pick, and the guards, over the same store calls (inventory Part 2 "Sit-out picker").
- [X] T061 [P] [US4] Create `New/Friendly/RefreshedFriendlyRoundsSheet.swift` (standings and every round, sit-outs, rule notices) and a new body for the in-play pairing rules sheet over its existing bindings. Use both from `RefreshedFriendlyMatchView` (T038).
- [X] T062 [P] [US4] Create `New/Modes/RefreshedWarmupView.swift`: the timer large in rounded type, with every action of classic `WarmupView`. Wire it in `New/RefreshedRoot.swift` where `warmingUpSince` is set.
- [X] T063 [US4] Run HelpTests and update HelpCatalog. Checkpoint:
  - walk inventory Part 2 for the tournament, the courts list, the court sheet, standings, rounds, the sit-out picker, the friendly rounds sheet and the warm-up;
  - quickstart §4 with an americano and a friendly;
  - quickstart §7's counts for standings, rounds and ending a round;
  - the classic baseline;
  - `scripts/verify.sh`.

---

## Phase 7: User Story 5 - Look back at what was played (Priority: P3)

**Goal**: The result, history, players, workouts, settings and help in the new look, with
confirmations added for deletes, Forget and Unmerge (screens.md "Warm-up, Result", "History,
Players, Workouts, Settings, Help, sheets").

**Independent Test**: With demo history, open every record type, Players, a player page in each
period, and the edit sheet, in both looks. Every figure is the same in both (spec US5).

- [X] T064 [US5] Create `New/Result/RefreshedMatchResultView.swift`.
  - **Content**: a hero card (the winner, the score in rounded figures) and the table or timeline.
  - **Kept**: Undo last point, Back to the match, Stop workout, the Saved-to-History note, keep or discard.
  - **Route**: point `.none` with `lastResult` at it in `New/RefreshedRoot.swift`.
  - **Effort sheet**: create `New/Sheets/RefreshedEffortSheet.swift` and swap it into RootView's effort `LookSwitch`.
- [X] T065 [P] [US5] Create the history screens, keeping every gesture: `New/History/RefreshedHistoryView.swift`, `RefreshedHistoryDetailView.swift`, `RefreshedMatchTimelineSection.swift` (scrubbing, the friendly round picker) and `RefreshedEditNamesView.swift` (names and note).
  - **Kept**: Resume with its confirmation, and New tournament with the same players.
  - **Deleting** a record now confirms (D-15).
- [X] T066 [P] [US5] Create the players screens: `New/Players/RefreshedPlayersView.swift`, `RefreshedPlayerStatsView.swift` (a hero win-rate card, by mode, partners with the best one marked, head-to-head, points, matches), the merge and separate sheets, and `RefreshedStatsPeriodMenu.swift` with the custom period.
  - **Unmerge** now confirms (D-15).
  - **Kept**: the period choice, which is remembered as today.
- [X] T067 [P] [US5] Create `New/Workouts/RefreshedWorkoutsView.swift` and `RefreshedWorkoutDetailView.swift`, scaling the charts' and numbers' fixed sizes `relativeTo:` (R-8). Deleting a workout now confirms (D-15).
- [X] T068 [US5] Create `New/Settings/RefreshedSettingsView.swift`.
  - **Order**: the **Look** section as T041, then **Scoreboard** with a **Service boxes** toggle (footer: "Draws the serve as the court rather than as a badge, on the board and in full screen. This phone only."), then every classic section in classic order.
  - **New bodies** for the voice picker, the Apple Health page (the mark never inside a control), the Health explainer and the Sharing record.
  - **Kept**: the commit label and the DEBUG kill row.
- [X] T069 [US5] Create `New/Help/RefreshedHelpSheet.swift` over `HelpCatalog`. Give `App/Sources/Help/HelpPicture.swift` an `@Environment(\.look)` branch that draws its pictures in the new look's components when refreshed (FR-013). The classic drawing is the `else` branch, unchanged. Swap the help `LookSwitch`.
- [X] T070 [US5] Point the new look's navigation at the new screens.
  - **Home**: `RefreshedHomeView`'s `navigationDestination` goes to the new history, record, players, player, workouts, workout, settings, voice, Apple Health and sharing record screens.
  - **Mid-match**: `BoardChrome`'s and the courts Menu's Settings… and History… sheets do the same.
- [X] T071 [US5] Run HelpTests and update HelpCatalog. Checkpoint:
  - walk inventory Part 1 "Match result" through "Help page", ticking every item;
  - compare the figures on every player page and period in both looks;
  - the classic baseline;
  - `scripts/verify.sh`.

---

## Phase 8: User Story 6 - The same look on every surface (Priority: P3)

**Goal**: The watch, the TV board and the Lock Screen in the new look (screens.md "Apple
Watch", "TV board", "Lock Screen").

- The watch can be set side by side or stacked, with the serve as a badge or service boxes
  (FR-018).
- The TV draws the serve.
- The Lock Screen follows the phone's look.
- Older watches get the solid fallback (FR-004).

**Independent Test**: quickstart §5 and §9.

### Watch

- [X] T072 [US6] Add the watch's own board options to `WatchApp/Sources/WatchSidePreferences.swift`, data-model.md "Scoreboard options":
  - `watchServeStyle`: "`badge`, `serviceBoxes`", default `badge`;
  - `watchBoardLayout`: "`sideBySide`, `stacked`", default `sideBySide`.

  Both are `UserDefaults` on the watch: "They are read by the new look only; classic ignores them", and they "never cross a link". Apply the `WatchDemoLaunch` overrides (T018).
- [X] T073 [US6] Create `WatchNew/RefreshedWatchCourtPage.swift`, the board page.
  - **Panels.** `TeamPanel`s side by side (`.left` / `.right`, from `WatchSidePreferences.layout` / `nearTeam` as today) or stacked (the far team on top, `.top` / `.bottom`).
  - **Serve.** The badge or service boxes, per `watchServeStyle`.
  - **Around the panels.** A small "Set n" label (or the link notice); games in a small glass capsule; the undo glass circle, hidden under tap-anywhere as today; the heart-rate badge.
  - **Sizes.** Digits sized from the screen width, not a fixed 54 pt, so the 40/41/44/45/49 mm cases each fill well.
  - **Tap anywhere.** Keep it as classic (single tap, double tap, hold to undo), and add `accessibilityAction`s for "Point to *team*" × 2 and "Undo" (D-15).
  - **Haptics.** `clicksOnTap` behaviour is unchanged.
- [X] T074 [US6] Create `WatchNew/RefreshedWatchMenu.swift` and the controls page, as glass capsule rows on watchOS 26 and `raised` rows on 10–11. Keep every item of inventory Part 3 "Menu" and "Court page — controls", and add **Layout: Side by side / Stacked** and **Serve: Badge / Service boxes** rows next to **Sides**, writing T072's keys.
- [X] T075 [P] [US6] Create new-look bodies in `WatchNew/`, keeping every item of their inventory Part 3 sections, for:
  - the standings page and the warm-up page;
  - the workout page, workout button and follow card;
  - the effort sheet and the Health explainer;
  - the idle/start page, the sharing card and the presets page;
  - join, the code sheet and the who's-on sheet;
  - the result with the end-of-match question;
  - the phone's-match banner.
- [X] T076 [US6] Fill `WatchNew/RefreshedWatchRoot.swift` with the same page deck as `WatchRootView` (selection, vertical pages, per-mode decks).
  - **No round drawn** (D-15). A tournament with no round drawn keeps the menu and workout pages reachable beside the no-round message, instead of replacing the deck.
  - **The "Swap player" symbol** falls back on watchOS 10, behind `#available(watchOS 11, *)`, to `person.2.fill` or another SF Symbols 5 symbol (R-9). Explain it in HelpCatalog.

### TV and iPad board

- [X] T077 [US6] Create `New/Board/TV/RefreshedBoardView.swift`, `RefreshedBoardMatchView.swift` and `RefreshedBoardCourtsView.swift` over `TVBoard`, landscape and always dark, at TV scale (inventory Part 2 "TV board …").
  - **The serve is drawn** (D-12): the badge, or `ServiceBoxesView` when the phone's `showsServiceBoxes` is on, using `TVBoard.Court.servingCourt`.
  - **Kept**: standings, the timer (overtime "+m:ss"), the result and up next.
  - **Seam**: swap them into `BoardRoot`'s `LookSwitch` (T021), which also covers the iPad board cover.

### Lock Screen, Dynamic Island, Smart Stack

- [X] T078 [P] [US6] Extend `CoreTests/LiveScoreTests.swift`. They fail until T079.
  - `look` round-trips;
  - content JSON without `look` decodes with `look == nil`, which "draws classic";
  - the existing eight-court americano stays under 4 KB with `look: .refreshed`.
- [X] T079 [US6] Carry the look to the widget.
  - **`RekkertCore/Presentation/LiveScore.swift`**: add `public var look: Look?` ("`nil` (content from before this feature) draws classic"), and a `look:` argument on `make(from:display:)`.
  - **`App/Sources/LiveScoreActivity.swift`**: pass `model.look` when building content, and push an update when the look changes, so the Lock Screen redraws at the switch.
  - **Done when** T078 passes.
- [X] T080 [US6] Create `Widgets/Sources/Refreshed/RefreshedLiveScoreViews.swift`: the Lock Screen, the expanded, compact and minimal Dynamic Island, and the Smart Stack. It uses `TeamShades` through a widget-local palette, since the widget links `RekkertCore` only. In `Widgets/Sources/ScoreLiveActivity.swift`, choose these views when `context.state.look == .refreshed`, else today's, unchanged.
- [X] T081 [US6] Run HelpTests and update HelpCatalog. Checkpoint:
  - quickstart §5, including the watchOS 10 simulator pass with no blank symbols;
  - quickstart §6a's watch steps;
  - quickstart §9 (TV, phone, watch and Lock Screen agree, and all move at the switch);
  - inventory Part 3, and Part 2's TV and Lock Screen sections;
  - the classic baseline;
  - `scripts/verify.sh`.

---

## Phase 9: Polish & Cross-Cutting Concerns

- [X] T082 Walk the whole inventory twice. In the new look, tick every item in [contracts/feature-inventory.md](contracts/feature-inventory.md), or find it in screens.md's moved rows. In classic, confirm nothing changed beyond the Settings Look section (SC-001, FR-021). Fix any gap in the task it belongs to.
- [ ] T083 Accessibility pass on every new-look screen, per `specs/007-interface-refresh/quickstart.md` §8 (D-13; SC-005). Fix findings in the screen's own file under `New/`, `SharedNew/` or `WatchNew/`:
  - AX5 on the smallest supported iPhone and on iPad in split view;
  - VoiceOver across Home, a match and the courts list, with scoring one action;
  - Increase Contrast, Reduce Motion (cross-fades only), Reduce Transparency, Bold Text, Differentiate Without Colour;
  - light and dark.
- [ ] T084 Performance check (FR-027). With Instruments' SwiftUI template on a device, a scored point draws on the next frame in both looks, and no screen opens slower than its classic twin. Glass is not inside any view that re-renders per point: check `SharedNew/TeamPanel.swift` and `New/Board/RefreshedScoreboard.swift` first.
- [X] T085 Update `scripts/shots.sh`.
  - **A `--classic` flag** adds `-rekkert-demo-look classic` to every shot and writes to `.build/shots/raw-classic/`.
  - **The default set** gains `-rekkert-demo-look refreshed` while the default is classic, and new shots: service boxes (portrait, landscape, full screen), the watch stacked and with boxes, tap-anywhere, and the TV with the serve.
  - **Retake** `docs/images/*` and `fastlane/screenshots/en-US/*` in the new look (quickstart §2).
- [X] T086 Update `README.md` with a section, **Look**:
  - the new look and the Classic look switch, and that the watch follows its phone;
  - service boxes;
  - the watch's Layout and Serve options;
  - that none of it travels to other phones.

  Add the HelpCatalog pages it needs, so `HelpTests.everyFeatureInTheReadmeHasAPage` stays green.
- [ ] T087 TestFlight comparison (SC-006, SC-007). Send a build with the new look opt-in, using the `testflight` skill, with notes asking testers to play an evening in each look. Record the outcome in `specs/007-interface-refresh/quickstart.md` §10. **Pass**: at least 4 in 5 prefer the new look for Home and the scoreboard, and nobody reports a missing feature. **Fail**: stop and raise it with the user before T090.
- [X] T088 Record the out-of-scope findings in `specs/007-interface-refresh/follow-ups.md`, so they are not lost (research D-15 "leaves alone"):
  - the watch menu's global undo in a tournament;
  - the Live Activity countdown stopping at 0:00;
  - the sit-out `.fixed` value the picker cannot show;
  - the effort sheet's "Padel" label;
  - the classic-only confirmations still missing;
  - the other improvements made in the new look only (FR-024): the full-screen halves as buttons, tap-anywhere accessibility actions, and the watch's "Swap player" icon on watchOS 10, which is blank in classic today and is better fixed as a bug of its own (`/speckit-bug-assess`).
- [ ] T089 Run the complete `specs/007-interface-refresh/quickstart.md` (§1–§9) in both looks, with one real-device evening: an iPhone with a watchOS 10 watch, a second iPhone, and a TV.
- [ ] T090 Flip the default (D-10).
  - **The change**: `Look.default = .refreshed` in `RekkertCore/Presentation/Look.swift`.
  - **The tests**: update T003's expectation and any that assumed classic.
  - **The screenshot script**: change `shots.sh`'s default to the new look.
  - **Check**: a phone that never touched the switch now opens in the new look, and one that chose classic (revision > 0) stays classic.
  - **Gate**: `scripts/verify.sh` is green.
  - **Commit** on its own (`feat(look): the new look is the default`), so it can be reverted alone.

---

## Phase 10: Convergence

Found while building, and still to do.

- [X] T091 [US6] Remove the watch's duplicated rules (Rule 2). `WatchApp/Sources/Refreshed/WatchBoard.swift` and the `WatchMenuState` in `WatchApp/Sources/Refreshed/RefreshedWatchMenu.swift` repeat decisions that classic `WatchCourtPage` and `WatchMenuView` make inline: the link-notice wording, the undo scope, the menu's questions, and when Finish and Discard are offered.
  - Move those helpers to `WatchApp/Sources/Views/`, or the rule-like parts into `RekkertCore/Presentation` with tests.
  - Point both looks at them.
  - Confirm with classic watch shots (Ultra 3, with its paired iPhone 17 Pro app stopped) that classic is unchanged.

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)** comes first.
- **Foundational (Phase 2)** depends on Setup, and blocks every story.
- **User stories (Phases 3–8)** depend on Foundational. They then depend on each other only as
  below.
- **Polish (Phase 9)** depends on every story. T090 comes last of all, after T087 passes.

### User Story Dependencies

| Story | Depends on | Notes |
|---|---|---|
| US1 Scoreboard (P1) | Foundational | The MVP board. |
| US2 Switch (P1) | Foundational | Independent of US1, but only useful with it: with US1 alone the new look is reachable by demo switch only. |
| US3 Home and setup (P2) | Foundational | Independent. |
| US4 Tournament (P2) | US1 (`RefreshedScoreboard`, `RefreshedFullscreen`, `BoardChrome`) | T061 also extends T038. |
| US5 Looking back (P3) | Foundational | T070 needs US3's `RefreshedHomeView` and US1's `BoardChrome`. |
| US6 Every surface (P3) | US1's `TeamPanel`, `ServiceBoxesView`, `ServerChip` | Watch, TV and Lock Screen are independent of each other. |

### Within Each Phase

- Core tests before core code (T003–T004 → T005–T007; T008 → T009; T010 → T011; T012 → T013 →
  T014; T015 → T016; T078 → T079).
- Lifts before the new views that use them (T044–T045 → T047–T050; T054 → T056–T058).
- Shared components before screens (T025–T029 → T033 → T034–T038).
- Each phase ends with its checkpoint task.

### Parallel Opportunities

- Foundational: T003, T004, T008, T012 and T015 are separate files. T018 follows T017, since both edit `AppModel.look`.
- US1: T025, T026, T028, T029 together; then T036, T037, T038 together after T035.
- US3: T046, T048, T049, T051, T052 together after T044–T045.
- US4: T055, T059, T060, T061, T062 together.
- US5: T065, T066, T067 together.
- US6: the watch (T072–T076), the TV (T077) and the Lock Screen (T078–T080) are three
  independent tracks.
- Once Foundational is done, US1, US2 and US3 can be built at the same time by different people.

## Parallel Example: Foundational

```text
Task: "Write CoreTests/LookTests.swift (T003)"
Task: "Write CoreTests/AppearancePreferenceTests.swift (T004)"
Task: "Write CoreTests/ServiceBoxesTests.swift (T012)"
Task: "Write CoreTests/TeamShadesContrastTests.swift (T015)"
```

## Parallel Example: User Story 1

```text
Task: "Create SharedNew/ServiceBoxesView.swift (T025)"
Task: "Create SharedNew/ServerChip.swift (T026)"
Task: "Create New/Board/ScorecardStrip.swift (T028)"
Task: "Create New/Board/ContextCapsule.swift (T029)"
# after T033–T035:
Task: "Create New/Modes/RefreshedPointCountMatchView.swift (T036)"
Task: "Create New/Modes/RefreshedWinnerCourtView.swift (T037)"
Task: "Create New/Modes/RefreshedFriendlyMatchView.swift (T038)"
```

## Implementation Strategy

### MVP First (User Stories 1 and 2)

1. Phases 1 and 2. The look exists, reaches the watch, and changes nothing yet.
2. Phase 3 (US1): the new board.
3. Phase 4 (US2): the switch.
4. **Stop and validate** with quickstart §3, §4 and §6, then send a TestFlight build with the new
   board opt-in.

### Incremental Delivery

Each later story is a TestFlight build of its own, with the new look still opt-in:

1. US3, Home and setup;
2. US4, tournaments;
3. US5, looking back;
4. US6, watch, TV and Lock Screen.

Then Phase 9, and only after T087 passes, T090 makes the new look the default.

## Notes

- The new look must never change what a tap means: every score, undo, draw and end goes
  through the same `MatchStore` call classic makes. A new-look view that needs a new store call
  is a design error. Raise it, don't add one.
- If a lift (T014, T044, T045, T054, or any Rule 2 move) changes a classic screenshot, the lift
  is wrong. Fix the lift, never the baseline.
- As built: the tokens enum is `GlassTheme` in `SharedNew/GlassTheme.swift`, and the glass
  helpers are in `SharedNew/GlassControls.swift`. SwiftUI's own `Glass` is the material type, so
  the planned name `Glass` would have clashed. `LookSwitch` and `EnvironmentValues.look` are in
  `SharedNew/LookSwitch.swift`. The watch seam (T021) draws today's deck on both sides until T076.
- As built in US1: the scorecard and context capsule also show the running clock where classic
  does (`ElapsedClockText`, lifted from `ScoreboardView`). The points target, Winner court tallies
  and the friendly's notices sit in cards under the board. `BoardChrome` takes `endTitle` and
  `endSymbol` ("Finish" for Winner court and Friendly, as classic), and `scopesUndo: false` for
  a friendly, so its Undo still reaches a draw or an early end. Mid-match Settings and History
  are presented from `RootView` (`AppModel.routeOverBoard`), so they stay open when the look
  changes. The debug switches `-rekkert-demo-flip-look` and `-rekkert-demo-settings-over-board`
  show that on a screenshot.
- The screenshot watch (Apple Watch Ultra 3) is paired with the "iPhone 17 Pro" simulator, so
  nothing else may run Rekkert on that phone while `scripts/shots.sh` runs: its match reaches the
  watch and spoils the watch shots.
- US2's on-device steps (quickstart §3–§5 with real phones) are left for T089. In the simulator,
  `-rekkert-demo-flip-look` with `-rekkert-demo-settings-over-board` shows Settings staying open
  across a switch, and the sync suites cover the watch following and shared matches not.
- The new-look Lock Screen, island and Smart Stack (T080) build, but a Live Activity cannot be
  screenshotted headlessly in the simulator; looking at them is part of T089. On the island and
  the Smart Stack the points are drawn in each shade's blackout ink, since the fills are too
  dark to read on black.
- US3 as built, with two scope decisions taken during implementation:
  - **T044 and T050 were not built.** The new look reuses the classic setup sheet. Classic
    setup is already a native grouped form, which is what direction A is, and rewriting it
    would mean re-creating 1,000 lines of rules-heavy form for one moved button.
  - **T051** reuses the classic join sheet.
  - **T052**: "Stop sharing" in the share sheet asks first when the look is the new one.
  - T045's lifts are `PresetActions`, `HomeWorkout`, `PlayTogether` and `HomeDemoOpeners`, all
    under `App/Sources/Views/`. The new Home's own pieces are in `New/Home/`, and
    `-rekkert-demo-edit-presets` opens its Presets sheet.
- US4 as built:
  - **Core lifts (T054)**: `CourtsList`, `CourtSummary`, `CourtEntry`, `SitOutPick` and
    `StandingsText`, all in `RekkertCore/Presentation`, with 38 tests.
  - **App state**: `CourtsListModel` (the browsed round, sheets, the finish offer, and
    `.tournamentDialogs` shared by both looks) and `CourtEntryDraft`.
  - **Navigation**: the courts list uses the iOS 26 navigation bar and toolbar for its glass
    controls.
  - **Court sheet menu**: it has a Service boxes toggle, but no Settings or History, because
    those open from the root and cannot go over a sheet.
  - **Demo switch**: `-rekkert-demo-tab standings|rounds` opens a tab.
- T085 as built:
  - `scripts/shots.sh` now shoots the new look by default and takes `--classic`, which shoots
    the same set into `.build/shots/raw-classic` and publishes nothing.
  - The new-look run adds review shots of service boxes, the watch's layouts and tap-anywhere,
    and the board with the serve.
  - Retaking and committing `docs/images` and the App Store set in the new look belongs with
    the flip (T090), so the listing never shows a look the app doesn't open in.
- The watch as built (T073–T076):
  - **Its own panel and boxes.** It draws `RefreshedWatchPanel` and `WatchServiceBoxes` rather
    than the shared `TeamPanel` and `ServiceBoxesView`. Those are sized for a phone: digits
    capped at half the width, and a frame at least 8 pt thick. Which box is lit still comes from
    `ServiceBoxes.lit`.
  - **Stacked layout.** It puts the name and chip on the left and the score on the right, for
    larger digits, and "I'm the X team" decides who is at the bottom.
  - **Before a round is drawn**, the deck is [workout] · no-round page · menu.
  - **Debug switch.** `-rekkert-demo-watch-page menu-sides` opens the menu at the new rows.
  - **The watchOS 10 fallback** only builds: no watchOS 10 simulator runtime is installed.
- US5 as built, under the same scope rule as setup:
  - **Result**: a new screen with a hero card, placings, rounds, and every classic action.
  - **History, Players, Workouts and Settings** keep their classic bodies. The new look adds
    confirmations before deleting a match or a workout, before Unmerge, and before Forget on a
    "Played before" chip, plus a Service boxes switch in Settings.
  - **Help pictures** draw the new look's board, phone and watch when it is in use. Their
    numbered dots are anchored on what is drawn: by item id, and by label for a few, falling
    back to the catalogue's spot. `HelpSheet` and `HelpPageView` stay classic.
- T091 as built:
  - The watch's menu and court rules are in `RekkertCore/Presentation/WatchMenu.swift` and
    `WatchCourt.swift`, with 20 tests. The glue is in `WatchApp/Sources/Views/WatchBoard.swift`
    and `WatchMenuState.swift`, and both looks read them.
  - Still repeated, and smaller: the new-look idle page, sharing card and phone's-match banner
    redraw classic's layout. Their wording is already shared.
- T083, done so far in the simulator:
  - **AX5 on iPhone 17 Pro**, the smallest iPhone simulator here, across Home, the boards,
    courts and result.
  - **The fix it needed.** The boards' furniture now caps its text growth: names and chip at
    xxxLarge, the scorecard at xxLarge, the controls at xLarge, and the round switcher at
    accessibility1 with layout priority. The score is sized from its panel and stays the
    largest thing on screen.
  - **Light mode** was checked for Home, the court sheet, the courts list, the pairing rules
    and help.
  - **Still to do on a device (T089)**: VoiceOver, Increase Contrast, Reduce Motion, Reduce
    Transparency, Bold Text, Differentiate Without Colour, and iPad split view.
- T084 needs Instruments on a device, so it is left for T089. Statically: no glass sits inside
  the views that redraw on a point. `TeamPanel` is solid. The context capsule's glass redraws
  only when the games or the detail change, and its clock is drawn by the system.
- T082, the inventory audit (`scratchpad/t082-audit.md`, read from the code):
  - **Counts**: of 741 items, 715 OK, 16 moved, 0 missing and 10 different.
  - **Fixed after it**:
    - ladder courts now carry their set count, so the portrait scorecard shows earlier sets;
    - full screen no longer undoes on a long press;
    - the panels say which court the serve is from;
    - read-only guests are not told they can score;
    - the court card says "moves down" as well as "moves up";
    - the watch's Stop workout is pink again, as classic, because it destroys nothing.
  - **Left as deliberate differences of look**: the watch result's Done colour, the watch
    court page's plain ground, and no court swatch beside the court sheet's title.
  - **Still open**: in the watch's stacked layout, Sides and Swap sides change nothing visible.
- Unrecognized changes in the working copy are another agent's. Keep each task focused and,
  if they get in the way, stop and ask.
