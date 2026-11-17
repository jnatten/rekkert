# Feature Specification: Interface Refresh

**Feature Branch**: `007-interface-refresh`

**Created**: 2026-11-17

**Status**: Draft

**Input**: User description: "lets try to rework the interface a bit. Lets make it look nice. Keep all features the same (or improved). If we are to make any big changes lets keep the original working with a settings switch."

## Clarifications

### Session 2026-11-17

- Q: Which surfaces get the new look? → A: All of them: iPhone, iPad, the full-screen and TV
  boards, the Apple Watch (with a version that works on watchOS 10), and the Lock Screen and
  Dynamic Island.
- Q: What should the new look be? → A: Not decided up front. Two or three distinct directions
  are drawn as mock-ups of Home, the scoreboard and the courts screen, and the owner picks one
  before anything is built.
- Q: How far may it go? → A: Restyle and rearrange. Screens may be rearranged, merged or split
  where it helps, provided every feature stays reachable; classic keeps today's arrangement.
- Q: Which of the three mock-up directions (A Glass, B Floodlight, C Clubhouse) does the new
  look follow? → A: A, Glass, with four changes:
  - The serve can be shown as service boxes as well as the badge: each team's half drawn as
    its two service boxes, the one served from lit, as the classic full screen does. It is an
    option, on the phone and on the watch.
  - The watch also gets a choice of layout: the two teams side by side, or one above the other.
  - In portrait, the scorecard (games per set, the set, the 40–40 rule) sits between the two
    halves, as direction C drew it, but in A's style.
  - Full screen shows only the point score, as large as it goes. The games and the set are a
    small capsule in A's style, not a scorecard.

## User Scenarios & Testing *(mandatory)*

### How Rekkert looks today

Rekkert works, but it looks like a settings app that happens to keep score. Home is two stock
grouped lists, presets and ways to start, every row the same blue icon and blue title. The
scoreboard is two flat blocks of colour with a number in each, and the set, the games and the
controls sit around it in small grey type. Tournament, ladder and friendly screens are stock
lists with a coloured dot beside each team. History and the player pages are lists of numbers.
The full-screen board, the TV board and the watch each grew their own way of drawing the same
scoreboard, so they share colours but not much else.

None of that gets in the way of scoring. It does mean the app looks unfinished next to what
it can do, and the screen people look at most, the score, gives no feel of a court or a match.

This feature gives Rekkert a look of its own that runs through every screen in scope. It
changes how things look and where they sit; it changes nothing about what a tap means, how a
match is scored, how rounds are drawn, or what travels between devices. Wherever the new look
moves or reshapes something, the old look stays available, unchanged, behind one switch in
Settings.

The new look covers every surface that draws Rekkert: the iPhone and iPad app, the full-screen
and TV boards, the Apple Watch, and the Lock Screen and Dynamic Island. Its direction was
picked from three mock-ups: **Glass**, Apple's own current style done with care, with floating
glass controls, calm cards and rounded figures, plus the four changes recorded under
Clarifications. The new look may rearrange, merge or split screens where that helps, as long
as everything stays reachable; the classic look keeps today's arrangement.

### User Story 1 - Score a match on the new board (Priority: P1)

Four friends start a match. The phone is propped against the fence in landscape. The board
shows both scores large enough to read from the far end of the court, the team colours, who
is serving and from which half, the server's name when the players are named, the set and
the games, and on a golden or star point that it is one. Tapping a side scores; undo, the
menu, full screen and ending the match are where a player expects them and out of the way of
a stray tap. The board looks like a scoreboard, not a form.

**Why this priority**: the scoreboard is on screen for the whole of every match, and in every
mode. If only one screen changes, it is this one.

**Independent Test**: start a best-of-three match with named players in the new look, play
through a game, a deuce, a set and a tiebreak; check that every piece of information the
classic board shows is on the new board and that each scoring and control tap does what it
does in the classic look.

**Acceptance Scenarios**:

