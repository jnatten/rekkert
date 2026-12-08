# Contract: Watch Screens (new look)

What each page shows, in order, and what each row does. Rows marked "asks" put up today's
confirmation before acting. "→ score" means the court goes back to its score afterwards
(FR-031).

## Pages

```text
With no match:   [Workout]  Start  Presets  Settings (short)
In a match:      [Workout]  Court 1 … Court n  Settings  [Standings]
                            ↑ Match actions (swipe down, the same over every court)
                            ↓ Court settings (swipe up, this court only)
```

- [Workout] appears only while a workout runs. [Standings] appears only in tournaments.
- The warm-up page and the "no round yet" page stand in a court's place, with Match actions
  above them and nothing below.
- Every court opens on its score: after an action, when the wrist goes down, and when the
  wearer swipes to it.

## Start (no scrolling at the default text size)

| Slot | Shows | Tap |
|---|---|---|
| Share | "Share" | Starts sharing, shows the code |
| | "Sharing · 3 of 8" | Sheet: Code, Who's on, Stop sharing (asks) |
| | "On Eve's sharing", with "Waiting for the next match" under it | Leave (asks) |
| Workout | "Start workout", with "Saves to Apple Health" directly under it | Starts the workout (explainer first time, as today) |
| | "Stop workout" (pink) | Stops it |
| Join | "Join a match" | Join sheet |
| | "Get on Eve's match" | Follows the phone |
| | "Join again" | Rejoins, then the join sheet |
| Status line (optional) | "iPhone not reachable" / "Can't reach your iPhone" | — |

These come up as prompts over the start screen and go when answered:

- the workout stopping ("Stopping workout in 0:45", with Stop workout and Keep going);
- "Stop the workout?";
- turned away for lack of room (OK);
- the between-matches question (Keep sharing / Stop sharing, or Stay / Leave).

At accessibility text sizes the stack may scroll. It never truncates its three buttons.

## Presets

1. "Quick match" (always first)
2. Saved presets, or the "No presets yet" note
3. A "Sharing · N of M" caption at the top while sharing, as today

## Match actions (above every court)

Rows are always in this order. A row that does not apply right now is left out.

| Row | When | Tap |
|---|---|---|
| Next round / Another round | The round can be drawn | Asks, then draws; → score |
| End round | Winner court; a friendly round under way with points; a ladder round in play | Asks; → score |
| Pause / Resume | A ladder round with a clock | → score |
| Add 2 min | A ladder round with a clock | → score |
| Finish & save | The session has results and the wrist may end it | Asks; → score (or the result page) |
| Discard / Call it off | The wrist may end the session | Asks; → score |
| Leave | Somebody else's match | Asks |

When nothing applies (for example, a guest with no way to end), the page shows one line:
"Nothing to do from here".

## Score (the court's page)

- **Header, left to right:**
  1. court swatch (tournaments);
  2. heart capsule (while a workout runs);
  3. court status, `detail` falling back to `compactDetail`;
  4. warning symbol (link trouble only);
  5. clock.

  The capsule and the clock never shrink. Only the status gives way.
- **Heart capsule:**
  - running: heart and the BPM;
  - running with no reading yet: heart and "––";
  - paused: pause symbol, in grey.

  Tap opens the workout page.
- **Warning symbol:** `exclamationmark.triangle.fill`, in yellow. Its VoiceOver label is the
  trouble ("Looking for the match", "iPhone out of reach", "Your iPhone is on Eve's match").
- Everything else on the board is unchanged.

## Court settings (below each court)

| Row | When | Tap |
|---|---|---|
| Swap serve | The wrist can score | → score |
| Swap player | The format names the server | → score |
| Undo | Always shown. Disabled when this court has nothing to take back | → score |
| Swap colours | Always | Swaps this court only, on the watch and its phone; → score |
| Fix score (steppers) | Americano and Mexicano courts the wrist may correct | Stays until the wrist goes down or a swipe |

There is no "I'm the ⟨colour⟩ team" row.

## Settings (to the right of the last court)

1. **Status:**
   - "Sharing · 3 of 8" while hosting;
   - each link status (in step, looking, out of reach);
   - "iPhone connected" or "iPhone not reachable";
   - the phone's-match banner with "Get on it".
2. **Sharing:** Share, or Code, Who's on and Stop sharing (asks).
3. **Workout:** Start (with "Saves to Apple Health"), Pause or Resume, Stop.
4. **Me:** "Me: Ada" / "Me: Them" / "Me: Not set". Tap: a list of `MeRoster.options`, with
   "Nobody" first. Team options carry their colour swatch.
5. **Layout:** Side by side / Stacked.
6. **Serve:** Badge / Service boxes.
7. **Sides:** Static / Follow phone / Manual.
8. **Swap sides.**
9. **Buzz:** Off / Every point / You and them.
10. **Swap phone sides.**
11. **Join a match**, and Join again where it applies.
12. **App version** (`CommitLabel`).

Settings with no match keeps only status (iPhone reach), Layout, Serve, Sides, Buzz and the
app version.

## Help and README

- `HelpCatalog`:
  - `watch.score` "Swipe or turn" gains a "New look:" item: "Down: Next round and Finish.
    Up: this court. Right: settings."
  - `watch.fixes` gains Undo, and notes that Swap colours acts on this court in the new look.
  - `watch.menu`'s Me item reads "New look: in Settings, for any match".
- README: the watch's new-look pages, under the look and the workout sections, with the
  demo flags `actions` and `settings` added to the list of demo flags.

## Demo flags (DEBUG)

`-rekkert-demo-watch-page` takes these values:

- `actions` (new): the page above the score;
- `controls`: the page below the score;
- `settings` (new);
- `menu`, `menu-sides`, `code`: now Settings;
- `presets`, `standings`, `workout`, `follow-phone`: as today.

New flags:

- `-rekkert-demo-watch-me ⟨player name | a | b⟩`;
- `-rekkert-demo-watch-hosting 3/8`, a pretend hosting status for the start screen and the
  court header;
- `-rekkert-demo-watch-guest ⟨host name⟩`, the start screen as a guest waiting on that host's
  sharing.
