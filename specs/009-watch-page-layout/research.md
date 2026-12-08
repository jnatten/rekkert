# Research: Watch Pages Laid Out by What They Are For

**Feature**: [spec.md](spec.md) | **Plan**: [plan.md](plan.md) | **Date**: 2026-12-08

The R-sections record what the code does today. The D-sections are the decisions taken from
them, each with the alternatives that were turned down.

## What the code does today

### R-1 The new look's watch deck

- `WatchRootView` owns the horizontal `selection` (`@State Int`) and hands it to
  `RefreshedWatchRoot` as a binding. The fixed tags are in `WatchDeck`
  (`RefreshedWatchRoot.swift`): standings 1000, menu 1001, workout 1002, presets 1003. Courts
  are tagged by court index; the single-court page, the warm-up page and the no-round page
  are tagged 0.
- Today's order is: workout, courts, standings, menu. With no match it is workout, idle page
  (`RefreshedWatchIdlePage`), presets.
- Each court is `RefreshedWatchCourtPage`. It holds a `.verticalPage` `TabView` with the
  scoreboard (tag 0) above `RefreshedWatchCourtControls` (tag 1). The page resets to 0 only
  when `round` changes.
- `selection` moves by itself in these cases:
  - when the workout page is showing and the workout stops;
  - when the state becomes nil;
  - through `showMyCourt` (on `.task`, on a round change and on a change of `store.me`);
  - through the decks' resets;
  - through `openDemoPage()`.
- Nothing reads `scenePhase` apart from `RekkertWatchApp`, which calls
  `model.becameActive()` on `.active`. Nothing reads `isLuminanceReduced`, so lowering the
  wrist changes nothing on screen.
- The classic look has its own deck (`WatchRootView`'s classic branch, `WatchCourtPage`,
  `WatchMenuView`) and reads the same `WatchMenu`, `WatchBoard` and `WatchCourt`.

### R-2 The menu's rows come from `WatchMenu` (RekkertCore)

- `WatchMenu(state:canRunRounds:canEndSession:)` produces two lists:
  - `roundActions`, which can hold pause/resume, add time, end round, finish and next round;
  - `endings`, which can hold finish, discard, call off and leave.
- Disabled rows are kept as `isEnabled: false`: a ladder's Next round before every court is
  done, and a friendly's End round before anything is played.
- When a tournament's plan is reached, `.finish` moves into `roundActions` ahead of Another
  round and leaves `endings`.
- Confirmations, questions and `roundSettledByNext` live there too. `WatchMenuTests` covers
  it.
- The classic look's `WatchMenuView` draws `roundActions` and `endings` as they are, and must
  keep doing so (FR-028).

### R-3 The scoreboard's top line

- `RefreshedWatchScoreboard.header` shows `board.linkNotice ?? snapshot.detail`.
- `WatchBoard.linkNotice` calls `WatchCourt.notice(...)`, which returns one of:
  - the first link trouble;
  - "your iPhone is on ⟨host⟩'s match";
  - **"Sharing · N of M" whenever this wrist is hosting**;
  - nil.

  That third case is why a sharing host never sees the court's status.
- `snapshot.detail` already says how the court stands, per format (`ScoreboardSnapshot.swift`):
  - "Round 3 · 7 to play";
  - "Set 2", "Tiebreak to 7", "Set 2 · sudden death";
  - "Round 3 · Ada & Bob won";
  - "11 to play".

### R-4 The heart on the scoreboard

- The scoreboard and the workout page read the same `model.workout.heartRate`, from the one
  `WorkoutController` in the one `AppModel`. There is no path where one has a reading and the
  other does not.
- `heartRate` is nil before the first sample, after a pause until the next sample, and when
  Health refused the read. In each case it is nil on both pages at once.
- The header is an `HStack` holding, in order:
  - the court swatch;
  - the heart capsule;
  - the detail `Text` with `.frame(maxWidth: .infinity)` and `.minimumScaleFactor(0.7)`;
  - the clock, `.fixedSize()`, a `Text(timerInterval: … .distantFuture)`;
  - a 10 pt spacer.

  The capsule has no `fixedSize` or `layoutPriority`. Its heart image is a fixed size, so the
  number is the only part that can give way, and it is truncated or dropped. A timer `Text`
  that is `fixedSize` may also claim the width of the longest value its range allows.
- With no reading, the capsule draws a bare heart with no placeholder.
- `scripts/shots.sh` captures the workout page with `-rekkert-demo-workout` (148 bpm), but
  never the new look's scoreboard with a workout running.
