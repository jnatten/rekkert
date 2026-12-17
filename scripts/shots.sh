#!/bin/bash
# Retakes every screenshot the landing page and the App Store listing use.
#
#   scripts/shots.sh              # build, then take all of them
#   scripts/shots.sh --docs       # only the ones docs/index.html shows
#   scripts/shots.sh --store      # only the App Store set
#   scripts/shots.sh --no-build   # reuse whatever is already in .build/shots
#   scripts/shots.sh --classic    # the same set in the classic look, into .build/shots/raw-classic
#                                 # only, to compare against; nothing is published from it
#   scripts/shots.sh --raw        # the new look into .build/shots/raw only, to look at a change
#                                 # without touching docs/images or fastlane
#
# Docs images land in docs/images/ at the sizes index.html declares. App Store images
# land in fastlane/screenshots/en-US/ at the simulator's own resolution, which is where
# `scripts/release.sh --screenshots` uploads them from. The product page header and search
# results images land in fastlane/creative/en-US/, for `scripts/release.sh --creative`.
#
# Override the devices if the listing needs a different size:
#
#   REKKERT_SHOTS_PHONE="iPhone 17 Pro" scripts/shots.sh
set -euo pipefail
cd "$(dirname "$0")/.."

DO_DOCS=1
DO_STORE=1
BUILD=1
LOOK=refreshed
PUBLISH=1
for arg in "$@"; do
  case "$arg" in
    --docs) DO_STORE=0 ;;
    --store) DO_DOCS=0 ;;
    --no-build) BUILD=0 ;;
    --classic) LOOK=classic; PUBLISH=0 ;;
    --raw) PUBLISH=0 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

# The Pro Max is the 6.9" slot App Store Connect insists on, and the tallest iPhone
# there is — which is what gets the presets and all six ways to start into one shot.
# "Join a match" sits below the fold now that there are six of them.
PHONE_NAME=${REKKERT_SHOTS_PHONE:-"iPhone 17 Pro Max"}
WATCH_NAME=${REKKERT_SHOTS_WATCH:-"Apple Watch Ultra 3 (49mm)"}
# The app runs on iPad, and App Store Connect will not take a version without the 13" set.
IPAD_NAME=${REKKERT_SHOTS_IPAD:-"iPad Pro 13-inch (M5)"}

DD=.build/shots
RAW=.build/shots/raw
[ "$LOOK" = classic ] && RAW=.build/shots/raw-classic
STORE=fastlane/screenshots/en-US
CREATIVE=fastlane/creative/en-US
IOS_ID=dev.natten.rekkert
WATCH_ID=dev.natten.rekkert.watchkitapp
IOS_APP="$DD/Build/Products/Debug-iphonesimulator/Rekkert.app"
WATCH_APP="$DD/Build/Products/Debug-watchsimulator/RekkertWatch.app"

# How long to let the app draw before the shutter. Raise it if a shot comes out
# on a spinner.
SETTLE=${REKKERT_SHOTS_SETTLE:-6}

udid_for() {
  xcrun simctl list devices available -j | python3 -c '
import json, sys
name = sys.argv[1]
for devices in json.load(sys.stdin)["devices"].values():
    for device in devices:
        if device.get("name") == name and device.get("isAvailable"):
            print(device["udid"])
            raise SystemExit
raise SystemExit("no available simulator named %r" % name)
' "$1"
}

# Resolved before the build so both steps name the very device the shots come off, by id.
# A name alone means the newest runtime, which is where a device Apple has replaced stops
# existing — and the pixel size of these is the whole point of them.
PHONE=$(udid_for "$PHONE_NAME")
WATCH=$(udid_for "$WATCH_NAME")
IPAD=$(udid_for "$IPAD_NAME")

if [ "$BUILD" = 1 ]; then
  echo "==> tuist generate"
  mise exec -- tuist generate --no-open >/dev/null

  echo "==> Build iOS app"
  xcodebuild -workspace Rekkert.xcworkspace -scheme Rekkert \
    -destination "id=$PHONE" \
    -derivedDataPath "$DD" -quiet build

  echo "==> Build watch app"
  xcodebuild -workspace Rekkert.xcworkspace -scheme RekkertWatch \
    -destination "id=$WATCH" \
    -derivedDataPath "$DD" -quiet build
fi

