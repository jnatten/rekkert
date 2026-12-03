#!/bin/bash
# Full verification: engine tests, project generation, both app builds,
# and an assertion that the watch app is embedded and configured correctly.
set -euo pipefail
cd "$(dirname "$0")/.."

DD=.build/dd
APP="$DD/Build/Products/Debug-iphonesimulator/Rekkert.app"
WATCH_APP="$APP/Watch/RekkertWatch.app"

echo "==> Assert no delay on the watch is counted in Int nanoseconds"
# Watches older than Series 9 and Ultra 2 run the 32-bit slice, where Int holds 2.1 s of
# nanoseconds. Anything longer traps there and nowhere else: the simulators, the test host and
# the watch used for Debug runs are all 64-bit.
if hits=$(grep -rn --include='*.swift' '\.nanoseconds(' Packages/RekkertKit/Sources Shared WatchApp); then
  echo "$hits"
  echo "FAIL: build the deadline as .now() + duration / .seconds(1), or with .seconds/.milliseconds"
  exit 1
fi
echo "  ok: no .nanoseconds( in code the watch runs"

echo "==> Assert every transport with links says which radio they are on"
# The protocol answers nil by default, which the sharing record prints as no radio at all.
# BluetoothTransport is not built on macOS, so no package test can catch it forgetting.
for file in $(grep -rlE 'public var links: \[LinkID\]' Packages/RekkertKit/Sources); do
  links=$(grep -cE 'public var links: \[LinkID\]' "$file" || true)
  radios=$(grep -cE 'public func radio\(of link: LinkID\)' "$file" || true)
  if [ "$radios" -lt "$links" ]; then
    echo "FAIL: $file has $links transport(s) with links and $radios saying which radio they are on"
    exit 1
  fi
done
echo "  ok: every transport with links names their radio"

echo "==> Assert nothing on the watch's board animates"
# The app draws an animation frame by frame, and a watch that stops drawing part way through
# one is left showing the in-between frame: a number that is a blur, or two rounds' names on
# top of each other (bug shared-guest-half-board). No simulator is booted here, so this only
# catches one coming back without its `compact`; scripts/board-at-rest.sh looks at the screen.
if hits=$(grep -nE '\.(animation|contentTransition|transition)\(' Shared/ScoreButton.swift Shared/ScoreboardView.swift WatchApp/Sources/Refreshed/RefreshedWatchCourtPage.swift | grep -v 'compact'); then
  echo "$hits"
  echo "FAIL: on the watch's board that has to be off — say so with compact, and run scripts/board-at-rest.sh"
  exit 1
fi
echo "  ok: every animation on the board is off for the watch"

echo "==> Package tests (macOS, no simulator)"
scripts/package-tests.sh

echo "==> tuist generate"
mise exec -- tuist generate --no-open

echo "==> Build iOS app (embeds watch app)"
xcodebuild -workspace Rekkert.xcworkspace -scheme Rekkert \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$DD" -quiet build

echo "==> Build watch app"
xcodebuild -workspace Rekkert.xcworkspace -scheme RekkertWatch \
  -destination 'generic/platform=watchOS Simulator' \
  -derivedDataPath "$DD" -quiet build

echo "==> Assert watch app is embedded and configured"
test -d "$WATCH_APP" || { echo "FAIL: watch app not embedded at $WATCH_APP"; exit 1; }
plist="$WATCH_APP/Info.plist"
check() {
  plutil -p "$plist" | grep -q "$1" || { echo "FAIL: expected $1 in watch Info.plist"; exit 1; }
  echo "  ok: $1"
}
check '"WKApplication" => true'
check '"WKCompanionAppBundleIdentifier" => "dev.natten.rekkert"'
check '"CFBundleIdentifier" => "dev.natten.rekkert.watchkitapp"'
check 'NSBluetoothAlwaysUsageDescription'

echo "==> Assert the watch may record a workout"
# The plist is written out by hand rather than generated, because WKBackgroundModes is an
# array and has no INFOPLIST_KEY_ of its own. These are the keys that buys, and the three
# above are the ones the generator used to supply — all of them silently absent if the
# dictionary in Project.swift loses a line.
check '"workout-processing"'
check 'NSHealthShareUsageDescription'
check 'NSHealthUpdateUsageDescription'