- Conclusion: the missing number is the layout squeezing the capsule, not missing data.

### R-5 Colours are one match-wide switch, shared by a phone and its own watch

- `DisplayPreferences` holds `isMirrored`, `areColorsSwapped`, `revision` and `updatedAt`.
  Two copies merge by whole value: the higher `revision` wins, and on a tie the later
  `updatedAt` wins (`adopting`). Changes are sent as absolute values. `MatchStore` resets
  the preferences for each new match (`resetDisplayForNewMatch`).
- It travels as `.display` over the pair transport. `FanOutTransport`'s scope does **not**
  carry `.display` (or `.haptics`) on shared-match links, so a guest's devices keep their own
  colours.
- Every screen gets its palette from the environment. It is built once at the root from
  `areColorsSwapped`:
  - `RootView`, `BoardScene`, `WatchRootView`: `TeamPalette(isSwapped:)` and
    `RefreshedPalette(isSwapped:)`;
  - the Lock Screen: `LiveScore.colorsSwapped`.
- Every court-specific screen asks `palette.court(index)` for the court's pair:
  - phone: `CourtScoreboardView`, `TournamentView`, `CourtCard`, `RefreshedCourtSheet`,
    `BoardCourtsView`, `RefreshedBoardCourtsView`, `HistoryDetailView`;
  - watch: `WatchCourtPage`, `RefreshedWatchCourtPage`, `WatchCourtSwatch`;
  - widgets: `LiveScoreViews`, `RefreshedLiveScoreViews`.

  `court(_:)` is therefore the single place where a court's own swap can be applied.
- On the watch, `areColorsSwapped` also decides two things:
  - which team is drawn first: `WatchSidePreferences.layout`, `ScoreboardLayout(isMirrored:
    display.areColorsSwapped)`;
  - the default near team: `display.blueSide`.

### R-6 Me today

- `HapticPreferences.me: Me?` is a `Me(session: UUID, player: PlayerID)`.
- It travels as `.haptics` between a phone and its own watch only (R-5). It merges by
  `revision`, then `updatedAt`, and is versioned by `schema` (currently 2), so an older
  build's re-save is detected.
- Decoding has a trap. If `me` holds a shape an older build cannot read, `decodeIfPresent`
  throws. Then the whole `HapticPreferences` fails to decode, and every buzz setting falls
  back to its default.
- `MatchStore` has these parts:
  - `me` is non-nil only for the current session;
  - `setMe(_:)` publishes and then calls `identifyAsMe()`;
  - `identifyAsMe()` renames this device's identity to the player's name, which is what
    Who's on shows, but only in a tournament and only when not solo;
  - `identify(as:)` is the name a guest picks on joining. In a tournament it also sets Me by
    name, and `reidentify()` re-applies it.
- Me is read in four places:
  - `WatchBoard.playingAs`: `tournament.side(of:round:court:)`;
  - `WatchHaptics.heard`: only the wearer's court buzzes, and "mine" is that side;
  - `showMyCourt`;
  - `WatchMenu.me`, the label "Me: Ada" / "Not set".
- Outside tournaments, the wearer's team is `WatchSidePreferences.nearTeam`: a per-board
  answer from `chooseOtherSide` ("I'm the orange team"), stored per session, round and court,
  falling back to `display.blueSide`.
- Players per format:
  - tournaments and friendlies have `Player` with a `PlayerID`;
  - a friendly round has `teams: BySide<[PlayerID]>` and `sitOuts`;
  - traditional, winner court and point count have two fixed `TeamInfo` sides, whose
    `players: [String]` may be empty ("Us"/"Them").

### R-7 Undo, Swap serve, Fix score per court

These already act per court:

- `WatchBoard.undo` / `canUndo`: per court in a tournament, match-wide otherwise, where there
  is only one court;
- `swapServingTeam(round:court:)` and `swapServingPlayer(round:court:)`;
- `WatchCourt.canCorrect` with `setScore(round:court:points:)`.

The menu's Undo row calls the match-wide `undoLast()`.

### R-8 The start screen

`RefreshedWatchIdlePage` is a `ScrollView` holding, in order:

1. the workout follow card;
2. the phone's match banner;
3. the sharing card, which has three forms: share; sharing, with Code and Stop sharing; and
   a guest waiting, with Leave;