test -d "$IOS_APP" || { echo "FAIL: no iOS app at $IOS_APP — drop --no-build"; exit 1; }
test -d "$WATCH_APP" || { echo "FAIL: no watch app at $WATCH_APP — drop --no-build"; exit 1; }

echo "==> Boot $PHONE_NAME, $WATCH_NAME and $IPAD_NAME"
xcrun simctl bootstatus "$PHONE" -b >/dev/null
xcrun simctl bootstatus "$WATCH" -b >/dev/null
xcrun simctl bootstatus "$IPAD" -b >/dev/null

# Every shot in the set is dark, and the phone gets the status bar Apple uses in
# its own marketing. watchOS has no status bar to override, so it keeps the clock
# it happens to be showing.
xcrun simctl ui "$PHONE" appearance dark >/dev/null
xcrun simctl status_bar "$PHONE" override \
  --time "09:41" --dataNetwork wifi --wifiMode active --wifiBars 3 \
  --cellularMode active --cellularBars 4 --batteryState charging --batteryLevel 100
xcrun simctl ui "$IPAD" appearance dark >/dev/null
xcrun simctl status_bar "$IPAD" override \
  --time "09:41" --dataNetwork wifi --wifiMode active --wifiBars 3 \
  --batteryState charging --batteryLevel 100

mkdir -p "$RAW"

# A simulator says it has booted a minute or more before it draws anything, and an app's
# first launch on a fresh one can outlast the settle time: either way the shot comes out a
# single colour. This exits 0 for such a shot, or for one that is not there at all.
BLANK="$DD/is-blank"
swiftc -O -o "$BLANK" - <<'SWIFT'
import CoreGraphics
import Foundation
import ImageIO

guard CommandLine.arguments.count == 2,
      let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL, nil),
      let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { exit(0) }
let width = image.width, height = image.height
var pixels = [UInt32](repeating: 0, count: width * height)
let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
    guard let context = CGContext(
        data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
        bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return false }
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    return true
}
exit(drawn && pixels.contains { $0 != pixels[0] } ? 1 : 0)
SWIFT

# A session outlives the app, so the home screen only turns up on a container that
# has never held one. Reinstalling before each shot is what makes these repeatable.
# A blank shot is taken again from the top, which is what gets a cold simulator through
# its first minute. No simulator watch is paired with the shots phone, so both are told
# to show the other as connected rather than say it is missing.
shoot() {
  local udid=$1 app=$2 bundle=$3 out=$4
  shift 4
  local tries=0
  while :; do
    xcrun simctl terminate "$udid" "$bundle" >/dev/null 2>&1 || true
    xcrun simctl uninstall "$udid" "$bundle" >/dev/null 2>&1 || true
    xcrun simctl install "$udid" "$app"
    xcrun simctl launch "$udid" "$bundle" "$@" -rekkert-demo-look "$LOOK" -rekkert-demo-paired >/dev/null
    sleep "$SETTLE"
    rm -f "$out"
    xcrun simctl io "$udid" screenshot "$out" >/dev/null 2>&1 || true
    "$BLANK" "$out" || break
    tries=$((tries + 1))
    if [ "$tries" -ge 20 ]; then
      echo "FAIL: $out is still blank after $tries tries"
      exit 1
    fi
    echo "  $out came out blank; taking it again"
  done
  echo "  $out"
}

# A just-booted simulator is slow in ways a blank shot does not show: the app's voices alone
# can hold up its first launch, and iOS relaunches the app the last run left open, so the first
# shot that counts comes out half drawn. A launch drawn once and thrown away is what settles it.
warm_up() {
  shoot "$1" "$2" "$3" "$DD/warm-up.png"
}

# Twenty taps land on 15-15 with the games at 3-0, which is the score the landing
# page's alt text describes — and the watch and the phone agree because of it.
SCORE=(-rekkert-demo traditional -rekkert-demo-points 20)

