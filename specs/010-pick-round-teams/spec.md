# Feature Specification: Pick This Round's Teams in a Friendly

**Feature Branch**: `010-pick-round-teams`

**Created**: 2026-12-15

**Status**: Draft

**Input**: User description: "A feature where in a friendly match you can select who plays together THIS round. The use case is you start a friendly match but the people has already gotten on court and are warming up in a group. Should be able to be used at any time. Should keep the rotation fair after a use. Say A B C D plays together. If i pick C B vs A D the next game could be A B vs C D; if that is the case the next after that should be D B vs A C, then C B vs A D again."

## Clarifications

### Session 2026-12-15

- Q: What happens when the teams are picked for a round that already has points scored? → A:
  Picking is not offered once the round has a point. It comes back as soon as the round is back
  to love, for instance after undoing the points.
- Q: Should players be able to pick the teams from the watch, or only from the phone? → A: From
  the phone, and from the watch as well with exactly four. The watch
  lists the three ways four can pair up, and a tap picks one.
- Q: On the phone, how should the organiser set the teams for the round? → A: Start from the
  drawn teams and swap two players at a time, between the sides or with someone sitting out.

## User Scenarios & Testing *(mandatory)*

### How a friendly draws its rounds today

A friendly is a group playing real matches on one court, re-partnered after every match. The
app draws every round, round 1 as soon as the friendly starts. Whoever is over the four seats
sits out, and the bench goes to whoever has sat out least. Among those on court, the draw
avoids repeat partners while a fresh partner is available, and after that it avoids repeat
match-ups. With exactly four players there are three ways to pair up. The first three rounds
use all three, and from then on the next round is the line-up played least so far. Ties go to
the line-up played first, with the same pairs on the same sides. Pairing rules (spec 006) can
keep players apart or together in every round, but nothing lets the group say who plays
together in one particular round.

In practice the group is often on court before anybody opens the app. Four friends have paired
up and are warming up, Cy and Bob against Ada and Dan. The organiser starts the friendly, and
the draw says Ada & Bob vs Cy & Dan. Today the only choices are to move people around to match
the phone or to score a round under the wrong names. This feature lets the organiser tell the
app who is actually playing, for this round only, and the rotation then carries on fairly from
there.

### User Story 1 - Match the app to the court (Priority: P1)

The organiser starts a friendly with Ada, Bob, Cy and Dan while the four are already warming up
as Cy & Bob against Ada & Dan. The board shows the drawn round, Ada & Bob vs Cy & Dan. Before
anyone scores, the organiser picks the teams for this round: Cy & Bob on one side, Ada & Dan on
the other. The board, the watch and every guest's phone now show Cy & Bob vs Ada & Dan, and
scoring starts from there.

**Why this priority**: this is the situation that was asked for, and without it the first round
of a friendly whose players are already on court is scored under the wrong names.

**Independent Test**: Start a friendly with four players, pick a line-up different from the one
drawn for round 1, and score a point. The board, the watch and a guest's phone all show the
picked teams, and the point goes to the picked team.

**Acceptance Scenarios**:

1. **Given** a friendly just started with round 1 drawn as Ada & Bob vs Cy & Dan and nothing
   scored, **When** the organiser swaps Ada and Cy and confirms, **Then** the round shows Cy &
   Bob vs Ada & Dan in place of the drawn teams.
2. **Given** a round with picked teams, **When** a point is scored on the phone or the watch,
   **Then** it goes to the picked team on the side it was picked for.
3. **Given** a friendly with its phone's watch and a guest connected, **When** the organiser
   picks the teams for the round in play, **Then** every device shows the same picked line-up.
4. **Given** a friendly still in warm-up, **When** the organiser picks the teams, **Then** the
   pick takes effect and the warm-up carries on as before.
5. **Given** a round whose teams were just picked, **When** the organiser taps Undo, **Then**
   the round goes back to the line-up it had before the pick.
6. **Given** a round in play with a point scored, **When** the organiser looks at the board,
   **Then** picking the teams is not offered.
7. **Given** a round in play whose points have all been undone, back to love, **When** the
   organiser looks at the board, **Then** picking the teams is offered again.
8. **Given** a friendly of exactly four players and a round in play with nothing scored,
   **When** a player picks one of the three pairings on the watch, **Then** the phone, the watch
   and every guest show that line-up.

---

### User Story 2 - The rotation stays fair after a pick (Priority: P1)

With four players, the friendly carries on from the picked round as if the draw had produced
it. The picked line-up counts as played and as the first one played, so the other two
line-ups come next, and the picked one comes back after them, same pairs on the same sides.

