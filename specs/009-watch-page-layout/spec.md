# Feature Specification: Watch Pages Laid Out by What They Are For

**Feature Branch**: `009-watch-page-layout`

**Created**: 2026-12-08

**Status**: Draft

**Input**: User description: "We need to improve the layout of the new interface on the watch. We need to optimize how many buttons are on each menu. The start screen would ideally be static without scrolling. We only need "Share" "Start workout" "Join a match". Quick match can be a part of the "Presets". When we are in a match a swipe down should list things that are done fairly often through a match or a night. Things like "Next round" "Finish". This needs to work whilst on any court. A swipe up should stay "Court specific" settings. Like swapping who's serving. Undo. Score fixing. Swapping the colors. More "settings like" features can be one to the far right. I think we can replace the "im the orange team" button entierly with the "Me: " concept from tournaments. If no names are specified we can have the user pick a team so we can show the serve indicators correctly. The settings page also includes sharing, starting stopping workouts. Layouts, buzz options. Side staticness and everything that doenst belong to "the match / tournament" or the court itself. For clarity this is a example of the layout we described over: [Workout page | Court 1 scoring (match/tourney actions above, C1 settings below) | Court 2 scoring (match/tourney actions above, C2 settings below) | Settings | Standings]. On the scores on the watch i want to see the court status (rounds, points left or similar) rather than the share status. Also the heart rate glyph on the scoreboard should show heart rate if it doesnt. The share status can be on top of the settings page."

## Clarifications

### Session 2026-12-08

- Q: Where does the Me row live? → A: On Settings, set once for the match.
- Q: When the link to a shared match is in trouble, what does the scoreboard show? → A: The
  court status stays. A small warning symbol appears beside it, and the full explanation is
  at the top of Settings.
- Q: When a match names no players, does the watch ask which team the wearer is on? → A: No.
  Blue is the near team, as today, and the wearer sets Me only if they are on the other team.
- Q: When does a court go back to its score from the page above or below it? → A: After an
  action is taken there, when the wrist goes down, and whenever the wearer moves to another
  court.
- Q: Does Swap colours recolour every court, as today, or only the court it was tapped on? →
  A: Only that court, on the watch and the phone alike.
- Q: Do the match actions keep a fixed order, or move the one the moment calls for to the
  top? → A: A fixed order. Rows that do not apply are left out, so the rest close up, but no
  two rows ever swap places.
- Q: Is there a Settings page before any match has started? → A: Yes, to the right of
  Presets, with the preferences that make sense without a match: layout, serve style, sides
  and buzz.
- Q: Outside tournaments, who learns the Me set on the watch? → A: The same as in
  tournaments. The watch and its own iPhone share one Me, and on a shared match the wearer
  is listed under that player's name in Who's on.

## User Scenarios & Testing *(mandatory)*

### How the watch is laid out today

This feature changes the new look on the Apple Watch (spec 007). The classic look stays as it
is. The one change that reaches the phone is that a court's colours can now be swapped on
their own (FR-032), and every screen that draws that court follows.

With no match on the wrist, the start screen is one scrolling list. It holds a card for any
workout that is about to stop, a banner when the phone is on somebody else's match, the
sharing card, a line saying whether the iPhone is in reach, Quick match, Join a match, Join
again, Start, Pause and Stop workout, and the app version. On a small watch the buttons people
came for are pushed below the fold. One swipe to the right is the presets page.

In a match, the pages run left to right: the workout (while one runs), one page per court, the
standings (tournaments only), and then the menu. Swiping up from a court's score shows that
court's controls: Swap serve, Swap player, Swap colours, "I'm the orange team", and, for
Americano and Mexicano, Fix score. Everything else is on the menu, in one long list of about
fifteen rows. That covers the round rows, sharing, the workout, five display preferences,
buzz, Swap phone sides, Undo, the endings, Join again and Join a match. Next round and Finish,
which a night of padel needs again and again, sit in the middle of the list next to
preferences that are set once.

The top line of the scoreboard tells you about the court: round number and points left, set,
tiebreak, who won. While the watch is sharing a match, though, that line says "Sharing · 3 of
8" instead, so the court's own status cannot be seen at all. The heart beside it is meant to
show the heart rate while a workout runs. Players report that they see a heart and no number.

### How it will be laid out

Each page holds one kind of thing, and its place says what it is for:

