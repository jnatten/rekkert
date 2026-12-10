# Bug Assessment: A watch's own join gives up on a slow runner, and then takes the host's match without becoming a guest

- **Slug**: standin-ci-flake
- **Created**: 2026-12-10
- **Source**: pasted text, plus the GitHub Actions run it names, read with `gh run view 48489347139 --log-failed` and `--log` (host `github.com`, policy branch: `allowlisted`)
- **Verdict**: valid
- **Severity**: medium

## Report (verbatim or summarized)

> CI flake: three WatchStandInTests failed on run 48489347139 (commit 2ebab9c, branch
> 007-interface-refresh) — aWatchWithNoPhoneJoinsTheHostItself (WatchStandInTests.swift:179
> watch.role == .guest, :184 host points, :187 watch points),
> aJoinOnItsOwnRadioIsSaidOnceTheHostsMatchIsOnTheWrist (:221 joined == [host sessionID]),
> aPhoneThatFollowedItsWatchOntoAMatchCanLeaveIt (:566 phone.canEndSession == false, :573/:574
> state == nil). Same code passed CI on 97396a6 and cef1b7e and passes locally every time. In
> the first test the watch held the host's sessionID but never became a guest and no points
> crossed for 10 s. Hypothesis: the host's match reaches an idle watch over its own radio link
> before the watch store has begun joining, so it is taken as an automatic hand-off (no role =
> .guest) and the join answer is spent. Earlier similar flakes fixed in 296c2d7 (see
> .specify/bugs/ci-test-flakes/).

What the run shows:

