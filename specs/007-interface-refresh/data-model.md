# Data Model: Interface Refresh

**Feature**: [spec.md](spec.md) | **Research**: [research.md](research.md)

The feature adds one preference and one optional field. Nothing in the match log, the snapshot,
History, presets, or anything a shared match carries changes (FR-025, Principle II).

## Look (`RekkertCore/Presentation/Look.swift`)

| Case | Raw value | Meaning |
|---|---|---|
| `classic` | `"classic"` | The interface as it was before this feature. |
| `refreshed` | `"refreshed"` | The new look. |

- `Look.default`: `.classic` until the last delivery slice, then `.refreshed` (D-10).
- An unknown raw value decodes as `.classic`, so a value from a future build degrades to the
  look every build has.
- Holds no behaviour. Views branch on it at the seams (D-3).

## AppearancePreference (`RekkertCore/Persistence/AppearancePreference.swift`)

| Field | Type | Notes |
|---|---|---|
| `look` | `Look` | What this phone, and its watch, draws. |
| `revision` | `UInt64` | 0 = never chosen. Each choice is the previous revision + 1. |
| `updatedAt` | `Date` | Tie-break only. |

Rules:

- `hasBeenSet` is `revision > 0`.
- `effectiveLook` is `look` when `hasBeenSet`, else `Look.default`. A phone that never touched
  the switch moves with the default when it flips; one that chose, keeps its choice (D-10).
- `choosing(_ look:at:)` returns the whole value at `revision + 1`. It is absolute, so a
  duplicate delivery is harmless.
- `adopting(_ other:)` takes the higher revision, then the later `updatedAt`. Only the phone
  authors it, so ties do not arise in practice; the rule is there so both ends settle the same
  way regardless.
- It is never reset by a new match, a resume, joining, or leaving.
- Persisted as `appearance.json` beside `display.json` and `haptics.json` through
  `SessionStore.loadAppearance()` / `save(_:)`. A missing or unreadable file reads as the
  default value (revision 0).

State transitions:

```text
(unset, rev 0) --choose(L)--> (L, rev 1) --choose(M)--> (M, rev 2) ...
watch:  holds last adopted value; adopts any higher revision from its phone; never authors
```

## MatchStore additions (`RekkertSync/MatchStore.swift`)

| Member | Device | Notes |
|---|---|---|
| `public private(set) var appearance: AppearancePreference` | both | Loaded at init. |
| `public func setAppearance(_ look: Look)` | phone | Saves, `queue`s and `sendLive`s `.appearance` (durable to the watch). No-op if unchanged. On the watch it is never called (no UI). |
| `shareAppearance()` | both | Re-sent beside `shareDisplay()` / `shareHaptics()` on synchronise and on the paired device's hello, only when `hasBeenSet`. |
| inbound `case .appearance(let incoming)` | both | `adopting`, then `apply(publish: false)`, then reply with a hello. A packet not from the paired device never gets here (`admits`). |

## Wire (`RekkertCore/Sync/Wire.swift`)

- New case `appearance(AppearancePreference)`.
- `FanOutTransport.Scope.sharedSession.carries`: `.appearance → false` (the exhaustive switch
  makes this a compile error until it is decided).
- See [contracts/appearance-sync.md](contracts/appearance-sync.md).

## LiveScore (`RekkertCore/Presentation/LiveScore.swift`)

| Field | Type | Notes |
|---|---|---|
| `look` | `Look?` | New, optional. `nil` (content from before this feature) draws classic. Set from the phone's `appearance.effectiveLook` each time the content is built. |

`LiveScore.make(from:display:)` gains an `appearance` argument. The 8-court 4 KB test is re-run
with the field present.

## TeamShades (`RekkertCore/Presentation/TeamShades.swift`)

The new look's colours as plain numbers, so they can be tested without SwiftUI (D-8):

