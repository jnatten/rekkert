# Research: Pick This Round's Teams in a Friendly

**Feature**: [spec.md](spec.md) · **Plan**: [plan.md](plan.md)

The spec's three clarifications settle scope:
- picking stops once a point is scored, and comes back at love;
- the watch picks only with four players;
- the phone picks by swapping.

Nothing is left marked for clarification. This file records what the code does today (R-1 to
R-8), as read at `3d628be8`, and the decisions the plan rests on (D-1 to D-12). D-12 came out
of `/speckit-analyze`, which found that log order alone let a late pick re-partner a round a
point had already been scored in.

## What the code does today

### R-1 · The friendly draw already counts every round it is given

`FriendlyScheduler.nextRound(for:)` (`RekkertCore/Friendly/FriendlyScheduler.swift`) builds a
`PairingHistory` from every round's `teams` and `sitOuts` in `session.rounds`. It reads
nothing else about how those rounds came to be. Then:

- **Two players**: the same two, the same sides.
- **Exactly four, once every line-up the rules allow has been played**: `replayedTeams` replays
  the allowed line-up with the fewest plays. Ties go to the lowest position in `rounds`, with the
  teams as they stood at that position, sides and all. Only rounds that partition exactly the
  four players now listed count.
- **Otherwise**: `RoundScheduler.split` benches whoever has sat out least, and `PairingSearch`
  pairs the rest, avoiding repeat partners first and then repeat match-ups.

So a round in `rounds` is history, however it got there. The user's example comes out as asked
with no change to the draw:

1. Round 1 is stored as C & B vs A & D.
2. The draw for round 2 finds that line-up seen once. The other two are unseen, so
   `replayedTeams` returns nil, and `PairingSearch` picks a line-up with fresh partners: A & B
   vs C & D, or A & C vs B & D.
3. Round 3 is the last unseen line-up.
4. For round 4 all three have been played once, and the tie goes to position 0: C & B vs A & D,
   on the same sides.

A drawn line-up that is replaced in `rounds` before anyone scores is simply not there, so it
counts as never played (FR-007).

### R-2 · How a friendly round is drawn and folded

`MatchStore.nextRound()` records `.nextRound(after: rounds.count − 1, at:, placed:)`. `placed`
is the draw as this device worked it out (spec 006, D-5). `SessionReducer` folds it for a
friendly only when:
- `rounds.count == after + 1`;
- the round in play is finished, or there is none;
- the friendly is not finished.

It takes `placed?.friendlyRound(for:)` if the placement fits the players, and otherwise draws
the round itself. It stamps `startedAt = at`. Round 1 is drawn as `.nextRound(after: −1)` when
the friendly starts, and again from "Start round 1" if it was taken back. Warm-up only holds the
clock (`warmupStartedAt`), so round 1 already exists while the group warms up.

`FriendlyScheduler.makeRound` builds every friendly round:
- a fresh `TraditionalState(firstServerIndex: index % 4)`;
- `unkept` judged by the rules in force at the fold.

### R-3 · Redrawing a round nothing has been played in

Tournaments already let a round in play be drawn again: `MatchStore.redrawRound(sittingOut:)`
picks the bench, and `setAway` from spec 008 does the same. Both are allowed only while
`canRedrawCurrentRound`, meaning nothing has been played in the round and it is not
confirmed. A friendly has no such path. Its reducer turns away any `nextRound` whose `after`
is not the last round.

### R-4 · Undo

`MatchLog.lastUndoableEvent` replays the log and takes the last event that is `isUndoable` and
changed the state. `undoTargets` also takes back any duplicate that would stand in for it, such
as two devices drawing the same round. `MatchStore` offers the targets only if
`access.mayUndo(kind)` allows every one: Full access may undo anything, Only score may undo only
`point` and `setScore`, and Read-only may undo nothing. Undoing an event removes it from the
fold, so whatever it replaced comes back as it was.

### R-5 · Older builds and the generalised gate

The gate has grown in two steps:
- **Spec 006** added `Wire.sharingProtocol` and per-device `peerProtocols`, learned from
  `hello`.
- **Spec 008** generalised it. `SessionState.sharingProtocolNeeded` says what a state needs:
  3 for a friendly with rules, 4 for a tournament anyone has left. `MatchStore` re-checks it
  whenever the state changes.