1. **Given** a match in the new look, **When** a point is scored on either side, **Then** the
   score, the games, the set, the server marker and the serve-side badge change exactly as
   they do in the classic look, and the change is on screen as fast as it is today.
2. **Given** a match with named players on golden point, **When** the score reaches 40–40,
   **Then** the board says it is a deciding point and who receives, as the classic board does.
3. **Given** the new full screen in sunlight, **When** blackout is switched on (from Settings or
   from the full screen itself), **Then** both halves turn black, with the names in the team
   colours and the digits white, as blackout does today.
4. **Given** a court whose colours are swapped, **When** the board is drawn, **Then** each team
   keeps its own colour on every surface showing that court.
5. **Given** the largest accessibility text size, **When** the board is drawn on the smallest
   supported iPhone, **Then** both scores are whole and readable and no control is clipped or
   unreachable.
6. **Given** service boxes turned on, **When** Sam serves from the deuce court, **Then** the box
   Sam is standing in is lit on Sam's half, seen from where the phone is, in portrait,
   landscape and full screen, and it moves when the serve moves, the sides swap, or the teams
   change ends.
7. **Given** the board in portrait, **When** it is drawn, **Then** the scorecard sits between
   the two halves, the far team's half above it and the near team's below.
8. **Given** full screen, **When** it opens, **Then** the point scores fill the halves and the
   games and set show only as a small capsule; nothing else is between the player and the
   score but the close, blackout and undo buttons.

---

### User Story 2 - Go back to the classic look (Priority: P1)

A player who has played on Rekkert every Thursday for a year updates the app, finds the new
look, and would rather have what they knew. In Settings, one switch puts the classic look
back. Everything they had is where they left it: the match on screen, the presets, the
history, every other setting. They can switch again at any time, mid-match included.

**Why this priority**: the user asked for it outright, and it is what makes larger changes
safe to ship: nobody loses the app they are used to.

**Independent Test**: with a match in progress in the new look, switch to classic in Settings,
return to the match, score a point, switch back; the match, its history entry and every
setting are unchanged, and each look is drawn as it should be.

**Acceptance Scenarios**:

1. **Given** the new look, **When** the classic switch is turned on in Settings, **Then** every
   screen in scope is drawn as it was before this feature, with nothing restarted and nothing
   lost.
2. **Given** a match in progress, **When** the look is switched, **Then** the score, the server,
   the timer, any sharing link, and the Lock Screen score carry on undisturbed.
3. **Given** a shared match where the host uses the new look and a guest the classic,
   **When** either scores, **Then** both see the same score in their own look; the choice of
   look never travels with the match.
4. **Given** the app relaunched, killed or updated, **When** it opens, **Then** it opens in the
   look last chosen on that device.

---

### User Story 3 - Start a session from a Home that invites it (Priority: P2)

The organiser opens Rekkert before the Thursday americano. Home shows the saved presets first,
each recognisable at a glance by what it is (mode, players, courts, target), and the six ways
to start, each telling its mode apart by more than a word. Joining a match is easy to find.
Setting up a new session is a short sheet of cards, players first and then the mode's rules,
and keeps every
option it has today: players, courts, target, length, sit-out points, 40–40 rule, sets,
tiebreak, pairing rules, preset name.

**Why this priority**: Home and setup are the first things anyone sees, and set the tone. They
come after the board because a session is set up once and scored for an hour.

**Independent Test**: from a fresh install with demo presets, start each of the six modes
and each preset in the new look; every option available in classic setup is available and
produces the same session.

**Acceptance Scenarios**:

1. **Given** saved presets, **When** Home opens, **Then** starting one takes one tap, as today,
   and pressing and holding one still offers to change, rename or delete it; the pencil still
   reorders them.
2. **Given** a new americano set up in the new look, **When** it starts, **Then** it is the same
   session, with the same players, courts, target, length and rules, that the classic setup
   would have made from the same choices.
3. **Given** a phone sharing or following a match, **When** Home or the join sheet is shown,
   **Then** what joining would cost is said as clearly as it is today.

