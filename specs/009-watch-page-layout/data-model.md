# Data Model: Watch Pages Laid Out by What They Are For

**Feature**: [spec.md](spec.md) | **Research**: [research.md](research.md)

Every new value below lives in `RekkertCore`, apart from the view-local page selections. That
keeps it testable on macOS with no device (Principles I and III). Stored and synced values are
marked **(stored)**. The rest is worked out from existing state every time it is read.

## Changed: `DisplayPreferences` (stored, synced between a phone and its own watch)

| Field | Type | Change | Notes |
|---|---|---|---|
| `isMirrored` | `Bool` | — | Phone-only meaning, as today |
| `areColorsSwapped` | `Bool` | — | The phone's match-wide swap. Still toggled by the phone's own control |
| `swappedCourts` | `[Int]` | **new** | Courts whose colours are swapped on their own. Sorted, unique, ≥ 0. Encoded only when not empty; decoded with `decodeIfPresent ?? []` |
| `revision` | `UInt64` | — | Bumped by every setter, including the new one |
| `updatedAt` | `Date` | — | Breaks a tie of revisions |

Derived:

- `isSwapped(court:) = areColorsSwapped != swappedCourts.contains(court)`
- `blueSide(court:) = isSwapped(court:) ? .b : .a`. The existing `blueSide` stays as
  `blueSide(court: 0)` for callers that have no court.
- `isDefault = !isMirrored && !areColorsSwapped && swappedCourts.isEmpty`

Transitions:

- `setting(court:swapped:)` adds or removes the court and bumps `revision`.
- `reset()` (each new match) clears everything and bumps `revision`.
- `adopting(_:)` is unchanged: a whole value, higher revision first, later `updatedAt` on a
  tie.

Validation: a negative index is never stored, and a court index beyond the match's courts is
harmless (nothing draws it).

## Changed: `HapticPreferences` (stored, synced between a phone and its own watch)

| Field | Type | Change | Notes |
|---|---|---|---|
| `me` | `Me?` (`session`, `player: PlayerID`) | — | Unchanged shape, so older builds keep reading a player Me |
| `mySide` | `MySide?` | **new** | A Me that is a team, in a format with fixed teams |
| `schema` | `Int` | 2 → **3** | Raised for `mySide`. The existing cap detects an older build's re-save |

New `MySide`:

| Field | Type | Notes |
|---|---|---|
| `session` | `UUID` | Kept with the match it was chosen in, as `Me` is |
| `side` | `TeamSide` | The wearer's team |
| `name` | `String?` | The named player picked, if one was. It is what goes to Who's on. Nil for a bare team |

Rules:

- At most one of `me` and `mySide` is set. Choosing one clears the other (`choosing(me:)`,
  `choosing(side:)`).
- Either is ignored when its `session` is not the current session's id. That is how a new
  match starts with Me unset (FR-024).

## New: `MeChoice` (worked out)

```text
MeChoice = .player(PlayerID)                 // tournaments and friendlies
         | .side(TeamSide, name: String?)    // traditional, winner court, point count
```

`MatchStore.meChoice` reads `.player` from `me`, or `.side` from `mySide`, for the current
session only.

## New: `MeRoster` (pure functions over `SessionState`)

| Function | Returns | Rule |
|---|---|---|
| `options(in:)` | `[MeOption]` (`choice`, `title`, `side?` for a swatch) | Tournament and friendly: every player, by name. Fixed teams: each named player, as `.side(side, name)`, then each team with nobody named, as `.side(side, nil)`. "Nobody" always heads the list, to clear Me (FR-021) |
| `side(of:in:round:court:)` | `TeamSide?` | Tournament: `side(of:round:court:)`. Friendly: `rounds[round].teams`, nil when sitting out. Fixed teams: the side (court 0 only) |
| `title(_:in:)` | `String` | "Me: Ada", "Me: ⟨team name⟩" or "Me: Not set" |
| `name(_:in:)` | `String?` | The player's name, or `MySide.name`. Nil for a bare team, which leaves Who's on alone (FR-034) |
| `choice(named:in:)` | `MeChoice?` | Matches a name typed when joining to a player in any format (`identify(as:)`, `reidentify()`) |
| `buzzSide(round:court:me:in:fallback:)` | `TeamSide?` | Whose point a buzz counts as the wearer's. Tournament with Me set: the wearer's side on that court, or nil (no buzz) if they are on another court or sitting out. Friendly: Me's side that round, otherwise `fallback`. Fixed teams: Me's side. No Me: `fallback` |

A player who left a tournament (spec 008) is still listed, with their name, and resolves to
no side on rounds they are not in.

## New: `WatchMenu.Action` (worked out, the new look only)

```text
Action = .nextRound(isAnother: Bool) | .endRound | .pause | .resume | .addTime(minutes: Int)
       | .finish | .discard | .callOff | .leave
```

`WatchMenu.actions: [Action]` lists only the actions that are enabled, in this fixed order:

1. next round
2. end round
3. pause or resume
4. add time
5. finish
6. discard, call off or leave

Each action carries `title`, `symbol` (in the watch app), `confirmation: Confirmation?` and
`endsSession`. `roundActions` and `endings` are unchanged for the classic look.

## New: `WatchStart` (worked out from plain inputs)

| Slot | Cases | Source |
|---|---|---|
| `share` | `.share`, `.sharing(countLine)`, `.guest(hostName?)` | `store.side`, `standIn.hosting`, `store.hostName` / `standIn.phonesHostName` |
| `workout` | `.start`, `.stop`, `nil` when Health is unavailable | `workout.isAvailable`, `isTracking` |
| `join` | `.join`, `.getOnPhonesMatch`, `.joinAgain` | `standIn.phonesMatchElsewhere == .canFollow`, `standIn.canJoinAgain` |
| `status` | `String?` | Phone out of reach, or `hostingTrouble == .cannotReachPhone` |

The order of precedence in `join`: getting on the phone's match, then joining again, then
joining.

## Changed: `WatchCourt` (worked out)

- New `linkTrouble(linkTrouble:isPhoneOnAnotherMatch:phonesHostName:) -> String?` gives the
  trouble line, without the sharing count.
- `notice(...)` is unchanged, for the classic look.

## Changed: `ScoreboardSnapshot` (worked out)

New `compactDetail: String` is the court status, shortened for a narrow header. Examples:

- "R3 · 7 to play"
- "R3 · Ada & Bob won"
- "Set 2"
- "TB 7"
- "STB 10"
- "Set 2 · SD"
- "11 to play"

`detail` is unchanged.

## Changed: `LiveScore` (Lock Screen and Dynamic Island content)

New `swappedCourts: [Int]`, read with `decodeIfPresent ?? []`, beside `colorsSwapped`. The
widget palettes take both.

## View-local state (watch app only, not stored)

| State | Where | Values | Reset by |
|---|---|---|---|
| Horizontal `selection` | `WatchRootView` | workout 1002, court index or 0, settings 1001, standings 1000, presets 1003 | Today's rules (research R-1) |
| Vertical page | `RefreshedWatchCourtPage` | −1 actions, 0 score, 1 court settings | An action done (via `returnToScore`), scene not active or luminance reduced, the page no longer shown, a round change (research D-2) |

## Retired from the new look

- `WatchSidePreferences.chooseOtherSide` and its per-board `chosen` map are no longer offered
  in the new look. The classic look still writes them, and `nearTeam` still reads them after
  Me (research D-6).
- The menu's match-wide Undo row: per-court Undo replaces it.
