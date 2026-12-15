# Quickstart: Proving Picked Teams Work

**Feature**: [spec.md](spec.md) · **Plan**: [plan.md](plan.md) · **Decisions**: [research.md](research.md)

There are four levels, fastest first. The first two run on every push. Tests marked *(new)*
are added by this feature's tasks. "Fails today" means the test is written first and fails at
`3d628be8` for the reason given (Principle III).

## Prerequisites

- Xcode 27 and the toolchain from `mise.toml` (`mise install`).
- For level 4:
  - two iPhones with Apple Watches on this build;
  - one iPhone on the current App Store or TestFlight build (protocol 4);
  - four people, or four names and some patience.

## 1. Device-free tests (seconds; every push)

**Before touching the reducer**, confirm that the pins on today's draw are green. They must
stay green through the whole feature (FR-014, SC-005):

```bash
swift test --package-path Packages/RekkertKit --filter "FriendlyNoRulesFingerprint|FriendlyTests|SeededDraw"
```

Then the new suites:

```bash
swift test --package-path Packages/RekkertKit --filter "FriendlyPick|LineupDraft|PairingOption|PickRefusal|PickText|WatchMenu|WireCompatibility|Help"
```

| Test *(new)* | Proves | Fails today |
|---|---|---|
| `FriendlyPickFoldTests` | The D-1 fold table, row by row: replace unplayed and keep `startedAt`; append after a finished round; turned away once played, with a stale index, with a non-fitting placement, or on a finished friendly; `picks` and `earlierLineups`; `unkept` judged at the fold; serve state fresh. Pick and point in both orders. A point that saw the pick lands on it; a point scored without it cancels it (D-12), including the two-picks case and a watch that drew and scored the next round itself. Pick and `nextRound` in both orders. | Yes: `pickRound` does not exist |
| `FriendlyPickRotationTests` | **The user's example** (SC-002): round 1 picked C & B vs A & D, then twelve rounds. Rounds 2–3 are the other two line-ups, rounds 4, 7 and 10 are C & B vs A & D with the same sides, and each line-up is played four times. **SC-003**: with four players, every pick of every line-up at every round 1–10 evens the three counts to within one inside two rounds, and they stay so over 30. **SC-004**: a pick of every bench for 5–8 players, and of 50 fixed-seed benches for 9–12, at rounds 1–6, levels sit-outs to within one inside one rotation. A replaced draw counts for nothing (FR-007). Rules: a rule-breaking pick says so and is never replayed. The forecast counts a picked round (FR-011). The suite runs in under 5 s in debug. | Yes |
| `FriendlyPickableTests` | `pickableRound` for every state, including back to `.inPlay` after undoing every point (FR-002). A friendly round ignores `setScore`, so Undo is the only way back to love. | Yes |
| `LineupDraftTests` | Every swap keeps the line-up whole. Swaps between partners, between bench players, or with a stranger are no-ops. `isUnchanged`, `placement`, `unkept`. 3-player singles with a bench. | Yes |
| `PairingOptionTests` | Three options, current first, the `teams.a[0]` orientation (FR-016). None with 3 or 5 players, and none once scored. | Yes |
| `PickRefusalTests` | `refusedPick(by:)`: a point sorted before the pick gives `.roundStarted`, and so does a later point scored without the pick that cancels it; a list change gives `.listChanged`; an identical pick from another device, a later pick, and an undone pick give nil. | Yes |
| `PickTextTests` | Every sentence in [contracts/screens.md](contracts/screens.md), and the singular and plural of `turnsAway`. | Yes |
| `WatchMenuTests` (+) | `.pickTeams` appears only with `canPickTeams` and four players, before any point, between End round and Next round, in both models. | Yes |
| `WireCompatibilityTests` (+) | `pickRound` round-trips. An older decoder reads it as `.unrecognised` and re-encodes it unchanged. `picks` and `earlierLineups` are absent when there is no pick. A point's `lineup` is absent when 0, is ignored by an older decoder, and reads as 0 when absent. `hostProtocol` is optional both ways. `sharingProtocolNeeded` is 5 with a picked round. | Yes |
| `HelpTests` (+) | The friendly's reworded third point fits the help's length rule. | Only if the length rule is broken |

## 2. Sync tests (a minute; every push)

```bash
swift test --package-path Packages/RekkertKit --filter "FriendlyPickSync|PickAdmission"
```

| Test *(new)*, on `CourtHarness` | Proves |
|---|---|
| `FriendlyPickSyncTests` | A pick on the host reaches the watch and two guests with identical rounds (SC-006). A watch pick with four players reaches the phone. Pick and point race in both orders, including the watch out of reach scoring without the pick: every device agrees, the drawn teams come back with the point when it was scored without the pick, and the picking phone's `refusedPick` is set only then or when the point sorted first. Pick and "Next round" from the watch race. Undo of a pick, and Only score not offered that Undo (FR-012). |
| `PickAdmissionTests` | A protocol-4 guest stays until the first pick, then is told to update. A 1.1 guest is told the match is full. A protocol-4 own watch is held back and `pairNeedsUpdate` is set. A guest whose host speaks 4 gets `canPickTeams == false`. A watch whose guest phone's host speaks 4 gets `canPickTeams == false` (FR-013, D-8). |

Then the gate:

```bash
scripts/verify.sh
```

## 3. Simulators (minutes; before review)

1. Run the iPhone app and its paired watch simulator. Start a friendly with Ada, Bob, Cy and
   Dan, with warm-up on. The warm-up screen names round 1's teams and offers "Pick teams" above
   "Start game". Pick once there, and see the watch follow. Then tap Start game.
2. Board: "Pick teams" shows beside the greyed-out End round. Open it, swap Ada and Cy, and tap
   **Use these teams**. The board and the watch show Cy & Bob vs Ada & Dan.
3. Score a point on the watch. "Pick teams" disappears from the board and from the watch menu.
   Undo the point. Both come back.
4. On the watch: menu → Pick teams. The three pairings show, with the current one checked. Tap
   another; the phone follows.
5. Play rounds to the end. At each Up next, "Pick teams" is under Start round, and its sheet
   starts from the offered teams.
6. Repeat in the other look (Settings → Look), on the phone and the watch.
7. Add a fifth player. The sheet shows "Sitting out", and a swap with the bench moves a player
   on court.

## 4. One real evening (before release)

- **SC-001**: time an organiser matching the board to the court from the moment the board
  shows. Target: under 15 seconds.
- **SC-008**: time a player doing the same on the watch with four. Target: under 10 seconds.
- **SC-007**: with a guest phone across the court, confirm a pick, and watch the guest's board
  change within the time a point takes.
- **FR-013**: the protocol-4 phone joins before the first pick and plays along, then is told to
  update the moment a pick is made.
- **SC-002 on court**: four players pick round 1 to match how they warmed up, then play on.
  Check that round 4 is round 1's teams again.