Using the example asked for: round 1 is picked as Cy & Bob vs Ada & Dan. Round 2 is one of the
two other line-ups, say Ada & Bob vs Cy & Dan. Round 3 is then the last of the three, Dan &
Bob vs Ada & Cy. Round 4 is Cy & Bob vs Ada & Dan again, and the three go on taking turns in
that order.

**Why this priority**: a pick that threw the rotation off would leave some pairs playing
together twice as often as others, and fairness is the reason the group lets the app draw the
rounds at all.

**Independent Test**: Start a friendly with Ada, Bob, Cy and Dan, pick Cy & Bob vs Ada & Dan
for round 1, and play twelve rounds without picking again. Rounds 2 and 3 are the two other
line-ups, rounds 4, 7 and 10 are Cy & Bob vs Ada & Dan on the same sides as picked, and each of
the three line-ups is played exactly four times.

**Acceptance Scenarios**:

1. **Given** four players and round 1 picked, **When** rounds 2 and 3 are drawn, **Then** they
   are the two line-ups not yet played, in whatever order the draw gives.
2. **Given** four players, round 1 picked and rounds 2 and 3 drawn, **When** round 4 is drawn,
   **Then** it is round 1's picked line-up with the same pairs on the same sides.
3. **Given** a round whose drawn line-up was replaced by a pick before anything was scored,
   **When** later rounds are drawn, **Then** the replaced line-up counts as never played.
4. **Given** four players who have played all three line-ups once, **When** the organiser picks
   one of them again for round 4, **Then** rounds 5 and 6 are the other two, in the order they
   were first played, and after round 6 each line-up has been played twice.

---

### User Story 3 - Pick the teams later in the evening (Priority: P2)

Halfway through the evening a round ends, and the board offers the next one, Ada & Cy vs Bob &
Dan. Two of the players have already walked back on court together and the rest of the group
is happy with that. Instead of taking the offered round, the organiser picks the teams for the
next round. The friendly goes on from the picked round, and later rounds are drawn around it as
usual.

**Why this priority**: the start of a friendly is where this matters most, but a group can line
itself up before the app at any round. The pick has to work in any round, not only the first.

**Independent Test**: Play three rounds of a friendly, then at the next-round offer pick a
line-up other than the one offered. Round 4 shows the picked teams, and round 5 is drawn as if
round 4 had been drawn that way.

**Acceptance Scenarios**:

1. **Given** a round that has just ended, **When** the board offers the next round, **Then** the
   organiser can pick the teams for it instead of taking the offered line-up.
2. **Given** a round in play later in the friendly with nothing yet scored, **When** the
   organiser picks the teams, **Then** that round's line-up is replaced, as in round 1.
3. **Given** a friendly, **When** the organiser picks teams in several rounds of the same
   evening, **Then** every draw after each pick counts every round played, picked or drawn.

---

### User Story 4 - More players than seats (Priority: P2)

Six players turn up and four of them are already on court. The organiser picks the two pairs on
court, and the two who are not picked sit this round out. Over the next rounds the bench goes
back to whoever has sat out least, counting the picked round. Nobody who was picked onto the
court has an extra sit-out to make up for it, and nobody who was benched by the pick has to sit
out again soon.

**Why this priority**: a group larger than four is common, and picking who is on court is
picking who sits out. The four-player case is the one asked for, though, so this comes second.

**Independent Test**: Start a friendly with six players, pick the four on court for round 1 so
that the bench is not the one drawn, and play six rounds. Everyone has sat out exactly twice,
and the draw never puts the same pair together twice while a fresh partner is on court.

**Acceptance Scenarios**:

1. **Given** more players than seats, **When** the organiser picks the teams, **Then** they pick
   the players for both sides and everybody not picked sits the round out.
2. **Given** a round whose bench was picked, **When** the next round is drawn, **Then** the
   bench goes to whoever has sat out least, counting the picked bench as a sit-out like any
   other.
3. **Given** a picked round, **When** later rounds are drawn, **Then** the picked partners count
   as having partnered and the picked opponents as having faced each other, exactly as in a
   drawn round.

---

### Edge Cases

- **A pick that matches the draw.** Picking the line-up the round in play already has changes
  nothing. This includes swapping two partners with each other, swapping two players who are
  both sitting out, or swapping players back to where they started. For the next round, it
  starts the round as offered.
- **A pick left unfinished.** The organiser makes a few swaps and then cancels, or leaves the
  board. The round keeps its line-up, and no other device ever saw the swaps.
- **A round already being scored.** Once a point has been scored in the round in play, its
  teams can no longer be picked, and the organiser picks the next round's teams when it is
  offered. Undoing every point, or correcting the score back to love, makes the pick available
  again (FR-002).