---

### User Story 4 - Run a tournament, a ladder or a friendly (Priority: P2)

Midway through an evening the organiser checks the courts screen: every court with its teams
in their colours and their score, who sits out, the round and how far through the planned
length it is, the countdown on a timed ladder. Standings and rounds are one tap away and read
like a league table rather than a settings list. Ending a round, drawing the next and
finishing the tournament stay deliberate and hard to hit by accident.

**Why this priority**: these screens run whole evenings for a group; they carry the most
information and gain most from a clearer layout, but each is used by one organiser.

**Independent Test**: run an eight-player, two-court americano, an All courts ladder and a
five-player friendly with pairing rules in the new look; every action and every piece of
information available in classic is available, and the results match a classic run of the
same evening.

**Acceptance Scenarios**:

1. **Given** a tournament round in the new look, **When** a court's score is entered by
   tapping, typing, the stepper or the result list, **Then** the result is the same as in
   classic.
2. **Given** a friendly whose round breaks a pairing rule, **When** the next round is offered
   and while it is played, **Then** the notice is shown in both places it is shown today.
3. **Given** the last planned round played out, **When** the phone that may finish is looked
   at, **Then** it asks once whether to finish or play another round, as today.

---

### User Story 5 - Look back at what was played (Priority: P3)

After the evening, players open History and the result screen. The result reads like a
result: who won, the score, the table. A player's page leads with their record and the
partner who suits them best, and the head-to-heads and per-mode figures are easy to scan. The
period picker, merging, separating and editing names and notes all work as they do today.

**Why this priority**: valued, but looked at after play rather than during it.

**Independent Test**: with the demo history loaded, open every History record type, the
Players list, a player's page with each period, and the edit sheet, in both looks; every
figure is the same in both.

**Acceptance Scenarios**:

1. **Given** a player's page in the new look, **When** the period changes, **Then** the figures
   are the same as classic shows for that period.
2. **Given** a filed match, **When** Edit is used to rename a player or add a note, **Then** the
   change follows through everywhere it does today.

---

### User Story 6 - The same look on every surface that shows the score (Priority: P3)

The board on the phone, the full-screen board, the board on the TV, the watch and the score
on the Lock Screen look like one family: the same team colours, the same way of marking the
server, the same kind of digits.

**Why this priority**: consistency is what makes it feel designed, but each surface is useful
on its own and can follow the phone.

**Independent Test**: with a shared americano on the TV board, a paired watch and the Lock
Screen score on, compare a court on each surface in the new look; colours, the server marker
and the score agree, and each surface also has its classic look behind the switch.

**Acceptance Scenarios**:

1. **Given** a match shown on the phone, the watch, the TV and the Lock Screen, **When** a
   point is scored, **Then** every surface in scope shows it in the new look, with the same
   colours for the same team.
2. **Given** a watch that cannot update past watchOS 10, **When** it shows the new look,
   **Then** it shows a version of it that works there, with nothing missing that the classic
   watch look shows.

---

### Edge Cases

- The look is switched mid-match, mid-countdown, mid-share, with the board on a TV, or with a
  sheet open: nothing but the drawing changes, and the screen the player is on stays open.
- Two devices on the same match use different looks: the score, the server and the rounds are
  the same on both; only the drawing differs.
- The watch follows its phone's choice of look; a watch with no phone in reach keeps the look
  it last had.
- Light and dark appearance, Increase Contrast, Reduce Transparency, Reduce Motion, Bold Text,
  Differentiate Without Colour, and every Dynamic Type size including the accessibility sizes:
  the new look works in each, and is no harder to read than classic in any.
- VoiceOver reads every screen in the new look at least as well as in classic: the same
  labels, in a sensible order, with scoring still one action.
- Long names, Nordic letters (æ, ø, å), nine or more players, eight courts on the TV board,
  singles, a long rule notice under the board: nothing is cut off that classic shows whole.
- Portrait and landscape on iPhone, every iPad size including split view, and an external
  display: the new look has a layout for each that classic has.