echo "==> iPhone"
warm_up "$PHONE" "$IOS_APP" "$IOS_ID"
# Stood up first: the last run ended on its side, and the phone keeps that through a reboot.
shoot "$PHONE" "$IOS_APP" "$IOS_ID" "$RAW/home.png" -rekkert-demo-presets -rekkert-demo-portrait
shoot "$PHONE" "$IOS_APP" "$IOS_ID" "$RAW/americano.png" -rekkert-demo americano -rekkert-demo-rounds
# The rounds list rather than the scoreboard: three rounds with three different
# partnerships in them is what a friendly is, and a scoreboard cannot show that.
shoot "$PHONE" "$IOS_APP" "$IOS_ID" "$RAW/friendly.png" -rekkert-demo friendly -rekkert-demo-friendly-rounds 3 -rekkert-demo-rounds-sheet
if [ "$DO_STORE" = 1 ]; then
  # A round that has been played rather than the one just drawn, which is all zeros.
  shoot "$PHONE" "$IOS_APP" "$IOS_ID" "$RAW/americano-round.png" -rekkert-demo americano -rekkert-demo-rounds -rekkert-demo-browse-round 1
  shoot "$PHONE" "$IOS_APP" "$IOS_ID" "$RAW/history.png" -rekkert-demo-workouts -rekkert-demo-history 0
  shoot "$PHONE" "$IOS_APP" "$IOS_ID" "$RAW/player.png" -rekkert-demo-players Jonas
  shoot "$PHONE" "$IOS_APP" "$IOS_ID" "$RAW/workout.png" -rekkert-demo-workouts 0
fi
if [ "$LOOK" = refreshed ]; then
  # The new look's own options, for review rather than for the listing.
  shoot "$PHONE" "$IOS_APP" "$IOS_ID" "$RAW/match-portrait-new.png" "${SCORE[@]}" -rekkert-demo-portrait
  shoot "$PHONE" "$IOS_APP" "$IOS_ID" "$RAW/match-boxes-portrait.png" "${SCORE[@]}" -rekkert-demo-service-boxes -rekkert-demo-portrait
fi
# Landscape last: the simulator stays turned until something turns it back.
shoot "$PHONE" "$IOS_APP" "$IOS_ID" "$RAW/match.png" "${SCORE[@]}" -rekkert-demo-landscape
if [ "$LOOK" = refreshed ]; then
  shoot "$PHONE" "$IOS_APP" "$IOS_ID" "$RAW/match-boxes.png" "${SCORE[@]}" -rekkert-demo-service-boxes -rekkert-demo-landscape
  shoot "$PHONE" "$IOS_APP" "$IOS_ID" "$RAW/fullscreen-boxes.png" "${SCORE[@]}" -rekkert-demo-fullscreen -rekkert-demo-service-boxes -rekkert-demo-landscape
  shoot "$PHONE" "$IOS_APP" "$IOS_ID" "$RAW/board-serve.png" "${SCORE[@]}" -rekkert-demo-board -rekkert-demo-service-boxes -rekkert-demo-landscape
fi
if [ "$DO_STORE" = 1 ]; then
  # The listing's first image. Search results show a landscape first shot on its own.
  shoot "$PHONE" "$IOS_APP" "$IOS_ID" "$RAW/match-workout.png" "${SCORE[@]}" -rekkert-demo-workout -rekkert-demo-landscape
  shoot "$PHONE" "$IOS_APP" "$IOS_ID" "$RAW/winner.png" -rekkert-demo winnercourt -rekkert-demo-landscape
  shoot "$PHONE" "$IOS_APP" "$IOS_ID" "$RAW/fullscreen.png" "${SCORE[@]}" -rekkert-demo-fullscreen -rekkert-demo-landscape
  shoot "$PHONE" "$IOS_APP" "$IOS_ID" "$RAW/board.png" -rekkert-demo americano -rekkert-demo-courts 4 -rekkert-demo-rounds -rekkert-demo-board -rekkert-demo-landscape
fi

echo "==> Apple Watch"
warm_up "$WATCH" "$WATCH_APP" "$WATCH_ID"
shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch.png" "${SCORE[@]}"
shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch-controls.png" "${SCORE[@]}" -rekkert-demo-watch-page controls
if [ "$LOOK" = refreshed ]; then
  shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch-stacked.png" "${SCORE[@]}" -rekkert-demo-watch-layout stacked
  shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch-boxes.png" "${SCORE[@]}" -rekkert-demo-watch-serve boxes
  shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch-tap-anywhere.png" "${SCORE[@]}" -rekkert-demo-tap-anywhere
  # The pages above the score and to its right, and the heart where it has to share the line.
  shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch-actions.png" -rekkert-demo americano -rekkert-demo-courts 2 -rekkert-demo-watch-page actions
  shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch-settings.png" -rekkert-demo americano -rekkert-demo-courts 2 -rekkert-demo-watch-page settings
  shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch-score-workout.png" -rekkert-demo americano -rekkert-demo-courts 2 -rekkert-demo-points 11 -rekkert-demo-workout
