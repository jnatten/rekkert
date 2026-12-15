# Implementation Plan: Pick This Round's Teams in a Friendly

**Branch**: `010-pick-round-teams` | **Date**: 2026-12-15 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/010-pick-round-teams/spec.md`

## Summary

In a friendly, the organiser can tell the app who is actually playing this round:
- **on the phone**, by swapping players in the drawn or offered line-up;
- **on the watch**, with four players, by tapping one of the three pairings.

The round in play can be picked until its first point, and again once it is back at love. The
next round can be picked instead of the one offered. The rotation then carries on as if the
draw had made the pick.

Reading the code (research R-1 to R-8) shaped the approach:

- **The draw needs no change** (D-2). It already builds its history from every round in
  `session.rounds`, and the four-player cycle already replays the line-up played least, ties
  going to the earliest, sides and all. A picked round stored as an ordinary round gives the
  user's example exactly: C & B vs A & D, then the other two, then C & B vs A & D again.
  FR-014 then holds by construction, and today's fingerprint pins prove it.
- **A pick is one new event**, `pickRound(round:at:placed:)` (D-1). It replaces the round in
  play while nothing is scored in it, keeping its clock, or it appends the next round once the
  round in play is over. Anything else is turned away. So a pick racing a point, or racing
  "Next round" on another device, settles the same way everywhere (Principle II).
- **A point names the line-up it was scored for** (D-12). Points carry
  the round's pick count as the scorer saw it, and a round keeps the line-ups its picks
  replaced. A point scored by a device that had not received a pick cancels that pick and
  counts for the teams that device was scoring. So a late pick can never re-partner a round
  somebody has scored in, even when it sorts first in the log. `/speckit-analyze` found this
  gap in the first plan.
- **What can be picked is a function of the state** (`pickableRound`, D-3). Picking is offered
  again at love without extra bookkeeping.
- **A pick that loses a race is reported to the phone that made it** (`MatchLog.refusedPick`,
  D-4). It is judged at the event's own place in the log, and again if a later point cancels
  it.
- **The phone's picker is a `LineupDraft`** whose only operation is swapping two players (D-5),
  so a whole line-up is a property of the type. The swaps stay on the phone until Confirm, which
  makes the whole pick one event and one Undo.
- **The watch lists `pairingOptions()`** for four players: three pairings, oriented so the first
  player of the round's first team keeps that side (D-6). There is a new row in both watch
  looks.
- **Older builds are kept off by the gate specs 006 and 008 built** (D-8):
  - The protocol goes to 5, and a friendly with a picked round needs it.
  - Older guests are turned away and an older own watch is held back, from the first pick to
    the end of the friendly.
  - A guest phone offers picking only to a host on 5.
  - A watch of a guest phone learns the host's protocol from the access table the host already
    sends, through a new optional `hostProtocol` field.

There is no new target, dependency, entitlement or Info.plist key. The evidence, decisions and
alternatives are in [research.md](research.md).

## Technical Context

**Language/Version**: Swift 6.2 tools, Swift 6 language mode. Default isolation is `MainActor`
in the apps and in `RekkertSync`; `RekkertCore` is nonisolated.

**Primary Dependencies**: Apple frameworks only, all already in use (SwiftUI, Foundation,
WatchKit). Nothing new.

**Storage**: additive optional fields on values that are already persisted:
- `FriendlyRound.picks` and `earlierLineups`, written only when a pick stands, in
  `active.json`, in History and in the event log;
- `lineup` on `.point`, written only for a friendly round with a pick standing;
- `ShareAccessTable.hostProtocol`, on the wire and in the persisted session.

All are read with `decodeIfPresent`, so a friendly nobody picks in encodes exactly as today.
The new event case is stored in the log like every other.

**Testing**:
- Swift Testing via `swift test --package-path Packages/RekkertKit`, on macOS with no device.
- New core suites: `FriendlyPickFoldTests`, `FriendlyPickRotationTests`,
  `FriendlyPickableTests`, `LineupDraftTests`, `PairingOptionTests`, `PickRefusalTests` and
  `PickTextTests`, plus additions to `WatchMenuTests`, `WireCompatibilityTests` and `HelpTests`.
- New sync suites on `CourtHarness`: `FriendlyPickSyncTests` and `PickAdmissionTests`.
- The existing `FriendlyNoRulesFingerprintTests`, `FriendlyTests` and `SeededDrawTests` must
  stay green untouched.
- `scripts/verify.sh` is the gate.
- Simulators and one real-device evening, per [quickstart.md](quickstart.md).

**Target Platform**: iPhone and iPad on iOS 26; Apple Watch on watchOS 10.0 and later; macOS
26 for package tests. The watch's new list page uses only `List`, `Button` and `NavigationLink`,
all of which watchOS 10 has.

**Project Type**: Mobile app (iPhone app, embedded watchOS app, widget extension), generated by
Tuist, over the local Swift package `RekkertKit`.

**Performance Goals**:
- A pick reaches the watch and guests as quickly as a point (SC-007). It is one event on the
  same path.
- `refusedPick` and `pickableRound` are evaluated on redraw. The first is cached per log length,
  like undo targets. The second is a constant-time look at the last round.
- The sweeps in `FriendlyPickRotationTests` cover:
  - every pick at rounds 1–10 for four players;
  - every bench at rounds 1–6 for 5–8 players;
  - 50 benches from a fixed-seed generator for 9–12 players.

  The whole suite must finish in under 5 s in a debug `swift test` on CI.

**Constraints**:
- **Principle II**:
  - the draw reads no score;
  - every device folds the same rounds;
  - a pick re-partners only a round nothing has been scored in, the same rule the tournament
    bench pick and spec 008's `setAway` follow;
  - a played round is never re-partnered.
- **FR-014 and FR-015**: no observable change to any friendly without picks, nor to Match,
  Winner court, Americano or Mexicano.
- **Older builds cannot be changed**. They must be kept off a friendly with a picked round
  (FR-013).

**Scale/Scope**:
- One court, and 3 to about 16 players per friendly for picking. The watch picks only with
  four.
- Up to nine guests sharing (spec 005), each with a watch.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Pre-research | Post-design |
|---|---|---|---|
| I. Domain logic lives in RekkertCore | Rules stay out of views and adapters | **Pass.** The feature is a fold rule plus a picker model. | **Pass.** These are all pure functions in `RekkertCore` (D-1 to D-6, D-11): the fold, `pickableRound`, `LineupDraft`, `pairingOptions()`, `refusedPick`, `PickText` and the `WatchMenu` row. `MatchStore` gains only `canPickTeams` (permissions and protocol), `pickTeams` and the cached refusal (D-7, D-8). The views render engine values ([contracts/screens.md](contracts/screens.md)). |
| II. Deterministic, convergent state (NON-NEGOTIABLE) | Same events → same state; late events never re-partner a round players have walked onto | **Attention**: the feature exists to re-partner a round. | **Pass.** <ul><li>A pick never re-partners a round a point was scored in: every point names the teams it was scored for, and one scored without a pick cancels it (D-12). This holds even when the pick sorts first in the log.</li><li>Every race in D-1's table folds to one answer on every device, and the loser is told (D-4).</li><li>The draw is unchanged and still reads no score (D-2).</li><li>Older builds, which would ignore the pick, are kept off from the first pick on (D-8).</li></ul> |
| III. Test the engine, test-first | Device-free tests pin every rule | **Pass.** | **Pass.** Every new suite fails at `3d628be8` for the stated reason before its code lands ([quickstart.md](quickstart.md)). The user's example is a test. SC-003 and SC-004 are swept exhaustively over small groups. The draw's existing pins stay untouched and green. |
| IV. verify.sh is the gate | Green means `scripts/verify.sh` | **Pass.** | **Pass.** There is no new Info.plist key, entitlement, background mode or embedding change. The new suites run inside `swift test`, which `verify.sh` calls. |
| V. Local-first, private by construction | Nothing leaves the devices at the court | **Pass.** | **Pass.** A pick travels only on the links a friendly already uses. `hostProtocol` is a version number in a table that already travels. There is no new data flow. |

No violations. Complexity Tracking is not needed.

**Principle II, in one line**: a pick is a correction of who walked onto a round, allowed only
before anyone scores in it. A point scored without the pick overrules it, on every device
alike.

## Project Structure

### Documentation (this feature)

```text
specs/010-pick-round-teams/
├── plan.md              # This file
├── research.md          # What the draw, fold, undo, gate and screens do today (R-1 – R-8); decisions D-1 – D-12
├── data-model.md        # pickRound, lineup on points, picks and earlierLineups, PickableRound, LineupDraft, PairingOption, PickRefusal
├── quickstart.md        # How to prove it works, fastest first
├── contracts/
│   ├── engine-api.md        # What RekkertCore and MatchStore expose, and what each guarantees
│   ├── wire-protocol.md     # The event, the stored fields, protocol 5 and who may record a pick
│   └── screens.md           # Where Pick teams appears, the sheet, the watch list, and their wording
├── checklists/
│   └── requirements.md
└── tasks.md             # Phase 2 output (/speckit-tasks; not created here)
```

### Source Code (repository root)

```text
Packages/RekkertKit/
├── Sources/RekkertCore/
│   ├── Friendly/
│   │   ├── FriendlyPick.swift        # NEW: PickableRound, LineupDraft, PairingOption;
│   │   │                             #   pickableRound, hasPickedRound, lineupDraft(),
│   │   │                             #   pairingOptions() (D-3, D-5, D-6)
│   │   └── FriendlySession.swift     # FriendlyRound.picks, earlierLineups, isPicked
│   │                                 #   (+ hand-written Codable) (D-12)
│   ├── Tournament/
│   │   └── RoundPlacement.swift      # friendlyRound(for:) made at a given index (D-1)
│   ├── Sync/
│   │   ├── MatchEvent.swift          # .pickRound; lineup on .point;
│   │   │                             #   isUndoable; payloadDate (D-1, D-7, D-12)
│   │   ├── SessionReducer.swift      # fold pickRound: replace unplayed, or append next (D-1)
│   │   ├── MatchLog.swift            # pickRound counted as progress; refusedPick(by:) (D-4)
│   │   ├── SessionModel.swift        # sharingProtocolNeeded: 5 with a picked round (D-8)
│   │   ├── ShareAccess.swift         # ShareAccessTable.hostProtocol (D-8)
│   │   └── Wire.swift                # sharingProtocol = 5 (D-8)
│   ├── Presentation/
│   │   ├── PickText.swift            # NEW: every sentence in screens.md (D-11)
│   │   └── WatchMenu.swift           # .pickTeams in RoundAction and Action; canPickTeams (D-6)
│   └── Help/ModeHelp.swift           # friendly's third point (D-11)
├── Sources/RekkertSync/
│   └── MatchStore.swift              # canPickTeams, pickTeams(_:) ×2, refusedPick,
│                                     #   dismissRefusedPick, pickProtocol; host stamps
│                                     #   hostProtocol into its access table; tap stamps
│                                     #   lineup (D-4, D-7, D-8, D-12)
└── Tests/
    ├── RekkertCoreTests/
    │   ├── FriendlyPickFoldTests.swift        # NEW
    │   ├── FriendlyPickRotationTests.swift    # NEW: the user's example; SC-002 – SC-004
    │   ├── FriendlyPickableTests.swift        # NEW
    │   ├── LineupDraftTests.swift             # NEW
    │   ├── PairingOptionTests.swift           # NEW
    │   ├── PickRefusalTests.swift             # NEW
    │   ├── PickTextTests.swift                # NEW
    │   ├── WatchMenuTests.swift               # + pickTeams row
    │   ├── WireCompatibilityTests.swift       # + pickRound, picks, lineup, hostProtocol, need 5
    │   └── HelpTests.swift                    # + reworded point
    └── RekkertSyncTests/
        ├── FriendlyPickSyncTests.swift        # NEW
        └── PickAdmissionTests.swift           # NEW