4. the turned-away card;
5. the iPhone line;
6. Quick match;
7. Join a match;
8. Join again;
9. the workout rows (Start, Pause, Stop and "Saves to Apple Health");
10. `CommitLabel`.

The between-matches question is already a `confirmationDialog`. Spec 002 FR-007 needs Apple
Health named on or beside every control that starts a workout.

### R-9 Tooling

- `scripts/verify.sh` greps three files for un-gated animation:
  `Shared/ScoreButton.swift`, `Shared/ScoreboardView.swift` and
  `WatchApp/Sources/Refreshed/RefreshedWatchCourtPage.swift`. Board code moved into a new file
  would escape that check.
- `scripts/shots.sh` and `scripts/board-at-rest.sh` pick watches by exact simulator name.
  Both default to "Apple Watch Ultra 3 (49mm)". `REKKERT_SHOTS_WATCH` and
  `REKKERT_BOARD_WATCH` override them, and the comment suggests "Apple Watch SE 3 (40mm)".
- `WatchDemoLaunch` takes `-rekkert-demo-watch-page` with the values presets, menu,
  menu-sides, code, standings, workout, controls and follow-phone. It also takes `-watch-sides`,
  `-watch-mine`, `-watch-link`, `-watch-layout`, `-watch-serve`, `-tap-anywhere`,
  `-demo-look`, `-health-explainer` and `-watch-join`.
- There is no WatchApp test target. Watch behaviour is tested through the RekkertCore types
  the views read: `WatchMenuTests`, `WatchCourtTests`, `HapticTests`, and `SyncTests`
  ("Watch and phone sync").
- The help pages `watch.score`, `watch.fixes` and `watch.menu` in `HelpCatalog` describe the
  classic look's navigation, with "New look:" notes in places. `Look.default` is `.classic`.

## Decisions

### D-1 One deck, three rows deep at each court

- **Horizontal order**, built in `RefreshedWatchRoot`:
  - in a match: workout, then each court (or the warm-up or no-round page), then Settings,
    then Standings. Settings takes the existing `WatchDeck.menu` tag (renamed
    `WatchDeck.settings`, same value 1001), so `selection` survives a look switch.
  - with no match: workout, start screen, Presets, Settings (idle form, same tag).
- **Vertical order** at each court: a `.verticalPage` `TabView` with match actions (tag −1),
  score (tag 0) and court settings (tag 1). It opens on 0, so swiping down reaches the page
  above and swiping up the page below. The warm-up and no-round pages get the same wrapper
  with no page below.
- `.verticalPage` is watchOS 10, so no fallback is needed.
- Alternatives turned down:
  - a `NavigationStack` push for the match actions: it is not reachable by a swipe or the
    crown, and the user asked for a swipe.
  - one shared match-actions page in the horizontal deck: it would not be "above every
    court", and would cost a swipe sideways.

### D-2 Back to the score (FR-031)

The court page owns its vertical selection and sets it back to 0 on four triggers:

- **An action is done.** The court page puts a `returnToScore` action in the environment.
  The match-actions and court-settings rows call it after the store call, or after the
  confirmation is answered yes. Cancelling does not call it. Fix score's steppers never
  call it.
- **The wrist goes down.** `@Environment(\.scenePhase)` leaves `.active`, or
  `@Environment(\.isLuminanceReduced)` turns true. Both exist on watchOS 10. On wrist-down the
  watch goes `.inactive` with luminance reduced, so the next raise shows the score.
- **The wearer moves to another court.** `RefreshedWatchRoot` passes `isShown: selection ==
  tag` to each court page, and a page that stops being shown resets. A `TabView` page's
  `onDisappear` is not reliable on watchOS, so it is not used.
- **The round changes.** This is today's behaviour and is kept.

Turned down: a timer back to the score. It fights a wearer who is reading the page, and the
wrist-down trigger already covers walking away.

### D-3 Match actions: a fixed list from `WatchMenu` (FR-009, FR-010)

- A new `WatchMenu.actions: [WatchMenu.Action]` for the new look, in one fixed order:
  1. `nextRound` (or Another round)
  2. `endRound`
  3. `pause` or `resume`
  4. `addTime`
  5. `finish`
  6. `discard`, `callOff` or `leave`
- It is built from the same inputs as `roundActions` and `endings`, with two differences:
  - rows that would be disabled are left out;
  - `finish` appears once, in its fixed place, even when the plan is reached.
- Each `Action` carries its title, its `Confirmation` (or none for pause, resume and add
  time; leave keeps its own question) and whether it ends the session.