fi
# The workout, counting and held. Only the counting one is shipped; the held one and its
# menu stay raw, because a stopped clock needs a sentence to explain and neither the page
# nor the listing has one to spare.
shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch-workout.png" "${SCORE[@]}" -rekkert-demo-workout -rekkert-demo-watch-page workout
shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch-workout-paused.png" "${SCORE[@]}" -rekkert-demo-workout-paused -rekkert-demo-watch-page workout
shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch-workout-menu.png" "${SCORE[@]}" -rekkert-demo-workout-paused -rekkert-demo-watch-page menu
if [ "$DO_STORE" = 1 ]; then
  shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch-menu.png" "${SCORE[@]}" -rekkert-demo-workout -rekkert-demo-watch-page menu
  shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch-tournament.png" -rekkert-demo americano -rekkert-demo-points 11
  shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch-standings.png" -rekkert-demo americano -rekkert-demo-rounds -rekkert-demo-watch-page standings
  shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch-friendly.png" -rekkert-demo friendly -rekkert-demo-points 9
  shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch-presets.png" -rekkert-demo-presets -rekkert-demo-watch-page presets
  shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch-idle.png"
  shoot "$WATCH" "$WATCH_APP" "$WATCH_ID" "$RAW/watch-result.png" "${SCORE[@]}" -rekkert-demo-finished

  echo "==> iPad"
  warm_up "$IPAD" "$IOS_APP" "$IOS_ID"
  # No workouts: an iPad cannot pair a watch, so it never has one to show.
  shoot "$IPAD" "$IOS_APP" "$IOS_ID" "$RAW/ipad-match.png" "${SCORE[@]}"
  shoot "$IPAD" "$IOS_APP" "$IOS_ID" "$RAW/ipad-home.png" -rekkert-demo-presets
  shoot "$IPAD" "$IOS_APP" "$IOS_ID" "$RAW/ipad-americano.png" -rekkert-demo americano -rekkert-demo-rounds -rekkert-demo-browse-round 1
  shoot "$IPAD" "$IOS_APP" "$IOS_ID" "$RAW/ipad-friendly.png" -rekkert-demo friendly -rekkert-demo-friendly-rounds 3 -rekkert-demo-rounds-sheet
  shoot "$IPAD" "$IOS_APP" "$IOS_ID" "$RAW/ipad-winner.png" -rekkert-demo winnercourt
  shoot "$IPAD" "$IOS_APP" "$IOS_ID" "$RAW/ipad-history.png" -rekkert-demo-timeline -rekkert-demo-history 0
  shoot "$IPAD" "$IOS_APP" "$IOS_ID" "$RAW/ipad-player.png" -rekkert-demo-players Jonas
  # Upright: an iPad app that multitasks is not allowed to turn itself, so the landscape
  # flag would do nothing here.
  shoot "$IPAD" "$IOS_APP" "$IOS_ID" "$RAW/ipad-fullscreen.png" "${SCORE[@]}" -rekkert-demo-fullscreen
  shoot "$IPAD" "$IOS_APP" "$IOS_ID" "$RAW/ipad-board.png" -rekkert-demo americano -rekkert-demo-courts 4 -rekkert-demo-rounds -rekkert-demo-board
fi

if [ "$PUBLISH" = 1 ] && [ "$DO_DOCS" = 1 ]; then
  echo "==> docs/images"
  cp "$RAW/watch.png" "$RAW/watch-controls.png" "$RAW/watch-workout.png" docs/images/
  for name in home americano friendly; do
    cp "$RAW/$name.png" "docs/images/$name.png"
    sips -z 1216 560 "docs/images/$name.png" >/dev/null
  done
  cp "$RAW/match.png" docs/images/match.png
  sips -z 552 1200 docs/images/match.png >/dev/null

  # index.html states each image's size, and a browser lays the page out from
  # those before the pixels arrive. A shot at a size it does not expect is a
  # silently crooked page, so say so rather than let it through.
  python3 - <<'PY'
import re, struct, sys, pathlib

