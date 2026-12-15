# Data Model: Pick This Round's Teams in a Friendly

**Feature**: [spec.md](spec.md) · **Plan**: [plan.md](plan.md) · **Decisions**: [research.md](research.md)

Everything here is in `RekkertCore` and nonisolated, except `MatchStore`'s additions in
`RekkertSync`. Every stored field is additive and read with `decodeIfPresent`.
`FriendlyRound.picks` and `earlierLineups` are written only when a round has been picked, and a
point's `lineup` only when the round it scores has a pick standing. A friendly nobody picks in
therefore encodes exactly as today.

## EventKind.pickRound *(new case)*

`RekkertCore/Sync/MatchEvent.swift`

| Payload | Type | Notes |
|---|---|---|
| `round` | `Int` | The index of the round being picked: the round in play, or the next one. |
| `at` | `Date?` | When the round starts, if this pick appends it. Ignored when it replaces the round in play. |
| `placed` | `RoundPlacement` | One court and the bench: who is on side A, who is on side B, who sits out. |

**Fold** (`SessionReducer`, friendly only, research D-1):

| State when folded | Result |
|---|---|
| `round == rounds.count`, the round in play finished or none, friendly not finished, `placed` fits | Append the picked round with `startedAt = at` and `picks = 1`. `earlierLineups` is set to the round the draw would have made here, `FriendlyScheduler.nextRound(for:)` as a placement (D-12). |
| `round == rounds.count − 1`, that round not finished and not `wasPlayed`, `placed` fits | Replace it with the picked round. Keep its `startedAt`, push its line-up onto `earlierLineups`, add one to `picks`, and start the score afresh. |
| Anything else | No change |

"Fits" is today's `RoundPlacement.friendlyRound` check: one court, the friendly's team size on
each side, the friendly's bench size, and every listed player exactly once. It is now made at
the round's own index. `unkept` is judged by the rules in force at the fold.

**Other properties**:
- `isUndoable`: true.
- `payloadDate`: `at`.
- Counted by `MatchLog` as progress.
- `ShareAccess.mayUndo` is unchanged: Full access only.

## EventKind.point · `lineup` *(new payload)*

`RekkertCore/Sync/MatchEvent.swift` (research D-12)

| Payload | Type | Notes |
|---|---|---|
| `lineup` | `Int?` | The round's `picks` as the scoring device saw it. `MatchStore` stamps it for a friendly round with `picks > 0`, and leaves it nil otherwise, including in every other format. Absent reads as 0, which also covers everything an older build recorded. |

**Fold** (friendly only): before applying a point to round `r`, if nothing has been scored in
that round yet and `lineup ?? 0 < rounds[r].picks`, the point was scored by a device that had
not received the later picks. Those picks are cancelled:
- the round's `teams` and `sitOuts` become `earlierLineups[lineup]`;
- `earlierLineups` is cut to its first `lineup` entries;
- `picks` becomes `lineup`;
- `unkept` is judged again.

A friendly round ignores `setScore` (its arm in `SessionReducer` does nothing for one), so score corrections cannot play a friendly round and need no `lineup`.

Then the point applies as usual. Because the log is in Lamport order, a device
that had received a pick always stamps at least that pick's count, so `lineup` is never above
`picks`.

## FriendlyRound · `picks` and `earlierLineups` *(new fields)*

`RekkertCore/Friendly/FriendlySession.swift`

| Field | Type | Notes |
|---|---|---|
| `picks` | `Int` | How many picks stand on this round: 0 for a drawn round. Encoded only when above 0, and 0 when absent. |
| `earlierLineups` | `[RoundPlacement]` | The line-ups the round had before each standing pick, oldest first, so `earlierLineups[g]` is the line-up at count `g`. Encoded only when not empty. Always `picks` long. |

- `FriendlyRound.isPicked` is computed as `picks > 0`.
- `FriendlySession.hasPickedRound` is true when any round `isPicked`.
- No screen shows these fields. They are read by the fold, `sharingProtocolNeeded`,
  `MatchStore`'s stamping and the tests.

## PickableRound *(new)*

`RekkertCore/Friendly/FriendlyPick.swift`

```text
enum PickableRound { case inPlay(index: Int), next(index: Int) }
FriendlySession.pickableRound: PickableRound?
```

| State | Value |
|---|---|
| Friendly finished, or no rounds | `nil` |
| Round in play finished (won or stopped) | `.next(index: rounds.count)` |
| Round in play neither finished nor `wasPlayed` | `.inPlay(index: rounds.count − 1)` |
| Round in play `wasPlayed` and not finished | `nil` |