- `roundActions` and `endings` stay exactly as they are for the classic look, and
  `WatchMenuTests`' existing cases are kept as the pin.
- Turned down: reordering `roundActions` in place. The classic look would change.

### D-4 Court settings rows (FR-011 to FR-013)

- The rows, in order: Swap serve, Swap player, Undo, Swap colours, then Fix score.
  - Swap serve and Swap player appear when the wrist can score; Swap player only when
    `snapshot.canSwapServingPlayer`.
  - Undo calls `WatchBoard.undo`, so it acts on this court, and is disabled when
    `!board.canUndo`.
  - Swap colours swaps this court (D-5).
  - Fix score appears when `board.canCorrect` allows it, as today.
- "I'm the ⟨colour⟩ team" is gone from the new look. The classic look keeps it (FR-028).
- The menu's match-wide Undo row is not carried over.

### D-5 Per-court colours (FR-032)

- `DisplayPreferences` gains `swappedCourts: [Int]`, sorted and without duplicates. It is
  written only when not empty and read with `decodeIfPresent ?? []`.
  - `setting(court:swapped:)` bumps `revision`, as the other setters do.
  - `isSwapped(court:)` is `areColorsSwapped != swappedCourts.contains(court)`, and
    `blueSide(court:)` follows from it.
  - `isDefault` also needs `swappedCourts` empty, and `reset()` clears it.
  - Merging stays whole-value by `revision`, then `updatedAt`.
- `MatchStore.toggleCourtColors(_ court:)` / `setCourtColorsSwapped(_:swapped:)` send the
  absolute set, so a repeated delivery is harmless. The phone's own Swap colours keeps
  toggling `areColorsSwapped`. A court the watch swapped therefore reads the other way from
  the rest, as the spec's assumption says.
- `TeamPalette` and `RefreshedPalette` gain `swappedCourts: Set<Int>` and an
  `init(display:)`. `shade`/`team` use `isSwapped != swappedCourts.contains(court)`.
  - Every root that builds a palette builds it from the whole `DisplayPreferences`:
    `RootView`, `BoardScene`, `WatchRootView`.
  - `LiveScore` gains `swappedCourts` (decodeIfPresent), and the widget palettes read it.
  - A single-court match is court 0, so one swap from its court settings recolours it.
- On the watch, `WatchSidePreferences.layout` and `nearTeam` take the court index, and use
  `isSwapped(court:)` and `blueSide(court:)` where they read `areColorsSwapped` and `blueSide`
  today.
- `.display` keeps travelling over the pair only (R-5). This keeps spec FR-032 as narrowed on
  2026-12-08: the watch and its own iPhone agree, and guests keep their own colours, as
  today.
- Older builds:
  - an older build ignores the new key;
  - an older paired phone that flips the board re-sends without it, at a higher revision, and
    the court swaps are lost. This is accepted. It is a visual preference that resets every
    match anyway, and pairs mismatch only briefly while one side updates.
  - `WireCompatibilityTests` pins both directions.
- Principle II: one value per pair, settled by a total order (revision, then time), as today.
  Two devices swapping the same court at the same moment settle on one answer.
- Two devices swapping different courts while out of contact keep only the later swap. Today
  a mirror flip and a colour swap race the same way.
- Turned down:
  - a per-court register map with its own revisions. It is field-level merge for a cosmetic
    preference, and goes beyond what the spec asks.
  - carrying `.display` on shared links. That changes who decides how a guest's board looks,
    which the spec does not ask for.

### D-6 Me for every match (FR-020 to FR-026, FR-034)

- In RekkertCore, a new `MeChoice` enum: `.player(PlayerID)`, or `.side(TeamSide, name:
  String?)`. `name` is set when a named player was picked in a fixed-team format.