- A match finishing while the phone is showing another screen, an alert arriving (lost
  match, watch to open, sharing stopped): it is presented as clearly in the new look.
- Animations in the new look never delay a score appearing or let a second tap land on a
  moved control.
- An update with a match in progress opens on that match, in the new look, with nothing lost.

## Requirements *(mandatory)*

### Functional Requirements

**Choosing the direction**

- **FR-001**: Before any screen is built, two or three distinct directions MUST be drawn as
  mock-ups of at least Home, the scoreboard (match, portrait and landscape) and the courts
  screen, in light and dark, and the owner MUST pick one. The rest of the new look follows
  the one picked.

**The new look**

- **FR-002**: Every surface MUST have a new look that shares one visual language: type,
  colour, spacing, shapes, icons and motion, applied the same way everywhere. The surfaces
  are the iPhone and iPad app, the full-screen board, the TV board, the Apple Watch, and the
  Lock Screen and Dynamic Island.
- **FR-003**: The new look MAY rearrange, merge or split screens and move controls between
  them, provided FR-005, FR-006 and FR-007 still hold.
- **FR-004**: On a watch that cannot update past watchOS 10, the new look MUST have a version
  that works there, with nothing missing that the classic watch look shows.
- **FR-005**: Every feature, action, setting and piece of information reachable in the classic
  look MUST be reachable in the new look. An inventory of today's features, by screen, is the
  checklist this is tested against.
- **FR-006**: A frequent action MUST take no more taps in the new look than in classic:
  starting a preset, starting a mode, scoring a point, undoing one, opening the board full
  screen, opening standings or rounds, ending a round, joining a match, and sharing a match.
- **FR-007**: Actions that end or discard something (ending a match, a round or a tournament,
  cancelling a round, discarding a match) MUST stay as hard to trigger by accident as they are
  today, and MUST stay off any surface that is tapped to score.
- **FR-008**: The scoreboard in the new look MUST show everything the classic scoreboard
  shows: both scores, team names, the server marker, the serve-side badge, the server's name,
  the set and games, the deciding-point state, the countdown on a timed round, the connection
  and watch state, and any rule notice.
- **FR-009**: The team colour pairs of each court MUST keep their identity (court 1 blue and
  orange, court 2 purple and green, and so on); shades MAY be refined, but a court's colours
  MUST be the same on every surface in the same look, and swapping a court's colours MUST
  work as today.
- **FR-010**: Blackout MUST exist in the new look's full screen, switched from Settings and from
  the full screen itself, as today.
- **FR-011**: The new look MUST support light and dark appearance, every Dynamic Type size,
  VoiceOver, Increase Contrast, Reduce Transparency, Reduce Motion, Bold Text and Differentiate
  Without Colour, and MUST be at least as readable as classic in each.
- **FR-012**: The new look MUST lay out on every iPhone and iPad size the app supports, in
  both orientations, and on an external display, wherever classic does.
- **FR-013**: Pictures in the in-app help MUST show the look in use.

**The scoreboard in the new look**

- **FR-014**: The new look MUST follow direction A, Glass, as drawn in the mock-ups, with the
  changes in the Clarifications.
- **FR-015**: In portrait, the board MUST place the scorecard between the two halves: the far
  team's half above it and the near team's below. The scorecard holds the games of each set
  played and in play, the current set, and the 40–40 rule.
- **FR-016**: Full screen in the new look MUST show the point score only, as large as the halves
  allow. The games and the set show as one small capsule, and the only controls are close,
  blackout and undo.
- **FR-017**: The phone MUST offer **service boxes**: each team's half drawn as its two service
  boxes, the box the serve is struck from lit, in place of the small badge. It applies to the
  board in portrait and landscape and to full screen. It is kept on that phone alone, like
  blackout, and is off until turned on.
- **FR-018**: The watch MUST offer, on the watch itself and kept on that watch alone:
  - **Serve**: the badge, or service boxes as on the phone;
  - **Layout**: the two teams side by side, or one above the other.