- **A pick and a point at the same moment.** The organiser picks on the phone while a point is
  scored on the watch. If the point was scored without the pick, because the watch had not yet
  heard of it, the pick does not take on any device, and the phone that made it says the round
  had already started. A point scored after the pick reached that device goes to the picked
  team. Either way every device settles on the same line-up and the same score.
- **Pairing rules.** A friendly keeps Ada and Bob apart (spec 006), and the organiser picks Ada
  & Bob as partners because that is who is on court. The pick stands. The round says it breaks
  the rule, as any round that breaks one does, on the phones and not on the watch. Rounds drawn
  after it follow the rules, and with four players a picked line-up that the rules do not allow
  is never drawn again by the cycle.
- **Four players and a repeat pick.** All three line-ups have been played once, and round 4 is
  drawn as round 1's line-up again. The organiser picks round 2's line-up instead. That one has
  now been played twice, so rounds 5 and 6 are round 1's and round 3's line-ups, in that order.
  From then on all three are level, and the cycle carries on in the order the line-ups were
  first played.
- **Singles.** With three players the pick names who plays whom and who sits out. With two
  players there is nothing to pick, and the pick is not offered.
- **The list changes.** A player is added or removed after a pick. The rounds already played
  stay as they were, and the draw treats the picked rounds as it treats drawn rounds when the
  list changes today. With four players, only rounds played by exactly the four now listed
  count towards the cycle.
- **A finished friendly.** Nothing can be picked once the friendly is finished.
- **A late point.** Correcting or undoing a point in an earlier round never changes a pick, and
  never changes a round drawn after one. The draw reads who played with and against whom, never
  the scores.
- **A device on an older Rekkert.** A guest's phone or a watch that predates this feature would
  keep the drawn teams. See FR-013.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: In a friendly, the organiser MUST be able to pick the teams for the round in play
  while nothing has been scored in it, including round 1 and including during warm-up. A pick
  names who partners whom, which pair plays on which side, and, with more players than seats,
  who sits out.
- **FR-002**: Once anything has been scored in the round in play, picking its teams MUST NOT be
  offered. It MUST be offered again as soon as the round is back to nothing scored, whether the
  points were taken back with Undo or the score was corrected to love. A pick MUST NOT take
  effect on any device if a point in that round was scored by a device that had not yet
  received the pick, in whichever order the two arrive. The phone that made the pick MUST say
  the round had already started.
- **FR-003**: Once the round in play is over, the organiser MUST be able to pick the teams for
  the next round instead of taking the line-up the board offers.
- **FR-004**: Picking MUST be available in every round for as long as the friendly is not
  finished, as often as the organiser wants. It MUST be offered only with three or more
  players.
- **FR-005**: On the phone, picking MUST start from the round's current line-up, or from the
  offered one when picking the next round. The organiser swaps two players at a time: tapping
  one and then another makes them trade places, whether across the sides or with someone
  sitting out. Every swap leaves a whole line-up, with every seat filled and nobody in two
  places. The swaps stay on the phone until the organiser confirms. Confirming applies the
  line-up as one pick, and cancelling leaves the round as it was. Confirming the round in play's
  current line-up changes nothing. For the next round, confirming starts it with the teams
  shown, whether or not they were changed.
- **FR-006**: A pick MUST apply to its round only. It MUST NOT become a rule, change the
  friendly's setup or pairing rules, or alter any other round. Later rounds are affected only
  through the history the draw reads (FR-007).
- **FR-007**: The draw after a pick MUST treat a picked round exactly as if the draw had
  produced it: its partners count as having partnered, its opponents as having faced each
  other, and its bench as having sat out. A line-up that was drawn and then replaced by a pick
  before anything was scored in it MUST count as never played.
- **FR-008**: With exactly four players, the draw MUST use each line-up the rules allow once
  before repeating any. After that, each round MUST be the allowed line-up played least so far.
  Ties go to the one played first, with the same pairs on the same sides as when it was first
  played. A picked round counts as played, in the round it was played and on the sides it was
  picked with. For the example asked for, round 1 picked as C & B vs A & D gives rounds 2 and 3
  as the other two line-ups in either order, and round 4 is C & B vs A & D again, on the same
  sides.
- **FR-009**: With more than four players, the bench MUST keep going to whoever has sat out
  least, counting benches that were picked. Among those on court, the draw MUST keep preferring
  fresh partners and then fresh match-ups, counting picked rounds.
- **FR-010**: A pick MAY break a pairing rule (spec 006). When it does, every phone in the
  friendly MUST say so for that round, as for any round that breaks a rule. Rounds drawn after
  it MUST follow the rules as before.
