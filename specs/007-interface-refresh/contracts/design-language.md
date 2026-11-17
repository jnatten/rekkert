# Contract: Design Language, "Glass"

**Requirements**: FR-002, FR-009, FR-011, FR-014–FR-019 | **Decision**: [research.md](../research.md) D-5

Direction A from the [design canvas](https://claude.ai/artifact/FTqA8pgQe4SGp788XpyP4V), rows
"A" and "A, as picked". The mock-ups are the reference for look and proportion; this page is
the reference for values and rules. Where they differ, this page wins and the mock-up is
updated.

## Principles

1. **The score is the hero.** On any board, the point score is the largest thing on screen by
   far, and nothing is drawn over it.
2. **Glass is for controls, never for content.** Toolbars, floating buttons, capsules and the
   tab bar float as glass. Cards, panels and the scorecard are solid.
3. **No text on glass over a team colour.** A chip on a panel uses a dark tint (black 18%) with
   a light rim; anything between panels is a solid card.
4. **Apple's own, done with care.** System fonts, SF Symbols, system glass and system controls.
   Polish comes from spacing, hierarchy and restraint, not decoration: no gradients, glows or
   coloured borders.
5. **Everything ending something is set apart.** It sits away from scoring targets, in red,
   and asks first.

## Colour

| Token | Dark | Light | Use |
|---|---|---|---|
| `background` | #000000 | #F2F2F7 | Screen ground |
| `card` | #1C1C1E | #FFFFFF | Cards, scorecard, sheets |
| `raised` | #2C2C2E | #E5E5EA | Selected rows, the watch's no-glass fill |
| `text` | #FFFFFF | #000000 | Primary text |
| `secondary` | #A1A1A6 | #6C6C70 | Secondary text (≥ 4.5:1 on `card` and `background`) |
| `hairline` | white 12% | black 10% | Separators |
| `track` | white 14% | black 8% | Progress tracks |
| `accentText` | #0A84FF | #0066D6 | Links, selected labels on plain ground |
| `accentFill` | #0A66F0 | #0A66F0 | Primary buttons (white text 5.0:1) |
| `selectedText` | #64B2FF | #0066D6 | Selected tab or segment label on its pill |
| `destructive` | #FF453A | #D70015 | End, leave, delete |
| `settled` | #30D158 | #1A7F37 | "Settled", connected states |

Mode tints, used for the mode's glyph tile at 20% (dark) or 12% (light) behind the glyph in
full colour:

| Mode | Dark | Light |
|---|---|---|
| Match | #0A84FF | #0066D6 |
| Points | #40C8E0 | #0A7C91 |
| Winner court | #8482FF | #4B48C8 |
| Friendly | #FF9F0A | #C25400 |
| Americano | #30D158 | #1A7F37 |
| Mexicano | #FF6482 | #D3164A |

### Team colours

The same in both appearances, with white text. They are held to contrast by the `TeamShades`
tests ([data-model.md](../data-model.md)).

| Court pair | A | B |
|---|---|---|
| 0 | blue #0A56D0 | orange #C24E08 |
| 1 | purple #7233BC | green #1A7F37 |
| 2–7 | today's hues (pink/teal, red/indigo, brown/mint, gold/cyan, magenta/olive, navy/coral), shades chosen in slice 1 to pass the same test | |

Blackout (full screen):

- Halves are black, digits white, and panel outlines in the team colour (3 pt).
- Names are in a lifted shade of the team's hue, because the panel shades fail on black (blue
  #0A56D0 is 3.3:1). For court 0 the lifts are blue #3D7FF0 and orange #E0661A. `TeamShades`
  carries a `blackoutInk` per shade and tests it at ≥ 4.5:1 on black.
- Buttons are dimmed to `secondary`. The context capsule is near-opaque `card` (88%).

## Type

All system fonts. Every size is a text style or scales `relativeTo:` one (FR-011).

| Role | Font | Style / size | Notes |
|---|---|---|---|
| Large title | SF Pro | `.largeTitle` bold (34) | Home, Courts |
| Card title | SF Pro | `.headline` | Preset name, court name |
| Body | SF Pro | `.body` / `.subheadline` | |
| Caption | SF Pro | `.caption` semibold | Labels in capsules |
| Point score | SF Pro Rounded bold, tabular | Sized to the panel: `min(w × 0.42, h × 0.78)` as today's full screen, ~200 pt on a phone board | Never truncates; scales down before it clips |
| Small figures | SF Pro Rounded semibold, tabular | `.title3` relative | Games, court scores, standings |

## Shape and space

- Cards: corner radius 26–30, continuous.
- Score panels: radius 30, with an 8 pt gap between the two halves.
- Insets: 16 pt screen margins, 12 pt between cards.
- Controls: 44 pt glass circles, or glass capsules grouping 2–4 icon buttons, each target
  ≥ 44 pt.

## Components

| Component | Rules |
|---|---|
| **Glass circle / capsule** | System glass (`glassEffect` / glass button style) on iOS 26 and watchOS 26. On watchOS 10–11, a `raised` fill. Icons are SF Symbols only (research D-11). |
| **Team panel** | Solid team colour; name at the top (`.headline`, white); point score centred; the server marker on the serving side: a white dot by the name and a dark-tint chip with the server's name, then the two-cell serve badge, or service boxes (below). The whole panel is one `Button` labelled "Point to *team*", valued with the score, with an "Undo" custom action (research D-13). |
| **Scorecard strip** (portrait) | Solid `card` between the two panels. Rows: far team, then near team, each with its colour dot. Columns: Set 1, Set 2, Set 3 (or as many as the match has), the current set highlighted. Beside them: "Set n of m", the 40–40 rule ("Star point", "Golden point", "Deuce"), sets won. |
| **Context capsule** (landscape, full screen) | One small glass capsule (dark glass in full screen) under the gap between the panels: "Games 3–2 · Set 1", with the rule when it matters. |
| **Service boxes** | Each half drawn as its two boxes, split along the centre service line, rounded on the outer corners. Lit: a white frame (95%), `max(8, 2.2% of the short side)` thick, with the ground left as it is. The mock-up's 10% white lift is not used: as the classic full screen found, a paler ground costs the digits their contrast. Its partner: sunk (black 28%), hairline frame (white 12%). Neither team serving: both boxes with a white 30% hairline frame. Which box is lit: `ServiceBoxes.lit` (research D-6); never worked out in a view. |
| **Two-cell badge** | As today's `ServeSideBadge`, drawn on the dark-tint chip. Used when service boxes are off. |
| **Mode tile** | Rounded square (radius 12) in the mode tint at 20%/12%, glyph in full tint. |
| **Preset card** | `card`, radius 26, ~226 pt wide in a horizontal row that shows about 1.6 cards; mode tile, name, summary, a play affordance. Tap starts it; press and hold opens Edit, Rename, Delete. |
| **Court card** | `card`; "Court n" and its status ("14 of 16" or ✓ Settled in `settled`); two team rows, each with its colour dot, names and a rounded score; a progress bar split into the two team colours over a `track`. The whole card opens the court. |
| **Round switcher** | A glass capsule: ‹ Round n of m ›, ends disabled. |
| **Floating tab bar** | System iOS 26 tab bar (Courts, Standings, Rounds). |
| **Primary button** | `accentFill` capsule, white `.headline` text, full width. |
| **Ending action** | `destructive` text button with 24 pt of clear space above and below, always followed by a confirmation dialog (research D-15). |

## Motion

- Score changes use a numeric content transition, over 0.2 s at most. The new number is
  readable on the next frame, and nothing waits on an animation (FR-027).
- Service boxes and the server marker move with a snappy spring.
- With Reduce Motion on, every transition is a cross-fade or nothing.
- Controls never move while a finger may be on its way to them. Nothing reflows on a score
  change, and space for the server chip is held on both halves.

## Per surface

| Surface | Notes |
|---|---|
| iPhone portrait board | The far team's panel on top, the scorecard, then the near team's panel. Top bar: watch circle, title (and "Shared · n"), and a capsule with Full screen, TV, Menu, Finish. Bottom bar: an Undo circle. |
| iPhone landscape board | Panels side by side. The top bar holds the watch and Undo on the left, the title in the middle, and the capsule on the right. The context capsule sits under the gap, below the panels. |
| Full screen | Points only, as large as the halves allow. The context capsule (dark glass) sits at the bottom centre. Close and blackout are bottom-left, undo bottom-right. Service boxes follow the phone's option. |
| iPad | The same components at regular width, in the same arrangement as the phone; the iPad "Board" button stays. |
| TV board | Landscape, always dark. Panels and court cards as on the phone, scaled for distance. The serve is drawn: the badge, or boxes if the phone's option is on. |
| Apple Watch | Always dark, the same tokens. Layout is side by side or stacked; the serve is a badge or boxes (FR-018). Digits sized per case size from the case's width, not a fixed 54 pt. Glass on watchOS 26, `raised` fill on 10–11. |
| Lock Screen, Dynamic Island, Smart Stack | Team colours as solid bars or dots, rounded tabular digits, `card`-coloured ground in the Lock Screen's own material. Compact island: the two points in team colours. |