| Field | Type | Notes |
|---|---|---|
| `pairs` | `[Pair]`, count 8 | Index = court % 8, as `TeamPalette`. |
| `Pair.a`, `Pair.b` | `Shade` | Hues as today: 0 blue/orange, 1 purple/green, 2 pink/teal, 3 red/indigo, 4 brown/mint, 5 gold/cyan, 6 magenta/olive, 7 navy/coral. |
| `Shade.light`, `Shade.dark` | `RGB` (0–1 doubles) | The fill in each appearance. |
| `Shade.ink` | `RGB` | The text colour drawn on that fill (white for direction A). |
| `Shade.blackoutInk` | `RGB` | The team's name colour on black in blackout: a lifted shade of the same hue. |

Invariants, held by tests:

- The contrast of `ink` on the fill is ≥ 4.5:1 (names) and therefore ≥ 3:1 (digits), in both
  appearances, for every pair.
- The contrast of `blackoutInk` on black is ≥ 4.5:1.
- The two fills of a pair are at least 1.25:1 apart in contrast with each other, so they differ
  in lightness and not only in hue. Court 0's blue and orange are 1.35:1. Telling the teams
  apart without colour rests on names and markers (research D-13); this margin keeps the
  colours from fighting it.

The classic `TeamPalette` and its asset colours are left exactly as they are.

## ServiceBoxes (`RekkertCore/Presentation/ServiceBoxes.swift`)

The rule for which service box is lit, lifted out of `FullscreenScoreView.servesFromTheTop`
(research D-6), so every surface draws the same answer.

| Input | Type | Notes |
|---|---|---|
| `court` | `ServeCourt?` | From `ScoreboardSnapshot.servingCourt` when this side serves; `nil` otherwise. |
| `placement` | `Placement`: `.left`, `.right`, `.top`, `.bottom` | Where this team's half is drawn on this screen. |

| Output | Type | Notes |
|---|---|---|
| `lit(court:placement:)` | `Box?`: `.first` or `.second` | Reading order: top before bottom in a side-by-side layout, left before right in a stacked one. `nil` when not serving. |

The rule:

- **Side by side** (landscape, full screen, watch side by side). The teams face each other
  across a vertical net.
  - `.left`: the ad court is `.first` (top).
  - `.right`: the deuce court is `.first` (top).

  These are today's `servesFromTheTop`, unchanged.
- **Stacked** (portrait, watch stacked). The net is horizontal.
  - `.top`: the far team faces the viewer, so its deuce (right-hand) court is `.first`, on the
    viewer's left.
  - `.bottom`: the near team faces away, so its deuce court is `.second`, on the viewer's
    right.

Invariant, held by tests: the side-by-side results equal what the classic full screen draws
today for every combination of serving side, court, order and mirroring. These tests are
written and green before the classic view is pointed at the new rule.

## Scoreboard options (device-local, never synced)

| Device | Key (UserDefaults) | Values | Default | Set from |
|---|---|---|---|---|
| Phone | `showsServiceBoxes` (in `FullscreenPreferences`) | Bool | `false` | Settings › Scoreboard; the board's menu |
| Watch | `watchServeStyle` (in `WatchSidePreferences`) | `badge`, `serviceBoxes` | `badge` | Watch menu › Serve |
| Watch | `watchBoardLayout` (in `WatchSidePreferences`) | `sideBySide`, `stacked` | `sideBySide` | Watch menu › Layout |

- They are read by the new look only; classic ignores them.
- They are not `AppearancePreference` and never cross a link (research D-7).

## DemoLaunch (`App/Sources/Views/DemoLaunch.swift`, `WatchApp/Sources/Views/WatchDemoLaunch.swift`)

| Argument | Effect |
|---|---|
| `-rekkert-demo-look classic` / `refreshed` | Sets the look for this launch without writing a revision, so a screenshot run leaves the stored choice alone. |
| `-rekkert-demo-service-boxes` (phone) | Service boxes on for this launch. |
| `-rekkert-demo-watch-layout stacked` (watch) | Stacked layout for this launch. |
| `-rekkert-demo-watch-serve boxes` (watch) | Service boxes for this launch. |
| `-rekkert-demo-tap-anywhere` (watch) | Turns tap-anywhere on, which has no demo switch today (R-10). |