- [Run 48489347139](https://github.com/jnatten/rekkert/actions/runs/48489347139) is `test.yml` on
  `2ebab9c` (the Home change, which touches only `App/`). It failed with 7 issues, all in
  `WatchStandInTests`.
- `:178`, the watch holding the host's session id, passed. `:179`, its role being guest, failed.
  So did both point checks that follow (`:184`, `:187`).
- The suite took **15.5 s**. On the two green runs before it, on `97396a6` and `cef1b7e`, it took
  5.2 s and 4.8 s, with the same engine and sync code. The two failing join tests each used up
  three 5 s `eventually` deadlines.
- Other suites in the same run were 10–15 % slower than in the green run, for example "How many
  guests a match takes" 17.6 s against 15.2 s. Only this suite tripled.
- The same expectations (`:179`, `:184`, `:187`, `:221`, `:566`, `:573`, `:574`) are listed in
  `.specify/bugs/ci-load-sharing-flakes/assessment.md` (2026-11-11) as failing under a saturated
  CPU. That fix's notes (`fix.md`, follow-ups) leave this suite's own `Court` fixture "on the
  machine's clock" and name moving it onto a test clock as still to do.

## Symptom

On a busy CI runner, a watch joining a host on its own radio sometimes ends up holding the host's
match without being its guest. It neither sends nor receives points, and the join is never
reported. Expected: the watch joins as a guest, or its join fails cleanly and leaves it on no
match.

## Reproduction

1. Push to any branch and let `test.yml` run. The three tests fail occasionally, when the runner is
   slow while the parallel pass is running.
2. Locally, the suite passes every time on an idle machine: 3/3 here, 28 tests in about 1.35 s. It
   also passed 8/8 with 13 `yes` processes running, which load the cores but not the main actor
   this suite runs on.
3. The earlier assessment reproduced these exact lines 3/3 with 26 busy loops
   (`for i in $(seq 1 26); do (while :; do :; done) & done`) while running
   `GuestWristTests|WatchStandInTests|RelayedPointTests`.
4. Not yet done, but deterministic and the first step of the fix: give the fixture a stand-in whose
   `ownWait` runs out before the host's answer lands, then let the answer arrive. If the watch
   ends up with the host's session id and a role other than guest, the late answer is confirmed
   as the second half of the symptom. [NEEDS CLARIFICATION: confirm with that test before
   changing `MatchStore`.]

## Suspected Code Paths

- `Packages/RekkertKit/Tests/RekkertSyncTests/WatchStandInTests.swift:15–17`. `quick` gives
  `phoneWait` 1 s and `ownWait` 3 s.
- `Packages/RekkertKit/Tests/RekkertSyncTests/WatchStandInTests.swift:135`. The fixture's
  `WatchStandIn` is built without `now:`/`sleep:`, so it measures `ownWait` in wall-clock time.
  The stores, the `LoopbackTransport` pairs and the fixture's `Radio` run at whatever pace the main
  actor gets, so under load the 3 s run out before the host's answer comes back.
- `Packages/RekkertKit/Sources/RekkertSync/WatchStandIn.swift:546–551` (`.giveUp`).
  `sharing.cancelJoining()` stands the links down, then `joining = .failed(.notFound)`. The
  store is no longer joining.
- `Packages/RekkertKit/Sources/RekkertSync/SharedSession.swift:592–595` (`cancelJoining`). It
  stands down and drops the standby code. It does not stop a snapshot already on its way being
  handled.
- `Packages/RekkertKit/Sources/RekkertSync/MatchStore.swift`, `case .snapshot`, the
  `else if log.isEmpty { log = incoming … }` branch, about 2441–2470. A store with nothing on that
  is not joining takes any match it is sent and keeps its role. This is "a phone with nothing on
  it is handed a peer's match", right for a pair and for a guest between matches. A watch that has
  just given up has neither role and is not joining, so the late answer from the host is taken the
  same way. It holds the match as solo, with its links going down, and never calls
  `announceJoined()`.
- `Packages/RekkertKit/Tests/RekkertSyncTests/WatchStandInTests.swift:175–187, 221, 561–574`. The
  three tests wait 5 s for the join with `eventually`. Once the stand-in has given up, nothing
  more happens, so every wait after it runs to its deadline.

## Root Cause Hypothesis

**High confidence, test fixture.** This suite's `Court` measures the stand-in's 3 s `ownWait` on
the wall clock, while the join it times depends on how busy the main actor is. On a slow runner
the join takes longer than 3 s, and the stand-in gives up before it lands. This is the cause the
`ci-load-sharing-flakes` fix found for `GuestWristTests` and fixed there by handing the stand-in
the radio clock. It left this fixture as a follow-up.

**Medium confidence, app behaviour.** What follows the give-up is a real, if rare, gap in the app.
The host's answer, already in flight, reaches a store that is no longer joining and has nothing
on. That store takes it as a hand-off and keeps its role, instead of joining or ignoring it. In the
app, `ownWait` is 20 s and longer than the 14 s search, so this needs the answer to land just
after a 20 s give-up. The result would be a wrist showing the host's match that it cannot score
on, and that never says it joined.

## Proposed Remediation

**Preferred**, in two steps, test first:

1. **Steady the fixture.** Give `WatchStandInTests`' `Court` the same kind of clock the harness
   uses: `WatchStandIn(…, now:, sleep:)` on a test clock that runs faster than the wall clock and
   can't be stalled by the main actor being busy elsewhere. If that is too heavy, widen `quick`:
   `ownWait` well beyond the `eventually` budgets (say 30 s; only `aWatchThatFindsNothingSaysSo`
   needs a give-up, and it sets its own 300 ms), and raise the join waits to `eventually(within:
   15)`. Polling returns as soon as the join lands, so this costs nothing when the tests pass.
2. **Close the late-answer gap.** First, a test that makes the stand-in give up and then delivers
   the host's snapshot (reproduction step 4). If it shows the solo hand-off, guard the
   `log.isEmpty` branch: a store that is neither guest nor host, whose pair is not a guest, that
   is not joining and not standing in, does not take a match from a shared-session link. That
   traffic can only be what is left of a join it gave up or a sharing it left. The watch then
   stays on nothing and shows "not found", which matches what it already said.

**Alternatives**:

- Treat the late answer as the join landing: become a guest and announce it, since the code was
  typed. It's friendlier, but it overturns a "not found" already on screen, and it needs the
  stand-in to undo its `.failed`.
- Only widen the timings (step 1, second option) and leave `MatchStore` alone. It is the smallest
  change and ends the flake, but it leaves the app's rare solo hand-off in place.

**Files likely to change**:

- `Packages/RekkertKit/Tests/RekkertSyncTests/WatchStandInTests.swift` (the fixture's clock or
  `quick`, the join deadlines, and the new late-answer test)
- `Packages/RekkertKit/Sources/RekkertSync/MatchStore.swift` (the guard in the `log.isEmpty`
  branch, only if step 2's test fails)
- possibly `Packages/RekkertKit/Sources/RekkertSync/SharedSession.swift` (if the guard belongs
  where joining is cancelled instead)

**Tests to add or update**:

- `aWatchThatGaveUpDoesNotTakeTheHostsLateAnswer`. The stand-in gives up, the host's snapshot
  arrives, and the watch has no match (or, under the alternative, is a guest), never solo on the
  host's.
- The three failing tests keep their expectations, on the steadier fixture.
- Run `WatchStandInTests` ×5 with 26 busy loops (the earlier recipe), and expect 0 failures.

## Risks & Considerations

- **Principle II (convergence).** The `log.isEmpty` branch is how idle devices and guests between
  matches pick up matches. Any guard there must keep every existing hand-off. The pair
  (`isFromPairedDevice`), a guest's next match, and a watch standing in for a guest phone must
  stay green, including in `GuestWristTests`, `HostWatchSharingTests`, `OwnWatchTests`,
  `RelayedPointTests` and `SyncTests`.
- On the wall clock, the fixture's waits stay load-sensitive however wide they are. The test
  clock is the lasting fix, and the widening is the cheaper fallback.
- The long simulations and the app are untouched by step 1, which is test-only.

## Decisions

Answered by the user on 2026-12-14:

- A late answer from the host after the watch has given up is **ignored**. The watch stays on no
  match and keeps saying "not found" (the preferred remediation, not the alternative).
- The fixture moves onto a **simulated clock** (`WatchStandIn(…, now:, sleep:)`), not the widened
  `quick` timings.