When the need rises:
- **The host** turns away guests that speak less (`turnAwayOlderGuests`): 1.1 is told the match
  is full, later builds are told to update.
- **A phone** holds the session back from its own watch if the watch speaks less
  (`updatePairHold`), and says so with `PairingText.watchNeedsUpdate`. That sentence is not
  about rules and fits any reason.
- **A guest** offers rules editing (`canEditPairingRules`) only when `peerProtocols[hostDevice]`
  is high enough.

The current protocol is 4.

### R-6 · The watch

The watch folds the same log through the same reducer. Its match menu is built by
`WatchMenu` in `RekkertCore/Presentation`, which serves two models:
- `RoundAction` rows for the classic look (`WatchMenuView`);
- `Action` rows for the new look (`RefreshedWatchMatchActions`).

`WatchMenuState` carries out the taps. A watch acts with its phone's access:
`access(for: [device, pairedDevice])` reads the `ShareAccessTable` its phone forwards. A
watch learns `peerProtocols` for its own phone from the phone's hello. It never sets
`hostDevice`, so it does not know which protocol the host of its phone's shared match speaks.

### R-7 · The friendly screens

Both looks build the board for a friendly:
- the classic look in `FriendlyMatchView`, with its footer;
- the new look in `RefreshedFriendlyMatchView`, with its round card.

