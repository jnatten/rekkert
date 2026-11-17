# Research: Interface Refresh

**Feature**: [spec.md](spec.md) | **Plan**: [plan.md](plan.md)

Read from the code at `890e0c5`. Findings are R-n, decisions D-n. The full per-screen record is
in [contracts/feature-inventory.md](contracts/feature-inventory.md).

## Findings

### R-1 Where each surface is drawn today

- **Phone and iPad.** `App/Sources/Views/RootView.swift` picks the root from the session
  state:
  - warm-up → `WarmupView`;
  - no session → `MatchResultView` or `HomeView`;
  - otherwise one view per mode: `TraditionalMatchView`, `PointCountMatchView`,
    `WinnerCourtView`, `FriendlyMatchView`, `TournamentView` (a tab view: Courts, Standings,
    Rounds).

  RootView also presents every app-wide sheet and alert: share code, join, help, TV guide, the
  board cover, effort, the Health explainer, and the sharing and next-match questions. Home
  owns the only `NavigationStack` (`HomeRoute`). Nothing lays out differently on iPad except
  for what `AppModel.canPairWatch` hides.
- **Scoreboard.** `Shared/ScoreboardView.swift`, `ScoreButton.swift` and `ServeSideBadge.swift`
  are compiled into the phone and the watch. The watch uses them with `compact: true`.
  `FullscreenScoreView` draws itself, with service boxes in place of the badge. Its halves are
  tap gestures rather than buttons.
- **TV and the iPad board.** `App/Sources/Board/*`, through `BoardRoot`, reading
  `RekkertCore.TVBoard`.
- **Lock Screen, Dynamic Island, Smart Stack.** `Widgets/Sources/*`. They link `RekkertCore`
  and `Shared/TeamColors.swift`, nothing else, and draw from a `LiveScore`.
- **Watch.** `WatchApp/Sources/Views/*`, rooted in `WatchRootView`'s page deck. It has no
  availability checks in any view; every API it uses exists on watchOS 10.

### R-2 The views already draw from shared presentation models

`RekkertCore/Presentation` holds `ScoreboardSnapshot` (phone and watch boards; also the source of
`TVBoard` and `LiveScore`), `TVBoard`, `LiveScore`, `SessionResult` and `PairingText`. A second
look can be drawn from the same values without a rule of its own (Principle I). Some
presentation logic does still live in views: label wording, which notice shows, and the
`linkNotice` that replaces the detail line on a hosting watch. That logic has to be lifted, not
copied (D-4).

### R-3 How phone settings reach the watch, and why neither existing value fits

- Personal settings travel as their own `Wire` cases (`.display`, `.haptics`, `.presets`), never
  inside the match log or snapshot.
- `FanOutTransport.Scope.sharedSession.carries` is an exhaustive switch that returns `false` for
  them, and `admits(_:)` applies the same rule inbound. So other people's phones neither get
  nor accept them. A new `Wire` case does not compile until it is classified there.
- `DisplayPreferences` is reset on every new match (`MatchStore.resetDisplayForNewMatch()`).
- `HapticPreferences` never resets, but either device may author it. The merge (`adopting`)
  is revision first, then schema. A watch on an older build that changes its buzz writes
  revision n+1 *without* any field it does not know. Its copy wins, and the phone loses that
  field.
- A payload that does not decode is answered with a hello and dropped
  (`MatchStore.handle(_:)`), so an older build ignores a message it does not know.

### R-4 Device-local precedents

`FullscreenPreferences` (blackout, phone `UserDefaults`, never synced) and `WatchSidePreferences`
(watch `UserDefaults`) are deliberately per device.

### R-5 The Lock Screen can only learn the look from `LiveScore`

The widget extension has no App Group and reads nothing but the `LiveScore` content state, which
already carries `colorsSwapped` the same way. `LiveScoreTests` holds an eight-court americano
under ActivityKit's 4 KB limit.

### R-6 The help is enforced against the screens

`HelpTests` scans `App/Sources`, `WatchApp/Sources` and `Shared` (not `App/Sources/Help` or
`DemoLaunch.swift`) for SF Symbol literals. Every symbol on screen must be explained or waived in
`HelpCatalog`, and every explained symbol must still be on screen. New-look files placed under
those folders are covered automatically; custom-drawn icons would escape the check. The Apple
Health mark must never sit inside a button or link.

### R-7 Team colours do not meet contrast today