- `MeRoster`, pure functions over `SessionState`, provides:
  - `options(in:)`, following FR-021:
    - tournaments and friendlies list their players (plus "Nobody");
    - fixed-team formats list each named player as `.side(side, name:)`, and each team with
      nobody named as `.side(side, name: nil)`.
  - `side(of:in:round:court:)`:
    - tournament: `side(of:round:court:)`;
    - friendly: the round's `teams`, nil when sitting out;
    - fixed-team formats: the side itself.
  - `title(_:in:)` gives "Me: Ada", "Me: Them" (the team's name) or "Me: Not set".
  - `name(_:in:)` gives the name that goes to Who's on: the player's name or the picked name,
    never a team name (FR-034).
- Storage: `Me` keeps its shape and key for `.player`, so older builds still read a tournament
  Me. A side lives under a new key in `HapticPreferences`:

  ```swift
  mySide: MySide?   // MySide = (session: UUID, side: TeamSide, name: String?)
  ```

  - `schema` goes to 3, using the existing "older build re-saved it" cap.
  - Choosing one clears the other.
  - Putting `.side` inside `Me` was turned down. An older build would throw decoding `Me`
    without `player`, and lose every buzz setting (R-6).
- `MatchStore`:
  - `meChoice: MeChoice?` is current-session only, like `me`;
  - `setMe(_ choice: MeChoice?)`; the existing `setMe(_ player:)` becomes a wrapper;
  - `identifyAsMe()` renames to `MeRoster.name` for every format, and leaves the name alone
    for a bare team;
  - `identify(as:)` and `reidentify()` match a typed name to a player in friendlies and
    fixed-team formats too. So the phone's existing "Playing as" picker sets Me in
    friendlies and fixed-team matches as well, which moves the watch's near end and its
    buzz. That is what FR-034's "whichever of them sets it" means.
- Readers:
  - `WatchBoard.playingAs` → `MeRoster.side(of: meChoice, …)`;
  - `WatchHaptics.heard` → `MeRoster.buzzSide`, which keeps "only your own court buzzes" to
    tournaments (FR-023). The app only plays what it returns;
  - `showMyCourt` is unchanged (tournaments only).
- `nearTeam` keeps its fallback order:
  1. Me's side on this board;
  2. otherwise, the classic look's per-board answer (`chooseOtherSide`, still in classic);
  3. otherwise, `blueSide(court:)`.
- Nothing is asked at match start (FR-026).
- Both looks read Me (decided 2026-12-08, T061). `WatchBoard` and `WatchHaptics` serve the
  classic look too, so its board and buzz now follow a Me set from the phone's "Playing as"
  in friendlies and named matches. That is the one way the classic look changes beyond
  per-court colours, and it is accepted: one answer for the wrist, whatever the look.
  Without a Me, classic keeps its own "I'm the orange team" answer, as before.
- The phone needs no new screen. It already holds the shared Me, and its tournament picker
  keeps working through the `setMe(_ player:)` wrapper.

### D-7 The scoreboard's top line (FR-014 to FR-016)

- `WatchCourt.linkTrouble(linkTrouble:isPhoneOnAnotherMatch:phonesHostName:) -> String?` holds
  the first two cases of `notice` and never the sharing count. `notice` stays as it is for
  the classic look.
- The new look's header:
  - shows `snapshot.detail` in every case;
  - when `linkTrouble` is non-nil, adds a warning symbol (`exclamationmark.triangle.fill`,
    yellow) labelled for VoiceOver with the trouble text;
  - shows the full text at the top of Settings.
- Header room on a 40 mm case is about 162 pt, and has to hold the swatch, the heart capsule,
  the clock and the symbol (R-4). Two changes make room:
  - The status text uses `ViewThatFits` between `snapshot.detail` and a new
    `snapshot.compactDetail`, which comes from RekkertCore and is tested. It drops the
    "Round N · " prefix to "R3 · 7 to play", and uses "TB 7" / "STB 10" for tiebreaks.
  - The capsule and the clock get `fixedSize()` and a higher `layoutPriority`, so only the
    status text gives way.

### D-8 The heart (FR-015)

- The capsule is `fixedSize()` with `layoutPriority(1)`. With no reading it shows "––", as
  the workout page does, and paused it shows the pause symbol, as today.
- The clock is capped with `.frame(minWidth:)` sized for "00:00", instead of letting a
  `fixedSize` timer claim its ideal width. Shots on 40 mm and 49 mm cases, at the default and
  the largest non-accessibility text size, confirm that the number stays.
- No change to `WorkoutController`. The data was never missing (R-4).

### D-9 The start screen (FR-001 to FR-006)

- In RekkertCore, a new `WatchStart` value is worked out from plain inputs: hosting status,
  guest host name, side, whether the phone is on a match elsewhere and its reach, whether
  joining again is possible, and the workout's tracking and availability. It names the three
  slots:
  - `share`: `.share`, `.sharing(countLine)` or `.guest(hostName)`;
  - `workout`: `.start` or `.stop`;
  - `join`: `.join`, `.getOnPhonesMatch` or `.joinAgain`.

  It also gives the optional status line.
- The view is a `VStack` with no `ScrollView`. It is wrapped in `ViewThatFits(in:
  .vertical)`, which falls back to a `ScrollView` only when the stack cannot fit at an
  accessibility text size (edge case in the spec).
- Workout:
  - "Saves to Apple Health" sits directly under the workout slot (spec 002 FR-007);
  - Pause and Resume move to Settings (in a match) and to the workout page;
  - the workout page stays tap-free.
- These become sheets over the start screen, each dismissed by its own answer:
  - the follow card (stopping in…, or "Stop the workout?");
  - the turned-away notice.

  The between-matches question stays a `confirmationDialog`.
- Quick match moves to the head of `RefreshedWatchPresetsPage`, above the list or the empty
  note. `CommitLabel` moves to Settings.

### D-10 Settings, in a match and before one (FR-017 to FR-019, FR-033)

- In a match, `RefreshedWatchSettings` is today's `RefreshedWatchMenu`, minus the round rows,
  the endings and Undo, and plus Me. From the top:
  1. status: sharing count, link statuses, iPhone reach, phone's-match banner;
  2. sharing rows;
  3. workout rows;
  4. Me;
  5. Layout, Serve, Sides, Swap sides, Buzz, Swap phone sides;
  6. Join a match / Join again;
  7. `CommitLabel`.
- Before a match, the same view in idle form:
  1. iPhone reach;
  2. Layout, Serve, Sides, Buzz;
  3. `CommitLabel`.
- Buzz already writes through `store.setHaptics` without a session, and the side preferences
  are watch-local, so no store change is needed for the idle form.

### D-11 Help, README, demo flags and the gate

- Help:
  - `HelpCatalog`'s `watch.score` "Swipe or turn" gains a "New look:" item for the new
    navigation (down: Next round and Finish; up: this court; right: settings).
  - `watch.fixes` gains Undo, and notes that Swap colours is per court in the new look.
  - `watch.menu`'s Me item drops "only: Americano and Mexicano" for the new look.
  - `HelpTests` keeps every new symbol covered, including the warning triangle.
- README: the watch sections (the look, the menu, the workout) describe the new pages.
- `WatchDemoLaunch`:
  - `-rekkert-demo-watch-page` gains `actions` (tag −1) and `settings`;
  - `controls` keeps meaning the page below;
  - `menu`, `menu-sides` and `code` map to Settings, so `shots.sh` still works.
  - New flags `-rekkert-demo-watch-me ⟨name|a|b⟩`, and `-rekkert-demo-watch-hosting 3/8`, a
    pretend hosting status for the start screen and the court header.
- `shots.sh` gains the scoreboard with a workout and the match actions page. The 40 mm runs
  use `REKKERT_SHOTS_WATCH="Apple Watch SE 3 (40mm)"` for SC-001 and SC-004.
- `verify.sh`'s animation grep gains any new file that draws the score. The plan keeps the
  scoreboard in `RefreshedWatchCourtPage.swift`, so the list only grows if that changes.

### D-12 Tests (Principle III)

These are written first and fail before the change:

- **`WatchMenuTests`**: the fixed `actions` order per format, disabled rows left out, `finish`
  in place when the plan is reached; the classic lists unchanged.
- **`WatchCourtTests`**: `linkTrouble` never returns the sharing count; `notice` unchanged.
- **`MeRosterTests`** (new): options per format, including named, unnamed and partly named;
  the side per round in a friendly; nil when sitting out; titles; Who's on names.
- **`HapticTests`**:
  - `mySide` round-trips;
  - schema 3, with an older payload still reading;
  - choosing one clears the other;
  - a friendly's buzz "mine" follows Me.
- **`CourtColoursTests`** (new):
  - `isSwapped(court:)` and `blueSide(court:)`;
  - `reset` and `isDefault`;
  - decoding without the key;
  - `adopting` with court sets.
- **`CourtStatusLineTests`** (new): `compactDetail` per format.
- **`LiveScoreTests`**: `swappedCourts` carried to the Lock Screen.
- **`WatchStartTests`** (new): each slot in each state.
- **`SyncTests`**:
  - a court swap reaches the other device and leaves the other courts alone;
  - a repeated delivery does not undo itself;
  - a same-moment swap on both devices converges;
  - Me as a side reaches the phone.
- **`WhoIsOnTests`**: a shared friendly lists the guest under Me's name; a team Me leaves the
  name alone.
- **`WireCompatibilityTests`**: display and haptics payloads from older and newer builds.
