# Bug Verification: A watch's own join gives up on a slow runner, and then takes the host's match without becoming a guest

- **Slug**: standin-ci-flake
- **Tested**: 2026-12-15
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: partial

## Summary

Locally, both parts of the bug are gone:

- **The CI symptom.** The load recipe that reproduces it (26 busy loops on the three sharing suites)
  passed 6 of 6, where the unfixed code failed 2 of 3 on the CI lines.
- **The late answer.** A watch that has given up its join no longer takes the host's late answer;
  the new test that stages it failed before the fix and passes now.

The full gate passes with no regressions. The result is *partial* only because the bug was seen
on GitHub Actions, and the fix has not run there yet.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction of the CI symptom (post-fix) | 26 × `(while :; do :; done) &`, then 6 × `swift test --skip-build --filter "GuestWristTests\|WatchStandInTests\|RelayedPointTests"` | pass | 6/6 green (43 tests, 23–34 s each). Before the fix the same recipe failed 2/3, on `WatchStandInTests.swift:178, 179, 184, 187, 221, 242`, the phone-follows-watch checks, and `:314` (see fix.md). |
| Reproduction of the late answer (post-fix) | `--filter aWatchThatGaveUpDoesNotTakeTheHostsLateAnswer` | pass | Failed at `:442–443` before the `MatchStore` change (fix.md). |
| New / updated tests | `--filter WatchStandInTests`, idle, ×3, and the six named tests on their own | pass | 29 tests in about 1.35 s each run. Passing: the three CI tests, the new test, and the two adjusted (`aPhoneThroughOnAnotherCodeIsNotTheJoinLanding`, `leavingForgetsTheCode`). |
| Regression suite | `scripts/verify.sh` | pass | Exit 0. 1,148 engine tests and 645 sync tests green. The 21 long simulations pass with their existing known issues (T059 timing checks). Both apps build. Embedding, plists, Health and the privacy manifest are asserted. |
| Lint / type-check | `verify.sh`'s board-animation grep, and the Swift 6 compiler via both app builds | pass | "every animation on the board is off for the watch". |
| Confirmation on GitHub Actions | push, then watch `test.yml` | not-run | Needs a push, which is the user's to make. |

## Output Excerpts

```
run 1: Test run with 43 tests in 6 suites passed after 23.225 seconds.
…
run 6: Test run with 43 tests in 6 suites passed after 33.640 seconds.

✔ Test run with 1148 tests in 112 suites passed after 24.783 seconds.
✔ Test run with 645 tests in 110 suites passed after 72.186 seconds.
━ Test run with 21 tests in 10 suites passed after 717.691 seconds with 37 known issues.
==> All checks passed
```

## Residual Risks

- **Not yet seen on CI.** The local load recipe stands in for a busy hosted runner. It reproduced
  the CI lines before the fix, but it is not the runner itself. The flake was intermittent there,
  about once in several runs, so several green runs are needed before calling it gone.
- **The stand-in's simulated clock runs at 50×.** The fixture's fixed `Task.sleep` pauses now span
  far more stand-in time. All of them guard "nothing happened" checks, which this makes stricter,
  and all pass. A future test that relies on a wall-clock pause for something to have happened
  should use `eventually`.
- **The `MatchStore` guard only acts after a join called off on an empty store.** Every other
  hand-off is unchanged, and the full sync suite confirms it. A store that calls off a join and is
  then legitimately handed a match by a non-paired link, without joining or configuring in
  between, would now ignore it. No such path exists in the app today.

## Recommendation

Hold, then close. Push the fix and watch `test.yml`. If `WatchStandInTests` stays green over the
next several runs, close the bug. If it fails again, rerun `/speckit-bug-assess` with that run's
log.
