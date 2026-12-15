---

description: "Task list for Pick This Round's Teams in a Friendly"
---

# Tasks: Pick This Round's Teams in a Friendly

**Input**: Design documents from `specs/010-pick-round-teams/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md),
[data-model.md](data-model.md), [contracts/](contracts/), [quickstart.md](quickstart.md)

**Tests**: Required. Principle III asks for engine tests first. In every phase the test tasks
come first, and **must fail for the stated reason before that phase's implementation**. The
draw's existing pins (T002) are never edited and must stay green through every task (FR-014,
SC-005).

**Organization**: Tasks are grouped by user story, in the spec's priority order (US1 and US2
P1; US3 and US4 P2), so each story can be built, tested and shipped on its own.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: The user story the task belongs to (US1–US4, as in spec.md)
- Paths are from the repository root. Some are shortened:

  | Short | Full path |
  |---|---|
  | `RekkertCore/` | `Packages/RekkertKit/Sources/RekkertCore/` |
  | `RekkertSync/` | `Packages/RekkertKit/Sources/RekkertSync/` |
  | `CoreTests/` | `Packages/RekkertKit/Tests/RekkertCoreTests/` |
  | `SyncTests/` | `Packages/RekkertKit/Tests/RekkertSyncTests/` |

- `R-n` and `D-n` are the findings and decisions in research.md. Find code by the function
  named, not by line number.
- SwiftPM picks up new files in existing targets, and Tuist globs `App/Sources/**` and
  `WatchApp/Sources/**`, so new files need no package or project changes.
- All UI text comes from `PickText` (T007, T016), which builds every sentence in
  [contracts/screens.md](contracts/screens.md). Views never compose pick wording themselves.
- **The draw is not touched.** No task edits `RekkertCore/Friendly/FriendlyScheduler.swift` or
  `RekkertCore/Tournament/RoundScheduler.swift` (D-2). After every task that touches
  `RekkertCore/Friendly/` or `RekkertCore/Sync/`, run
  `swift test --package-path Packages/RekkertKit --filter "FriendlyNoRulesFingerprint|FriendlyTests|SeededDraw"`.
  If it goes red, that task broke FR-014: fix the task, never the pins.
- Core tests build logs the way `CoreTests/FriendlyPlacementTests.swift` does:
  - `MatchLog.append(_:from:)` with two fixed `DeviceID`s, `early` and `late`, so the Lamport
    order is known;
  - `log.drawFriendlyRound(from:)`;
  - `merge` to interleave two devices.

  Friendlies come from `makeFriendly(players:)` in `CoreTests/FriendlyTestSupport.swift`, whose
  players are `P0`…`Pn`. In the user's example, A, B, C and D are `P0`, `P1`, `P2` and `P3`.

### Glossary

| Spec (user-facing) | Code and research |
|---|---|
| line-up (who partners whom, the sides, the bench) | `RoundPlacement` with one court, or a round's `teams` + `sitOuts` |
| pick / picked round | a `pickRound` event / a round with `picks > 0` (`isPicked`) |
| a point scored without the pick | a `.point` whose `lineup ?? 0` is below its round's `picks` (D-12) |
| the round in play can be picked | `pickableRound == .inPlay(index:)` |
| the next round can be picked instead of the offer | `pickableRound == .next(index:)` |
| the organiser | whoever may run rounds: the host, or Full access (`canPickTeams`) |
| "the round had already started" | `PickRefusal.roundStarted` |

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: A known-good baseline

- [X] T001 Run `swift test --package-path Packages/RekkertKit` and `scripts/verify.sh` on the
  working copy, which is `3d628be8` plus this feature's docs, and confirm both pass. Any failure
  found here is not this feature's, and must be raised with the user before going on.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The event and its fold, the picker model, the words, and the gate that keeps older
builds off. Every story needs these.

**⚠️ CRITICAL**: No user story work can begin until this phase is complete.

### Tests for the foundation ⚠️ (write first; they must fail)

- [X] T002 Confirm that the draw's pins pass, and read them so you know what they pin:
  - `CoreTests/FriendlyNoRulesFingerprintTests.swift`
  - `CoreTests/FriendlyTests.swift`
  - `CoreTests/SeededDrawTests.swift`
  - `CoreTests/FriendlyPairingDrawTests.swift`
  - `CoreTests/FriendlyPlacementTests.swift`

  This feature never edits them. They are FR-014's proof that a friendly with no picks draws as
  today.
- [X] T003 [P] Write `CoreTests/FriendlyPickFoldTests.swift` (`@Suite("A pick folds into a friendly")`), one test per row of the fold table in data-model.md:
  - `replacesAnUnplayedRoundInPlay`. Round 1 drawn, then `.pickRound(round: 0, at: later, placed:)`. The round shows the picked teams, `picks == 1`, `earlierLineups == [the drawn placement]`, and its `startedAt` is the drawn round's, not `later`.
  - `appendsTheNextRoundOnceTheRoundIsOver`. A finished round 1, then `.pickRound(round: 1, at: t, placed:)`. There are two rounds. The second is picked, with `startedAt == t` and `earlierLineups == [the placement nextDraw() gave before the pick]`.
  - `turnedAwayOncePlayed`. A point in round 1, then a pick of round 0, changes nothing. Turned away too:
    - a stale index (`round: 5`);
    - a pick of round 0 after round 1 has been drawn;
    - a finished friendly;
    - a tournament state.
  - `turnedAwayWhenThePlacementDoesNotFit`. Each of these changes nothing:
    - a player twice;
    - a stranger;
    - three on a side;
    - a bench of the wrong size;
    - two courts.
  - `unkeptIsJudgedAtTheFold`. With `P0` and `P1` kept apart, picking them as partners gives `unkept` naming them (FR-010).
  - `theScoreStartsAfresh`. A `setFirstServer` before an in-play pick is reset to `index % 4` (D-9).
  - Races between a pick and a point. Fork two logs from the same base and `merge` them, giving the scorer two points where it needs a Lamport stamp above the pick's:
    - `aPointSortedBeforeThePickWins`: the drawn teams stay, and the point counts.
    - `aPointThatSawThePickLandsOnIt`: the point is recorded after the pick merged into the scorer's log, with `lineup: 1`. It lands on the picked side A.
    - `aPointScoredWithoutThePickCancelsIt` (D-12): the pick sorts first, but the point carries no `lineup`. The round goes back to the drawn teams with `picks == 0`, and the point counts for them.
    - `aPointThatSawOnlyTheFirstOfTwoPicksCancelsTheSecond`: `lineup: 1` against `picks == 2` restores the first pick's teams.
    - `aWatchThatDrewAndScoredTheNextRoundItselfKeepsIt`: the phone's pick of the next round sorts before the watch's `nextRound` and point, and the watch's draw comes back.
  - `aPickAndANextRoundEitherWayGiveThePick`. "Next round" from one device and a pick of the same index from the other, merged in both orders, give the picked line-up.
  - `twoPicksTheLaterStays`.
  - `undoOfAnInPlayPickRestoresTheDraw` and `undoOfANextRoundPickReturnsToTheOffer`.

  It fails to compile until T009–T012.
- [X] T004 [P] Add to `CoreTests/WireCompatibilityTests.swift`:
  - `aPickRoundRoundTrips`.
  - `anOlderBuildKeepsAPickRoundAsUnrecognised`: decode through a test-local copy of the pre-feature `EventKind` shape, or assert `MatchEvent` decodes an unknown case as `.unrecognised` and re-encodes it byte for byte.
  - `picksAreWrittenOnlyWhenAPickStands`. Quote the data model: "Encoded only when above 0, and 0 when absent" for `picks`, and "Encoded only when not empty" for `earlierLineups`.
  - `aPointsLineupIsOptional`: a point without `lineup` decodes as nil, and reads as 0 in the fold. An older `EventKind` shape decodes a point that has `lineup: 1` and ignores the key. A friendly point with no pick standing encodes byte for byte as today.
  - `hostProtocolIsOptionalBothWays`: a table without the key decodes to nil, and an older shape ignores it.
  - `aFriendlyWithAPickedRoundNeedsProtocolFive`: `sharingProtocolNeeded == 5`, and 3 with rules but no pick.

  It fails until T009, T010 and T014.
- [X] T005 [P] Write `CoreTests/FriendlyPickableTests.swift` (`@Suite("What can be picked")`), covering every row of data-model.md's `PickableRound` table:
  - nil when finished or with no rounds;
  - `.inPlay(0)` right after round 1 is drawn, and during warm-up;
  - nil after a point;
  - `.inPlay(0)` again after `undo` of that point (FR-002). A friendly round ignores `setScore`, so Undo is the only way back to love;
  - `.next(1)` once round 1 is won, and once it is stopped.

  It fails until T013.
- [X] T006 [P] Write `CoreTests/LineupDraftTests.swift` (`@Suite("Picking by swapping")`), all with `session.lineupDraft()`:
  - `everySwapKeepsTheLineUpWhole`: for 3–8 players, every pair of swaps leaves every player exactly once, with the right team size on each side.
  - `swappingAcrossTheSidesRePartners`: swapping `P0` and `P2` turns `P0 & P1 v P2 & P3` into `P2 & P1 v P0 & P3`.
  - `noOpSwaps`: two partners, two players on the bench, or a player who is not in the draft.
  - `swappingWithTheBench`: with five players.
  - `isUnchangedAfterSwappingBack`.
  - `placementIsWhatItShows`.
  - `aNextRoundDraftStartsFromTheOffer`: once round 1 is over, the draft equals `nextDraw()`.
  - `unkeptPreviewsTheRules`.
  - `singlesWithThree`.

  It fails until T013.
- [X] T007 [P] Write `CoreTests/PickTextTests.swift` (`@Suite("Pick wording")`), with one test per sentence in contracts/screens.md, using Ada, Bob, Cy and Dan:
  - `pickTeams`;
  - `sheetTitle` for `.inPlay(0)` ("Teams for round 1") and `.next(3)` ("Teams for round 4");
  - `hint`;
  - `confirm` for `.inPlay(0)` ("Use these teams") and `.next(3)` ("Start round 4");
  - `undoPick` ("Undo pick");
  - `turnsAway`: nil for 0, "Picking turns away 1 phone on an older Rekkert." for 1, and the plural for 3;
  - both `refused` sentences, with the round number;
  - `option` ("Ada & Dan vs Bob & Cy");
  - `warmupLineup` ("Round 1 · Ada & Bob vs Cy & Dan").

  It fails until T016.
- [X] T008 [P] Write `SyncTests/PickAdmissionTests.swift` (`@Suite("Older builds stay off a friendly with picked teams", .serialized) @MainActor`) on `CourtHarness`, using `startFriendly()` and the store's switch to speak an older protocol, as `SyncTests/AbsenceAdmissionTests.swift` does:
  - `aProtocolFourGuestStaysUntilTheFirstPick`, then is told to update.
  - `aProtocolOneGuestIsToldTheMatchIsFull`.
  - `anOlderOwnWatchIsHeldBack`: `pairNeedsUpdate` becomes true on the host's phone.
  - `aGuestOffersPickingOnlyToAProtocolFiveHost`: `canPickTeams` is false while the host speaks 4.
  - `aGuestsWatchNeedsTheHostOnFive`: a watch of a guest phone sees `canPickTeams == false` while the forwarded table's `hostProtocol` is nil or 4.

  It fails until T014–T015.

### Implementation for the foundation

- [X] T009 In `RekkertCore/Sync/MatchEvent.swift`:
  - Add `case pickRound(round: Int, at: Date? = nil, placed: RoundPlacement)`, with a doc comment that summarises D-1: it replaces an unplayed round in play, or appends the next round once the round in play is over, and otherwise does nothing.
  - Put it in the `true` arm of `isUndoable`.
  - Return its `at` from `payloadDate`.
  - In `RekkertCore/Sync/MatchLog.swift`, add it to the `true` arm of `hasProgress`.
  - Give `case point` a last payload `lineup: Int? = nil` (D-12), documented as "the round's picks as the scoring device saw it; absent reads as 0".

  Fix every pattern the compiler flags. Patterns on `.point` gain a trailing `_`, including `MatchLog.touching`. Any other exhaustive switch treats `.pickRound` as it treats `.nextRound`.
- [X] T010 In `RekkertCore/Friendly/FriendlySession.swift`:
  - Add `public var picks: Int` and `public var earlierLineups: [RoundPlacement]` to `FriendlyRound`, each with an init parameter defaulting to `0` and `[]`, a coding key, and `decodeIfPresent ... ?? 0` or `?? []`. Encode `picks` only when above 0 and `earlierLineups` only when not empty, quoting data-model.md: "Encoded only when above 0, and 0 when absent", and "Encoded only when not empty".
  - Add `public var isPicked: Bool { picks > 0 }`.
  - Add `public var hasPickedRound: Bool { rounds.contains(where: \.isPicked) }` to `FriendlySession`.
- [X] T011 In `RekkertCore/Tournament/RoundPlacement.swift`, give `friendlyRound(for:)` an `index: Int? = nil` parameter, defaulting to `session.rounds.count`. Pass it to `FriendlyScheduler.makeRound(index:teams:sitOuts:in:)`. Keep every fit check unchanged: one court, `teamSize` a side, `sitOutCount` on the bench, everybody exactly once. Existing callers are unchanged.
- [X] T012 In `RekkertCore/Sync/SessionReducer.swift`, fold `.pickRound(round, at, placed)` for `.friendly` only (D-1; the data-model.md fold table):
  - **Append**: `!session.isFinished && round == session.rounds.count && (session.currentRound?.isFinished ?? true)`, and `placed.friendlyRound(for: session)` is non-nil. Append it with `startedAt = at`, `picks = 1` and `earlierLineups = [RoundPlacement(draw)]`, where `draw` is `FriendlyScheduler.nextRound(for: session)` computed before appending: the round the draw would have made here. If the draw throws, which needs fewer than two players and so cannot happen when `placed` fits, leave the stack empty.
  - **Replace**: `!session.isFinished && round == session.rounds.count - 1`, the last round `!isFinished && !wasPlayed`, and `placed.friendlyRound(for: session, index: round)` is non-nil. Replace it, keeping the replaced round's `startedAt`, with `picks = old.picks + 1` and `earlierLineups = old.earlierLineups + [RoundPlacement(old)]`.
  - **Anything else**, and every other state: no change.
  - **Cancel (D-12)**: in the `.point` arm, for a friendly only, before the score is applied, let `g = lineup ?? 0`. If the round is not finished, nothing has been scored in it yet (`!wasPlayed`), `g < rounds[round].picks`, and `g` indexes `earlierLineups`:
    - set the round's `teams` and `sitOuts` from `earlierLineups[g]`;
    - keep the first `g` entries of `earlierLineups`;
    - set `picks = g`;
    - recompute `unkept` with `session.activeRules.breaks(teams)`;
    - keep `score` and `startedAt`, since the round had nothing scored before this point.

    Then apply the score as today.

  **Done when** T003 passes and the pins in T002 still do.
- [X] T013 Create `RekkertCore/Friendly/FriendlyPick.swift`:
  - `public enum PickableRound { case inPlay(index: Int), next(index: Int) }` with `index`.
  - `FriendlySession.pickableRound`, per the data-model.md table. It must be the same test the fold makes in T012.
  - `public struct LineupDraft` with `pickable`, `round` (`pickable.index`), `teams`, `sitOuts`, `original` and `swapping(_:_:)`, which returns `self` for:
    - two players on the same side;
    - two players both on the bench;
    - a player not in the draft.

    It also has `placement`, `isUnchanged` and `unkept(in:)`, via `session.activeRules.breaks(teams)`.
  - `FriendlySession.lineupDraft() -> LineupDraft?`, seeded from `currentRound` for `.inPlay` and from `nextDraw()` for `.next`.

  The invariant to keep is data-model.md's: "every player of the friendly appears exactly once, on side A, side B or the bench, with the friendly's team size on each side". **Done when** T005 and T006 pass.
- [X] T014 Raise the protocol to 5 (D-8):
  - **`RekkertCore/Sync/Wire.swift`**: `sharingProtocol = 5`. Extend the doc comment: "5 from spec 010 (picked teams)".
  - **`RekkertCore/Sync/SessionModel.swift`**: `sharingProtocolNeeded` returns 5 for `.friendly` with `hasPickedRound`, checked before the rules arm, which still returns 3.
  - **`RekkertCore/Sync/ShareAccess.swift`**: add `public private(set) var hostProtocol: Int?` to `ShareAccessTable`, with an init parameter defaulting to nil. Add `with(hostProtocol:)`, which bumps `revision` only when the value changes, as `with(hostName:)` does.
  - **`RekkertSync/MatchStore.swift`**:
    - add `static let pickProtocol = 5` beside `absenceProtocol`;
    - wherever the host creates its table (`startSharing`), or relaunches with one, stamp `hostProtocol: ownProtocol`, so a store acting as an older build stamps nil.

  **Done when** T004 passes.
- [X] T015 In `RekkertSync/MatchStore.swift`, add `public var canPickTeams: Bool` and `public func pickTeams(_ draft: LineupDraft)`, per contracts/engine-api.md:
  - **`canPickTeams`** requires all of:
    - `canRunRounds`;
    - a friendly with `pickableRound != nil` and three or more players;
    - on a guest phone (`role == .guest && keepsHistory`), `peerProtocols[hostDevice] ≥ pickProtocol`.

    On a watch (`!keepsHistory`) it also requires:
    - `peerProtocols[pairedDevice] ≥ pickProtocol`;
    - `accessTable?.hostProtocol ≥ pickProtocol` when `pairedRole == .guest`;
    - exactly four players, with `pickableRound` being `.inPlay`.
  - **`pickTeams`** does nothing unless `canPickTeams` and `draft.round == pickableRound?.index`. Then, per data-model.md's "Confirming" table:
    - a changed draft records `.pickRound(round: draft.round, at: Date(), placed: draft.placement)`;
    - an unchanged `.inPlay` draft records nothing;
    - an unchanged `.next` draft records `.nextRound(after: draft.round - 1, at: Date(), placed: draft.placement)`, the same plain draw `nextRound()` makes.
  - **Stamping `lineup` (D-12)**: in `tap(round:court:team:)`, which records `.point`, pass `lineup: picks > 0 ? picks : nil`, where `picks` is the addressed friendly round's `picks`. Pass nil for every other format.

  The existing `turnAwayOlderGuests` and `updatePairHold` then act on the new need, so do not add a gate of your own. **Done when** T008 passes.
- [X] T016 Create `RekkertCore/Presentation/PickText.swift`, a `public enum PickText` with every member listed in contracts/engine-api.md and the exact sentences in contracts/screens.md:
  - Names are joined with " & " and sides with " vs ", in the order the round lists them, and a missing player reads as `session.name(_:)` does ("—").
  - `turnsAway(0)` is nil.

  **Done when** T007 passes.

**Checkpoint**: a pick can be recorded and folds identically everywhere. Older builds are kept off from the first pick. Nothing is on screen yet.

---

## Phase 3: User Story 1 - Match the app to the court (Priority: P1) 🎯 MVP

**Goal**: before the first point of the round in play, including during warm-up, the organiser
swaps the drawn teams into the ones on court, on the phone in either look. With four players,
a player on court can do it from the watch. Every device shows the pick. Undo takes it back.
Once a point is scored the option goes away, and it comes back at love. A pick that loses a race
to a point says so on the phone that made it.

**Independent Test**: start a friendly with four players, swap two players for round 1 and
confirm, and score a point. The phone, the watch and a guest all show the picked teams, and the
point went to the picked team (spec US1).

### Tests for User Story 1 ⚠️ (write first; they must fail)

- [X] T017 [P] [US1] Write `CoreTests/PickRefusalTests.swift` (`@Suite("A pick that did not take")`), using `early` and `late` and `merge`:
  - `aPointSortedFirstIsRoundStarted`: `refusedPick(by: picker) == .roundStarted`.
  - `aListChangeIsListChanged`: a `.configure` that drops a player sorts first.
  - `aPointScoredWithoutThePickIsRoundStarted`: the pick sorts first, and a later point without `lineup` cancels it (D-12).
  - `anIdenticalPickFromAnotherDeviceIsNotRefused`.
  - `aLaterPickByAnotherDeviceIsNotRefused`.
  - `anUndonePickIsNotRefused`.
  - `onlyThePickersOwnPickCounts`: `refusedPick(by: other)` is nil.

  It fails to compile until T021.
- [X] T018 [P] [US1] Write `SyncTests/FriendlyPickSyncTests.swift` (`@Suite("Picked teams across devices", .serialized) @MainActor`) on `CourtHarness`:
  - `aHostPickReachesItsWatchAndTwoGuests`: identical rounds everywhere (SC-006).
  - `aPickDuringWarmUpTakes`.
  - `aPickFirstTakesThePoint`: the watch scores after the pick reached it, so its point carries `lineup: 1` and lands on the picked team.
  - `aWatchOutOfReachCancelsThePick` (D-12): cut the host's link to its watch, pick on the phone, score on the watch, then reconnect. Every device shows the drawn teams with the point, whatever the log order, and only the phone has `refusedPick?.refusal == .roundStarted`. With the watch out of reach this covers both orders of pick and point.
  - `undoTakesBackAPickEverywhere`.
  - `onlyScoreIsNotOfferedUndoOfAPick`: a guest set to Only score has `canUndo == false` right after a pick (FR-012).
  - `aWatchPicksAmongThreeWithFour`: `pickTeams(_ option:)` on the host's watch reaches the phone. Write it now; it compiles after T029.

  It fails until T015, T022 and T029.
- [X] T019 [P] [US1] Write `CoreTests/PairingOptionTests.swift` (`@Suite("The watch's three pairings")`):
  - `threeWithFourCurrentFirst`;
  - `theFirstPlayerOfSideAKeepsTheSide`: round `P0 & P1 v P2 & P3` gives `P0 & P1 v P2 & P3` (current), `P0 & P2 v P1 & P3` and `P0 & P3 v P1 & P2`;
  - `noneWithThreeOrFive`;
  - `noneOnceScored`;
  - `noneForTheNextRound`.

  It fails until T029.
- [X] T020 [P] [US1] Add to `CoreTests/WatchMenuTests.swift`:
  - `aFriendlyOffersPickTeamsBeforeThePoint`: `.pickTeams` is in `roundActions` and in the new look's actions when `canPickTeams: true` with four players. It comes after End round and before Next round.
  - `pickTeamsIsOfferedDuringWarmUp`.
  - `noPickTeamsWithoutCanPickTeams`.
  - `noPickTeamsWithFivePlayers`.

  It fails until T030.

### Implementation for User Story 1

- [X] T021 [US1] In `RekkertCore/Sync/MatchLog.swift`, add `public enum PickRefusal { case roundStarted, listChanged }` and `public func refusedPick(by device: DeviceID) -> PickRefusal?` (D-4):
  - Walk `effectiveEvents`, folding with `SessionReducer.apply`.
  - For the **last** `.pickRound` whose `id.device == device`, compare the state before and after it.
  - It is refused if the state is unchanged **and** the target round at that point does not show the placement.
  - It is also refused if it applied, but a later-folded `.point` for that round lowered `picks` below the count this pick set: it was cancelled (D-12). Track the count the pick produced while walking.
  - The reason is `.listChanged` if `placed.friendlyRound(for:index:)` is nil against that state, and otherwise `.roundStarted`.

  **Done when** T017 passes.
- [X] T022 [US1] In `RekkertSync/MatchStore.swift`:
  - Add `public var refusedPick: RefusedPick?`, worked out from `log.lastRefusedPick(by: device)` and cached per `(sessionID, events.count)`, as `knownUndoTargets` is.
  - Add `public func dismissRefusedPick()`, which remembers the dismissed event id so the same refusal does not come back.
  - Clear both on `pickTeams`.

  **Done when** T018's refusal tests pass.
- [X] T023 [P] [US1] Create `App/Sources/Views/PickTeamsSheet.swift`, the classic sheet in contracts/screens.md, holding a `LineupDraft` in `@State`:
  - Title `PickText.sheetTitle`, hint `PickText.hint`.
  - Sections for side A and side B, each with its `palette.color` dot, then "Sitting out" when `!draft.sitOuts.isEmpty`.
  - A tap selects a row, with a checkmark. A second tap on another row calls `swapping` and clears the selection. A tap on the selected row clears it.
  - `PairingText.unkept(_:in:offered: true)` for `draft.unkept(in:)`.
  - `PickText.turnsAway(model.store.olderPeersTurnedAwayByPicking)`, which is 0 once a round is picked.
  - Cancel, and `PickText.confirm(draft.pickable)` ("Use these teams" or "Start round N"), which calls `model.store.pickTeams(draft)` and dismisses. The store decides what an unchanged draft does: nothing for the round in play, and the offered draw for the next round.
  - Dismiss by itself when `session.pickableRound?.index != draft.round` or `!model.store.canPickTeams`.
- [X] T024 [P] [US1] Create `App/Sources/Refreshed/Modes/RefreshedPickTeamsSheet.swift`, the same behaviour as T023 in the new look's style. Use `refreshedPalette`, `GlassTheme` and `refreshedCard()`, following `App/Sources/Refreshed/Tournament/RefreshedSitOutPicker.swift`.
- [X] T025 [US1] In `App/Sources/Views/FriendlyMatchView.swift`'s `footer`, when the round is not finished and `model.store.canPickTeams`, show a bordered "Pick teams" button (`PickText.pickTeams`, `person.line.dotted.person`) beside "End round N now". The button presents `PickTeamsSheet`.

  When `model.store.refusedPick` is set, show `PickText.refused(_:round:)` at the top of the footer, with a close button that calls `dismissRefusedPick()`.
- [X] T026 [US1] In `App/Sources/Refreshed/Modes/RefreshedFriendlyMatchView.swift`'s `inPlay`, do the same: a capsule "Pick teams" beside `endRoundButton`, sitting with the notes in compact height. It presents `RefreshedPickTeamsSheet`. Put the refusal notice at the top of `roundCard`.
- [X] T027 [US1] In `App/Sources/Views/WarmupView.swift`, for a friendly (`case .friendly(let session)? = model.store.state`, with a `currentRound`):
  - show `PickText.warmupLineup` under the timer, and the bench line if any;
  - above `start`, show a bordered "Pick teams" button when `model.store.canPickTeams`, which presents `PickTeamsSheet`;
  - in the toolbar, show `PickText.undoPick` (`arrow.uturn.backward`), calling `model.store.undoLast()`, only when `session.currentRound?.isPicked == true && model.store.canUndo`. Never show a plain Undo here: it would take back round 1's draw and empty the board mid-warm-up.
- [X] T028 [US1] In `App/Sources/Refreshed/Modes/RefreshedWarmupView.swift`, do the same as T027 in the new look, presenting `RefreshedPickTeamsSheet`, with "Undo pick" in its toolbar under the same condition.
- [X] T029 [US1] In `RekkertCore/Friendly/FriendlyPick.swift`:
  - add `public struct PairingOption` (`teams`, `isCurrent`, `Identifiable`) and `FriendlySession.pairingOptions()`, per data-model.md. It returns three options only with exactly four players and `.inPlay`. The current pairing comes first, then the other two by `teams.a[0]`'s partner in list order, each oriented so `teams.a[0]`'s pair is side A.

  In `RekkertSync/MatchStore.swift`:
  - add `public func pickTeams(_ option: PairingOption)`. It records the pick as T015 does, and does nothing for `isCurrent`.

  **Done when** T019 passes.
- [X] T030 [US1] In `RekkertCore/Presentation/WatchMenu.swift`:
  - add `.pickTeams` to `RoundAction` and to `Action`: id `"pickTeams"`, title `PickText.pickTeams`, no confirmation, always enabled;
  - add `canPickTeams: Bool = false` to `init`.

  In the `.friendly` arm, insert `.pickTeams` when `canPickTeams` and `session.pairingOptions()` is not empty. Unlike End round and Next round, do this **whether or not `isWarmingUp`**, since warm-up is when groups line up. It goes after End round and before Next round, and has a `rank` to match in the new look's ordering. **Done when** T020 passes.
- [X] T031 [US1] In `WatchApp/Sources/Views/WatchMenuState.swift`:
  - pass `canPickTeams: model.store.canPickTeams` to `WatchMenu`;
  - in both `tap` functions, return nil for `.pickTeams` without a haptic, because the menu views navigate to the list themselves;
  - add `func pick(_ option: PairingOption)`, which plays `.click` and calls `model.store.pickTeams(option)`, or plays `.failure` if the round is no longer `.inPlay` afterwards with a different line-up.
- [X] T032 [P] [US1] Create `WatchApp/Sources/Views/WatchPickTeamsList.swift`:
  - a `List` of `session.pairingOptions()`, each row `PickText.option` with the names in side colours and a checkmark on `isCurrent`;
  - tapping the current row pops back, and tapping another calls `WatchMenuState.pick(_:)` and pops back.

  In `WatchApp/Sources/Views/WatchMenuView.swift`, make the `.pickTeams` row a `NavigationLink` to it. Use only watchOS 10 APIs.
- [X] T033 [P] [US1] Create `WatchApp/Sources/Refreshed/RefreshedWatchPickTeams.swift`, the same as T032 in the new look (`WatchGlass.swift` styles). Make `RefreshedWatchMatchActions.swift`'s `.pickTeams` row open it.

**Checkpoint**: US1 works on its own. Run its independent test and quickstart level 3, steps 1–4.

---

## Phase 4: User Story 2 - The rotation stays fair after a pick (Priority: P1)

**Goal**: the friendly carries on from a picked round as if the draw had made it. This needs
**no new code** (D-2). This phase proves it.

**Independent Test**: pick `P2 & P1 v P0 & P3` for round 1 and play twelve rounds. Rounds 2–3
are the other two line-ups, rounds 4, 7 and 10 are the picked one on the same sides, and each
line-up is played four times (spec US2).

### Tests for User Story 2 ⚠️

- [X] T034 [P] [US2] Write `CoreTests/FriendlyPickRotationTests.swift` (`@Suite("The rotation after a pick")`). Every round goes through the real fold: `MatchLog` with `.configure`, `drawFriendlyRound`, `.pickRound`, and a point plus `.endRound` to finish each round. A helper may apply events straight to a `SessionState` with `SessionReducer.apply` for the sweeps.
  - `theUsersExample` (SC-002). Round 1 picked as `P2 & P1 v P0 & P3`, then eleven drawn:
    - `partition` of rounds 2 and 3 are the other two line-ups;
    - rounds 4, 7 and 10 equal round 1's `teams` exactly, sides included;
    - each line-up is played four times.
  - `aReplacedDrawCountsForNothing` (FR-007). Round 1 drawn as X and picked as Y: X is unseen when round 2 is drawn, so rounds 2 and 3 are X and Z in some order.
  - `aRepeatPickAtRoundFour` (the spec's edge case). Rounds 1–3 drawn; round 4 drawn as round 1's, then picked as round 2's. Rounds 5 and 6 are round 1's then round 3's, and after round 6 each line-up has been played twice (US2 scenario 4).
  - `fourPlayerSweep` (SC-003). For every round index 0–9, and each of the six oriented line-ups picked there, play to round 30. Within two rounds of the pick the three counts differ by at most one, and they stay so.
  - `aRuleBreakingPickIsSaidAndNeverReplayed` (FR-010). With `P0` and `P1` kept apart, pick them as partners for round 1:
    - its `unkept` names them;
    - rounds 2–20 never pair them;
    - the two allowed line-ups alternate.
  - `theForecastCountsAPickedRound` (FR-011). After that pick, `session.forecast()` equals what drawing the next rotation actually gives: the same number of rounds breaking a rule.

  These are expected to **pass as soon as Phase 2 is done**. Confirm they do. If any fails, the fault is in the fold (T012) or in `LineupDraft` (T013), never in the draw.
- [X] T035 [US2] Confirm `jj diff --stat` shows no change to `RekkertCore/Friendly/FriendlyScheduler.swift` or `RekkertCore/Tournament/RoundScheduler.swift`, and that the T002 pins pass. **Done when** T034 passes with the draw untouched.

**Checkpoint**: US1 + US2 is the MVP the request asked for.

---

## Phase 5: User Story 3 - Pick the teams later in the evening (Priority: P2)

**Goal**: at the Up next offer, pick the next round's teams instead of taking the offered ones.
A pick of a later round in play works as round 1's does.

**Independent Test**: play three rounds, then pick a line-up other than the offered one at Up
next. Round 4 shows it, and round 5 is drawn as if round 4 had been drawn that way (spec US3).

### Tests for User Story 3 ⚠️ (write first; they must fail)

- [X] T036 [P] [US3] Add to `SyncTests/FriendlyPickSyncTests.swift`:
  - `aPickAtUpNextAndAWatchNextRoundRaceToThePick`: the host picks `.next` while its watch taps Next round, in both orders. Every device ends on the picked line-up.
  - `aLaterRoundPickCountsInTheNextDraw`: three rounds played, round 4 picked. Every device's round 5 equals `FriendlyScheduler.nextRound` on a session whose round 4 was drawn with those teams.
  - `severalPicksInOneEvening`: picks at rounds 1, 3 and 6, with identical rounds everywhere (US3 scenario 3).

  The race test fails until the store is driven to pick `.next`, which T015 allows. It must fail first if T012's append branch is broken, so check it against a deliberately broken branch once.

### Implementation for User Story 3

- [X] T037 [US3] In `App/Sources/Views/FriendlyMatchView.swift`'s `upNext`, when `model.store.canPickTeams`, add a borderless secondary "Pick teams" button under "Start round N+1". It presents `PickTeamsSheet`, which seeds from `nextDraw()` through `lineupDraft()`, and whose confirm reads "Start round N+1" and starts the round, changed or not (FR-005). `FriendlyUpNextPanel` stays unchanged (D-10).
- [X] T038 [US3] In `App/Sources/Refreshed/Modes/RefreshedFriendlyMatchView.swift`'s `upNext`, do the same under `startButton`, in both the compact and regular layouts.

**Checkpoint**: run US3's independent test and quickstart level 3, step 5.

---

## Phase 6: User Story 4 - More players than seats (Priority: P2)

**Goal**: with more than four, picking who is on court picks who sits out, and the bench evens
out afterwards. The sheet's "Sitting out" section and the bench swaps were built in T023–T024
on `LineupDraft`. This phase proves the fairness, and checks the screens with a bench.

**Independent Test**: six players, round 1 picked with a bench other than the drawn one, six
rounds played. Everyone has sat out exactly twice, and nobody repeats a partner while a fresh one
is on court (spec US4).

### Tests for User Story 4 ⚠️

- [X] T039 [P] [US4] Add to `CoreTests/FriendlyPickRotationTests.swift`:
  - `sixPlayersAPickedBench`: the independent test above, using `benchCounts` and `partnerCounts` from `FriendlyTestSupport`.
  - `benchSweep` (SC-004). At every round index 0–5, pick a bench, keeping the drawn pairs where they fit. Within one full rotation after the pick (`n / gcd(n, 4)` rounds), every sit-out count must be within one of every other. Which benches:
    - for 5–8 players, every possible bench;
    - for 9–12 players, 50 benches chosen by a `SeededGenerator` with a fixed seed.

    The sweep covers rounds 1–6, which is the bound SC-004's "any round" is tested to. Apply events to a `SessionState` with `SessionReducer.apply`, never `MatchLog.state(of:)` in the loop. The whole `FriendlyPickRotationTests` suite must run in under 5 s in a debug `swift test`.
  - `aPickedRoundCountsAsPartnersAndOpponents` (US4 scenario 3).
  - `threePlayerSingles`: a pick that changes who sits out; the next round benches whoever has sat out least.

  Expected to pass on Phase 2's code. If any fails, the fault is in the fold or the draft, not the draw.
- [ ] T040 [US4] On the simulator, with five and then six players, in both looks: the sheet shows "Sitting out", a swap with the bench moves a player on court, and Confirm shows the new bench under the board. With three players, the sheet shows one a side and one sitting out. Fix what is found in `App/Sources/Views/PickTeamsSheet.swift` and `App/Sources/Refreshed/Modes/RefreshedPickTeamsSheet.swift`.

**Checkpoint**: all four stories work on their own.

---

## Phase 7: Polish & Cross-Cutting Concerns

**Purpose**: Words, the gate, and evidence

- [X] T041 [P] Update `README.md` (D-11; contracts/screens.md "Help and README"):
  - In **Friendly**, after the pairing rules paragraph, add: "Already paired up on court? Before the first point, Pick teams swaps players into the line-up that is actually playing, and the watch can pick among the three pairings of four. The picked round counts as if drawn, so the rotation carries on fairly from it."
  - In the older-builds sentence at line 104, cover a friendly with picked teams as well as one with rules.
- [X] T042 [P] In `RekkertCore/Help/ModeHelp.swift`, change the friendly's third point to "When a round is won the board waits. Start the next, or pick its teams." `HelpTests` caps a point at 90 characters, a mode at three points, and checks every SF Symbol named in the apps, which includes `person.line.dotted.person` from T025; it is explained on the phone's Warm-up help page, since `person.2.badge.gearshape` already means pairing rules there. Run `swift test --package-path Packages/RekkertKit --filter Help`.
- [X] T043 Run `swift test --package-path Packages/RekkertKit` and `scripts/verify.sh`; both must pass. These must pass unchanged:
  - the T002 pins;
  - `WatchMenuTests`, apart from T020's additions;
  - `AbsenceAdmissionTests` and `PairingRulesAdmissionTests`;
  - every sharing suite.
- [ ] T044 Run quickstart.md level 3 on simulators, steps 1–7, against contracts/screens.md. Do it in both looks on the phone and the watch, at the largest Dynamic Type size, and with VoiceOver on, checking that the selected row and the swap are announced. Also run the two-phone `scripts/share.sh --keep` check with a guest. Fix what is found.
- [ ] T045 Run quickstart.md level 4 on real devices before release, covering SC-001, SC-007, SC-008, FR-013 and SC-002 on court. Record the outcome in `specs/010-pick-round-teams/validation.md`, as `specs/005-steady-sharing-nine-guests/validation.md` does.

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: none.
- **Foundational (Phase 2)**: after Setup. **T002 before any change to `RekkertCore/`.** Blocks
  every story.
- **US1 (Phase 3)**: after Foundational. The phone part (T021–T028) and the watch part
  (T029–T033) depend only on Phase 2 and on each other's own files, so either can land first.
- **US2 (Phase 4)**: after Foundational. It is tests only, so it can run beside US1.
- **US3 (Phase 5)**: after T023–T026, because it reuses the sheets and edits the same two board
  files.
- **US4 (Phase 6)**: after T023–T024, for T040. T039 needs only Phase 2.
- **Polish (Phase 7)**: after the stories being shipped. T042 after T025, which names the
  symbol.

### User Story Dependencies

```text
Foundational ──► US1 (phone T021–T028, watch T029–T033) ──► US3
             ├─► US2 (tests only)
             └─► US4 (T039 any time; T040 after the sheets)
```

### Within Each User Story

- Tests are written first and must fail for the reason given. US2 and US4's rotation tests are
  the exception: they prove an unchanged draw, so they pass once Phase 2 lands.
- Engine (RekkertCore), then store (RekkertSync), then views.
- After every engine task, the T002 pins stay green.

### Parallel Opportunities

- **Phase 2**: T003–T008 are separate test files, so they can be written in parallel. Then:
  - T009 → T010 → T011 → T012 run in order (T012 needs the others);
  - T013 and T016 can run beside T012;
  - T014 → T015 run in order, in the same file as each other.
- **US1**:
  - T017–T020 can be written in parallel;
  - T021 → T022 run in order;
  - T023 and T024 can run in parallel, then T025, T027 (classic) and T026, T028 (new look);
  - T029 → T030 → T031, then T032 and T033 in parallel.
- **US2**: T034 can be written while US1's views are being built.
- **US3**: T036 any time after Phase 2. T037 and T038 touch different files.
- **US4**: T039 any time after Phase 2.
- **Polish**: T041 and T042 in parallel.

---

## Parallel Example: Foundational and User Story 1

```bash
# Phase 2 test files, written together after T002:
Task: "Write CoreTests/FriendlyPickFoldTests.swift (T003)"
Task: "Add pickRound, picks, lineup and hostProtocol cases to CoreTests/WireCompatibilityTests.swift (T004)"
Task: "Write CoreTests/FriendlyPickableTests.swift (T005)"
Task: "Write CoreTests/LineupDraftTests.swift (T006)"
Task: "Write CoreTests/PickTextTests.swift (T007)"
Task: "Write SyncTests/PickAdmissionTests.swift (T008)"

# User Story 1 tests together:
Task: "Write CoreTests/PickRefusalTests.swift (T017)"
Task: "Write SyncTests/FriendlyPickSyncTests.swift (T018)"
Task: "Write CoreTests/PairingOptionTests.swift (T019)"
Task: "Add pickTeams cases to CoreTests/WatchMenuTests.swift (T020)"

# The two sheets together:
Task: "Create App/Sources/Views/PickTeamsSheet.swift (T023)"
Task: "Create App/Sources/Refreshed/Modes/RefreshedPickTeamsSheet.swift (T024)"
```

---

## Implementation Strategy

### MVP First (User Stories 1 and 2, both P1)

1. Phase 1: confirm the baseline (T001).
2. Phase 2: the event, the fold, the draft, the words, and protocol 5. Even the MVP must keep
   older devices off a friendly with a picked round.
3. Phase 3: picking during warm-up and before the first point, on the phone in both looks and
   on the watch.
4. Phase 4: prove the rotation. This is the user's own example, as a test.
5. **Stop and validate**: US1 and US2's independent tests, and quickstart level 3 steps 1–4.
   This already solves the request as asked.

### Incremental Delivery

1. Foundational + US1 + US2 → TestFlight (MVP).
2. US3: picking at Up next.
3. US4: the fairness proof and screen check for benches.
4. Polish, then the real-device evening (T045) before the App Store.

Each step keeps the T002 pins green and `scripts/verify.sh` passing.

---

## Notes

- [P] tasks touch different files and depend on nothing unfinished.
- The T002 pins are the contract with every existing friendly. Never regenerate them to make a
  task pass, and never touch the draw to make a rotation test pass.
- Commit with jj after each task or logical group, in the conventional style the history uses
  (e.g. `feat(friendly): …`), with no AI attribution trailers.
- Stop at any checkpoint to validate a story on its own.

### What changed while implementing

- **Only points carry `lineup`.** For a friendly, `SessionReducer` ignores `setScore`, so a
  friendly round can't be played, or put back to love, by a score correction. The cancel rule
  and the stamping are on `.point` only.
- **Only the first point of a round can cancel a pick.** A later point that hadn't seen the
  pick lands as it is, so a round played under the picked teams is never re-partnered after
  the fact (`onlyTheFirstPointDecides`).
- **The store's refusal carries its round.** `MatchStore.refusedPick` is a `RefusedPick`
  (event, round, refusal), because the phone's sentence names the round.
- **Turned-away count.** The store gained `olderPeersTurnedAwayByPicking`, so the app needs no
  protocol number.
- **Pick teams has its own symbol.** It uses `person.line.dotted.person`, explained on the
  phone's Warm-up help page. The help already uses `person.2.badge.gearshape` for pairing
  rules, and the watch menu and phone Rounds help pages were already at their nine-item limit.
- **Order of work.** The test targets compile as a whole, so the engine and store parts of US1
  (T021, T022, T029, T030) were built with Phase 2, before US1's screens.

## Phase 8: Convergence

- [X] T046 Show `PairingText.watchNeedsUpdate` (`applewatch.slash`, footnote, secondary) on `App/Sources/Views/WarmupView.swift` and `App/Sources/Refreshed/Modes/RefreshedWarmupView.swift` when `model.store.pairNeedsUpdate`. A pick made during warm-up holds back an older own watch, and the phone must say so before the board appears, per FR-013 (partial)
- [X] T047 Show the round's `unkept` notes (`PairingText.unkept(_:in:offered: false)`) under round 1's line-up on `App/Sources/Views/WarmupView.swift` and `App/Sources/Refreshed/Modes/RefreshedWarmupView.swift`, so a pick that breaks a pairing rule says so during warm-up, per FR-010 (partial)
- [X] T048 After a pick in the classic watch look, return to the score page, as `RefreshedWatchPickTeams` does through `returnToScore`. Do it in `WatchApp/Sources/Views/WatchPickTeamsList.swift` and `WatchApp/Sources/Views/WatchMenuView.swift`, or with a hand-off from `WatchApp/Sources/Views/WatchRootView.swift`, per contracts/screens.md "Apple Watch" (partial)
- [X] T049 Announce each swap for VoiceOver ("Ada and Cy swapped", built in `RekkertCore/Presentation/PickText.swift` with a test in `CoreTests/PickTextTests.swift`) from `App/Sources/Views/PickTeamsSheet.swift` and `App/Sources/Refreshed/Modes/RefreshedPickTeamsSheet.swift`, per T044 (partial)
