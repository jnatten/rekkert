# Contract: The Engine's Pick API

**Feature**: [../spec.md](../spec.md) · **Data model**: [../data-model.md](../data-model.md)

What `RekkertCore` and `RekkertSync` expose for the apps to render and forward taps
(Principle I). The views hold no rule of their own. Every check, option and sentence below
comes from an engine function and is testable on macOS.

## RekkertCore

```swift
public enum PickableRound: Sendable, Hashable {
    case inPlay(index: Int)
    case next(index: Int)
    public var index: Int { get }
}

public struct LineupDraft: Sendable, Hashable {
    public let pickable: PickableRound
    public var round: Int { get }                       // pickable.index
    public private(set) var teams: BySide<[PlayerID]>
    public private(set) var sitOuts: [PlayerID]
    public func swapping(_ one: PlayerID, _ other: PlayerID) -> LineupDraft
    public var placement: RoundPlacement { get }
    public var isUnchanged: Bool { get }
    public func unkept(in session: FriendlySession) -> [UnkeptRule]
}

public struct PairingOption: Sendable, Hashable, Identifiable {
    public let teams: BySide<[PlayerID]>
    public let isCurrent: Bool
}

public enum PickRefusal: Sendable, Hashable { case roundStarted, listChanged }

extension FriendlySession {
    public var pickableRound: PickableRound? { get }
    public var hasPickedRound: Bool { get }
    public func lineupDraft() -> LineupDraft?          // nil when pickableRound is nil
    public func pairingOptions() -> [PairingOption]     // empty unless exactly four and .inPlay
}

extension FriendlyRound {
    public var picks: Int                               // picks standing; 0 when absent on decode
    public var earlierLineups: [RoundPlacement]         // line-up before each pick; picks long
    public var isPicked: Bool { get }                   // picks > 0
}

extension EventKind {
    case pickRound(round: Int, at: Date? = nil, placed: RoundPlacement)
    // gains a last payload, `lineup: Int? = nil`: the round's picks as the scorer saw it (D-12)
    case point(round: Int, court: Int, team: TeamSide, lineup: Int? = nil)
}

extension MatchLog {
    public func refusedPick(by device: DeviceID) -> PickRefusal?
    public func lastRefusedPick(by device: DeviceID) -> RefusedPick?   // with its event and round
}

public struct RefusedPick: Sendable, Hashable {
    public let event: EventID
    public let round: Int                                // the round's index, for "Round N had…"
    public let refusal: PickRefusal
}

extension SessionState {
    public var sharingProtocolNeeded: Int { get }       // 5 for a friendly with a picked round
}

extension ShareAccessTable {
    public private(set) var hostProtocol: Int?          // stamped by the host; nil from older hosts
}

public enum PickText {                                  // RekkertCore/Presentation/PickText.swift
    public static let pickTeams: String
    public static func sheetTitle(_ pickable: PickableRound) -> String
    public static let hint: String
    public static func confirm(_ pickable: PickableRound) -> String
                                                        // "Use these teams" / "Start round N"
    public static let undoPick: String                  // "Undo pick", on the warm-up screens
    public static func turnsAway(_ count: Int) -> String?   // nil for 0
    public static func refused(_ refusal: PickRefusal, round: Int) -> String
    public static func option(_ option: PairingOption, in session: FriendlySession) -> String
    public static func swapped(_ one: PlayerID, _ other: PlayerID, in session: FriendlySession) -> String
                                                        // "Ada and Cy swapped", announced to VoiceOver
    public static func warmupLineup(_ round: FriendlyRound, in session: FriendlySession) -> String
                                                        // "Round 1 · Ada & Bob vs Cy & Dan"
}

extension WatchMenu {
    public init(state: SessionState?, canRunRounds: Bool, canEndSession: Bool, canPickTeams: Bool = false)
    // RoundAction and Action each gain `.pickTeams`, id "pickTeams", title PickText.pickTeams,
    // no confirmation. Offered only when canPickTeams and the friendly's pairingOptions() is
    // not empty. It comes after End round and before Next round.
}
```

### Guarantees

- `pickableRound` matches the fold exactly. `pickRound` recorded for `pickableRound.index`
  against the state it was read from applies, unless another event sorts before it in the log.
- `LineupDraft` always holds a whole line-up. `swapping` never produces a duplicate, an empty
  seat, or a side of the wrong size. Swapping two partners, two bench players, or a player who
  is not in the draft is a no-op.
- `pairingOptions()` returns three options, current first, each oriented so that the round in
  play's `teams.a[0]` stays on side A. It returns none with fewer or more than four players, or
  once the round has a point.
- `refusedPick(by:)` returns non-nil only for this device's own last effective pick, and only
  in one of two cases:
  - that pick changed nothing **and** its round did not show its line-up at that point;
  - a point folded later cancelled it.

  A pick that another later pick replaced, or that duplicated an identical pick, is not
  refused.
- A point whose `lineup` is lower than its round's `picks` cancels the picks
  above it before it is applied. Every device cancels the same picks, and `lineup` is never
  above `picks` (research D-12).
- No function here reads a score, except `wasPlayed`, which only asks whether anything has been
  scored yet. The draw itself is unchanged (research D-2).

## RekkertSync · MatchStore

```swift
public var canPickTeams: Bool { get }
public func pickTeams(_ draft: LineupDraft)           // phone
public func pickTeams(_ option: PairingOption)        // watch
public var refusedPick: RefusedPick? { get }          // this device's own, until dismissed or the next pick
public var olderPeersTurnedAwayByPicking: Int { get } // a host's older guests a first pick turns away; 0 once picked
public func dismissRefusedPick()
static let pickProtocol = 5
```

### `canPickTeams`

True only when all of these hold:

1. `canRunRounds`, which means Full access, or the host's own phone, and not blocked between
   matches.
2. The state is a friendly with `pickableRound != nil` and three or more players.
3. On a guest phone, `peerProtocols[hostDevice] ≥ 5`.
4. On a watch:
   - `peerProtocols[pairedDevice] ≥ 5`;
   - if `pairedRole == .guest`, also `accessTable?.hostProtocol ≥ 5`;
   - exactly four players, and `pickableRound` is `.inPlay`.

### `pickTeams`

- It does nothing unless `canPickTeams` and the draft's or option's round still equals
  `pickableRound.index`.
- A changed draft, or an option that is not `isCurrent`, records
  `.pickRound(round:, at: Date(), placed:)` and clears `refusedPick`.
- An unchanged draft for `.inPlay`, or the option that `isCurrent`, records nothing.
- An unchanged draft for `.next` records `.nextRound(after:, at: Date(), placed:)` with the
  offered placement, exactly as `nextRound()` does. It is a plain draw, not a pick.

### Stamping `lineup`

`tap(round:court:team:)` on a friendly round stamps
`lineup: rounds[round].picks` when that is above 0, and nil otherwise. Every other format leaves
it nil.

### `refusedPick`

`log.lastRefusedPick(by: device)`, cached per log length as undo targets are. Dismissing it
remembers its event, so the same refusal does not come back; the next pick is a new event,
judged afresh.

### Gate

- The existing `turnAwayOlderGuests` and `updatePairHold` act on `sharingProtocolNeeded`, so
  both act on the first picked round without new code.
- The host stamps `hostProtocol` with its `ownProtocol` whenever it builds or revises its
  `ShareAccessTable`.
