# Follow-ups from the Interface Refresh

Found while inventorying the classic screens (research R-9, D-15), and left alone by this feature
because they are behaviour rather than look, or because classic stays as it was (FR-021, FR-024).
Each is worth a spec or a bug report of its own.

## Behaviour, the same in both looks

- **The watch menu's Undo is global in a tournament.** The court page undoes on its own court;
  the menu's Undo calls `undoLast()` and can take back a point on another court.
- **The Live Activity countdown stops at 0:00.** The phone and the TV count overtime as
  "+m:ss"; the Lock Screen freezes at nought.
- **Sit-out compensation has a `.fixed` value the picker cannot show.** A session that holds it
  shows nothing selected.
- **The effort sheet says "Padel"** while the workout is saved to Apple Health as tennis.
- **"Swap player" is probably blank on watchOS 10.** Classic uses
  `person.2.arrow.trianglehead.counterclockwise`, an SF Symbols 6 icon. The new look falls back
  to `person.2.fill`; classic does not. Worth a `/speckit-bug-assess`.

## Improvements the new look made that classic does not have

Kept out of classic by FR-024. Each could be brought over if classic is kept for long:

- A confirmation before deleting a preset, a history entry or a workout, Forget, Unmerge,
  Stop sharing (share sheet), a guest's Leave, the Winner court whistle and "End round N now".
- The full-screen halves as real buttons to VoiceOver.
- Tap-anywhere on the watch with accessibility actions.
- Settings and History reachable during a match; a menu on the tournament courts list.
- The TV board drawing which side the serve is from.
- The watch keeping its menu and workout reachable before a round is drawn.

## Brought over when rebased onto main (2026-12-03)

Main gained these while the refresh was on its branch. Each now reaches the new look:

- **Players leaving a tournament early** (008): Who's here… and its question on the courts, the
  away notes under the courts and the standings, a tournament short of players offering only to
  finish, and a closed round offering the next draw. `CourtsList` decides it for both looks.
- **The pairing rule sheet opened once** (bug pairing-rule-sheet-closes): the in-play rules sheet
  holds its own edit and puts `.pairingRuleSheet` on its list.
- **The watch's board does not animate** (bug shared-guest-half-board): the new look's watch board
  drops its animations too, `verify.sh` guards it, and `REKKERT_BOARD_LOOK=refreshed
  scripts/board-at-rest.sh` looks at it. Not yet run on a simulator.
- **The fairer bench** (Americano partner turns, mixed bench): the sit-out picker's preview and
  footer, in `SitOutPick`, follow main's draw.