- **FR-019**: Wherever service boxes are drawn, the lit box MUST be the one the server stands
  in, seen from where the screen is. It follows the teams' positions on that screen, swapped
  sides, and changes of ends, and agrees with the badge and with the classic full screen.

**The classic switch**

- **FR-020**: Settings MUST have one switch that puts back the classic look on every surface in
  scope. Once every surface has the new look, it is the default; until then, the same switch
  turns it on.
- **FR-021**: The classic look MUST keep working as it does before this feature: the same
  screens, in the same places, with the same behaviour.
- **FR-022**: Changing the look MUST take effect at once, without a restart, and MUST NOT change
  any match, session, preset, history record, player, or setting other than the look itself.
- **FR-023**: The look MUST be a preference of the device (the watch following its phone) and
  MUST NOT travel with a match, a preset or a shared session.
- **FR-024**: Improvements made as part of this feature (a confirmation, a shortcut, an
  accessibility fix) are made in the new look. Classic keeps today's behaviour (FR-021). An
  improvement that would also suit classic is recorded as a follow-up, not changed there.

**Keeping it honest**

- **FR-025**: The scoring, drawing, syncing and saving of matches MUST NOT change; only how they
  are drawn and where the controls sit.
- **FR-026**: The screenshot and demo switches MUST be able to show either look, so the
  website and App Store screenshots can be retaken in the new look and classic can still be
  checked.
- **FR-027**: Opening a screen and showing a scored point MUST be no slower in the new look than
  in classic.

### Key Entities

- **Look**: which of the two looks a device draws, new or classic. One value per phone,
  followed by that phone's watch. Not part of any match, preset, or shared session.
- **Feature inventory**: the list, by screen and surface, of everything the classic look
  shows and lets a player do. The yardstick for FR-005 and SC-001.
- **Scoreboard options**: how one device draws the board in the new look. On a phone, service
  boxes on or off. On a watch, the serve as a badge or service boxes, and the teams side by
  side or stacked. Each is kept on its own device and travels nowhere.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 100% of the items in the feature inventory can be reached and used in the new
  look.
- **SC-002**: From 3 m away, in daylight, a tester can read both scores and say who is serving
  within 2 seconds on the new board, at least as reliably as on the classic board.
- **SC-003**: Switching between the looks takes at most 2 taps from Settings, takes effect
  within 1 second, and leaves every match, record and setting as it was.
- **SC-004**: Each frequent action listed in FR-006 takes the same number of taps or fewer in
  the new look.
- **SC-005**: Every screen in scope, in both looks, shows no clipped score, name or control at
  the largest accessibility text size on the smallest supported iPhone and on iPad.
- **SC-006**: In a TestFlight round, at least 4 in 5 testers who compare the two looks say they
  prefer the new one for Home and for the scoreboard.
- **SC-007**: Nobody in that TestFlight round reports a feature they used before as missing or
  harder to find.
- **SC-008**: The project's checks pass with the new look on and with classic on.

## Assumptions

- The new look is what everybody gets after updating; classic is one switch away, not the
  other way round. While it is being built it is opt-in from the same switch, and it becomes the
  default in the release that completes it.
- The switch is per device and lives in the phone's Settings; the watch follows its phone, as
  it already does with the haptics settings.
- The look changes presentation only. The engine, the rules, the draws, the wire format and
  what is saved are untouched, so devices on different looks, or on an older Rekkert, play
  together as before.
- The words of the app keep their meaning and tone; text may be shortened or moved where a
  layout calls for it, but nothing an explanation says today is lost.
- The team colour identities stay, because players, the TV and the Lock Screen already teach
  them; refining their shades counts as a change to the look, not to the colours.
- The classic look is kept working for as long as the switch exists; retiring it is a separate
  decision, not part of this feature.
- The app icon, the website and the App Store listing text are out of scope; the screenshots
  are retaken once the new look is in.
- No new third-party dependency is needed; the new look is built with what the platforms
  provide.