```
             | Match/tournament actions | Match/tournament actions |          |
Workout page | Court 1 score            | Court 2 score            | Settings | Standings
             | Court 1 settings         | Court 2 settings         |          |
```

- **Left and right** move between the workout, the courts, the settings and the standings.
- **Swipe down** from any court's score, and the page above holds the match and tournament
  actions: Next round, End round, Finish and the like. They are the same whichever court you
  open them from.
- **Swipe up** from a court's score, and the page below holds that court's settings: Swap
  serve, Undo, Fix score, Swap colours.
- **Settings**, to the right of the last court, holds everything that belongs to neither the
  match nor a court. That covers sharing and its status, the workout, the layout, the serve
  style, the sides, buzz, joining another match and the app version.
- **With no match**, the pages are the start screen, Presets, and a shorter Settings, with the
  workout to the left while one runs.

### User Story 1 - The start screen fits on one screen (Priority: P1)

Kari raises her wrist before the evening starts. The start screen shows Share, Start workout
and Join a match, and nothing else, with nothing to scroll. She taps Start workout, and the
button becomes Stop workout. To play a quick match she swipes right to Presets, where Quick
match is the first entry above her saved presets.

**Why this priority**: it is the first screen of every evening. Today, on a small watch, the
button people came for is below the fold.

**Independent Test**: On the smallest supported watch at the default text size, open the app
with no match. Check that Share, Start workout and Join a match are all on screen and that
the screen does not scroll. Repeat while sharing, while a workout runs, and while waiting on
somebody else's sharing.

**Acceptance Scenarios**:

1. **Given** no match, no sharing and no workout, **When** the app opens, **Then** the start
   screen shows Share, Start workout and Join a match. It does not scroll.
2. **Given** the watch is sharing, **When** the start screen shows, **Then** the Share slot
   reads "Sharing · 3 of 8". Tapping it offers the code, who's on, and Stop sharing. The
   other two slots are unchanged.
3. **Given** the watch is waiting on Eve's sharing for the next match, **When** the start
   screen shows, **Then** the Share slot says it is on Eve's sharing and waiting for the next
   match. Tapping it asks whether to leave.
4. **Given** a workout is running, **When** the start screen shows, **Then** the workout slot
   reads Stop workout, and the screen still does not scroll.
5. **Given** the start screen, **When** Kari swipes right, **Then** Presets shows Quick match
   first, followed by her saved presets. With none saved, Quick match is still there, above a
   line saying that presets saved on the iPhone show up here.
6. **Given** the phone is on a shared match the watch is not, **When** the start screen
   shows, **Then** the Join a match slot offers to get on the phone's match instead.
7. **Given** the workout is counting down to stop after a match, **When** the start screen
   shows, **Then** that shows as a prompt over the start screen with Stop workout and Keep
   going. It is not a card that pushes the buttons down.

---

### User Story 2 - Next round and Finish from any court (Priority: P1)

An Americano on two courts. Ola is on court 2 and the round has just finished. He swipes down
from the score and sees Next round at the top. He taps it, confirms, and the next round is
drawn. Later he swipes down again from court 1 and gets the same page, now with Finish & save.

**Why this priority**: this is what the user asked for most directly. These actions are taken
many times a night, and today they are buried in the middle of a long menu.

**Independent Test**: Start a two-court Americano. From each court's score, swipe down. The
page is the same on both, and Next round is the first row once the round can be drawn. Do the
same for a friendly, a ladder, a winner court and a single match. Each shows only the actions
its format allows.

**Acceptance Scenarios**:

1. **Given** any court's score in a tournament, **When** the wearer swipes down, **Then** the
   match actions page shows. It is the same page from every court.
2. **Given** an Americano round whose courts are all done, **When** the match actions page
   shows, **Then** Next round is its first row. Tapping it asks the same question it asks
   today, then draws the round.
3. **Given** a ladder round under way, **When** the match actions page shows, **Then** it
   offers End round, Pause (or Resume) and Add 2 min, in that order. Rows the moment cannot
   use, such as a Next round that is not ready yet, are not shown.
4. **Given** a single match with points played, **When** the match actions page shows,
   **Then** it offers Finish & save and Discard, and nothing else.
5. **Given** somebody else's match on this wrist, **When** the match actions page shows,
   **Then** it offers Leave, which asks first as it does today.
6. **Given** the warm-up, **When** the wearer swipes down from the warm-up page, **Then** the
   match actions page offers what the warm-up allows (calling the match off). Start game
   stays on the warm-up page itself.