html = pathlib.Path("docs/index.html").read_text()
declared = re.findall(r'src="(images/[^"]+)"[^>]*width="(\d+)" height="(\d+)"', html)
bad = []
for src, width, height in declared:
    data = pathlib.Path("docs").joinpath(src).read_bytes()
    actual = struct.unpack(">II", data[16:24])
    if actual != (int(width), int(height)):
        bad.append(f"  {src}: file is {actual[0]}x{actual[1]}, index.html says {width}x{height}")
if bad:
    sys.exit("FAIL: index.html and the images disagree\n" + "\n".join(bad))
print(f"  ok: {len(declared)} images match the sizes index.html declares")
PY
fi

if [ "$PUBLISH" = 1 ] && [ "$DO_STORE" = 1 ]; then
  echo "==> $STORE"
  # One flat folder per locale is deliver's own layout: it reads the device from each
  # image's pixel size, so the names only decide the order they appear in the listing.
  # Two digits, so the tenth sorts after the ninth rather than after the first. Ten each is
  # all App Store Connect takes.
  rm -rf "$STORE"
  mkdir -p "$STORE"
  cp "$RAW/match-workout.png" "$STORE/iphone-01-match.png"
  cp "$RAW/home.png" "$STORE/iphone-02-home.png"
  cp "$RAW/americano-round.png" "$STORE/iphone-03-americano.png"
  cp "$RAW/friendly.png" "$STORE/iphone-04-friendly.png"
  cp "$RAW/winner.png" "$STORE/iphone-05-winner-court.png"
  cp "$RAW/history.png" "$STORE/iphone-06-history.png"
  cp "$RAW/player.png" "$STORE/iphone-07-player.png"
  cp "$RAW/workout.png" "$STORE/iphone-08-workout.png"
  cp "$RAW/fullscreen.png" "$STORE/iphone-09-fullscreen.png"
  cp "$RAW/board.png" "$STORE/iphone-10-tv.png"
  cp "$RAW/ipad-match.png" "$STORE/ipad-01-match.png"
  cp "$RAW/ipad-home.png" "$STORE/ipad-02-home.png"
  cp "$RAW/ipad-americano.png" "$STORE/ipad-03-americano.png"
  cp "$RAW/ipad-friendly.png" "$STORE/ipad-04-friendly.png"
  cp "$RAW/ipad-winner.png" "$STORE/ipad-05-winner-court.png"
  cp "$RAW/ipad-history.png" "$STORE/ipad-06-history.png"
  cp "$RAW/ipad-player.png" "$STORE/ipad-07-player.png"
  cp "$RAW/ipad-fullscreen.png" "$STORE/ipad-08-fullscreen.png"
  cp "$RAW/ipad-board.png" "$STORE/ipad-09-tv.png"
  cp "$RAW/watch.png" "$STORE/watch-01-scoreboard.png"
  cp "$RAW/watch-controls.png" "$STORE/watch-02-controls.png"
  cp "$RAW/watch-workout.png" "$STORE/watch-03-workout.png"
  cp "$RAW/watch-tournament.png" "$STORE/watch-04-tournament.png"
  cp "$RAW/watch-standings.png" "$STORE/watch-05-standings.png"
  cp "$RAW/watch-friendly.png" "$STORE/watch-06-friendly.png"
  cp "$RAW/watch-menu.png" "$STORE/watch-07-menu.png"
  cp "$RAW/watch-presets.png" "$STORE/watch-08-presets.png"
  cp "$RAW/watch-idle.png" "$STORE/watch-09-start.png"
  cp "$RAW/watch-result.png" "$STORE/watch-10-result.png"
  # App Store Connect rejects an upload whose pixel size is not one it lists for the
  # device, and it is the only place that knows the current list — so print what came
  # out rather than assert anything about it.
  find "$STORE" -name '*.png' | sort | while read -r shot; do
    echo "  $shot  $(sips -g pixelWidth -g pixelHeight "$shot" | awk '/pixel/ {printf "%s", $2 " "}')"
  done
  echo "  upload them with: ./scripts/release.sh --screenshots"

  echo "==> $CREATIVE"
  rm -rf "$CREATIVE"
  swift scripts/creative.swift "$RAW" "$CREATIVE"
  echo "  upload them with: ./scripts/release.sh --creative"
fi

echo "==> Done"