echo "==> Assert the watch app still installs on watchOS 10"
# Raising the floor fails nothing at build time: the App Store just stops offering the app to
# the watches that cannot update past watchOS 10.6.1, and nobody on a newer watch notices.
min=$(plutil -extract MinimumOSVersion raw -o - "$plist")
test "$min" = "10.0" || {
  echo "FAIL: the watch app's minimum is $min, not watchOS 10.0 — it would no longer install on Apple Watch SE (1st generation), Series 4 or Series 5"
  exit 1
}
echo '  ok: "MinimumOSVersion" => "10.0"'

echo "==> Assert the iPhone app may look at the local network"
# Without these two, sharing a match fails at runtime with nothing in the UI to explain it.
iosplist="$APP/Info.plist"
check_ios() {
  plutil -p "$iosplist" | grep -q "$1" || { echo "FAIL: expected $1 in iOS Info.plist"; exit 1; }
  echo "  ok: $1"
}
check_ios 'NSLocalNetworkUsageDescription'
check_ios 'NSBonjourServices'
check_ios '"_rekkert-score._tcp"'
check_ios '"ITSAppUsesNonExemptEncryption" => false'

echo "==> Assert the iPhone app may keep talking with the screen off"
# Without these the app is suspended on lock and the two watches quietly stop agreeing on the
# score — which is the whole reason the Bluetooth transport exists.
check_ios 'bluetooth-central'
check_ios 'bluetooth-peripheral'
check_ios 'NSBluetoothAlwaysUsageDescription'
check_ios 'NSHealthShareUsageDescription'
check_ios 'NSHealthUpdateUsageDescription'

echo "==> Assert a TV gets the board rather than a copy of the phone"
# Before iOS 27 UIKit builds the TV's scene from this entry alone; without it the TV is black.
check_ios '"UIWindowSceneSessionRoleExternalDisplayNonInteractive"'
check_ios '"UISceneDelegateClassName" => "Rekkert.BoardSceneDelegate"'

echo "==> Assert a scanned code opens the app and the app may scan one"
# Without the domain the QR code in the share sheet opens the website instead of the app, and
# without the camera key the join sheet's scan button crashes the app.
check_ios 'NSCameraUsageDescription'
plutil -p Derived/Entitlements/Rekkert.entitlements | grep -q '"applinks:rekkert.natten.dev"' \
  || { echo "FAIL: no associated domain in Rekkert.entitlements"; exit 1; }
echo "  ok: applinks:rekkert.natten.dev in Rekkert.entitlements"

echo "==> Assert the watch app carries the same version as the iPhone app"
# The watch app used to generate its own plist and so could not drift. Now that it is
# written out, a forgotten $(MARKETING_VERSION) pins it at 1.0 (1) — which App Store Connect
# rejects by email an hour after the upload.
for key in CFBundleShortVersionString CFBundleVersion; do
  ios=$(plutil -extract "$key" raw -o - "$iosplist")
  watch=$(plutil -extract "$key" raw -o - "$plist")
  test "$ios" = "$watch" || { echo "FAIL: $key is $watch on the watch, $ios on the phone"; exit 1; }
  echo "  ok: $key matches ($ios)"
done
ios=$(plutil -extract RekkertCommit raw -o - "$iosplist")
watch=$(plutil -extract RekkertCommit raw -o - "$plist")
test -n "$ios" || { echo "FAIL: the iOS app was built without its commit"; exit 1; }
test "$ios" = "$watch" || { echo "FAIL: RekkertCommit is $watch on the watch, $ios on the phone"; exit 1; }
echo "  ok: RekkertCommit matches ($ios)"