7. **Given** an Americano whose planned rounds are all played, **When** the match actions page
   shows, **Then** it reads Another round, Finish & save, Discard, in that order. The rows are
   in the same order they always are; only the ones that do not apply are missing.

---

### User Story 3 - A court's own settings, one swipe below its score (Priority: P1)

On court 1, the wrong team has been given the serve. Ida swipes up from court 1's score and
taps Swap serve, and the watch goes straight back to the score. A point was also scored by
mistake, so she swipes up again and taps Undo. Only court 1 changes. Court 2's score is
untouched.

**Why this priority**: these are the corrections made mid-game, with the ball about to be
played. They must be one swipe and one tap away, and must not reach another court.

**Independent Test**: Start a two-court tournament and score a point on each court. From
court 1's score, swipe up and use Swap serve, Undo and Swap colours. Court 1's score changes,
court 2's does not, and nothing on the page asks which court is meant.

**Acceptance Scenarios**:

1. **Given** court 1's score, **When** the wearer swipes up, **Then** court 1's settings show
   Swap serve, Swap player where the format names a server, Undo, Swap colours, and, where
   the score can be put right from the wrist as today, Fix score.
2. **Given** court 1's settings, **When** the wearer taps Undo, **Then** the last point on
   court 1 is taken back and court 2 is not touched. Undo is greyed out when court 1 has
   nothing to take back.
3. **Given** court settings in any format, **When** they show, **Then** there is no "I'm the
   orange team" row. The Me row in User Story 4 replaces it.
4. **Given** a wrist that cannot score this match, **When** court settings show, **Then**
   rows that change the score are absent. Swap colours, which only changes how the court is
   drawn, stays.
5. **Given** court 1's settings, **When** the wearer taps Swap serve, **Then** the watch goes
   back to court 1's score at once.
6. **Given** court 1's settings or the match actions page is showing, **When** the wearer
   lowers their wrist and raises it again, **Then** court 1's score shows.
7. **Given** the match actions page above court 1, **When** the wearer swipes to court 2,
   **Then** court 2 shows its score, not the page above it.
8. **Given** a two-court tournament, **When** the wearer taps Swap colours under court 1,
   **Then** court 1's teams change colour on the watch and on the phone. Court 2 keeps its
   colours on both.

---

### User Story 4 - "Me" for every kind of match (Priority: P2)

Per starts a quick match where nobody is named. Today the watch draws the court as if he
were blue, and he has to find "I'm the orange team" to correct it. With this feature, he sets
Me to the orange team once on Settings, and the serve indicator is drawn from his end. In a
friendly where the players are named, he picks himself from the list. Each new round he is
partnered differently, and the board follows him without being asked again.

**Why this priority**: the serve indicator is only right when the watch knows which end the
wearer is at. Tournaments already have a Me. Every other format has a per-board button
instead, which has to be answered again each round of a friendly.

**Independent Test**: In a friendly with named players, set Me to one player and play three
rounds in which that player changes team. The board puts that player's team at the near end
in every round, with no other answer given. In a quick match with no names, set Me to a team.
The serve indicator is drawn from that team's end.

**Acceptance Scenarios**:

1. **Given** a match that names its players, **When** the wearer opens Me, **Then** it lists
   those players and "Nobody".
2. **Given** a match that names no players, **When** the wearer opens Me, **Then** it lists
   the two teams by name and colour.
3. **Given** Me is a player, **When** a round puts that player on the other team or another
   court, **Then** each board puts that player's team at the near end, and the serve is drawn
   from there.
4. **Given** Me is a player who is sitting out, or who is not on this court, **When** the
   court shows, **Then** it is drawn the way it is when Me is not set.
5. **Given** a tournament, **When** Me is set, **Then** it does what it does today: it picks
   the court that buzzes and the court the watch opens on each round.
6. **Given** a match ends, **When** the next one starts, **Then** Me starts unset.
7. **Given** Me is set on the watch, in any format, **When** the wearer's own iPhone is
   asked who they are, **Then** it has the same answer.
8. **Given** a quick match with no names, **When** it starts, **Then** the watch asks nothing.
   Blue is the near team until the wearer sets Me to the other team on Settings.
9. **Given** a shared friendly with named players, **When** the wearer sets Me to Eve on the
   watch, **Then** the host's Who's on lists this wearer as Eve, as a tournament does today.

