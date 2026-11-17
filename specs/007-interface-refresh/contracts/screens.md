# Contract: Screens in the New Look

**Requirements**: FR-002–FR-007, FR-014–FR-019, FR-020 | **Inventory**: [feature-inventory.md](feature-inventory.md) | **Style**: [design-language.md](design-language.md)

How each screen is arranged in the new look, and every place where it differs from classic.

- Anything a screen's inventory section lists and this page does not move stays on that screen,
  restyled.
- **Moved** rows say where an item went.
- **Added** rows are improvements (research D-15).
- Nothing is removed.

The classic look keeps every screen as it is today (FR-021).

## Seams (research D-3)

| Seam | Classic | New look |
|---|---|---|
| `RootView` root | Today's switch over session state | The same switch, to the new views. Warm-up, result and every mode have a new-look root. |
| `RootView` sheets and alerts | Unchanged | The same presentations and bindings. Sheets with their own layout (join, share code, TV guide, effort, Health explainer, help) get a new-look body; system alerts are shared. |
| `BoardRoot` (TV, iPad board) | Unchanged | New-look board views from the same `TVBoard`. |
| `WatchRootView` | Unchanged | New-look page deck. |
| `ScoreLiveActivity` | Unchanged | New-look views when `LiveScore.look == .refreshed`. |

## iPhone and iPad

### Home

Layout, top to bottom:

- A glass watch circle, top left.
- A glass capsule, top right: Help, Settings, Edit.
- The large title.
- **Presets**: a horizontal row of preset cards.
- **Start**: a 2 × 3 grid of mode tiles.
- **Join a match**: a full-width glass capsule, labelled "Scan or enter code".
- **Play together** and **Workout**: cards, shown when they have something to say, under Join.
- **History**: one card with Past matches, Players, Workouts.

| Item (inventory Part 1, Home) | New look |
|---|---|
| Preset rows | Moved: cards in a horizontal row. Tap starts it at once (no sheet); press and hold gives Edit…, Rename…, Delete. |
| Edit mode drag-to-reorder | Moved: **Edit** opens a "Presets" sheet: a list with drag handles and swipe to delete. The order still travels to the watch. |
| Swipe to delete a preset | Moved: into the press-and-hold menu (with a confirmation) and the Edit sheet. |
| "Start" rows | Moved: a 2 × 3 grid of tiles. |
| Sharing section, Join again, sharing badge states, SharedWithLine | Kept, as a "Play together" card under Join. The step-off confirmations are unchanged. |
| History section rows | Moved: one card of three. |
| Toolbar Help, Settings | Kept, in the capsule. |
| Watch badge | Kept, as the glass circle. |

### New session and Edit preset (sheet)

- One sheet of cards, in the classic order: Players, then the mode's rules, then Length (for
  tournaments), Pairing rules (friendly), and Save as preset.
- **Start** (or **Save** when editing) is a floating primary capsule.
- Every field, footer, forecast line, keyboard behaviour and suggestion row in the inventory is
  kept as it is: Return chains, Return adds a row, chips with Forget, a suggestions bar above
  the keyboard.

| Item | New look |
|---|---|
| Start in the navigation bar | Moved: to the floating capsule. The step-off confirmation for guests is kept. |
| Player rows' swipe to delete | Kept. |

### Scoreboard: Match, Points, Winner court, Friendly

The layout is fixed by [design-language.md](design-language.md), per surface.

