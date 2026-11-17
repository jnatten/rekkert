# Quickstart: Validating the Interface Refresh

**Feature**: [spec.md](spec.md) | **Plan**: [plan.md](plan.md)

How to show the feature works, end to end. The details of what each screen must hold are in
[contracts/feature-inventory.md](contracts/feature-inventory.md) and
[contracts/screens.md](contracts/screens.md). They are not repeated here.

## Prerequisites

- The pinned toolchain: `mise install`, then `mise exec -- tuist generate --no-open`.
- Simulators: iPhone 17 Pro Max, the smallest supported iPhone (iPhone SE (3rd generation) or
  the smallest available), iPad Pro 13-inch (M5), Apple Watch Ultra 3 (49mm), and an Apple
  Watch on watchOS 10 (Series 5 / SE 40mm runtime).
- For the real-device pass: an iPhone with a paired watch on watchOS 10, a second iPhone, and an
  Apple TV or AirPlay display.

## 1. The gate

```sh
scripts/verify.sh
```

Expected:

- It passes.
- The package tests include the appearance sync suite
  ([contracts/appearance-sync.md](contracts/appearance-sync.md)), the `TeamShades` contrast
  suite, `LiveScoreTests` with the `look` field, and `HelpTests` covering the new folders.
- If the direction bundles fonts, the font assertions pass for the app, watch app and widget
  extension.

## 2. Both looks on every screen (FR-005, FR-021, SC-001, SC-008)

```sh
scripts/shots.sh --no-build            # new look (default)
scripts/shots.sh --no-build --classic  # the same set in classic
```

Expected:

- Every shot exists in both looks.
- Classic shots match the images committed before this feature, apart from the Settings switch
  row.
- Walk [contracts/feature-inventory.md](contracts/feature-inventory.md) against the new-look
  build and tick every item, or find it in [contracts/screens.md](contracts/screens.md)'s
  "moved to" column.

## 3. Switching mid-match (US2, FR-022, SC-003)

1. Start a best-of-three match with named players; score into the first set; turn on the Lock
   Screen score; share it to the second phone.
2. Open the match menu, then Settings, and turn **Classic look** on.

Expected:

- It takes 2 taps from Settings and is in effect within 1 second.
- Settings is still open.
- The score, the server, the share and the Lock Screen score carry on; the Lock Screen redraws
  in classic at the next point.
- The second phone does not change look.

Turn it off again. Same result the other way.

## 4. Mixed looks on one shared match (US2-AS3, FR-023)

Host on the new look, guest on classic, both scoring. Expected: the same score, server and
rounds on both, each in its own look. Repeat with an americano on two courts and a friendly
with pairing rules.

## 5. The watch follows its phone (FR-023, FR-004)

- Switch the look on the phone with its watch in reach. Expected: the watch redraws within a
  second.
- With the watch out of reach (Bluetooth off), switch, then bring the watch back. Expected: it
  follows when it reconnects.
- Relaunch the watch away from its phone. Expected: it opens in the last look it had.
- On the watchOS 10 simulator, go through every page of a match, a tournament and the menu in
  the new look. Expected: nothing missing that classic shows; no blank symbols.

## 6. The scoreboard from 3 m (US1, SC-002)

Prop the phone at the side of a court (or 3 m away in daylight), new look, landscape.
Expected: a tester reads both scores and says who serves within 2 seconds. Do the same in
classic and compare. Repeat with blackout on.

## 6a. Service boxes, the portrait scorecard, full screen (FR-015–FR-019)

1. Turn on Settings › Scoreboard › **Service boxes**.
2. Play a game with Sam serving, through deuce, ad and a change of server, in portrait,
   landscape and full screen.

Expected:

- The lit box is the one Sam stands in, seen from the phone:
  - portrait, far end: the viewer's left for the deuce court;
  - landscape, right half: the upper box for the deuce court, as the classic full screen.
- The lit box follows Swap sides, Swap colours and a change of ends.
- The portrait scorecard sits between the halves.
- Full screen shows only the points and the small capsule.

On the watch:

1. In the menu, set **Layout** to Stacked and **Serve** to Service boxes. Expected: the same lit
   box as the phone's portrait for the same game.
2. Relaunch. Expected: the options are kept on the watch and did not change on the phone.

## 7. Reach and safety (FR-006, FR-007, SC-004)

Count taps in both looks for:

- starting a preset;
- starting each mode;
- scoring a point and undoing it;
- full screen;
- standings;
- rounds;
- ending a round;
- joining;
- sharing.

Expected: the new look is never more. Every end, leave or delete asks first in the new look
(research D-15).

## 8. Accessibility (FR-011, FR-012, SC-005)

For every new-look screen:

- Dynamic Type at AX5 on the smallest iPhone, and on iPad in split view;
- VoiceOver across Home, a match and the courts list;
- Increase Contrast, Reduce Motion, Reduce Transparency, Bold Text and Differentiate Without
  Colour;
- light and dark.

Expected: no clipped score, name or control; scoring stays one action with VoiceOver.

## 9. TV and Lock Screen (US6)

With the board on a TV and the Lock Screen score on, score an americano on two courts.
Expected:

- The TV, the phone, the watch and the Lock Screen show each court in the same colours.
- The serve side is drawn on the TV in the new look.
- Switching the look moves all of them.

## 10. TestFlight round (SC-006, SC-007)

Before the default flips:

- Send a build with the new look opt-in.
- Ask testers to play an evening in each and compare.
- Pass: at least 4 in 5 prefer the new look for Home and the scoreboard, and nobody reports a
  missing or harder-to-find feature.