---

### User Story 5 - The scoreboard says how the court stands (Priority: P2)

Kari is hosting a shared Americano and playing on court 1. Her score's top line reads
"Round 3 · 7 to play", not "Sharing · 6 of 8". A workout is running, and the heart beside
that line shows 142. To see who's on her sharing, she swipes to Settings, where the sharing
status is at the top.

**Why this priority**: the top line is the only room on the scoreboard for how the court
stands. Today, a sharing host never sees that line.

**Independent Test**: Host a shared tournament on the watch with a workout running. On every
court's score, the top line shows that court's status, and the heart shows a number. On
Settings, the first thing shown is the sharing status.

**Acceptance Scenarios**:

1. **Given** the watch is sharing, **When** a court's score shows, **Then** the top line shows
   the court's status: the round and points left, the set, a tiebreak, sudden death, or who
   won, as the format says today. It never shows the sharing count.
2. **Given** a workout is running and a heart-rate reading has arrived, **When** the score
   shows, **Then** the heart shows the current beats per minute and keeps up as readings
   come in. It is the same number the workout page shows.
3. **Given** a workout has just started and no reading has arrived yet, **When** the score
   shows, **Then** the heart shows dashes in place of the number, not a bare heart.
4. **Given** the workout is paused, **When** the score shows, **Then** the heart shows it is
   paused, as it does today.
5. **Given** the watch is sharing, **When** the wearer opens Settings, **Then** the top of the
   page shows the sharing count, whether each link to the match is in step, and whether the
   iPhone is in reach.
6. **Given** the link to the shared match drops, **When** a court's score shows, **Then** the
   court status stays on the top line, a small warning symbol appears beside it, and Settings
   explains what is wrong.

---

### User Story 6 - Settings to the right (Priority: P3)

Between matches, Ida wants the teams one above the other and her watch to buzz only when the
other team scores. She swipes right past the last court to Settings and changes both. Stop
workout and Join a match are on the same page, and so is the sharing status.

**Why this priority**: these are set once or twice a night. Moving them out of the way is
what makes room for User Stories 1 to 3, but setting them is not urgent.

**Independent Test**: In a match, swipe to Settings. Check that every row listed in FR-018 is
there, and that none of the match actions or court settings are.

**Acceptance Scenarios**:

1. **Given** a match with one court, **When** the wearer swipes right from the score, **Then**
   Settings shows. In a tournament, Standings is one more swipe to the right.
2. **Given** Settings, **When** it shows, **Then** it holds the sharing status and sharing
   rows, the workout rows, Me, the layout, the serve style, the sides, Swap sides, buzz, Swap
   phone sides, Join a match (and Join again where it applies), and the app version at the
   foot.
3. **Given** Settings, **When** it shows, **Then** none of Next round, Finish, Discard,
   Leave, Swap serve, Undo, Fix score or Swap colours is on it.
4. **Given** no match, **When** the wearer swipes right from Presets, **Then** Settings shows
   Layout, Serve style, Sides and Buzz. A layout chosen there is the one the first match
   opens with.

---

### Edge Cases

- **A tournament with no round drawn yet.** The "no round yet" page stands where a court
  would. Swiping down from it gives the match actions, which offer Next round once a round
  can be drawn. There are no court settings below it.
- **Warm-up.** The warm-up page stands where a court would. It has the match actions above
  it and no court settings below it, because no court has started.
- **A ladder round with every action live.** End round, Pause, Add 2 min, Finish & save and
  Discard can all apply at once. They keep the fixed order of FR-010, so on a small watch
  only the end of the list, where the session-ending rows are, needs a scroll.
- **The largest text sizes.** If the start screen cannot fit its three controls at an
  accessibility text size, it may scroll. Its controls are never cut off or shrunk until
  they cannot be read.
- **Some players named, others not.** Me lists the named players. A team with no named
  players is listed as the team.
- **The player chosen as Me leaves a tournament early (spec 008).** Their courts are drawn as
  if Me were not set, and Me still names them, marked as gone.
- **A guest's wrist.** Settings does not offer to share somebody else's match. The match
  actions offer Leave. Court settings drop any row this wrist cannot use.
- **One-off notices on the start screen.** The phone was turned away for lack of room, the
  workout is about to stop, or the host is asking whether to keep sharing. Each appears as a
  prompt over the start screen and needs an answer. When it is answered, the static screen
  is back.