This is the same test the fold makes, so it goes back to `.inPlay` as soon as the score is
back at love (FR-002).

## LineupDraft *(new)*

`RekkertCore/Friendly/FriendlyPick.swift`

| Field | Type | Notes |
|---|---|---|
| `pickable` | `PickableRound` | What is being picked, from `pickableRound`. `round` is its index. |
| `teams` | `BySide<[PlayerID]>` | Seeded from the round in play, or from `nextDraw()` for `.next`. |
| `sitOuts` | `[PlayerID]` | The same. |
| `original` | `RoundPlacement` | What it started from, for `isUnchanged`. |

**Operations**:
- `swapping(_ one: PlayerID, _ other: PlayerID) -> LineupDraft` exchanges the two players'
  places. If both are on the same side, or both are on the bench, it returns the draft unchanged.
  If either player is not in the draft, it also returns the draft unchanged.
- `placement: RoundPlacement`.
- `isUnchanged: Bool`.
- `unkept(in: FriendlySession) -> [UnkeptRule]`, via `activeRules.breaks(teams)`.

**Invariant**: every player of the friendly appears exactly once, on side A, side B or the
bench, with the friendly's team size on each side. Every operation preserves it, so a draft can
always be confirmed (FR-005).

**Confirming** (`MatchStore.pickTeams`):

| `pickable` | Draft | Records |
|---|---|---|
| `.inPlay` | changed | `pickRound` |
| `.inPlay` | unchanged | nothing |
| `.next` | changed | `pickRound` |
| `.next` | unchanged | `nextRound(after:at:placed:)` with the offered placement: a plain draw, not a pick |

## PairingOption *(new)*

`RekkertCore/Friendly/FriendlyPick.swift`

```text
FriendlySession.pairingOptions() -> [PairingOption]
```

| Field | Type | Notes |
|---|---|---|
| `teams` | `BySide<[PlayerID]>` | Oriented so the pair containing the round in play's `teams.a[0]` is on side A (FR-016). |
| `isCurrent` | `Bool` | True for the round in play's own pairing. |

There are three options with exactly four players and `pickableRound == .inPlay`, and none
otherwise. The current one comes first, then the other two ordered by `teams.a[0]`'s partner in
list order.

## PickRefusal *(new)*

`RekkertCore/Sync/MatchLog.swift`

```text
enum PickRefusal { case roundStarted, listChanged }
struct RefusedPick { event: EventID, round: Int, refusal: PickRefusal }
MatchLog.refusedPick(by device: DeviceID) -> PickRefusal?
MatchLog.lastRefusedPick(by device: DeviceID) -> RefusedPick?
```

The last effective (not undone) `pickRound` recorded by `device` is refused in either case
(research D-4, D-12):
- folding it changed nothing, and its target round does not show its line-up at that point;
- a point folded later cancelled it.

The reasons:
- `.listChanged`: the placement no longer fits the players.
- `.roundStarted`: every other case, meaning the round was played, the round moved on, the
  friendly finished, or the pick was cancelled by a point scored without it.

## Fields added elsewhere

| Where | Field | Notes |
|---|---|---|
| `Wire` | `sharingProtocol = 5` | 5 from spec 010 (picks). |
| `SessionState` | `sharingProtocolNeeded` | 5 for a friendly with `hasPickedRound`, else 3 with rules, else as today. |
| `ShareAccessTable` | `hostProtocol: Int?` | Stamped by the host with its own protocol. Optional, decoded if present, and absent from older hosts. Read by a watch whose phone is a guest (D-8). |
| `MatchStore` | `static let pickProtocol = 5` | Beside `pairingRulesProtocol` and `absenceProtocol`. |

## State transitions of a round, with picks

```text
             pickRound(.inPlay)                    point
  drawn ──────────────────────────► picked ──────────────────────────► played ──► finished
    │  ▲                              │  ▲                              │
    │  ├──────── undo pick ───────────┘  └── undo / set to love ────────┘
    │  └── point with an older lineup (scored without the pick): pick cancelled, then scored
    │                                                                   (pick offered again at love)
    └── point ──► played  (no pick offered until back at love)

  finished ── pickRound(.next) ──► next round, picked   (undo: back to finished with Up next)
  finished ── nextRound ─────────► next round, drawn    (pickable while unplayed)
```
