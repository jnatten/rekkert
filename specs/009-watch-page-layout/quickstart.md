# Quickstart: Proving the Watch Layout Works

**Feature**: [spec.md](spec.md) · **Plan**: [plan.md](plan.md)

Fastest checks first. Each level assumes the one before it passes.

## Prerequisites

- The toolchain from `mise.toml` (`mise install`).
- For level 3: the iOS and watchOS simulators, including "Apple Watch SE 3 (40mm)" and
  "Apple Watch Ultra 3 (49mm)".
- For level 4: an iPhone and a paired Apple Watch on this build (README, "Running on a real
  iPhone and Watch").

## 1. Device-free tests (seconds; every push)

```bash
swift test --package-path Packages/RekkertKit
```

| Suite | What it proves |
|---|---|
| `WatchMenuTests` (additions) | `actions` in the fixed order of FR-010 in every format: single match, winner court, friendly, Americano before and after the plan, ladder mid-round and between rounds, warm-up, guest. Disabled rows are left out, and `finish` appears once. The classic `roundActions` and `endings` cases are unchanged. |
| `WatchCourtTests` (additions) | `linkTrouble` gives the trouble, or "Your iPhone is on Eve's match", and never "Sharing · …". `notice` is unchanged. |
| `MeRosterTests` (new) | The options per format: named, unnamed and partly named; "Nobody" first. The side per round in a friendly, nil when sitting out. A tournament player who left. Titles. The Who's on name is nil for a bare team. `choice(named:)` in each format. |
| `HapticTests` (additions) | `mySide` round-trips. Choosing either clears the other. Schema 3, and an older payload still reads. In a friendly, the "mine" buzz follows Me through three rounds (SC-008). A tournament still buzzes only the wearer's court. |
| `CourtColoursTests` (new) | `isSwapped(court:)` and `blueSide(court:)` XOR the match-wide swap. `reset` and `isDefault`. An empty set is not encoded. `adopting` keeps the higher revision's set. |
| `CourtStatusLineTests` (new) | `compactDetail` for every `detail` form in `ScoreboardSnapshot`. |
| `WatchStartTests` (new) | Each slot in each state: idle, hosting, guest waiting, phone elsewhere, join again, workout running, Health unavailable. At most one status line. |
| `LiveScoreTests` (additions) | `swappedCourts` reaches the Lock Screen's palette, and an older payload decodes. |
| `WireCompatibilityTests` (additions) | Display and haptics payloads from older and newer builds decode both ways ([contracts/wire-and-storage.md](contracts/wire-and-storage.md)). |
| `RekkertSyncTests/SyncTests` (additions) | A court swap on the watch reaches the phone and leaves the other courts alone. A repeated delivery does not undo itself. Swaps on both devices at once converge. Me as a side reaches the phone. |
| `RekkertSyncTests/WhoIsOnTests` (additions) | A guest who sets Me to Eve on a shared friendly is listed as Eve. A team Me leaves the name alone. |
| `HelpTests` | Every symbol the new rows use has a help item. |

## 2. The gate (minutes; every push)

```bash
scripts/verify.sh
```

It must pass with:

- package tests, `tuist generate` and both app builds;
- the watch embedded, and watchOS 10.0 as the minimum;
- no un-gated animation in `RefreshedWatchCourtPage.swift`. If the scoreboard moves to a new
  file, add that file to the grep list in the same change.

## 3. Simulators and screenshots (minutes; before a TestFlight)

Take the new look's watch pages on the smallest and the largest case:

```bash
REKKERT_SHOTS_WATCH="Apple Watch SE 3 (40mm)" scripts/shots.sh --docs --raw
REKKERT_SHOTS_WATCH="Apple Watch Ultra 3 (49mm)" scripts/shots.sh --docs --raw
REKKERT_BOARD_WATCH="Apple Watch SE 3 (40mm)" REKKERT_BOARD_LOOK=refreshed scripts/board-at-rest.sh
```

Then check each of these by eye in `.build/shots/raw/`, or by launching the watch app with the
flags shown:

| Check | Launch flags (after `-rekkert-demo-look refreshed`) | Pass when |
|---|---|---|
| SC-001 start screen, idle | none (no match) | Share, Start workout (with "Saves to Apple Health") and Join a match are all visible, and the screen does not scroll |
| SC-001 start screen, sharing | `-rekkert-demo-watch-hosting 3/8` | The Share slot reads "Sharing · N of M", and the screen still does not scroll |
| SC-001 start screen, workout | `-rekkert-demo-workout` | The workout slot reads Stop workout, and the screen does not scroll |
| SC-001 start screen, guest waiting | `-rekkert-demo-watch-guest Eve` | The Share slot reads "On Eve's sharing" with "Waiting for the next match" under it, and the screen does not scroll |
| SC-004 match actions | `-rekkert-demo americano -rekkert-demo-courts 2 -rekkert-demo-watch-page actions` | The first three rows are visible without scrolling, in the fixed order |
| Court settings | `… -rekkert-demo-watch-page controls` | Swap serve, Swap player, Undo, Swap colours and Fix score; no "I'm the … team" |
| SC-006 header while sharing | `-rekkert-demo americano -rekkert-demo-courts 2 -rekkert-demo-watch-hosting 3/8` | The top line shows "Round N · … to play", not "Sharing" |
| SC-007 heart on the scoreboard | `-rekkert-demo traditional -rekkert-demo-points 20 -rekkert-demo-workout` | The header shows the heart and 148, on 40 mm and 49 mm, at the default and the largest non-accessibility text size |
| Link trouble | `… -rekkert-demo-watch-link down` | The court status stays, with a yellow warning symbol beside it |
| Settings | `… -rekkert-demo-watch-page settings` | The status is at the top. Me is there. No match actions or court rows |
| Idle Settings | `-rekkert-demo-watch-page settings` with no match | iPhone reach, Layout, Serve, Sides, Buzz and the version, and nothing else |

## 4. On a wrist (one evening)

1. Open the app with no match. Start a workout, then stop it, without scrolling.
2. Start a two-court Americano on the phone and share it.
3. On court 2:
   - swipe down, tap Next round, and confirm. The next round is drawn, and the watch is
     back on the score.
   - swipe up, tap Undo. Only court 2 changes.
   - swipe up, tap Swap colours. Court 2 changes colour on the watch and the phone, and
     court 1 does not.
4. Leave the match actions page showing and lower the wrist. On the next raise, the score is
   showing.
5. Swipe right to Settings. Set Me to yourself. Next round, the watch opens on your court,
   and your team is at the near end.
6. Start a friendly with named players. Set Me on Settings. Over three rounds, your team is
   at the near end each time, with no other answer given (SC-008).
7. Start a quick match with nobody named. Nothing is asked. Set Me to the orange team. The
   serve badge is drawn from the orange end.