- **The watch is sharing, but the link to the match is in trouble.** The court status stays,
  with a small warning symbol beside it (FR-016).
- **The results page after a match.** It is unchanged.

## Requirements *(mandatory)*

### Functional Requirements

**Start screen**

- **FR-001**: With no match on the wrist, the start screen MUST show exactly three controls:
  Share, Start workout and Join a match. At the default text size it MUST NOT scroll on any
  supported watch.
- **FR-002**: Each of the three MUST keep its place and change its wording and its effect as
  things change:
  - **Share** reads "Sharing · N of M" while hosting, and opens the code, who's on, and Stop
    sharing. While waiting on somebody else's sharing, it reads "On ⟨host⟩'s sharing" and
    offers to leave.
  - **Start workout** reads Stop workout while a workout runs.
  - **Join a match** offers to get on the phone's match when the phone is on a shared match
    that the wrist is not on. It also takes over what Join again does today.
- **FR-003**: Start workout MUST name Apple Health on the control or directly beside it, as
  spec 002 FR-007 requires of every control that starts a workout.
- **FR-004**: One-off notices on the start screen MUST appear as prompts over it, not as rows
  that push its controls down. This covers the workout counting down to stop, being turned
  away for lack of room, and the between-matches question.
- **FR-005**: The start screen MAY carry one short status line when something stops its
  controls from working, such as an iPhone out of reach. That line MUST fit within the
  no-scroll layout.
- **FR-006**: Quick match MUST move to the presets page and be its first entry, even when no
  presets are saved. The app version MUST move to the foot of Settings (FR-033).

**Pages in a match**

- **FR-007**: In a match, the pages MUST run left to right in this order: the workout (while
  one runs), one page per court, Settings, and Standings (tournaments only). The warm-up
  page or the "no round yet" page takes a court's place when one of those applies.
- **FR-008**: Every court page, and any page standing in a court's place, MUST have a match
  actions page above it, reached by swiping down from the score. The page MUST be the same
  whichever court it is opened from, and its actions MUST act on the whole match.
- **FR-009**: The match actions page MUST offer whichever of these the match allows at that
  moment: Next round (or Another round), End round, Pause or Resume the round clock, Add
  time, Finish & save, Discard (or Call it off) and Leave. Each MUST ask the same question
  before acting that it asks today.
- **FR-010**: The match actions page MUST list only actions that can be taken at that moment,
  always in this order: Next round (or Another round), End round, Pause or Resume, Add time,
  Finish & save, then Discard, Call it off or Leave. Rows that do not apply MUST be left out
  and the rest close up. Two rows MUST NOT ever swap places.
- **FR-011**: Every court page MUST have a court settings page below it, reached by swiping up
  from the score. It MUST offer, for that court only: Swap serve, Swap player (where the
  format names a server), Undo, Swap colours, and Fix score where the score can be put right
  from the wrist today.
- **FR-012**: Undo on court settings MUST take back the last point on that court only. It
  MUST be unavailable when that court has nothing to take back. The scoreboard's own undo,
  its button and long press, MUST keep working as today.
- **FR-013**: In the new look, the menu's match-wide Undo row and the "I'm the ⟨colour⟩ team"
  row MUST be removed. Court-settings Undo (FR-012) and Me (FR-020 to FR-026) replace them.
- **FR-031**: A court MUST go back to its score from the page above or below it: when an
  action there is done (after its confirmation, where it asks one; cancelling stays put),
  when the wrist goes down, and when the wearer moves to another court, which opens on its
  score. Fix score's steppers are the exception: they take several taps, so the page stays
  until the wrist goes down or the wearer swipes away.
- **FR-032**: Swap colours MUST change the colours of that court only. The watch and its own
  iPhone MUST draw that court the same way round on every screen, as the match-wide swap is
  shared between them today. Other courts MUST keep their colours. A court's swap MUST
  last for the rest of the match, across rounds, and a new match MUST start with no court
  swapped, as a swap does today.

**Scoreboard**

- **FR-014**: The scoreboard's top line MUST always show the court's own status: round and
  points left, set, tiebreak, sudden death, or who won, worded per format as today. It MUST
  NOT show the sharing count.
- **FR-015**: While a workout runs, the heart on the scoreboard MUST show the current heart
  rate in beats per minute, the same figure the workout page shows, kept up to date as
  readings arrive. Before the first reading it MUST show dashes, not a bare heart. While
  the workout is paused it MUST show the paused state. Tapping it MUST still open the
  workout page.