App/Sources/
├── Views/
│   ├── FriendlyMatchView.swift       # Pick teams in play and in Up next; refusal notice (D-10)
│   ├── WarmupView.swift              # a friendly's round 1 line-up, Pick teams, Undo pick (D-10)
│   └── PickTeamsSheet.swift          # NEW: the classic sheet over LineupDraft (D-5)
└── Refreshed/Modes/
    ├── RefreshedFriendlyMatchView.swift  # the same in the round card (D-10)
    ├── RefreshedWarmupView.swift         # the same as WarmupView (D-10)
    └── RefreshedPickTeamsSheet.swift     # NEW: the new look's sheet (D-5)

WatchApp/Sources/
├── Views/
│   ├── WatchMenuState.swift          # passes canPickTeams; taps .pickTeams (D-6)
│   ├── WatchMenuView.swift           # the row, and navigation to the list
│   └── WatchPickTeamsList.swift      # NEW: the three pairings, classic look
└── Refreshed/
    ├── RefreshedWatchMatchActions.swift  # the row, and navigation to the list
    └── RefreshedWatchPickTeams.swift     # NEW: the three pairings, new look

README.md                             # Friendly: picking teams; older builds line (D-11)
```

**Structure Decision**: the existing layout stays.
- The pick, the picker model and the watch options go in `RekkertCore/Friendly`, beside the
  friendly they belong to.
- The event and its fold go in `RekkertCore/Sync`, beside every other.
- `MatchStore` gains the gate and the gated action.
- Each look gains one sheet on the phone and one list on the watch, as each look already has
  its own bench picker (R-7). Both are driven by the same engine values.
- The draw, in `FriendlyScheduler` and `RoundScheduler`, is not touched.

## Complexity Tracking

No constitution violations to justify.