`Shared/TeamColors.swift` has 8 fixed pairs indexed by `court % 8`. Pair 0 (blue/orange) comes
from asset catalogues duplicated in the app, watch and widget. Pairs 1–7 are fixed RGB with no
dark variant. White on the orange is about 3.0:1 in light appearance (#E97314) and 2.2:1 in
dark (#FF9235). Names on it fail 4.5:1 in both, and the big digits fail 3:1 in dark.
Swapping is `DisplayPreferences.areColorsSwapped`, followed by every surface.

### R-8 Accessibility and sizing today

- Most numbers are fixed point sizes that ignore Dynamic Type: share code 46, results 40/44,
  player 44, effort 64, watch score 54, watch code 80. `scaledFont` and `AppleHealthMark` are
  the exceptions.
- Full-screen halves are not buttons to VoiceOver.
- In tap-anywhere mode the watch score faces lose their hint and have no custom actions.
- Nothing adapts to the watch case size.

### R-9 Inconsistencies the inventory turned up

| Area | Today |
|---|---|
| Serve side | Phone board: small badge. Full screen: service boxes. TV: not shown, although `TVBoard.Court.servingCourt` carries it. Lock Screen: a dot only. |
| Confirmations | Asked: tournament whistle, Home's stop sharing. Not asked: deleting a preset, history entry or workout; Forget; Unmerge; the share sheet's Stop sharing; a guest's Leave; the Winner court whistle; "End round N now". |
| Reach mid-match | History, Players, Workouts and Settings are reachable only from Home, which is not shown during a match. |
| Watch, no round drawn | `WatchNoRoundView` replaces the page deck: menu, workout, finish and leave are unreachable. |
| Watch undo | The menu's Undo is global even in a tournament; the court page's is per court. |
| Timers | Phone and TV count overtime as "+m:ss"; the Live Activity stops at 0:00. |
| Tournament menu | No options menu on the courts list; swap colours, swap sides, serve swaps, calling the score and the workout are only in each court's sheet. |
| Watch symbol | "Swap player" uses `person.2.arrow.trianglehead.counterclockwise` (SF Symbols 6), likely blank on watchOS 10. |

### R-10 Screenshots

`scripts/shots.sh` drives `DemoLaunch` (phone) and `WatchDemoLaunch` launch arguments on the
simulators for the website, the App Store set (iPhone, iPad 13", watch) and the creative images.
Tap-anywhere has no demo switch.

### R-11 What the platform floors allow

- iOS 26 has Liquid Glass (`glassEffect`, glass button styles, floating tab bars) and SF
  Symbols 7.
- The watch target must run on watchOS 10, which has none of the 26 glass APIs.
- Custom fonts need `UIAppFonts` in each bundle's Info.plist: app, watch app and widget
  extension. A missing font fails silently to the system font. `Font.custom(_:size:relativeTo:)`
  scales with Dynamic Type.

## Decisions

### D-1 One value names the look

`Look` is an enum in `RekkertCore/Presentation`, `classic` and `refreshed`, with stable string
raw values. It sits with the other presentation values so `LiveScore` can carry it. It holds no
rules: views branch on it, nothing else does.

*Alternatives:* a Bool `isClassic` reads badly once a third look is ever wanted; a SwiftUI-only
enum cannot travel to the widget.

### D-2 The phone owns the look and its watch follows, on a message of its own

- `AppearancePreference { look, revision, updatedAt }` is carried by a new
  `Wire.appearance(AppearancePreference)` case.
- Only the phone authors it; the watch only adopts it and never writes one.
- `Scope.sharedSession.carries` returns `false` for it, enforced by the compiler.
- `MatchStore` holds `appearance`, persists it to `appearance.json` through `SessionStore`, and
  re-sends it wherever `.display` and `.haptics` are re-sent (synchronise, hello from the
  paired device).
- It is never reset by a new match.
- An older watch drops the message (R-3) and simply stays classic, the only look it has.

*Alternatives rejected:*
- A field on `HapticPreferences`: an older watch that changes its buzz would drop the field and
  flip the phone's look back (R-3).
- `DisplayPreferences`: it resets every match.
- `UserDefaults` plus the WatchConnectivity application context: the transport owns the
  session's delegate, and the application context carries the match snapshot.

### D-3 Seams, not edits: classic stays as it is

- The new look is written beside the classic one, in new folders:
  - `App/Sources/Refreshed/`;
  - `Shared/Refreshed/` (compiled into phone and watch);
  - `WatchApp/Sources/Refreshed/`;
  - `Widgets/Sources/Refreshed/`.
- A look is picked at four seams only:
  - `RootView` (the phone's root, its sheets and its alerts);
  - `BoardRoot` (TV and the iPad board);
  - `WatchRootView`;
  - `ScoreLiveActivity` (the widget).
- Classic files change only at those seams, in Settings (the switch, D-9), in `DemoLaunch`, and
  where D-4 lifts logic out of them without changing behaviour.
- Below a seam each look owns its navigation, which is what lets the new look rearrange screens
  (FR-003).

*Alternative rejected:* restyling the existing views behind `if look == …` branches. It puts two
designs in every file, and classic could no longer be said to be "as it was".

### D-4 Lift, never copy

When the new look needs something a classic view works out, the work moves into
`RekkertCore/Presentation`, with a test, and the classic view is pointed at it. That is a pure
move that the inventory re-check covers. Examples: which detail line or notice a board shows,
the wording of a court's status, which actions a role may take on a screen. The two looks then
cannot disagree about anything but drawing (Principle I; FR-025).

### D-5 The direction: A, Glass, with four changes

Three directions were drawn on the
[design canvas](https://claude.ai/artifact/FTqA8pgQe4SGp788XpyP4V): A Glass, B Floodlight
and C Clubhouse, each as Home, the portrait and landscape scoreboard, and the courts screen,
in dark and light. The owner picked **A** (FR-001, FR-014), with the changes recorded in the
spec's Clarifications. The row "A, as picked" on the same canvas draws them. The full design
language is in [contracts/design-language.md](contracts/design-language.md).

What A implies for the build:

- **System fonts only.** SF Pro for text, SF Pro Rounded for every score, tabular figures. No
  font files, so no `UIAppFonts` and no font assertion in the gate (D-14). Dynamic Type comes
  from text styles and `relativeTo:`.
- **Liquid Glass where the platform has it.** On iOS 26 the floating controls, capsules and
  the tab bar use the system's glass (`glassEffect`, glass button styles), so they are the
  system's own, not imitations. On watchOS 26 the same; on watchOS 10–11 a solid
  `#2C2C2E` fill stands in, behind `if #available(watchOS 26, *)` (constitution: watch code
  that uses anything newer carries a fallback).
- **Glass never sits over a team colour behind text.** The mock-ups found white text on glass
  over orange drops below contrast, so chips on the panels use a dark tint (black 18%) with a
  light rim, and the portrait scorecard is a solid card, not glass (FR-015).

*Alternatives:*
- B, Floodlight: the most distinctive, but it bundles two fonts and a new accent colour.
- C, Clubhouse: the calmest, but its serif scores are least like a scoreboard.

Their best ideas were folded into A instead: B's court-drawn halves became service boxes, and
C's scorecard between the halves.

### D-6 Service boxes: one rule for every surface, lifted out of the full screen

- Classic full screen already draws each half as two service boxes, the lit one framed in
  white and its partner sunk (`FullscreenScoreView.serveCourt`). Which box is lit is worked out
  in that view: `servesFromTheTop`, the left half's ad court and the right half's deuce court
  being the upper box.
- The new look needs the same answer on the board in landscape and portrait, in full screen,
  and on the watch side by side and stacked, so it moves to `RekkertCore/Presentation` as
  `ServiceBoxes.lit(court:side:placement:)` (D-4).
- `placement` is where the half is drawn on that screen (left, right, top or bottom), and the
  answer is which of its two boxes is lit (first or second, reading left to right or top to
  bottom).
- It is tested against the classic full screen's existing behaviour first, every combination,
  before the classic view is pointed at it (FR-019).
- The portrait rule follows from the court: the far team faces the viewer, so its right is
  the viewer's left; the near team's right is the viewer's right.

### D-7 Where the scoreboard options live

- **Phone, service boxes on or off** (FR-017): a `showsServiceBoxes` flag in `UserDefaults`,
  held by `FullscreenPreferences` beside blackout. That type already holds how this phone
  draws its board; its name stays, to keep the classic file untouched. It is set in the new
  look's Settings under **Scoreboard**, and from the board's menu. It never travels, like
  blackout.
- **Watch, serve and layout** (FR-018): `UserDefaults` on the watch, beside
  `WatchSidePreferences` and for the same reason: how this wrist reads the court. They are set
  in the watch menu as two rows, **Serve: Badge / Service boxes** and **Layout: Side by side /
  Stacked**, next to "Sides". They never travel.
- They are not in `AppearancePreference` (D-2): those are about how one device is held and
  read, not which look the pair uses.
- On a watch that has never set them: the serve shows as a badge, and the layout is side by
  side (today's).

### D-8 Team colours: same hues, contrast-checked shades for the new look

- The new look defines light and dark shades for all eight court pairs. Their RGB values live as
  plain numbers in `RekkertCore/Presentation/TeamShades.swift`, so a package test can hold
  them to WCAG contrast: names ≥ 4.5:1 and digits ≥ 3:1 against the text colour drawn on them,
  in both appearances.
- The classic `TeamPalette` keeps its values untouched. The new look reads its shades through a
  look-aware palette with the same API (`color(side)`, `court(index)`, `name(side)`), and
  swapping works as before (FR-009).
- The widget compiles the shades file too.
- Direction A's mock-ups settled court 0 and 1 with white text on every shade, the same in
  both appearances:
  - blue #0A56D0 (6.45:1);
  - orange #C24E08 (4.79:1);
  - purple #7233BC (7.2:1);
  - green #1A7F37 (5.08:1).

  The blue was taken deeper than iOS's own so it differs from the orange in lightness, not
  only hue. Pairs 2–7 are derived the same way, keeping today's hues, at the first slice. The
  contrast test is what accepts them.

### D-9 The switch

- Settings in both looks gets a **Look** section at the top: a **Classic look** toggle, with a
  footer saying what it changes and that the watch follows.
- It writes `MatchStore.setAppearance(_:)`. The roots re-render on the next frame, and
  open sheets stay open: they are presented from RootView and keep their bindings.
- Both looks bind Home's navigation to the same `HomeRoute` path held on `AppModel`, so a switch
  made in Settings lands in Settings again (spec edge case).
- The new look also puts Settings in the match menu, so the look can be switched mid-match
  (R-9 "Reach mid-match"; FR-003).

### D-10 Default and rollout

- `Look.default` is `.classic` while the new look is being built. Each slice merges with the
  look switchable in Settings, so every TestFlight build is whole, and testers try the new look
  by turning the switch off.
- A screen not yet built in the new look falls back to its classic view at its seam.
- The last slice flips the default to `.refreshed` (FR-020). Anyone who never touched the switch
  then gets the new look; anyone who turned classic on explicitly keeps it, because a revision
  above zero means a choice was made.

### D-11 Icons stay SF Symbols

The new look uses SF Symbols only, so `HelpTests` keeps covering it (R-6). Every symbol it adds
is explained or waived in `HelpCatalog` in the same change. The help's pictures
(`HelpPicture.swift`) draw in the look in use (FR-013). On the watch, any symbol newer than
SF Symbols 5 gets a fallback.

### D-12 Lock Screen and TV

- `LiveScore` gains `look: Look?`. Absent reads as classic, so an activity started before the
  update keeps the look it was started in, and the field costs a few bytes under the 4 KB test.
- The widget picks its views at the activity's root.
- The TV board reads the phone's own `appearance` (same device).
- In the new look the TV draws the serve side, which `TVBoard` already carries (R-9).

### D-13 Accessibility is designed in, not checked after

- Every new-look number is a text style or a `relativeTo:` size.
- Score halves are `Button`s with a label and value, and custom actions for undo.
- Reduce Motion removes the transitions.
- Increase Contrast and Differentiate Without Colour add the team's name or marker to anything
  told apart by colour alone.
- Each screen gets a pass at AX5 on the smallest supported iPhone and on iPad (SC-005).

### D-14 Screenshots and the gate

- `DemoLaunch` and `WatchDemoLaunch` take `-rekkert-demo-look classic|refreshed`.
- `shots.sh` takes the new look by default and takes a `--classic` set for comparison. Docs and
  App Store images are retaken in the last slice.
- Direction A bundles no fonts (D-5), so the gate gains no font assertion. Glass on the watch
  needs no new assertion either. The watch target's deployment target is watchOS 10.0, which
  the gate already asserts, so an unguarded watchOS 26 glass call is a compile error in the
  gate's watch build.
- `WatchDemoLaunch` also takes `-rekkert-demo-watch-layout stacked` and
  `-rekkert-demo-watch-serve boxes`, and the phone takes `-rekkert-demo-service-boxes`, so
  every option has a screenshot.

### D-15 What the new look fixes and what it leaves alone

The new look fixes these. Per FR-024 they are made in the new look only; classic keeps today's behaviour, and the ones that would suit it too are recorded as follow-ups:

- the serve side drawn the same way on every surface, the TV included;
- a confirmation on every action that ends, leaves or deletes something;
- Settings, History and Players reachable during a match;
- a menu on the tournament courts list;
- the watch's no-round state keeping the menu and workout reachable;
- the full-screen halves as real buttons;
- tap-anywhere with accessibility actions;
- a fallback for the watch symbol.

It leaves alone the behaviour that is the same whatever the look. These are follow-ups, not
part of this feature:

- the watch menu's global undo in a tournament;
- the Live Activity stopping its countdown at 0:00;
- the sit-out compensation value the picker cannot show;
- the effort sheet's "Padel" label.