| Item (inventory Part 2) | New look |
|---|---|
| Toolbar: watch/workout/sharing badges | Kept: the watch circle, and "Shared · n" under the title. Workout and sharing state open the same popovers as today. |
| Full screen, TV, menu, End/Leave | Kept, in the top capsule. End and Leave now always confirm (Added; guests' Leave did not). |
| Undo | Kept: the glass circle, bottom (portrait) or top left (landscape). Long-press undo on a panel is kept. |
| Set and games line, "Set n · tiebreak", deciding point | Moved: portrait, into the scorecard strip; landscape, into the context capsule. |
| Serve badge | Kept, on the dark chip. **Service boxes** replace it when on (FR-017). |
| Deciding-point side picker | Kept: the same choice, presented on the board as today. |
| Match options menu | Kept, all items. Added: **Settings** and **History** at the bottom, so both are reachable mid-match (research R-9). |
| Points: target and progress | Kept, in the context capsule or scorecard. |
| Winner court: round, tallies, whistle | Kept. The tally sits in the scorecard (portrait) or capsule (landscape). The whistle confirms (Added). |
| Friendly: Up next, "End round N now", rule notice under the board | Kept. "End round N now" confirms (Added). The rule notice sits under the scorecard (portrait) or capsule (landscape) and shrinks to fit at large sizes, as today. |
| Friendly rounds sheet | Kept, restyled as cards. |

### Full screen

| Item | New look |
|---|---|
| Point score | The only large thing; as large as the halves allow (FR-016). |
| Games and set ("3–0 · Set 1" pill) | Kept, as the dark-glass context capsule. No scorecard. |
| Close, blackout (moon), undo | Kept, glass circles; they fade as today once the phone is set down. |
| Service boxes | Follow the phone's option. Classic full screen always draws them; in the new look, with the option off, the serve is the badge. |
| Halves | Added: real buttons to VoiceOver. |

### Tournament (americano, mexicano), ladder

The Courts screen, from the top:

- the watch circle, the Undo circle, and a TV / Menu capsule;
- the large title;
- the round switcher and "16 to play";
- the court cards;
- the sit-out row;
- the hint line;
- the primary **Finish round and draw the next**;
- **Finish tournament** in red, set apart.

Courts, Standings and Rounds sit on the floating tab bar.

| Item (inventory Part 2, Courts list) | New look |
|---|---|
| Court rows with dots and scores | Moved: court cards with a split progress bar. Tapping a card opens the court sheet as today. |
| Round chevrons, "Round n of m", browsing earlier rounds, reopen | Kept, in the round switcher. |
| Sit-out line, sit-out picker | Kept: the sit-out row opens the picker for phones that may run rounds. |
| Length progress, "finish or play another" offer | Kept. |
| Timer (ladder), pause, add time, whistle | Kept, in a glass capsule under the title. The whistle confirms, as today. |
| Swap colours, swap sides, serve swaps, call the score, workout | Kept in each court's sheet. **Added**: the courts list gets a Menu with the tournament-wide ones (swap colours, I'm playing as, call the score, help, Settings, History). |
| Finish tournament | Kept, red, with its confirmation. |

Court sheet: the new-look board for one court, plus the classic entry methods (type, stepper,
results list) as a card under it.

Standings and Rounds: cards of ranked rows (rank, name, figures in rounded tabular). The
Rounds tab keeps every round's teams, scores and sit-outs.

### Warm-up, Result

- **Warm-up**: the timer large, in rounded type, on `background`. Its actions are kept.
- **Result**: a hero card with the winner, the score in rounded figures, and the table or
  timeline below it. Undo last point, Back to the match, Stop workout, the Saved-to-History
  note, and keep or discard are all kept.

### History, Players, Workouts, Settings, Help, sheets

These keep their content and order, restyled as cards with the design language's type. Every
gesture and confirmation in the inventory is kept. New confirmations are added for deleting a
history entry or a workout, Forget, and Unmerge (research D-15).

Settings adds two sections at the top:

1. **Look**: a **Classic look** toggle. Its footer says what it changes, that the watch
   follows, and that nothing else changes (FR-020).
2. **Scoreboard** (new look only): a **Service boxes** toggle. Its footer says it draws the
   serve as the court rather than as a badge, on the board and in full screen (FR-017).

The classic Settings gets the **Look** section only.

The help pictures (`HelpPicture`) are drawn in the look in use (FR-013).

## TV board

| Item | New look |
|---|---|
| Single match | The landscape board at TV scale. Serve drawn (Added: classic never draws the serve side). |
| Courts grid | Court cards as on the phone, at TV scale. |
| Standings, timer, result, up next | Kept, restyled. |

## Lock Screen, Dynamic Island, Smart Stack

Same content as the inventory (Part 2): names, points, games, sets, serving, countdown, leaders
and result. The new look's colours and rounded digits are used when `LiveScore.look ==
.refreshed`.

## Apple Watch

| Item (inventory Part 3) | New look |
|---|---|
| Court page, scoreboard | Team panels side by side (today) or stacked (FR-018). Points large; the server dot and chip; the badge or service boxes; games in a small glass capsule; an undo glass circle (hidden under tap-anywhere, as today). |
| Court page, controls | Kept, as glass capsule rows. |
| Menu | Kept, all items, as glass capsule rows. Added: **Layout** and **Serve** rows next to **Sides**. |
| Standings, workout, warm-up, presets, idle, join, result, code, guests | Kept, restyled. |
| No round drawn | Added: the menu and workout stay reachable (research D-15). |
| Tap anywhere | Kept. Added: accessibility actions for both teams and undo. |
| "Swap player" symbol | Added: a fallback symbol on watchOS 10. |
| Glass | System glass on watchOS 26; a `raised` fill on 10–11. |