While a round is in play, they show "End round N now", **disabled until the round
`wasPlayed`**, then the bench and any unkept rule. Once the round is over they show Up next
(`session.nextDraw()`), with the bench and unkept rule of the offered round, and "Start round
N+1". `FriendlyUpNextPanel` repeats the offer on the full-screen cover of a propped-up phone,
and on purpose offers nothing there that ends a round. The empty board ("The first round was
taken back") offers "Start round 1". The tournament bench picker exists once per look
(`SitOutPickerView` and `RefreshedSitOutPicker`), so a picker is built twice.

### R-8 · Words

`ModeHelp` gives a friendly three short points. The third, "When a round is won the board
waits. Start round draws the next.", is where picking belongs. `README.md` describes the
friendly at line 74, and older builds at lines 104 and 166.

## Decisions

### D-1 · A pick is one new event (FR-001, FR-003, FR-005, FR-011)

- **Decision**: add `EventKind.pickRound(round: Int, at: Date?, placed: RoundPlacement)`.
  Folded into a friendly, it **applies** in two cases:
  - **The next round**: `round == rounds.count`, the round in play is finished or there is none,
    and the friendly is not finished. The picked round is **appended** and stamped
    `startedAt = at`.
  - **The round in play**: `round == rounds.count − 1`, and that round is neither finished nor
    `wasPlayed`. The picked round **replaces** it and keeps its `startedAt`.

  In both cases the placement must fit the players: everybody once, the right team size, the
  right bench size. The round is built by `makeRound` at its own index, with one more pick
  counted and the line-up it stands in for kept (D-12).
  Anything else is turned away and changes nothing: a played round, a stale index, a placement
  that no longer fits, a finished friendly, or another format.
- **Rationale**: one event covers both places the spec offers a pick, and it settles every race
  the same way on every device:

  | Race | Order in the log | Result everywhere |
  |---|---|---|
  | Pick and a point in the round in play | point first | The pick is turned away. The phone that made it says so (D-4). |
  | | pick first, and the point was scored by a device that had received the pick | The point lands on the picked team on its side. |
  | | pick first, but the point was scored without it | The point cancels the pick (D-12). The earlier teams come back and the point counts for them. The phone that made the pick is told (D-4). |
  | Pick of the next round and "Next round" on another device | draw first | The drawn round is unplayed, so the pick replaces it. |
  | | pick first | The draw finds the round already there and is turned away. |
  | Two picks from two phones | either | Both apply in log order; the later one is what stays. |
  | Pick and a change to the player list | list first | The placement no longer fits, and the pick is turned away (D-4). |

- **Alternatives considered**:
  - *Reuse `nextRound`, letting `sitOuts` mean "picked", as the tournament bench pick does.*
    Rejected. It overloads a field whose meaning differs by format. The one gain, a protocol-3
    build following a between-rounds pick, is worth nothing, because older builds are turned
    away once any pick exists (D-8).
  - *Two events, a draw and then a redraw.* Rejected. Undo would have to take back two
    things, and the race with "Next round" would produce two rounds.

### D-2 · The draw is untouched (FR-006 – FR-009, FR-014)

- **Decision**: no change to `FriendlyScheduler`, `RoundScheduler` or `PairingSearch`. A
  picked round is stored as an ordinary `FriendlyRound`, so the history, the bench count, the
  four-player cycle and the pairing-rule forecast all count it (R-1).
- **Rationale**: FR-007 to FR-009 are what the draw already does with any round in `rounds`.
  FR-014 then holds by construction: with no `pickRound` in the log, every fold is the one
  folded today. The existing `FriendlyNoRulesFingerprintTests` and `FriendlyTests` pins must
  stay green, and they are the proof.
- **Alternatives considered**: *a "picked" flag the draw weighs differently.* Rejected,
  because the spec asks for exactly the opposite: a picked round counts as if drawn.

### D-3 · What can be picked now (FR-001 – FR-004)

- **Decision**: add `FriendlySession.pickableRound: PickableRound?`, worked out from the state:
  - `.inPlay(index)` when the round in play is neither finished nor `wasPlayed`;
  - `.next(index)` when it is finished;
  - nil when the friendly is finished or has no rounds. The empty board keeps "Start round 1",
    and the pick follows on round 1.
- **Rationale**: FR-002's "offered again as soon as the round is back to love" comes for free.
  `wasPlayed` is false again after every point is undone, or after the score is set back to
  0–0. The gate is the same state check the reducer makes in D-1, so the board never offers
  something the fold would turn away, except in a race.

### D-4 · A pick that did not take (FR-002)

- **Decision**: add `MatchLog.refusedPick(by device: DeviceID) -> PickRefusal?`. It folds the
  log and looks for the last `pickRound` this device recorded that is still effective (not
  undone). It returns why the pick was refused, in either of two cases: folding it changed
  nothing **and** the target round at that point does not show the picked line-up, or a point
  folded later cancelled it (D-12). The reasons:
  - `.roundStarted`: the round had been played or had moved on, or the pick was cancelled by a
    point scored without it;
  - `.listChanged`: the placement no longer fits the players.

  `MatchStore.refusedPick` exposes it for the phone to show, until it is dismissed or the
  device makes another pick. The answer is cached per log length, as undo targets are. The
  watch shows nothing (the spec asks it of the phone), but it does play the failure haptic if
  its own tap was turned away at once.
- **Rationale**: the refusal is only known once the event is folded in order. A point from
  another device can arrive after the pick and still sort before it. Asking the log at the
  event's own position is exact, and it does not mistake these for refusals:
  - two phones picking the same teams: the second changes nothing, but its round shows its
    line-up;
  - a later pick by somebody else: the earlier pick took effect when it was folded.

### D-5 · The phone's picker (FR-005, FR-010)

- **Decision**: add `LineupDraft` in `RekkertCore`, a value with three slots: side A, side B and
  the bench. It starts from the round in play's line-up, or from `nextDraw()` for the next round.
  `swapping(_:_:)` exchanges two players wherever they stand. Swapping two partners, or two
  players on the bench, leaves the draft as it was.
  - `placement` gives the `RoundPlacement` to record.
  - `isUnchanged` says whether it equals the line-up it started from.
  - `unkept(in:)` previews the rules it would break, worded as on the offer.

  The view keeps one selected player between taps.
  - **Confirm** reads "Use these teams" for the round in play and "Start round N" for the next
    round. A changed draft records `pickRound`. An unchanged draft closes the sheet for the
    round in play. For the next round it records a plain `nextRound` carrying the offered
    placement: it starts the round as offered, and since that is not a pick it turns no older
    device away.
  - **Cancel** records nothing.

  On a host, the sheet also says how many older phones the first pick will turn away, using
  `olderPeersTurnedAwayByPicking` (`olderPeersTurnedAway(ifNeeding: 5)`, and 0 once a pick
  stands), as the rules editor does.
- **Rationale**: the user's answer was to swap. A model where every swap keeps the line-up whole
  makes FR-005's "every seat filled, nobody twice" a property of the type, not a check.
  Keeping the swaps on the phone until Confirm means the watch and guests only ever see whole
  picks, and each pick is one Undo.

### D-6 · The watch's three pairings (FR-016)

- **Decision**: add `FriendlySession.pairingOptions() -> [PairingOption]`. It is not empty only
  with exactly four players and `pickableRound == .inPlay`.
  - It gives the three partitions, in a fixed order: the current one first, then the other two
    by the partner of `teams.a[0]`, in list order.
  - Each is oriented so that the pair containing the round's `teams.a[0]` is on side A.
  - Each carries `isCurrent` and its title.

  `WatchMenu` gains a "Pick teams" row in both models, offered when `canPickTeams` is passed in
  and the options are not empty. It opens a list of the three in each look. Tapping a current
  one goes back. Tapping another records `pickRound` with a click haptic and goes back to the
  board.
- **Rationale**: this is the spec's orientation rule, and it is testable as a pure function.
  Three rows fit the smallest watch, and every control needed is a list and a button, so
  watchOS 10 needs nothing new.

### D-7 · Who may pick, and Undo (FR-012, FR-016)

- **Decision**: add `MatchStore.canPickTeams`. It is true when all of these hold:
  - `canRunRounds`;
  - `pickableRound != nil`;
  - three or more players;
  - on a guest phone, the host speaks 5 or more;
  - on a watch, its phone speaks 5 or more, and, when the phone is a guest, the host does too
    (D-8);
  - on a watch, exactly four players and `.inPlay`.

  Add `pickRound` to `isUndoable`, to `payloadDate` and to `MatchLog`'s list of progress
  events. `ShareAccess.mayUndo` needs no change, because Only score may undo only points and
  score corrections, so it cannot take back a pick.
- **Rationale**: picking runs the rounds, so it follows `canRunRounds` like everything else on
  the board. Undo already restores whatever a removed event replaced (R-4): the drawn round
  comes back after an in-play pick, and the finished round with its Up next after a
  between-rounds pick.

### D-8 · Older builds (FR-013)

- **Decision**: raise `Wire.sharingProtocol` to 5. `SessionState.sharingProtocolNeeded` becomes
  5 for a friendly with any `isPicked` round, otherwise 3 with rules, as today. The existing
  gate then:
  - turns older guests away the moment the first pick folds;
  - holds the friendly back from the phone's own watch if it speaks less than 5, with the
    existing sentence;
  - keeps both off for as long as a picked round stands. If every pick is cancelled (D-12), the
    need falls back. The held-back watch is then released and folds the same rounds, because it
    ignores the pick and the cancel leaves the drawn teams. A turned-away guest stays refused, as
    it does today.

  Two additions so that no new device can record a pick that an older one would drop:
  - a guest phone offers picking only to a host that speaks 5 (D-7);
  - the host stamps its protocol into the `ShareAccessTable` it already sends
    (`hostProtocol`, optional). A watch whose phone is a guest reads it there, since a watch
    never learns the host's protocol itself (R-6). The host stamps it when it opens a fresh
    table, never on a table it kept through a relaunch, which stays exactly as it was. A share
    begun on an older build therefore never offers picking to a guest's watch, the safe side.
- **Rationale**: an older build would ignore `pickRound` (it reads as `.unrecognised`) and keep
  the drawn teams, so it must not be left on the friendly (FR-013). Specs 006 and 008 made this
  gate for exactly this. The table already reaches every guest and its watch, and an older host
  leaves the field out, which reads as "too old".
- **Alternatives considered**:
  - *Offer picking only when every device on the friendly speaks 5.* Rejected. One un-updated
    watch would quietly disable the feature for the whole court, and the spec accepts turning
    older devices away instead.
  - *Not offering picking on the watch of a guest phone.* Rejected, because FR-016 ties the
    watch to its phone's permission.

### D-9 · Clock and serve

- **Decision**: a pick of the round in play keeps the round's `startedAt`. A pick of the next
  round is stamped like a draw. Either way the round's score state is fresh, as `makeRound`
  builds it, so a serve correction made before an in-play pick is reset.
- **Rationale**: the spec's assumption says a pick corrects who is playing, not when the round
  began. A serve correction names slots of the line-up it was made for. After re-partnering,
  starting from the default is clearer than carrying a correction meant for other people.

### D-10 · Where picking is offered (FR-001, FR-003, FR-016)

- **Decision**:
  - **Warm-up**: while a friendly warms up, the phone shows `WarmupView` or
    `RefreshedWarmupView` (from `RootView` and `RefreshedRoot`), not the board, and neither names
    the teams. For a friendly, both now show round 1's line-up under the timer, with "Pick teams"
    above "Start game". This is the moment the spec was written for. Neither screen has an Undo,
    so each also gets "Undo pick" in its toolbar, shown only when `currentRound?.isPicked` and
    `canUndo`. A plain Undo would take back round 1's draw and empty the board in the middle of
    warm-up.
  - **Round in play, `.inPlay`**: "Pick teams" in the classic footer and in the new look's round
    card, next to the disabled "End round N now". The two never compete, because End round is
    enabled only once something is scored.
  - **Up next, `.next`**: "Pick teams" as a secondary button under "Start round N+1", in both
    looks. The draft starts from the offered line-up.
  - **Not offered** on the full-screen `FriendlyUpNextPanel` (R-7: a propped-up phone gets as
    few controls as it can), nor on the empty board.
  - **Watch**: the menu row, in both looks. Unlike End round and Next round, which `WatchMenu`
    holds back while `isWarmingUp`, it is offered during warm-up too.
- **Rationale**: these are where the spec's stories happen: during warm-up, right after
  starting, and at the offer. The full-screen cover is one tap away from the board.

### D-11 · Words

- **Decision**: add `PickText` in `RekkertCore/Presentation`. It holds every sentence in
  [contracts/screens.md](contracts/screens.md): the button, the sheet title and hint, Confirm,
  the turned-away count, the two refusals, and the watch row and options.
  - `ModeHelp`'s third friendly point becomes "When a round is won the board waits. Start the
    next, or pick its teams." (`HelpTests` pins the length.)
  - `README.md` gets a paragraph in the friendly section, and the older-builds line at 104 names
    picks along with rules.
- **Rationale**: the text is built from engine values and tested on macOS, as `PairingText` is
  (Principle I).

### D-12 · A point names the line-up it was scored for (FR-002, Principle II)

- **Decision**:
  - Each friendly round keeps `picks`, the number of picks standing on it, and
    `earlierLineups`, the line-up before each one. An appended pick stores the round the draw
    would have made there.
  - `.point` gains `lineup: Int?`: the round's `picks` as the scoring device saw
    it. It is stamped only when above 0, and absent reads as 0.
  - When the first point of a round is folded with a lower `lineup` than the round's `picks`, it was
    scored by a device that had not received the later picks. Those picks are cancelled: the
    round goes back to `earlierLineups[lineup]`, and then the score applies.
  - Only the first point decides. Once a point has fixed a round's teams, a later point that
    had not seen a pick lands as it is, so a round played under the picked teams is never
    re-partnered after the fact.
- **Rationale**: log order alone, as first planned, lets a pick that sorts first re-partner a
  round a disconnected watch had already scored in. The point would land on teams nobody
  played. That is a late event re-partnering a round players walked onto, which Principle II
  forbids. A point that says which line-up it was scored against decides it:
  - every device folds the same events, so every device cancels the same picks;
  - Lamport order guarantees a device that had seen a pick stamps at least its count, so
    `lineup` never exceeds `picks`.

  The same reasoning covers a pick of the next round racing a watch that drew and scored that
  round itself. The appended pick's `earlierLineups[0]` is that very draw, so the watch's point
  brings it back.
- **Older builds**:
  - **Ignoring the key**: an older build drops the unknown `lineup` key when it decodes a point.
  - **Points it records** carry no `lineup`, which reads as 0. That is right, because an older
    build never applies a pick.
  - **Relaying**: relayed through an older build, the key would be lost. The gate (D-8) keeps
    older builds off a friendly once a pick stands, so no point with a `lineup` above 0 passes
    through one.
- **Alternatives considered**:
  - *Accept the window and amend the constitution, as the tournament bench pick and spec 008's
    `setAway` live with it.* Rejected for this feature: the fix is one optional field, and a
    friendly's round in play is exactly where people start scoring on a watch out of the
    phone's reach.
  - *Carry a version vector on the pick.* Rejected. It says what the picker had seen, not
    whether a later point had seen the pick, which is the question.
