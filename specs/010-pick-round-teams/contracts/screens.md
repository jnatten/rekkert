# Contract: Screens and Words

**Feature**: [../spec.md](../spec.md) · **Decisions**: [../research.md](../research.md) (D-5, D-6, D-10, D-11)

Every sentence comes from `PickText` (or `ModeHelp`), so the two looks and the watch say the
same thing. Wording is final unless a test of it fails for length.

## iPhone, both looks

### Where "Pick teams" appears

Shown only when `canPickTeams`.

| Board state | Classic (`FriendlyMatchView` footer) | New look (`RefreshedFriendlyMatchView` round card) |
|---|---|---|
| Warm-up (the phone shows the warm-up screen, not the board) | `WarmupView`: round 1's line-up under the timer ("Round 1 · Ada & Bob vs Cy & Dan", with the bench below if any, any rule the round breaks, and the watch-needs-updating line when the phone is holding its watch back), and "Pick teams" as a bordered button above "Start game". Once round 1 is picked, "Undo pick" (`arrow.uturn.backward`) in the toolbar, shown only while `currentRound?.isPicked` and `canUndo` | `RefreshedWarmupView`: the same, in its own style |
| Round in play, nothing scored (`.inPlay`) | "Pick teams" (`person.line.dotted.person`), bordered, beside the disabled "End round N now" | The same, as a capsule beside End round. In compact height it sits with the notes. |
| Round over, Up next (`.next`) | "Pick teams" as a borderless secondary button under "Start round N+1" | The same, under the Start button |
| Round in play with a point | not shown | not shown |
| Empty board ("The first round was taken back") | not shown. Start round 1 first. | not shown |
| Full-screen cover (`FriendlyUpNextPanel`) | not shown | not shown |

### The sheet

`PickTeamsSheet` in `App/Sources/Views/` and `RefreshedPickTeamsSheet` in
`App/Sources/Refreshed/Modes/`. Both are driven by a `LineupDraft`.

- **Title**: `PickText.sheetTitle`, e.g. "Teams for round 1" for `.inPlay(0)`, and "Teams for
  round 4" for `.next(3)`.
- **Hint** under the title: "Tap two players to swap them."
- **Sections**: side A with its colour dot, side B with its colour dot, and "Sitting out" (shown
  only when the friendly has a bench). One row per player.
- **Swapping**: tapping a row selects it (highlighted, checkmark). Tapping a second row swaps the
  two and clears the selection. Tapping the selected row again clears it. A swap that changes
  nothing gives no feedback beyond clearing the selection. A swap that changes something is
  announced to VoiceOver with `PickText.swapped`, e.g. "Ada and Cy swapped".
- **Rule notice**: under the sections, any `draft.unkept(in:)`, worded as on the offer
  (`PairingText.unkept(_:in:offered: true)`).
- **Turned away**: for a host only, `PickText.turnsAway(n)` when
  `olderPeersTurnedAwayByPicking > 0`, which is 0 once a round is picked:
  - "Picking turns away 1 phone on an older Rekkert."
  - "Picking turns away 3 phones on an older Rekkert."
- **Buttons**:
  - Cancel records nothing.
  - `PickText.confirm(pickable)` reads "Use these teams" for the round in play, and "Start
    round N" for the next round. It calls `pickTeams(draft)`. For the round in play, an
    unchanged draft simply closes. For the next round, an unchanged draft starts the round as
    offered.
- The sheet closes by itself if `pickableRound` stops matching its draft's round. For example, a
  point arrived from the watch.

### A pick that did not take

When `refusedPick` is set, a notice goes in the footer or round card, above everything else,
with a close button that calls `dismissRefusedPick()`:

| Refusal | Sentence |
|---|---|
| `.roundStarted` | "Round N had already started, so your teams weren't used." |
| `.listChanged` | "The players changed, so your teams weren't used. Pick again." |

## Apple Watch, both looks

| Look | Where | Row |
|---|---|---|
| Classic | `WatchMenuView`, from `WatchMenu.RoundAction.pickTeams` | "Pick teams" |
| New | `RefreshedWatchMatchActions`, from `WatchMenu.Action.pickTeams` | "Pick teams" |

The row is offered only with `canPickTeams` (which on a watch means four players and nothing
scored), after End round and before Next round. It is offered during warm-up too, when End
round and Next round are not.

Tapping it opens a list of the three `pairingOptions()`:
- each row is `PickText.option`, e.g. "Ada & Dan vs Bob & Cy", with the two names in their side
  colours;
- the current pairing carries a checkmark.

Tapping the current one goes back. Tapping another records the pick with a click haptic and goes
back to the board. A pick the watch makes and sees turned away at once plays the failure haptic.
The watch shows no refusal sentence.

## Help and README

- **ModeHelp, friendly, third point**: "When a round is won the board waits. Start the next, or
  pick its teams."
- **README, Friendly**: a paragraph after pairing rules. "Already paired up on court? Before
  the first point, Pick teams swaps players into the line-up that is actually playing, and
  the watch can pick among the three pairings of four. The picked round counts as if drawn,
  so the rotation carries on fairly from it."
- **README, older builds (line 104)**: the sentence about friendlies with rules also covers a
  friendly with picked teams.