- **FR-016**: When the link to a shared match is in trouble (looking for the match, phone out
  of reach), the scoreboard MUST keep the court status on its top line and show a small
  warning symbol beside it. The symbol MUST be labelled for VoiceOver with what is wrong. The
  full explanation MUST be at the top of Settings (FR-017).

**Settings**

- **FR-017**: Settings MUST start with the sharing status: the sharing count while hosting,
  whether each link to the match is in step, whether the iPhone is in reach, and the banner
  for a phone on another match.
- **FR-018**: Below that, Settings MUST hold: the sharing rows (Share, or Code, Who's on and
  Stop sharing), the workout rows (Start, Pause or Resume, Stop, with Apple Health named as
  FR-003 requires), Me (FR-025), Layout, Serve style, Sides, Swap sides, Buzz, Swap phone
  sides, Join a match (and Join again where it applies), and the app version at the foot.
  Settings MAY scroll.
- **FR-019**: None of the match actions (FR-009) or court settings (FR-011) may appear on
  Settings.
- **FR-033**: With no match on the wrist, a Settings page MUST be to the right of Presets. It
  MUST start with whether the iPhone is in reach, then offer Layout, Serve style, Sides and
  Buzz, with the app version at the foot. Rows that only mean something in a match (Me, Swap
  sides, Swap phone sides) MUST NOT be on it. Sharing, the workout and joining stay on the
  start screen. A preference set here MUST be the one the next match opens with.

**Me**

- **FR-020**: Every match type MUST have a Me, as tournaments do today.
- **FR-021**: When the match names its players, Me MUST offer those players and "Nobody".
  When it names none, Me MUST offer the two teams by name and colour. When only some are
  named, it MUST offer the named players, and each team without named players as the team.
- **FR-022**: On every court the chosen player is on, their team MUST be the near team, and
  the serve indicators MUST be drawn from that end. This MUST follow the player through
  every round and court without being asked again. A board without the chosen player, or
  with Me unset, MUST be drawn as it is today when nobody has said.
- **FR-023**: In tournaments, Me MUST keep its current effects: which court buzzes, and the
  court the watch opens on each round. It MUST keep matching what the wearer's iPhone shows.
- **FR-024**: Me MUST last for the match it was set in. A new match starts with Me unset.
- **FR-034**: In every format, Me MUST be one answer shared by the watch and its own iPhone,
  whichever of them sets it, as in tournaments today. On a shared match, setting Me to a
  player MUST list the wearer under that player's name in Who's on. When Me is a team, not
  a player, the wearer's name in Who's on MUST stay as it was.
- **FR-025**: In the new look, the Me row MUST be on Settings, and nowhere else. It shows who
  Me is ("Me: Not set" when nobody), and tapping it offers the choices in FR-021. The classic
  look keeps its own rows (FR-028).
- **FR-026**: When a match starts, the watch MUST NOT ask the wearer who they are, whether or
  not the match names its players. Until Me is set, blue MUST be the near team, as today.

**Throughout**

- **FR-027**: Everything the new look offers today MUST still be reachable, apart from the two
  rows FR-013 replaces. The table below is the check.
- **FR-028**: Only the new look's pages change. The classic watch look MUST stay as it is,
  apart from drawing each court in its own colours (FR-032).
- **FR-029**: All of this MUST work on watches that stop at watchOS 10, as the constitution
  requires.
- **FR-030**: Every page and row MUST be labelled for VoiceOver. The pages above and below a
  score MUST be reachable with VoiceOver.

### Where today's controls go

| Today | Where it is today | Where it goes |
|-------|-------------------|---------------|
| Quick match | Start screen | Presets, first entry |
| Share / Code / Stop sharing (no match) | Start screen | Start screen, Share slot |
| Start / Stop workout (no match) | Start screen | Start screen, workout slot |
| Pause / Resume workout (no match) | Start screen | Removed from the start screen; on Settings once in a match |
| Join a match / Join again / Get on it | Start screen | Start screen, Join slot |
| iPhone connected line | Start screen | Short status line, only when there is trouble (FR-005) |
| App version | Start screen, menu | Foot of Settings, with or without a match |
| Next round, End round, Pause, Add time, Finish & save | Menu | Match actions (above every court) |
| Discard / Call it off / Leave | Menu | Match actions, last |
| Me (tournaments) | Menu | Settings, for every match type |
| Undo (match-wide) | Menu | Court settings, per court |
| Share / Code / Who's on / Stop sharing | Menu | Settings |
| Workout rows | Menu | Settings |
| Layout, Serve, Sides, Swap sides, Buzz, Swap phone sides | Menu | Settings |
| Join a match / Join again | Menu | Settings |
| Sharing and link status | Menu header, scoreboard top line | Top of Settings |
| Swap serve, Swap player, Swap colours, Fix score | Court controls | Court settings (unchanged) |
| I'm the ⟨colour⟩ team | Court controls | Replaced by Me, on Settings |

