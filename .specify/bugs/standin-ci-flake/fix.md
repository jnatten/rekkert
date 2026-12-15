# Bug Fix: A watch's own join gives up on a slow runner, and then takes the host's match without becoming a guest

- **Slug**: standin-ci-flake
- **Fixed**: 2026-12-14
- **Assessment**: ./assessment.md
- **Status**: applied (verified locally, idle and under load; still to be confirmed on GitHub Actions)

## Summary

The fix has two parts:

- **The app.** A watch, or a phone, that calls off a join while it holds nothing no longer takes
  the host's late answer as a match of its own. The decision is to ignore it: the watch stays on
  no match, and its "not found" stands.
- **The tests.** The stand-in in `WatchStandInTests`' own fixture now times its waits on a
  simulated, turn-counting clock instead of the wall clock. A busy runner can no longer make it give
  up before the host has had the chance to answer. That give-up was what made the three tests fail
  on CI.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `Packages/RekkertKit/Sources/RekkertSync/MatchStore.swift` | modified | New `joinCalledOff`. `cancelJoining()` sets it when a join was under way on an empty store. `beginJoining()`, `configure()` and a match handed on by the pair clear it. In `case .snapshot`, an empty store with `joinCalledOff` ignores a match that did not come from its paired device. |
| `Packages/RekkertKit/Tests/RekkertSyncTests/WatchStandInTests.swift` | modified, added test | `TickClock`: each stand-in tick moves the clock on by the tick, whatever the real wait, and sleeps a fiftieth of it. The fixture's `WatchStandIn` gets `now:`/`sleep:` from it, with a 100 ms tick (20 ms on the wall clock before). New `aWatchThatGaveUpDoesNotTakeTheHostsLateAnswer`. `aPhoneThroughOnAnotherCodeIsNotTheJoinLanding` also lengthens `ownWait`. `leavingForgetsTheCode` waits for the watch to let go instead of assuming 400 ms is enough. |

## Diff Highlights

```swift
// MatchStore.cancelJoining()
if isJoining, log.isEmpty { joinCalledOff = true }

// MatchStore, case .snapshot, before "an empty store is handed the match"
} else if log.isEmpty, joinCalledOff, !packet.isFromPairedDevice {
    // The host's answer to a join this end has already called off: taken as a
    // hand-off it would sit here as a match of its own that nobody scores with, under
    // the "not found" just said.
} else if log.isEmpty {
    joinCalledOff = false
    log = incoming
```

```swift
// WatchStandInTests: the stand-in's clock
func sleep(_ duration: Duration) async {
    try? await Task.sleep(for: duration / 50)
    lock.withLock { elapsed += duration }
}
```

## Tests Added or Updated

- `WatchStandInTests.aWatchThatGaveUpDoesNotTakeTheHostsLateAnswer`. The stand-in gives up
  (`ownWait` 300 ms, no host on the radio). The host's snapshot then arrives over the watch's own
  link. The watch stays on no match, and `joining` stays `.failed(.notFound)`.
- `WatchStandInTests.aPhoneThroughOnAnotherCodeIsNotTheJoinLanding`: `ownWait` is 30 s as well as
  `phoneWait`, so its fixed 200 ms pause still means "nothing settled the join" once the stand-in's
  clock runs faster than the wall clock.
- `WatchStandInTests.leavingForgetsTheCode` waits for `watch.state == nil` with `eventually`
  before its fixed pause. The pause stays for the check that nothing was dialled.
- The three tests that failed on CI (`aWatchWithNoPhoneJoinsTheHostItself`,
  `aJoinOnItsOwnRadioIsSaidOnceTheHostsMatchIsOnTheWrist`,
  `aPhoneThatFollowedItsWatchOntoAMatchCanLeaveIt`) keep their expectations unchanged.

## Local Verification

- New test before the `MatchStore` change: **failed** at `WatchStandInTests.swift:442–443`. The
  watch held the host's session id and a state. After the change: passes.
- `swift test --package-path Packages/RekkertKit --skip <long suites>`, on a quiet machine: **1,148
  engine tests and 645 sync tests pass**.
- `swift test … --no-parallel --filter 'RekkertSyncTests\.(StandInDelayTests|OlderHostTests)/'`:
  passes.
- `WatchStandInTests`, idle: passed in every run, 29 tests in about 1.35 s.
- **Under load.** The earlier assessment's recipe: 26 busy loops, then
  `--filter "GuestWristTests|WatchStandInTests|RelayedPointTests"`.

  | Code | Result |
  |---|---|
  | Before (wall clock) | Failed 2 of 3. `WatchStandInTests.swift:178, 179, 184, 187, 221, 242` and the phone-follows-watch checks (`:592, 599, 600`, which were `:566, 573, 574`) in one run, and `:314` in another. These are the CI lines. |
  | Final code | **Passed 5 of 5.** |

## Deviations from Assessment

- **The guard is keyed on a join called off, not on roles.** The assessment's first shape was "a
  store that is neither guest nor host, whose pair is not a guest, not joining and not standing in
  ignores a match from a shared-session link". It made two dozen sync tests fail, including
  `SyncTests.aColdWatchPicksUpTheSessionFromASnapshot`, `anEmptyPeerIsNotAConflict`, `StarTests`,
  `FarewellTests` and `LateJoinerTests`. Many links, in the tests and in the pair, are not marked
  as the paired device, so "not from the pair" does not mean "a stranger's link". The narrower
  `joinCalledOff` only covers the case at hand, a join this end gave up while it held nothing. It
  leaves every other hand-off as it was.
- **The simulated clock counts turns.** The assessment pointed at the radio clock the shared
  harness uses. This fixture has no radio clock: its links are plain loopbacks. So the stand-in
  gets a clock that moves on by one tick each time it sleeps one, at 50× the wall clock. A 20 ms
  tick let the stand-in's own deadlines (`phoneWait`, `grace`, the 300 ms `ownWait`) crawl on a
  starved main actor, and other tests then failed under load. A 100 ms tick, still finer than the
  app's 2 s and the harness's 1 s, fixed that.
- **Scope.** Two existing tests in the same file changed: `aPhoneThroughOnAnotherCodeIsNotTheJoinLanding`
  (`ownWait`) and `leavingForgetsTheCode` (`eventually`). Both had relied on wall-clock timings.

## Follow-ups

- Confirm on GitHub Actions: push, and check `WatchStandInTests` over the next several `test.yml`
  runs.
- The fixture's other fixed `Task.sleep` pauses all guard "nothing happened" checks, which a faster
  stand-in clock makes stricter. A future test that needs something to have happened should use
  `eventually`, as `leavingForgetsTheCode` now does.
- `QuietChildTests`, `OneRadioTests` and `PerParticipantDeliveryTests` still use real-time budgets
  (follow-up from `ci-load-sharing-flakes`).