- **FR-011**: Every device on the friendly, meaning the phone, its watch and any guest, MUST
  show the picked line-up and MUST draw the same later rounds from the same events. The draw
  stays a function of the session, the round number, who has played with and against whom, and
  the pairing rules, and never of the scores. The next-round offer and the pairing-rule forecast
  (spec 006, FR-010) MUST name what the draw will actually produce after a pick.
- **FR-012**: The host's phone, and a guest's phone with Full access, MUST be able to pick
  teams. A guest with Only score or Read-only access MUST NOT be offered it, nor an Undo that
  would take back a pick. On a phone that may pick, Undo MUST take a pick back. A pick for the
  round in play goes back to the line-up it replaced. A pick for the next round takes that round
  back, as undoing a drawn round does today.
- **FR-013**: A device on a version of Rekkert that predates this feature MUST NOT be left
  scoring a round under teams other than the ones every up-to-date device shows. Keeping such a
  device out of the friendly once a pick is made and telling it to update is acceptable. This
  includes a phone's own watch that has not yet installed the update.
- **FR-014**: A friendly in which nobody picks MUST draw exactly the rounds it draws today: the
  same benches, partners and sides, round for round, for the same session.
- **FR-015**: Picking teams MUST apply only to the Friendly format. Match, Winner court,
  Americano and Mexicano are unchanged.
- **FR-016**: In a friendly of exactly four players, the watch MUST offer to pick the teams for
  the round in play while nothing has been scored in it (FR-002). It lists the three ways the
  four can pair up, and a tap picks one. The pair that includes the player named first in the
  round's first team stays on that team's side, and the other pair takes the other side. The
  watch MUST NOT offer picking with any other number of players, MUST NOT offer it instead of
  the next round (FR-003), and MUST offer it only when its phone may pick (FR-012). A pick made
  on the watch is a pick like any other: it counts the same in the draw, and Undo takes it back
  in the same way.

### Key Entities

- **Picked line-up**: the teams the organiser says are playing one round. It names the two
  pairs (or two singles players), which side each plays on, and who sits out. It belongs to
  that round alone.
- **Friendly round**: one match of the friendly. Its line-up is now either drawn or picked, and
  everything after it, including the draw, the stats and history, treats the two alike.
- **Four-player cycle**: the order in which the three ways of pairing four players come round.
  It is set by the order the line-ups were first played, picked rounds included.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: From the board, an organiser can change the round in play to the line-up on court
  in under 15 seconds.
- **SC-002**: With four players and round 1 picked, over twelve rounds with no further picks,
  each of the three line-ups is played exactly four times. The picked line-up is played in
  rounds 1, 4, 7 and 10, on the sides it was picked with.
- **SC-003**: With four players and a pick in any round from 1 to 10, within two rounds of the
  last pick the three line-ups have been played equally often, give or take one. They stay that
  way for as long as nobody picks again.
- **SC-004**: With five to twelve players and a pick in any round, within one full rotation of
  the bench after the last pick, everyone has sat out equally often, give or take one.
- **SC-005**: For friendlies in which nobody picks, from 2 to 12 players over 30 rounds, every
  round is identical to the one drawn before this feature.
- **SC-006**: In every friendly with a pick, played on a phone and its watch with or without
  guests, all devices show identical teams for every round.
- **SC-007**: A picked line-up reaches the watch and guests' phones as quickly as a point does.
- **SC-008**: With four players, a player on court can change the round in play to the line-up
  on court from the watch in under 10 seconds.

## Assumptions

- The phone picks with three or more players. The watch picks only in a friendly of four, where
  three pairings fit on its screen. Choosing sides there, or picking a bench, would take more
  than a short list, so in every other case the watch shows the picked round and goes on drawing
  and scoring rounds as it does today.
- Who may pick follows the sharing levels as they stand. Picking runs the rounds, like changing
  the pairing rules, so it belongs to the host and to Full access (spec 006). As with the
  levels themselves, this is a convention each phone keeps rather than a lock.
- A picked round looks like any other round in History, on the result screen and in the stats.
  It is not marked as picked.
- Picking the teams of the round in play corrects who is playing, not when the round started.
  The round's clock keeps counting from when the round was drawn.
- Picking ahead, for a round that is not yet due while another is in play, is out of scope. The
  next round's teams are picked when that round is offered.
- The pick does not learn anything about the players. A group that wants the same split every
  round sets a pairing rule (spec 006) instead.
- Breaking older versions is acceptable once a pick is made, in line with specs 005 and 006, so
  long as no device is left showing teams different from the others (FR-013).