echo "==> Assert the Live Activity extension is embedded and configured"
# Without the plist key the request is refused at runtime, and without the extension there is
# nothing to draw it: either way the Lock Screen stays empty and nothing says why.
WIDGETS="$APP/PlugIns/RekkertWidgets.appex"
test -d "$WIDGETS" || { echo "FAIL: widget extension not embedded at $WIDGETS"; exit 1; }
check_ios '"NSSupportsLiveActivities" => true'
widgetsplist="$WIDGETS/Info.plist"
for expected in '"CFBundleIdentifier" => "dev.natten.rekkert.widgets"' '"NSExtensionPointIdentifier" => "com.apple.widgetkit-extension"'; do
  plutil -p "$widgetsplist" | grep -q "$expected" || { echo "FAIL: expected $expected in extension Info.plist"; exit 1; }
  echo "  ok: $expected"
done
for key in CFBundleShortVersionString CFBundleVersion; do
  ios=$(plutil -extract "$key" raw -o - "$iosplist")
  widgets=$(plutil -extract "$key" raw -o - "$widgetsplist")
  test "$ios" = "$widgets" || { echo "FAIL: $key is $widgets in the extension, $ios on the phone"; exit 1; }
  echo "  ok: extension $key matches ($ios)"
done

echo "==> Assert both apps may talk to Health"
# Checked where Tuist writes them rather than on the signed bundle: a simulator build with no
# team signs ad-hoc, and the entitlements it applies live in a -Simulated.xcent that codesign
# does not report. These files are what feed both, so a dropped line in Project.swift is
# caught here whether or not anybody has a team set.
for entitlements in Derived/Entitlements/Rekkert.entitlements Derived/Entitlements/RekkertWatch.entitlements; do
  test -f "$entitlements" || { echo "FAIL: no entitlements at $entitlements"; exit 1; }
  plutil -p "$entitlements" | grep -q '"com.apple.developer.healthkit" => true' \
    || { echo "FAIL: no HealthKit entitlement in $entitlements"; exit 1; }
  echo "  ok: HealthKit entitlement in $(basename "$entitlements")"
done

# healthkit here would delist the app from every iPad, and this one ships for iPad too.
if plutil -p "$iosplist" | grep -A5 UIRequiredDeviceCapabilities | grep -qi healthkit; then
  echo "FAIL: healthkit in UIRequiredDeviceCapabilities takes the app off every iPad"
  exit 1
fi

# App Review turns down a build whose Health use is not named as Apple Health, and the
# permission sheet is the one screen every user of it sees.
for target in "$plist" "$iosplist"; do
  for key in NSHealthShareUsageDescription NSHealthUpdateUsageDescription; do
    plutil -extract "$key" raw -o - "$target" | grep -q 'Apple Health' \
      || { echo "FAIL: $key in $(dirname "$target" | xargs basename) does not say Apple Health"; exit 1; }
    echo "  ok: $key in $(dirname "$target" | xargs basename) says Apple Health"
  done
done

# Apple's icon is added by hand, under Apple's terms, so nothing else would notice it gone.
for catalog in App/Resources/Assets.xcassets WatchApp/Resources/Assets.xcassets; do
  find "$catalog/AppleHealth.imageset" \( -name '*.png' -o -name '*.pdf' -o -name '*.svg' \) 2>/dev/null | grep -q . \
    || { echo "FAIL: Apple Health icon missing from $catalog; see specs/002-healthkit-ui-disclosure T002"; exit 1; }
  echo "  ok: Apple Health icon in $catalog"
done
echo "  ok: healthkit is not a required capability"

echo "==> Assert both apps ship a privacy manifest"
# App Store Connect rejects an upload that uses UserDefaults without declaring a reason,
# and the failure arrives by email long after the build. Both bundles carry the sources
# that touch it, so both need the file — and it has to reach the bundle root.
for manifest in "$APP/PrivacyInfo.xcprivacy" "$WATCH_APP/PrivacyInfo.xcprivacy"; do
  test -f "$manifest" || { echo "FAIL: no privacy manifest at $manifest"; exit 1; }
  plutil -p "$manifest" | grep -q 'NSPrivacyAccessedAPICategoryUserDefaults' \
    || { echo "FAIL: $manifest does not declare UserDefaults"; exit 1; }
  echo "  ok: ${manifest#"$APP/"}"
done

echo "==> All checks passed"
