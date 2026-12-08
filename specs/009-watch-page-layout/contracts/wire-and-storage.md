# Contract: Wire and Storage

Two payloads change shape, plus the Lock Screen's content. Neither payload travels on a
shared-match link: `FanOutTransport`'s scope carries `.display` and `.haptics` to the paired
device only. So the sharing protocol number does not move, and no guest admission changes.

## `.display` — `DisplayPreferences`

Newer build, with a court swapped:

```json
{ "isMirrored": false, "areColorsSwapped": false, "swappedCourts": [1],
  "revision": 7, "updatedAt": 786000000 }
```

- `swappedCourts` is omitted when empty, so an unswapped match encodes exactly as today.
- A newer build reading an older payload treats a missing `swappedCourts` as `[]`.
- An older build reading a newer payload ignores the unknown key. It draws court 1 as
  match-wide, which is correct for every court that is not swapped on its own.
- An older build re-sending drops the key at a higher revision, and the newer build adopts
  that. Court swaps are lost until the next swap. This is accepted (research D-5).
- Stored in the same file as today, through `store.save(DisplayPreferences)`. There is no
  migration.

Tests in `WireCompatibilityTests` and `CourtColoursTests`:

- decoding a payload from an older build;
- decoding a newer payload with the older shape. This is simulated with a struct of today's
  fields, decoding to a value with `areColorsSwapped` intact;
- an empty set is omitted.

## `.haptics` — `HapticPreferences`

Newer build, with Me as a team:

```json
{ "mode": "byTeam", "onlyWhenSomeoneElseScores": true, "strength": "medium",
  "tapAnywhere": false, "workoutOnMatchStart": "off", "workoutOnMatchEnd": "off",
  "mySide": { "session": "…", "side": "b", "name": "Kari" },
  "revision": 12, "updatedAt": 786000000, "schema": 3 }
```

- `me` keeps today's shape, `{ "session", "player" }`, for a player Me, so older builds keep
  reading tournament Me.
- `mySide` is a new top-level key. It is never nested in `me`, because an older build would
  throw on a `me` with no `player` and drop every buzz setting.
- `schema` goes to 3. The existing cap applies: a payload that says 3 but lacks the fields an
  older build does not write is read as that older schema.
- An older build re-sending drops `mySide` at a higher revision. The newer build adopts that,
  and Me goes back to unset for a fixed-team match. This is accepted, for the same reason as
  for display.

Tests in `HapticTests` and `WireCompatibilityTests`:

- round trips for `mySide` alone, `me` alone, and neither;
- choosing either clears the other;
- a schema-2 payload decodes with `mySide == nil`;
- a schema-3 payload decodes in a struct shaped like schema 2 without throwing.

## Who's on — `identity` (unchanged field, wider use)

The device's `identity` string, which the access table and Who's on show, is now set by
`identifyAsMe()` in every format, to `MeRoster.name`. The field, its wire form and its
travel on shared links are unchanged. That is how a guest is listed under Me's name on a
shared friendly (FR-034). A team Me with no name leaves `identity` as it was.

Tests in `WhoIsOnTests` and `RenameTests`.

## Lock Screen — `LiveScore`

`swappedCourts: [Int]` sits beside `colorsSwapped`. It is decoded with `decodeIfPresent ??
[]`, because an activity started by an older app build may still be on screen after an
update. Tests are in `LiveScoreTests`.

## Convergence (Principle II)

- Both preferences stay one value per pair, ordered by `revision`, then `updatedAt`, then
  the existing tie rule. Every device that has seen the same payloads holds the same value.
- A colour swap and Me are sent as absolute values, so a repeated delivery is a no-op.
- `SyncTests` adds:
  - a court swap made on each device at the same moment settles on the same answer on both;
  - Me set as a side on the watch is adopted by the phone;
  - a court swap on the watch leaves the other courts as they were on the phone.