### Key Entities

- **Me**: who the wearer is in the current match. It is a player, if the match names its
  players, or a team, if it does not. It lasts for one match, is shared by the watch and its
  own iPhone, and decides the near end on every board the wearer plays on. In tournaments it
  also decides the court that buzzes. On a shared match, a player chosen as Me is the name
  the wearer goes by in Who's on.
- **Match actions page**: the page above every court's score. It holds what acts on the whole
  match or tournament, and is the same from every court.
- **Court settings page**: the page below a court's score. It holds what acts on that court
  alone.
- **Court colours**: which way round a court's two teams are coloured. Kept per court for the
  match, shared by every device on it, and changed from that court's settings.
- **Settings page**: the page to the right of the last court. It holds what belongs to this
  wrist and the evening rather than to the match or a court, topped by the sharing status.
  With no match, a shorter Settings sits to the right of Presets.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: On the smallest supported watch at the default text size, the start screen
  shows all three controls without scrolling. This holds in each of four states: idle,
  hosting, waiting on somebody else's sharing, and with a workout running.
- **SC-002**: From any court's score, Next round and Finish & save take one swipe, one tap and
  one confirmation, in every format that offers them.
- **SC-003**: From any court's score, Swap serve, Undo and Swap colours take one swipe and one
  tap.
- **SC-004**: On the smallest supported watch, the first three rows of the match actions page
  are visible without scrolling, in every format.
- **SC-005**: An audit of today's start screen, menu and court controls finds every action
  reachable in the new layout, apart from the two FR-013 replaces.
- **SC-006**: While sharing, the scoreboard's top line shows the court's status 100% of the
  time the link is in step.
- **SC-007**: With a workout running, the scoreboard's heart and the workout page show the
  same heart rate at any moment once the first reading has arrived.
- **SC-008**: In a friendly with Me set to a player, the serve indicator is drawn from that
  player's end in every round they play, with no further answer given.
- **SC-009**: On the match actions page, court settings and the start screen, the wearer
  never has to scroll past a greyed-out row to reach one that works. The one exception is
  Undo in court settings. It keeps its place, greyed out, when the court has nothing to take
  back (FR-012).

## Assumptions

- Only the new look changes (spec 007). The classic watch look and the phone's own screens
  stay as they are, with two exceptions: a tournament's Me still matches across the watch
  and the phone, and every look on every device draws a court's own colours (FR-032).
- The order Settings then Standings is taken from the user's diagram. Outside tournaments
  there are no standings, so Settings is the last page.
- Swap sides and Swap phone sides go to Settings with the Sides preference. They change how
  this wrist or the phone draws the court, not the match.
- A court's colours are shared state, kept in step between a phone and its own watch the way
  the match-wide swap is today. Other people's devices on a shared match keep their own
  colours, as they do today. Two devices swapping the same court at once must settle on one answer
  (constitution Principle II). The phone's own Swap colours control is out of scope and keeps
  acting on every court; a court swapped from the watch reads the other way round from the
  rest.
- Discard and Call it off stay on the match actions page, last and asking first, because they
  end the match. They are not preferences.
- Rows that cannot be used at the moment are hidden on the match actions page, not greyed
  out, to keep the count of buttons down. Undo on court settings is the exception: it stays
  greyed out, because people reach for it in a hurry.
- Me for formats other than tournaments is new behaviour in the engine, not only in the watch
  views (constitution Principle I). The watch and the phone must agree on what it means.
- The heart showing no number is taken to be a bug in what the scoreboard shows. The heart
  rate readings themselves already reach the workout page.
- The smallest supported watch is the 40 mm Apple Watch SE (1st generation) on watchOS 10
  (spec 003).
