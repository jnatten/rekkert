# Contract: Feature Inventory

The yardstick for FR-005 and SC-001: everything the classic look shows and lets a player do,
screen by screen, as of commit `890e0c5`. It was read from the code, not from memory.

How it is used:

- Every bullet under **Shows** and **Actions** is a checklist item. A new-look screen is done
  when each item from the classic screens it replaces is either on it, or is listed in
  [screens.md](screens.md) as moved, with where it went.
- A rearrangement that drops an item is a defect, not a design choice (FR-003, FR-005).
- The classic look is checked against the same list once the switch is in, to show it is
  unchanged (FR-021).
- Items marked as gaps or inconsistencies are today's behaviour. The new look keeps the
  behaviour unless [research.md](research.md) D-15 lists it as fixed there.

Part 1 is the iPhone/iPad app outside play, Part 2 the in-play screens, the TV board and the
Lock Screen, and Part 3 the watch.

---

## Part 1 — iPhone and iPad: setup, history, settings, help


Conventions: `canPairWatch` = `WCSession.isSupported()` → false on iPad. `workout.isAvailable` = Health available + iPhone + watch paired + Rekkert installed on watch. All Demo switches are DEBUG only. Screens below Home are pushed on Home's single `NavigationStack` (`HomeRoute`); no split view on iPad.

---

### Home (`App/Sources/Views/HomeView.swift` + `SharingSection.swift`, `ConnectionBadge.swift`)
- **Reached from**: RootView root whenever no session is live, not warming up, and no unacknowledged result (`lastResult`). Unreachable mid-match: everything under it (History, Players, Workouts, Settings) is too.
- **Shows**:
  - Nav title "Rekkert" (large).
  - **Presets** section (only if any presets): row per preset = mode symbol, name, summary caption (e.g. "Best of 3 · Golden point", "Americano · 8 players · 2 courts · …", "Friendly · 5 players · first to 6 · N rules"). Footer: SharedWithLine (when hosting) + text: edit mode "Drag to reorder. Tap one to change it."; iPhone "Saved setups, ready on your Apple Watch in the same order. Press and hold one to edit or rename it."; iPad "Saved setups. Press and hold one to edit or rename it."
  - **Start** section: 6 modes, each symbol + title + subtitle: Match ("Games, sets and match"), Points ("One round, counted 1, 2, 3 to a target"), Winner court ("Games until the whistle, round after round"), Friendly ("Rotating teams, match after match"), Americano ("Everyone partners everyone"), Mexicano ("Re-paired by standings each round"). Footer: SharedWithLine ("Shared with N on 123 456", only when hosting).
  - **Play together** section (SharingSection), 3 states:
    - Not sharing: "Share" row (subtitle "Others at the court follow and score your matches until you stop"); "Join a match" ("Scan or type the host's code"); "Join again" ("Back on 123 456, no code to type") only if a kept guest code exists.
    - Hosting: "Sharing on 123 456" row with "N of M on · until you stop"; "Stop sharing" (destructive, xmark.circle).
    - Guest between matches: "On X's sharing" / "Waiting for X's next match" (or generic host wording); "Leave" (destructive).
    - Footer: "Everyone at the court sees the same scoreboard… 30 minutes go by with no match on."
  - **Workout** section (only if `workout.isAvailable`): header "Workout" + Apple Health mark (icon + "Apple Health"). Rows: when tracking, "Hold the workout"/"Pick it back up" (pause.circle/play.circle, subtitle explains); main row "Start a workout"/"Starting a workout…"/"Stop the workout" with subtitle "On your Apple Watch"/"Waiting for your Apple Watch"/"Running on…"/"Paused on…". Footer = failure text ("Turn on Apple Health access for Rekkert in Settings." / "Couldn't start on your watch") or long explanation.
  - **History** section (only if history non-empty OR stored workouts): "Past matches" + "Players" (only if history non-empty); "Workouts" (only if workouts stored).
  - Toolbar leading: ConnectionBadge (iPhone only; green applewatch.radiowaves… "Watch connected" / grey applewatch.slash "Watch not reachable"; not tappable); SharingBadge (only while sharing: person.2.fill accent if peers>0 else grey; person.2.slash + pulse when reconnecting; orange + "Bluetooth off"/"Bluetooth not allowed" text or host-out-of-reach time).
  - Toolbar trailing: Edit/✓ (only if presets), "How Rekkert works" (questionmark.circle), "Settings" (gearshape).
- **Actions**:
  - Tap preset → starts it immediately (no sheet; preset's own warm-up). If a guest on someone's sharing → step-off confirmation "Start your own match? This takes you off X's sharing." [Start anyway (destructive) / Cancel].
  - Long-press preset → context menu: Edit… (opens NewSession editor sheet), Rename… (alert with text field, Cancel/Save; empty name ignored), Delete (destructive, **no confirmation**).
  - Swipe-left preset → Delete (no confirmation).
  - Toolbar Edit → edit mode: delete buttons, drag handles to reorder (order syncs to watch), tap a preset opens its editor; ✓ (`role: .confirm`) exits. Edit mode auto-exits when last preset deleted.
  - Tap mode row → NewSession sheet for that mode.
  - Share → starts hosting and opens ShareCodeSheet. Sharing-on row → ShareCodeSheet. Stop sharing → confirmation dialog "Stop sharing? Everyone else stops following your matches." [Stop sharing].
  - Join a match → JoinMatchSheet. Join again → rejoins kept code directly (no sheet).
  - Leave (guest) → confirmation "Leave X's sharing? Your watch leaves too." (iPad omits watch clause) [Leave].
  - Workout rows: Start (may show HealthExplainer first, then Health permission), Stop, Hold/Pick back up. Start disabled while starting.
  - SharingBadge tap: host → ShareCodeSheet; guest lost/reconnecting/radio trouble → JoinMatchSheet; otherwise not tappable.
  - "?" → HelpSheet (app-wide). Gear → push Settings.
  - History links push HistoryView / PlayersView / WorkoutsView.
- **Platform/size notes**: plain inset List, same on iPad. iPad: no ConnectionBadge, no Workout section, preset footer wording drops watch. Codes read digit by digit for VoiceOver ("Sharing on 4 8 2 9 1 5, N of M on"); guest row combined into one element. AppleHealthMark must never be inside a button/link (Apple rule, comment in `Shared/AppleHealthMark.swift`).
- **Demo switch**: default launch. `-rekkert-demo-presets` seeds 4 presets; `-rekkert-demo-portrait`; `-rekkert-demo-share-empty <code>` hosting state; `-rekkert-demo-workout-follow ask` makes workout section appear on simulator (`pretendsAvailable`), plus `-rekkert-demo-workout` / `-rekkert-demo-workout-paused` for tracking rows (alone they do not unhide the section).

---

### New session / Edit preset sheet (`App/Sources/Views/NewSessionView.swift`)
- **Reached from**: Home mode row (new); Home preset context menu Edit… / edit-mode tap (`init(editing:)`); HistoryDetail "New tournament, same players" (`init(mode:from:)`, names copied with fresh IDs, name/config/ladder copied).
- **Shows (common)**:
  - Inline nav title = mode title. Toolbar: Cancel; Start (new; disabled unless `canStart`) or Save (editing; disabled unless `canStart` and preset name non-empty).
  - Top section SharedWithLine when new and this phone is hosting.
  - Editing: "Name" preset field section at top (footer "Changes reach your Apple Watch too." on iPhone). New: "Save as preset" section at bottom: "Preset name" field; footer: empty → "Name this setup to save it. Saved presets can be started from your Apple Watch…" (iPad: shorter); named → "“X” will be saved and can be started from either device." / "…will be saved."
  - Warm-up toggle section ("Opens on a timer with no score, until you start the game."). New: defaults to last used value (UserDefaults `newSessionWarmup`); editing: preset's value.
  - Keyboard accessory bar: in player/team-player fields, up to 8 roster names matching what's typed (bordered chips, horizontal scroll) + "Done"; in name/preset fields just "Done".
- **Match (traditional)**: Sport segmented Padel/Tennis · Teams section: Doubles/Singles segmented; doubles = per side colour dot + "Team name" (headline; defaults Us/Them) + "Player 1", "Player 2"; singles = colour dot + "Player 1"/"Player 2"; header "Teams"/"Players"; footer "Player 1 serves first for their side." / "Player 1 serves first." · Scoring: "At 40–40" picker Deuce/Golden point/Star point + caption explanation · Format: "Sets to win" stepper 1–5 (def 2), "Games per set" 1–9 (def 6), "Tiebreak at N–N" toggle (def on), "Super tiebreak in deciding set" toggle (10-pt; disabled when sets to win <2), "Swap sides" picker Never/Odd games/Every set; footer explanation only when not Never (special wording for one-set match).
- **Points**: Teams section (as above) · Points: "Play to" picker 16/21/24/32 (+ current custom value), "Target" stepper 2–99, "Ends when" Total points played/First to target, "Serves each" stepper 1–5 (def 2); footer = target + serve explanation. No sport/scoring sections.
- **Winner court**: "Courts" segmented Our court/All courts + footer.
  - Our court: Sport · Teams · Scoring (At 40–40 + caption; footer "Games run on and on…").
  - All courts (ladder): Players section first (with "Pair N" caption beside names when Fixed pairs) · Played before chips · "Winner court" section: Name field, "Courts" stepper 1–8, "Partners" picker Fixed pairs/Split after each round, "First round" picker Random/As listed; footer per partners · Sport · Scoring: "Rounds" segmented Timed/A match; Timed → "Round length: N min" stepper 1–60 (def 12); A match → sets/games/tiebreak/super-tiebreak rows; At 40–40 + caption; footer per timed. Players footer: "At least 4 players are needed." / "Fixed pairs need an even number of players." / "Everyone plays every round." / "N pairs|players sit out each round, rotating fairly, and come back in on the bottom court."
- **Friendly**: "Friendly" section Name field · Players section (footer: "At least 2…" / "Doubles|Singles, and everyone plays every round." / "…so N sit out each round — whoever has sat out least plays next.") · Played before chips · Pairing section (see PairingRulesSection) · Sport · Scoring · Format (default sets to win 1).
- **Americano / Mexicano**: Players section · "Tournament": Name, "Courts" stepper 1–8 · Length: picker Open / Full rotation (Americano only) / Set rounds; "Rounds" stepper 1–30 when Set rounds (remembers last count, def 7); footer ("Rounds go on until you finish…" / "After round N you're asked…" / "Ends once everyone has partnered everyone. At least N rounds with P players on C courts…") · Points: Play to, "Target" stepper 4–99, Ends when, Serves each; footer · "Sit-outs": Compensation picker None / Half the target (N) / Full target (N) + caption "Players benched for a round still score this many points." · Mexicano only: "Pairing" → "Each court" picker 1+4 vs 2+3 / 1+3 vs 2+4. Players footer "At least 4…" / "Everyone plays every round." / "N players sit out each round, rotating fairly."
- **Players section (group modes)**: header "Players (N named)"; one text field per row (4 blank rows by default); "Add player" (+) button. **Played before** section (only if roster suggestions exist): horizontal row of up to 12 bordered name chips; footer "Tap to add. Press and hold to forget someone."
- **Actions**:
  - Start: if guest on someone's sharing → step-off confirmation [Start anyway / Cancel]. Start saves preset if named, remembers names in roster, saves warm-up default, configures; Friendly/Americano/Mexicano/ladder immediately draw round 1. Dismisses.
  - Save (editing) → updates preset name/config/warm-up.
  - Cancel / swipe-down → dismiss, **no unsaved-changes guard**.
  - Keyboard Return chains: team name → P1 → P2 → next side's team name → … → dismiss; singles P1 → P2 → done; session Name → first player; player → next player, **on last player Return adds a new row**; preset name → done.
  - Swipe-left player row → delete row.
  - Chip tap → fills first blank row or appends; long-press chip → menu "Forget <name>" (destructive, no confirmation; removes from roster).
  - Keyboard chip tap → fills current field and advances; Done dismisses keyboard.
  - Friendly: changing players prunes pairing rules to named players.
- **Platform/size notes**: plain Form; no iPad layout. `canStart`: Match/Points/Our court always; ladder ≥4 named (+even if fixed pairs); Friendly ≥2 named and no rule conflicts; Americano/Mexicano ≥4. Hidden state: compensation `.fixed` exists in the model with no picker tag (selection shows blank if ever loaded). Editing can't change mode.
- **Demo switch**: `-rekkert-demo-new <traditional|pointCount|winnerCourt|friendly|americano|mexicano>`; `-rekkert-demo-new-players Ada,Bob,…`; `-rekkert-demo-new-apart N`; `-rekkert-demo-new-together` (with apart = clash); `-rekkert-demo-roster` seeds Played-before chips; `-rekkert-demo-rematch` (with history, opens the rematch form from a tournament record).

---

### Pairing rules section (`App/Sources/Views/PairingRulesEditor.swift` — `PairingRulesSection`)
- **Reached from**: embedded in NewSession Friendly; in the in-play `PairingRulesSheet`.
- **Shows**: header "Pairing". <4 named players → no rows, footer "Pairing rules apply when four or more play doubles." ≥4 → a row per rule as plain text ("Ada, Bob and Cy apart" / "Ada and Bob together"; tinted primary so it reads as text, not a link) with orange exclamationmark.triangle.fill when it clashes; "Keep players apart…" (person.2.slash), "Keep two together…" (person.2). Footer: no rules → "Say who should never be partners, or who always should, to even the matches."; conflicts → one line per conflict ("X can't be kept both apart and together." etc.); else forecast if some rule can't always be kept ("X and Y can't be kept apart in N of every M rounds — whoever sits out decides." / "…in any round with these players."); plus caller notes.
- **Actions**: tap rule → PairingRuleSheet to edit; swipe-left → delete; add buttons → PairingRuleSheet for new rule.
- **Platform/size notes**: clash icon a11y "Clashes with another rule".
- **Demo switch**: `-rekkert-demo-rule-sheet apart|together` opens the sheet (first rule of that kind if any).

### Pairing rule sheet (`PairingRulesEditor.swift` — `PairingRuleSheet`)
- **Reached from**: PairingRulesSection add/edit.
- **Shows**: inline title "Keep apart"/"Keep together"; list of named players with accent checkmark on picked; footer: clash text for this rule, or "None of these will be partners. They can still play against each other." / "These two will be partners whenever both are on court. If one sits out, the other plays with whoever is drawn."
- **Actions**: tap player toggles; Together keeps max 2 (third pick drops earliest). Cancel; Done (disabled unless well-formed — apart ≥2, together =2 — and no clash).
- **Platform/size notes**: picked rows get `.isSelected` trait.
- **Demo switch**: `-rekkert-demo-rule-sheet <kind>`.

### Pairing rules sheet, in play (`PairingRulesEditor.swift` — `PairingRulesSheet`)
- **Reached from**: in-play friendly match options menu (MatchOptionsMenu), when `canEditPairingRules`.
- **Shows**: inline "Pairing rules"; PairingRulesSection with notes "Changes apply from the next round. The round being played stays as it is." + (turning rules on for the first time with older-version guests) "N phone(s) on an older Rekkert will be taken off this match…".
- **Actions**: Cancel; Save (disabled while conflicts) → `setPairingRules`.
- **Demo switch**: `-rekkert-demo friendly -rekkert-demo-pairing-rules`.

---

### Settings (`App/Sources/Views/SettingsView.swift`)
- **Reached from**: Home toolbar gear only.
- **Shows** (List, title "Settings"):
  1. Header "Full screen": toggle "Black out the colours" (moon.fill); footer (mentions board's moon button).
  2. Toggle "Score on the Lock Screen" (lock.iphone); footer differs if Live Activities are off in iOS Settings.
  3. Toggle "Call the score" (speaker.wave.2); when on: "Voice" row (current "Name (Premium|Enhanced|Compact)" or "Default") → VoicePicker; "Speed" segmented Slow/Normal/Fast. Footer.
  4. iPhone only: "Buzz on a point" picker Off/Every point/You and them (hand.tap); when not Off: toggle "Only when someone else scores", "Strength" segmented Light/Medium/Strong. Footer varies by mode.
  5. iPhone only, header "Watch": toggle "Tap anywhere to score" (applewatch) + footer.
  6. iPhone + `workout.isAvailable`, header "Workout on your watch": "When a match starts" picker Do nothing/Ask me/Start workout (figure.tennis); "When a match ends" picker Do nothing/Ask me/Stop workout (flag.checkered). Footer composed from choices.
  7. Header Apple Health mark: `HealthDisclosure.summary`; reach line (secondary) when not recording-capable: Health unavailable / "…Rekkert doesn't use Apple Health on iPad." / "Recording a workout needs an Apple Watch paired with this iPhone." / "Install Rekkert on your Apple Watch to record workouts."; link "What Rekkert saves and reads" → AppleHealthView.
  8. Link "Sharing record" (doc.text.magnifyingglass) + footer (stays on device unless shared).
  9. DEBUG: "End app as the system would" (destructive, SIGKILL, no confirm) + footer.
  10. Empty section whose footer is the commit hash (caption2 mono, tertiary).
- **Actions**: toggles/pickers apply immediately; haptic + tap-anywhere + workout cues written through store and synced to watch. Picking a non-off workout start cue may first show HealthExplainer + Health permission; setting saved only after. Navigation to Voice, Apple Health, Sharing record.
- **Platform/size notes**: iPad hides sections 4–6. iPhone with no watch paired still shows 4–5, hides 6.
- **Demo switch**: `-rekkert-demo-settings`; `-rekkert-demo-settings-apple-health` (scrolls to Health section); `-rekkert-demo-buzz [everyPoint|byTeam]`; `-rekkert-demo-workout-follow ask|automatic|start:ask,end:automatic`.

### Voice picker (`App/Sources/Views/VoicePickerView.swift`)
- **Reached from**: Settings → Voice (only visible when Call the score is on).
- **Shows**: inline "Voice"; sections by quality (Premium, Enhanced, Compact), best first; row = voice name + localized language; accent checkmark on current. If only compact voices: footer telling user to download Enhanced/Premium in iOS Settings › Accessibility › Spoken Content › Voices › English.
- **Actions**: tap row → selects voice and immediately speaks "Thirty, fifteen… Game, Blue".
- **Demo switch**: `-rekkert-demo-voices` (also turns announcer on).

### Apple Health disclosure (`App/Sources/Views/AppleHealthView.swift`)
- **Reached from**: Settings → "What Rekkert saves and reads".
- **Shows**: inline "Apple Health"; centered Apple Health mark (48pt, clear row bg); "Saved to Apple Health" (Workouts, Active energy, Resting energy, Effort — title + reason caption); "Read from Apple Health" (Workouts, Active energy, Resting energy, Effort, Heart rate, Resting heart rate, Date of birth); "When"; "Where it goes"; "Change access" (two paths).
- **Actions**: none (read-only).
- **Platform/size notes**: same content on iPad. App Review relevant (HealthKit disclosure spec 002).
- **Demo switch**: `-rekkert-demo-apple-health`.

### Health explainer sheet (`App/Sources/Views/HealthExplainer.swift`)
- **Reached from**: app-wide (RootView) before the first Health permission ask: Home "Start a workout", or Settings workout-start cue. Delayed until no other sheet is up.
- **Shows**: medium/large detents; Apple Health mark (60), "Rekkert works with Apple Health", body, footnote "Apple Health asks next…".
- **Actions**: Continue (borderedProminent, large, full width) → proceeds to system Health prompt; Not now; swipe-down = Not now.
- **Demo switch**: `-rekkert-demo-health-explainer`.

### Sharing record (`App/Sources/Views/SharingRecordView.swift`)
- **Reached from**: Settings → Sharing record.
- **Shows**: title "Sharing record"; empty → ContentUnavailableView "Nothing recorded yet" + explanation; else sections newest first, header summary lines (first semibold primary, rest plain; combined for VO); entries newest first: event kind (monospaced body) + caption "date time · Watch|iPhone · Watch link|This device|Host abcd|Guest abcd · radios".
- **Actions**: toolbar ShareLink → exports `rekkert-sharing-<day>.txt` (header: app version/build/commit, iOS, device, watch). Only way data leaves.
- **Demo switch**: none.

---

### Join a match sheet (`App/Sources/Views/JoinMatchSheet.swift`)
- **Reached from**: app-wide `model.showingJoin`: Home "Join a match"; SharingBadge (guest lost/cut off/"Rejoin"); "Still looking…" alert → "Enter a new code"; in-play match options; incoming join link (URL or Camera QR browse activity) → prefilled and auto-submitted. Opening your own share link shows ShareCodeSheet instead. Any presented sheet is dismissed first.
- **Shows** (inline title "Join a match" / "Who are you?"):
  - Entry form: warning row (exclamationmark.triangle) when joining would cost the current match: guest "You are following a shared match. Joining another one leaves it."; host "You are sharing this match [with N phone(s)]. Joining another one stops that [for them/all of them]." · "Scan the host's code" (qrcode.viewfinder; only if device supports DataScanner) · "Code" field: large-title monospaced centered, placeholder "···-···", number pad, one-time-code autofill, auto-hyphen grouping; footer "Six digits, as the host reads them out." · Join button: "Join" / "Stop sharing and join" / "Leave and join" (destructive when it steps off); disabled until valid code.
  - Searching: spinner "Looking for the match…"; joined: "Joined. Waiting for the match…".
  - Failure: ContentUnavailableView (antenna slash) with title per failure: "No match on 123-456 nearby"/"Nothing found", "Code not accepted", "Cannot see the local network", "No room on this match", "Bluetooth is off on your iPhone", "Rekkert can't use Bluetooth", "Update Rekkert to join" + advice text.
  - Who are you?: buttons for each player name in the joined match; footer "The host sees your name beside your phone, to decide what it may do."; "Just watching".
- **Actions**: type code (keyboard submit = join); Scan → push CodeScannerView; Join; Try again (resets field, refocuses); Open Settings (only for local-network blocked / not found); pick name / Just watching (identify then dismiss); toolbar Cancel (cancels in-flight join) or Skip (on who-are-you); swipe-away mid-search cancels join. Auto: remembered identity in match → identifies silently; no names → just dismisses. Scanned/linked code that would step off is shown, not sent, waiting for explicit Join.
- **Platform/size notes**: field gets focus on open.
- **Demo switch**: `-rekkert-share-join <code>` (via link path; auto-submits); `-rekkert-share-as <name>` auto-answers Who are you.

### Code scanner (`App/Sources/Views/CodeScanner.swift`)
- **Reached from**: JoinMatchSheet "Scan the host's code" (push).
- **Shows**: inline "Scan the code"; camera authorized → live VisionKit DataScanner (QR only, highlighting, bottom edge to edge); not determined → blank while system asks; denied → "Rekkert cannot use the camera" + "Allow camera access in Settings…, or go back and type it in."
- **Actions**: point camera (non-Rekkert QR codes ignored; first valid one pops back and is received); Open Settings; Back.
- **Demo switch**: none (no camera on simulator).

### Share code sheet (`App/Sources/Views/ShareCodeSheet.swift`, `JoinQRCode.swift`)
- **Reached from**: app-wide `model.showingShareCode`: Home "Share" (starts hosting) or "Sharing on…" row; SharingBadge tap when hosting; in-play match options; opening own join link.
- **Shows**: inline "Sharing"; QR of join link (200×200, dark on white always, 16pt padding, rounded; a11y "QR code for joining this match"); code text (46pt semibold monospaced, minScale 0.5, selectable); "Let them scan this with their camera, or read the code out." + invitation per default access (follow and score it / keep the score / follow); live (1 s refresh) "Nobody has joined yet" / "N of M joined" / "Looking for them again" (accent when someone on); participant list: name or "Phone N" + state "In step" (green) / "Catching up" (secondary) / "Out of reach since 14:05" (orange); access card: "New phones join as" menu picker Read-only/Only score/Full access; per guest row (name or "Phone N") menu picker "Default (X)" / Read-only / Only score / Full access, current label shows override or "Default"; footnotes "Only you can finish this match." + keep-phone-nearby/screen-won't-sleep text.
- **Actions**: change default access; per-guest override; Done; bottom bar "Stop sharing" (bordered, destructive, **no confirmation** — unlike Home) → stops and dismisses; select/copy code text.
- **Platform/size notes**: fixed 46pt code (not Dynamic Type); `safeAreaBar` bottom (iOS 26 API). Screen kept awake while sharing (RootView).
- **Demo switch**: `-rekkert-demo <mode> -rekkert-share-host <code> -rekkert-demo-share-sheet` (share-host only runs with a seeded match); `-rekkert-share-access readOnly|score|full`.

---

### Match result (`App/Sources/Views/MatchResultView.swift`)
- **Reached from**: RootView automatically when a session finishes and `lastResult` is set (replaces Home until Done).
- **Shows**: full-bleed gradient tinted with winner's team colour (accent if none); symbol trophy.fill / equal.circle.fill / flag.checkered (44pt, VO-hidden); headline (largeTitle bold, minScale 0.6); score (40pt heavy rounded mono, tinted, 1 line, minScale 0.5); detail; placings card (rank, name — #1 semibold, value + detail) when any; rounds card (round title + score, two sides with colour dots, winner semibold, "Stopped part-way", "Sitting out: …") when any. Bottom bar: Done; undo row; Stop workout; "Saved to History." / "Saved to History — undoing takes it back out."
- **Actions**: Done (borderedProminent large, tinted) → acknowledges, back to Home; "Undo last point" or "Back to the match" (arrow.uturn.backward; only if rewind available and this phone may score) → reopens match; "Stop workout" (pink, only while tracking).
- **Platform/size notes**: no nav bar/toolbar; ScrollView + bottom inset.
- **Demo switch**: `-rekkert-demo <mode> -rekkert-demo-finished` (modes: traditional, points, winnercourt, ladder, friendly, americano, mexicano).

### Effort sheet (`App/Sources/Views/EffortSheet.swift`)
- **Reached from**: app-wide after a watch workout ends (RootView; waits until nothing else is presented and no between-match question); WorkoutDetail "Effort" row.
- **Shows**: medium detent; inline "How hard was that?"; "Padel · <weekday hh:mm>" (if start known; note: says Padel though saved as tennis); big score (64pt heavy rounded, effort colour) or "–"; label Easy/Moderate/Hard/All Out or "Tap to rate"; 10-capsule EffortScale (green→red, lit to selection).
- **Actions**: tap capsule to pick (selection haptic); Skip; Save (disabled until picked). App-wide: swipe-down = skip.
- **Platform/size notes**: EffortScale is a VO adjustable element ("Effort", value "7 · Hard" / "Not rated", swipe up/down). Fixed 64pt.
- **Demo switch**: `-rekkert-demo-effort` (app-wide ask; pair with `-rekkert-demo-workouts` for a real record).

---

### History list (`App/Sources/Views/HistoryView.swift`)
- **Reached from**: Home → "Past matches".
- **Shows**: title "History" (Home calls it "Past matches"); row: title (headline); mode symbol + name · finished date+time; per-mode summary: Match = score line; Tournament = top 3 "1. Name 42 · 2. …"; Winner court = "N rounds · games a–b"; Points = "a–b · to N"; Friendly = result detail; note line (note.text icon, 1 line) if any. Empty overlay "No matches yet".
- **Actions**: tap → HistoryDetail; swipe-left Delete (**no confirmation**, no Edit button).
- **Demo switch**: `-rekkert-demo-history` (needs seeded data, e.g. `-rekkert-demo-timeline`, `-rekkert-demo-workouts`, `-rekkert-demo-players`).

### History detail (`App/Sources/Views/HistoryDetailView.swift`)
- **Reached from**: History row; PlayerStats Matches row; WorkoutDetail Matches row.
- **Shows**: inline title = record title. Outcome block (headline title2 bold; score 32pt heavy rounded tinted winner colour, minScale 0.5; detail; mode symbol+name · weekday date time). "Note" section if note. "Leaderboard" (rank, name, value + detail) when placings. Timeline (MatchTimelineSection). Tournament: section per round "Round N" / "Round N · Cancelled" (dimmed 50%): per court "Court N", two sides with court colour dot, "A & B", score in court colour; "Sitting out: …". Match: "Sets" (Set N a–b (tb)). Winner court (our court): "Rounds" (Round N a–b). Friendly: section per played round (sides with dots, names, games; "Stopped part-way"; "Sitting out: …"). Resume section footer varies (tournament / friendly / "never ran its course" / "played out to the end").  Missing record → "Nothing here".
- **Actions**: toolbar "Edit" → EditNames sheet (always available). "New tournament, same players" (tournaments) → NewSession sheet prefilled. "Resume this session" (only if resumable) → confirmation dialog "Pick this up again?" [Resume / Cancel], message adds sharing context ("It's shared with N on 123 456." or "This takes you off X's sharing."); Resume makes it the live session on phone+watch, pops back.
- **Demo switch**: `-rekkert-demo-history <index>`; `-rekkert-demo-edit-names`; `-rekkert-demo-rematch` (tournament record).

### Match timeline section (`App/Sources/Views/MatchTimelineSection.swift`)
- **Reached from**: embedded in HistoryDetail when a point timeline file exists.
- **Shows**:
  - Non-tournament (needs ≥1 timed lead step): section "Timeline": "Round" menu picker (friendly with >1 round; defaults to last); readout ("Drag across to see the score at any moment." or "hh:mm  6–4  3–2  30–15  142 bpm"); momentum chart (150pt high: stepped lead areas in team colours, game ticks, dashed set lines annotated with set score, zero line, "<Team> ahead" labels top/bottom-left, selection rule); heart-rate chart (110pt, only with workout series: zone bands, paused stretches grey, pink line, "Heart rate from Apple Health", x-axis times); stats grid (team names with dots; Points won, Longest run, "Golden points|Star points (N)" won if any played, Breaks except Points mode). Footer (iPhone, no series): "Start a workout on your watch before you play, and its heart rate…".
  - Tournament (only with workout series): section "Heart rate": chart 140pt with alternating round bands labelled "R1" or "R1 16–8" (own court score when identity known), zone bands, pink line. Non-interactive.
- **Actions**: drag/scrub across either chart (selection shared between both); round picker.
- **Platform/size notes**: fixed chart heights; y-axis gutter labels sized to "000" so plots align. VO: "Who was ahead" + "A led by up to N, B by up to M"; "Heart rate from Apple Health" + range; "Heart rate, round by round"; zone bands hidden.
- **Demo switch**: `-rekkert-demo-timeline -rekkert-demo-history 0`.

### Edit names sheet (`App/Sources/Views/EditNamesView.swift`)
- **Reached from**: HistoryDetail toolbar "Edit".
- **Shows**: inline "Edit". Group modes (tournament/friendly): "Name" field (placeholder format name or "Friendly"; footer "Leave it empty and it goes back to being called “X”."); "Players" one field each (no add/remove; footer: change applies everywhere in this match only). Side modes (match/points/winner court): "Name" field (placeholder = auto title from teams; footer "Leave it empty and it is listed under the two team names."); "Teams"/"Players": singles = colour dot + field (placeholder side name); doubles = colour dot + "Team name" (headline) + Player 1/2 (padded to two slots). "Note" multiline field 3–8 lines ("Where, who, how it went").
- **Actions**: Return-key chain through fields; Cancel; Save (always enabled) → renames + note.
- **Demo switch**: `-rekkert-demo-edit-names` (with `-rekkert-demo-history N`).

---

### Players list (`App/Sources/Views/PlayersView.swift`)
- **Reached from**: Home → Players.
- **Shows**: title "Players" + nav subtitle = period title; search field; row: name, orange triangle if name clashes ("Shares a name with somebody they played with"), caption "note · 5–3[, 1 drawn] · 9 played" or "No finished games yet", win-rate % bold right. Overlays: spinner (loading); "No players yet"; "Nobody played" + "No match in History finished in <span>." + "Show all time"; search no-results.
- **Actions**: search; StatsPeriodMenu (toolbar calendar); "Show all time"; tap row → PlayerStats.
- **Platform/size notes**: rows combined for VO.
- **Demo switch**: `-rekkert-demo-players` (seeds weeks of history); `-rekkert-demo-period last:30:day|current:month|previous:year|year:2025|all`.

### Player page (`App/Sources/Views/PlayerStatsView.swift`)
- **Reached from**: Players row; Partners / Head-to-head rows on another player page (recursive).
- **Shows**: inline title = name, subtitle = period. Summary (combined VO): "Win rate", big rate (44pt heavy rounded, tint) or "–", record line, note, "N played · last <date>". Clash section (if two same-named people in one session): warning label (count) + "Tell them apart…" + footer. "By mode" (if >1 mode): mode icon+name, rate + line. "Partners": best partner first (semibold, "★ Best partner") then others, rate + line; footer min games. "Head to head" opponents + footer (Our-court winner court excluded). Per tournament format (Americano/Mexicano/Winner court): "Average a round", "Share of the points", "Rounds played" + footer. "Merged in": name + note + "Unmerge". "Matches": AppearanceRow (title; mode icon/name · date; "with X and Y" or "against …"; tally line). Empty: "Nothing in this period" + Show all time; spinner; "Nobody here".
- **Actions**: StatsPeriodMenu; toolbar "Edit" menu (ellipsis.circle): Merge with… → MergePlayer sheet; Separate matches… → SeparatePlayer sheet (empty selection); Add a note…/Edit note… → alert with text field "e.g. from work" [Cancel/Save]. "Tell them apart…" → Separate sheet preselected with clashing seats. "Unmerge" (borderless, no confirmation). Tap partner/opponent → their page; tap match → HistoryDetail.
- **Demo switch**: `-rekkert-demo-players <Name>`; `-rekkert-demo-player-sheet merge|separate`.

### Merge player sheet (`PlayerStatsView.swift` — `MergePlayerView`)
- **Reached from**: Player page Edit → Merge with….
- **Shows**: inline "Merge <name> with"; searchable list of other players (PlayerRow); footer (merge counts as one, undoable); empty search overlay.
- **Actions**: tap candidate → confirmation dialog "Merge A and B?" (message warns about shared sessions or says records combine) [Merge / Cancel]; Merge → page switches to merged person; toolbar Cancel.
- **Demo switch**: `-rekkert-demo-players <Name> -rekkert-demo-player-sheet merge`.

### Separate player sheet (`PlayerStatsView.swift` — `SeparatePlayerView`)
- **Reached from**: Player page Edit → Separate matches…; clash "Tell them apart…".
- **Shows**: inline "Separate <name>"; "Matches that were somebody else": AppearanceRows with tint checkmark when chosen; footer (unticked stay). "Move them to" navigation-link picker: "A new player" or existing players ("name · note"); if new: "Who is this? e.g. from work" note field + footer.
- **Actions**: tap rows to tick; choose destination; Cancel; Move (disabled if none ticked; no confirmation).
- **Demo switch**: `-rekkert-demo-players <Name> -rekkert-demo-player-sheet separate`.

### Stats period menu (`App/Sources/Views/StatsPeriodMenu.swift`)
- **Reached from**: toolbar (icon-only calendar) on Players list and Player page.
- **Shows**: menu sections with checkmarked toggles + date-span subtitle: All time | Last 7 days, Last 30 days, Last 90 days, Last 12 months, Last 5 years | This week, This month, Year to date | Last week, Last month, Last year | "Year" submenu (years with data) | current custom period (if not a preset) + "Custom…" (slider icon).
- **Actions**: pick period (persisted across launches, shared by both screens); Custom… → CustomPeriod sheet.
- **Demo switch**: `-rekkert-demo-custom-period` (opens sheet); `-rekkert-demo-period …`.

### Custom period sheet (`StatsPeriodMenu.swift` — `CustomPeriodView`)
- **Shows**: inline "Custom period"; segmented Last/Since/Between. Last: number field (number pad, title3 mono) + unit word + stepper 1–9999; Unit segmented Days/Weeks/Months/Years; footer "Counted back from today, today included." Since: "From" date (≤ today); footer. Between: From / To (≥ From); footer "Both days are included." "Counts" section: period title + span.
- **Actions**: edit; Cancel; Done (applies).
- **Demo switch**: `-rekkert-demo-players -rekkert-demo-custom-period`.

---

### Workouts list (`App/Sources/Views/WorkoutsView.swift`)
- **Reached from**: Home → Workouts (only when workouts stored; effectively iPhone only).
- **Shows**: inline "Workouts"; row: "Weekday day month" headline; figure.tennis + start–end · duration; summary "N matches · kcal · avg bpm · Hard". Footer (non-empty) "Deleting one here removes Rekkert's copy. The workout itself stays in Apple Health." Empty overlay "No workouts yet".
- **Actions**: tap → WorkoutDetail; swipe-left delete (no confirmation).
- **Demo switch**: `-rekkert-demo-workouts`.

### Workout detail (`App/Sources/Views/WorkoutDetailView.swift`)
- **Reached from**: Workouts row.
- **Shows**: inline title "Wed 12 Nov"; headline duration (32pt heavy rounded) + date · start–end. "Workout": Active energy, Total energy, Average heart rate, Highest heart rate (each if present); Effort row; "Saved as: Tennis, indoor"; "Saved in: Apple Health". "Time in zones" (if data): Zone N, bpm range, duration, % + coloured capsule bar (empty zones draw nothing); footer. "Matches": "No matches were scored during this one." or rows (title; mode · time; per-match "avg 140 bpm · 210 kcal") + footer.
- **Actions**: Effort row: within 5 days of workout end it's a button showing "7 · Hard" (coloured) or "Add" (accent) → EffortSheet; older shows static value if rated, hidden if not. Match row → HistoryDetail.
- **Platform/size notes**: zone row combined for VO.
- **Demo switch**: `-rekkert-demo-workouts 0`.

---

### Help sheet (`App/Sources/Help/HelpSheet.swift`)
- **Reached from**: app-wide `model.showingHelp` (Home "?" toolbar, TournamentView); also a local sheet from in-play MatchOptionsMenu.
- **Shows**: inline "How Rekkert works"; segmented chapter picker in section header: Watch / Modes / Phone (Watch hidden on iPad; opens on first available chapter = Watch on iPhone, Modes on iPad); rows: page symbol + title + "where to find" caption. Pages: Watch (The score, Fix the match, The menu, Sharing from the wrist, Your wrist, Workout, Warm-up, With nothing on); Modes (one per GameMode); Phone (Home, The match screen, Warm-up, Fix the match, Rounds, A tournament, Share a match, Beyond the phone, History and players, Settings).
- **Actions**: switch chapter; tap row → HelpPage; Done.
- **Demo switch**: `-rekkert-demo-help [page id]` e.g. `phone.home`, `watch.score`, `mode.friendly`.

### Help page (`App/Sources/Help/HelpPageView.swift`, `HelpPicture.swift`)
- **Shows**: inline title; "where to find" headline; by picture type: mode → real ScoreboardView sample shrunk to 45% in a phone frame + card ("pick it when" + bullet points); watch.score → drawn watch mock (190×232, dark) with numbered orange/accent dots + numbered legend; phone.match → phone mock (50%) with toolbar glyphs from items, golden-point banner, numbered dots + legend; button pages → legend with glyph tiles (black tile for watch, light for phone). Legend rows: label (semibold), description, chevron; expanded: "e.g. …" italic + optional "only" capsule. "Tap one for an example." Items needing a watch hidden on iPad.
- **Actions**: tap row to expand/collapse (animated); tap a numbered dot on the picture → opens that item and scrolls to it.
- **Platform/size notes**: pictures fixed-size with hard-coded font sizes (9–14pt); rows combined for VO; dots labelled with item label. `HelpTests` require every SF Symbol drawn in App/WatchApp/Shared (outside Help/) to be explained by a help item or listed in `selfExplanatory`, and every explained symbol to still be on screen; README features must map to a page.
- **Demo switch**: `-rekkert-demo-help <page id>`.

---

### Cross-cutting

**RootView app-wide presentations** (`App/Sources/Views/RootView.swift`)
- Root switch: WarmupView (if warming up) → Home / MatchResultView (no session) → per-mode match view.
- Sheets: ShareCodeSheet (`showingShareCode`), JoinMatchSheet (`showingJoin`, prefilled + auto-submit from links), HelpSheet (`showingHelp`), TVGuideSheet (`showingTVGuide`), BoardCover full-screen cover (`showingBoard`), EffortSheet (after workout; swipe = skip), HealthExplainer (swipe = Not now). Effort/explainer/between-match alerts poll until nothing else is presented.
- Links: `onOpenURL` + `NSUserActivityTypeBrowsingWeb` (Camera QR) → join; own code → share sheet; dismisses whatever is up first.
- Alerts: "Still looking for the shared match" [Keep looking / Enter a new code / Leave]; "Open Rekkert on your watch" [OK]; "X stopped sharing" / "X's sharing has ended" [OK]; "Sharing stopped" (30-min idle) [OK]; "Switched to the newer match" ("“X” was started earlier elsewhere and has been saved to History.") [OK]; host "Keep sharing for the next match?" [Keep sharing (cancel) / Stop sharing], message guest count; guest "Stay for X's next match?" [Stay / Leave]; "X started a new match" [OK / Leave] (cannot be dismissed without an answer); "Start a workout?" [Start workout / Not now].
- Side effects: screen kept awake while sharing or board on TV; team-colour swap (`teamPalette`) applied to every screen incl. setup dots and history; external TV board scene (iOS 27 `sceneAccessory`).
- Demo: `-rekkert-demo-landscape` / `-rekkert-demo-portrait`; `-rekkert-demo-board`, `-rekkert-demo-tv-guide`, `-rekkert-demo-tv-shot`, `-rekkert-share-join`, `-rekkert-demo-help`.

**Easy to drop by accident**
- Hidden gestures: preset long-press menu (Edit/Rename/Delete), edit-mode drag-reorder (order mirrors watch), swipe-delete on presets/setup player rows/pairing rules/history/workouts, long-press "Forget" on Played-before chips.
- Keyboard behaviour: Return chains, Return on last player adds a row, keyboard accessory suggestion chips + Done, number-pad code field with auto-hyphen and one-time-code autofill.
- Conditional text that carries real rules: sit-out/players footers, length footer with fewest-rounds count, deuce/serve/target explanations, swap-sides footer only when on, pairing forecast/conflict lines, "Pair N" labels for fixed ladder pairs, super-tiebreak disabled at 1 set.
- One-tap preset start (no sheet) and step-off confirmation for guests (Home preset tap, NewSession Start, Resume message).
- "Join again" row, SharingBadge states (rejoin, share-again, out-of-reach time, Bluetooth text), SharedWithLine in Start/Presets footers and setup sheet.
- Result screen extras: Undo last point / Back to the match, Stop workout, Saved-to-History note.
- History detail: Edit (names + note), Resume (+ confirmation), New tournament same players; timeline scrubbing and friendly round picker.
- Effort rating only within 5 days; Settings Health "reach" explanation line; Sharing record export; CommitLabel; DEBUG kill row.
- iPad branches all keyed off `AppModel.canPairWatch` (badge, workout UI, settings sections, help chapter/items, footers, timeline footer).
- Destructive actions with no confirmation: preset delete, history delete, workout delete, Forget player, Unmerge, ShareCodeSheet "Stop sharing" (Home's equivalent does confirm).
- Constraints: Apple Health mark never inside a control; HelpTests symbol coverage (adding/removing SF Symbols breaks tests both ways); fixed point sizes (ShareCode 46, result 40/44, history 32, player 44, workout 32, effort 64, charts 110–150) don't follow Dynamic Type — only AppleHealthMark uses `@ScaledMetric`.

---

## Part 2 — iPhone and iPad in play, the TV board, the Lock Screen


Scope: what each in-play surface shows and lets the user do today. Routing is by session state in `App/Sources/Views/RootView.swift`: warm-up → `WarmupView`; `.traditional` → `TraditionalMatchView`; `.pointCount` → `PointCountMatchView`; `.winnerCourt` → `WinnerCourtView`; `.friendly` → `FriendlyMatchView`; `.tournament` → `TournamentView`; no state → `MatchResultView` or `HomeView`. Role gates used throughout: `canScore` (access ≠ readOnly and not blocked between matches), `canRunRounds` (access == full), `canEndSession` (host or solo), `canUndo`.

---

### Phone scoreboard component (`Shared/ScoreboardView.swift`, `Shared/ScoreButton.swift`, `Shared/ServeSideBadge.swift`, `Shared/ScoreboardLayout.swift`, `Shared/RoundCountdownText.swift`)
- **Reached from**: embedded at the top of Traditional, Points, Winner court, Friendly, and the tournament court sheet. The watch uses it too, with `compact: true`.
- **Shows**:
  - Header (non-compact): court swatch + "Court N" (tournament only); detail line (caption) such as "Set 2", "Set 2 · sudden death", "Tiebreak to 7", "Super tiebreak to 10", "Blues won", "Round 3 · 4 to play", "Round 2 · deciding point", "All square"; colour secondary, **orange when sudden death**, **yellow when `notice` is set** (watch only uses notice); then "·" + round countdown (timed ladder) **or** elapsed clock since round/session start (system timer, clamped to now, absent once the board is over).
  - Countdown (`RoundCountdownText`): mm:ss counting down; paused → frozen remaining; past end → "+m:ss" counting up in **orange**.
  - Two big buttons side by side (left/right order = `ScoreboardLayout.phone`: `display.isMirrored XOR snapshot.endsSwapped`; animated `.snappy` when the court turns over).
  - Each button: full team-colour fill; team name (headline, white 0.85, 1 line, **truncates, no shrink** on phone); **serve marker** = 7pt filled dot before the serving team's name; number (120pt rounded bold, `minimumScaleFactor 0.4`, numeric content transition, white).
  - **Serve-side badge** (`ServeSideSlot`/`ServeSideBadge`): two small rounded rectangles = the two service boxes seen from behind the server, lit half = side served from; on the serving side only, space reserved on both sides so numbers stay aligned. Phone `nearTeam` is always team A: A's badge below its number, B's above and drawn mirrored ("from across the net"). Server's name rides beside the badge when known and different from the team name (singles hides it).
  - Locked board (match won, round finished/confirmed/cancelled, court settled): both buttons 0.55 opacity and disabled; serve marker/badge gone.
  - Games line under the buttons (traditional/friendly/winner court/ladder): completed sets "6-4" secondary + current set semibold, mirrored with the layout, horizontally scrollable, anchored to the trailing (latest) end.
- **Actions**:
  - Tap a button → point to that team (`onTap`; friendly and court sheet address the round/court explicitly so a late tap lands where it was aimed).
  - Long press a button → undo (`onUndo`; court-scoped on the court sheet).
  - `takesTaps: model.store.canScore` → read-only guests get plain faces with no tap/long press.
- **Platform/size notes**: number font hard-coded 120pt (54 compact) with shrink to 0.4; header uses Dynamic Type styles (subheadline/caption) on phone; compact (watch) header uses `scaledFont(size: 11)` relative to caption2, detail shrinks to 0.7 so the clock keeps its width; reserved 10pt at the trailing end for watch page dots. A11y: label "Team, value, <Player> serving"/"Team, value"; hint "Double tap to add a point" / "Scoring is closed"; serve slot label e.g. "Ada serving from your right, the deuce court" / "...their ad court". **Long-press undo has no accessibility action** (toolbar Undo is the VoiceOver path).
- **Demo switch**: any `-rekkert-demo <mode>`; `-rekkert-demo-points N` (N taps on court 0), `-rekkert-demo-deuce` (reaches sudden death), `-rekkert-demo-swap-sides [oddGames|everySet]` (court turns over), `-rekkert-demo-swap-player`, `-rekkert-demo-swap-colours`.

### Sudden-death / deciding-point side picker (inline in `TraditionalMatchView`, `WinnerCourtView`, `FriendlyMatchView`, `CourtScoreboardView`)
- **Reached from**: appears under the scoreboard whenever `snapshot.isSuddenDeath` (golden/star point; ladder: also a level court after the whistle; not when locked on the court sheet).
- **Shows**: orange-tinted (0.2) band; "Sudden death — receivers choose the side" (court sheet: "Deciding point — receivers choose the side" when the ladder court awaits a decider); segmented picker "Right (deuce)" / "Left (ad)", current = `suddenDeathCourt` or deuce.
- **Actions**: pick side → `chooseServeSide` (court-scoped on the court sheet); disabled when `!canScore`.
- **Platform/size notes**: Traditional pads bottom 30 (it is the last thing above the home indicator); others 12. Not available in full screen.
- **Demo switch**: `-rekkert-demo traditional -rekkert-demo-deuce`.

### Common in-play toolbar (all mode screens + warm-up)
- **Reached from**: nav bar of Traditional, Points, Winner court, Friendly, Warm-up (Courts list has its own variant, see below).
- **Shows** (leading group): `ConnectionBadge`, `SharingBadge`, `WorkoutBadge`, `TVButton` (iPad/regular width only).
- **Actions** (trailing, in order): "Full screen" (`arrow.up.left.and.arrow.down.right`; not on Warm-up) → `FullscreenScoreView`; `BoardButton` "Board" (`tv`, regular width only) → `BoardCover`; "Undo" (`arrow.uturn.backward`, disabled when `!canUndo`; not on Warm-up); `MatchOptionsMenu`; `EndSessionButton`.
- **Platform/size notes**: compact width moves the TV entry into the options menu; comments say the bar is full and one more item truncates the title. Title inline.
- **Demo switch**: `-rekkert-demo-fullscreen`, `-rekkert-demo-board`.

### Watch / workout / sharing badges (`App/Sources/Views/ConnectionBadge.swift`)
- **Reached from**: leading toolbar of every in-play screen.
- **Shows**:
  - `ConnectionBadge` (only where `WCSession.isSupported`, i.e. not iPad): `applewatch.radiowaves.left.and.right` green when the pair is reachable, else `applewatch.slash` secondary. A11y "Watch connected" / "Watch not reachable".
  - `WorkoutBadge` (only while the watch tracks a workout): pulsing pink `heart.fill`, or secondary `pause.fill` when paused. A11y "Workout running" / "Workout paused". Glyph only, not a control.
  - `SharingBadge`:
    - Sharing: icon `person.2.fill`, or `person.2.slash` when reconnecting / host out of reach / Bluetooth trouble; pulses while reconnecting; extra text "Bluetooth off" / "Bluetooth not allowed" or the host-out-of-reach time (HH:MM). Tint: orange (out of reach / Bluetooth), secondary (reconnecting or nobody on), accent (≥1 peer). The peer count is **not** shown (only in a11y): "Sharing, nobody has joined yet", "Sharing with N phones", "Connected to / Looking for the shared match", "Reconnecting to the shared match", "Host out of reach since …", Bluetooth sentences.
    - Guest cut off (guest, match held, link off): grey `person.2.slash` "Rejoin".
    - Not sharing but kept host code: orange `person.2.slash`, a11y "Not sharing: tap to share again on <code>".
- **Actions**: SharingBadge is a button when hosting / reconnecting / out of reach / Bluetooth trouble: host → share-code sheet, guest → join sheet; "Rejoin" → join sheet; kept-code → re-shares immediately on the same code (no confirmation). Otherwise a static glyph.
- **Platform/size notes**: icon-only on purpose (a count would push items into overflow).
- **Demo switch**: `-rekkert-share-host <code>` (+ `-rekkert-share-access readOnly|score|full`, `-rekkert-demo-share-sheet`), `-rekkert-share-join <code>` (+ `-rekkert-share-as <name>`), `-rekkert-demo-workout`, `-rekkert-demo-workout-paused`.

### Match options menu (`App/Sources/Views/MatchOptionsMenu.swift`)
- **Reached from**: `ellipsis.circle` in the toolbar of Traditional, Points, Winner court, Friendly, Warm-up and the tournament court sheet (with that round/court). A11y "Match options".
- **Shows / Actions** (in menu order, each conditional):
  1. "Rounds and standings" (`list.bullet.rectangle`) — friendly only → `FriendlyRoundsSheet`.
  2. "Show on a TV" / "The board is on a TV" (`airplay.video`) — compact width only → `TVGuideSheet`.
  3. Sharing rows (`SharingMenuItems`): host with code "Show the code"; host without code "Share again" (re-hosts + sheet); guest with link off "Rejoin the match"; guest reconnecting "Enter a new code"; otherwise (solo) "Share" + "Join someone else's". Guest: read-only text note ("The host lets you follow the score, not keep it" / "...keep the score, nothing else"). Host and guest: `IdentityPicker` "Who are you?" (Just watching + player names; non-tournament sessions with names).
  4. "Use my score everywhere" (`checkmark.circle`) — host, unfinished match, ≥1 reachable peer → confirm "Use this phone's score?" with destructive "Use my score" / "Cancel" + explanatory message.
  5. Workout (when available): "Pause workout"/"Resume workout" while tracking; "Stop workout" or "Start workout" (subtitle "Saves to Apple Health"; "Starting workout…" and disabled while starting).
  6. Toggle "Call the score" (`speaker.wave.2`) — spoken announcer.
  7. "Swap serving team" — `canScore`.
  8. "Swap serving player" — `canScore` and the serving side has two named players and the board is live.
  9. "Swap sides" (`rectangle.2.swap`) — always; flips this phone's board (`display.isMirrored`).
  10. Picker "Swap sides automatically": Never / Odd games / Every set — `canRunRounds` and the mode has an ends rule.
  11. "Pairing rules…" — friendly, ≥4 players, `canRunRounds`, host on a new enough protocol → `PairingRulesSheet`.
  12. "Swap colours" (`circle.lefthalf.filled`) → `toggleTeamColors` (synced, all surfaces).
  13. "How Rekkert works" → `HelpSheet`.
- **Platform/size notes**: "Rounds and standings" lives here because the toolbar is full. Workout control uses a button whose title flips, not a toggle.
- **Demo switch**: `-rekkert-demo-pairing-rules` (opens Pairing rules), `-rekkert-demo-rounds-sheet`, `-rekkert-demo-tv-guide`, `-rekkert-demo-help [page]`.

### End / Leave button and end confirmations (`App/Sources/Views/EndSessionButton.swift` + each mode view)
- **Reached from**: trailing toolbar of every mode screen except the tournament (which ends from its list).
- **Shows**: "End" (`flag.checkered`) on Traditional/Points/Warm-up; "Finish" (`stop.circle`) on Winner court/Friendly; for a guest without end rights: "Leave" (`rectangle.portrait.and.arrow.right`).
- **Actions**:
  - End/Finish → confirmation dialog. Title: with results "End this match?" / "End this round?" (Points) / "Finish this session?" (Winner court) / "Finish this friendly?"; nothing played "Call this off?". Buttons with results: "Save to history" (destructive), "Discard" (destructive); without: "Discard"; always "Keep playing" (cancel). Warm-up: "Call this off?" → "Discard" / "Keep warming up".
  - Leave → `sharing.stop()` **immediately, no confirmation**.
- **Demo switch**: `-rekkert-demo-finished` (ends straight to the result screen).

### Traditional match (`App/Sources/Views/TraditionalMatchView.swift`)
- **Reached from**: starting a Match (Home/new session/preset/resume); joining a host's match.
- **Shows**: nav title "Match"; scoreboard component (sets/games line, tiebreak/super-tiebreak/sudden-death detail, serve marker + badge + server name, elapsed clock); sudden-death side picker; locked board once won ("<Team> won").
- **Actions**: tap/long-press scoring; common toolbar; options menu; End.
- **Platform/size notes**: content ignores bottom safe area; same layout portrait/landscape/iPad (no landscape-specific layout). Score announced via `.announcesScore`.
- **Demo switch**: `-rekkert-demo traditional` (star point; Blues/Oranges with players), plus `-rekkert-demo-deuce`, `-rekkert-demo-swap-sides`, `-rekkert-demo-points N`, `-rekkert-demo-fullscreen`, `-rekkert-demo-landscape|-portrait`.

### Point count (`App/Sources/Views/PointCountMatchView.swift`)
- **Reached from**: starting a Points session.
- **Shows**: nav title "Points"; scoreboard (no games line; detail "N to play" / "<Team> won" / "All square"); footer (thin material) "N of T points left to play" or "First to T — N more to win it".
- **Actions**: tap/long-press scoring; toolbar; options menu; End ("End this round?").
- **Demo switch**: `-rekkert-demo points` (target 16).

### Winner court (`App/Sources/Views/WinnerCourtView.swift`)
- **Reached from**: starting a Winner court session.
- **Shows**: nav title "Winner court"; scoreboard (detail "Round N" / "Round N · sudden death", round clock); sudden-death picker; footer: "Rounds won a – b" and "Games won a – b", numbers in team colours, monospaced.
- **Actions**: scoring; "Whistle — end round N" (`flag.pattern.checkered`, prominent, large) — `canRunRounds`, disabled until a point/game is played, **no confirmation**; toolbar; options; Finish ("Finish this session?").
- **Demo switch**: `-rekkert-demo winnercourt` (two rounds played, third under way).

### Friendly (`App/Sources/Views/FriendlyMatchView.swift`)
- **Reached from**: starting a Friendly (group of 2–N players, partnerships redrawn each round).
- **Shows**:
  - Nav title = friendly name or "Friendly"; scoreboard for the current round (detail "Round N", "Round N · set 2", "· tiebreak to 7", "· super tiebreak to 10", "· sudden death", "· stopped", "· <names> won"); sudden-death picker.
  - Footer while a round is live: watch-update notice (`applewatch.slash`, "Update Rekkert on your Apple Watch to follow this friendly there.", shrinks to 0.5) when needed; "Sitting out: …"; **broken pairing-rule notices** (`exclamationmark.triangle`, e.g. "Ada and Kim are partners this round — the rules couldn't keep them apart.", shrink to 0.5).
  - Footer once the round is finished: "Up next" + "A & B vs C & D" (names in team colours, 2 lines, shrink 0.7); next round's bench; next round's broken-rule notices ("…this round", full size, no shrink).
  - Empty state when every round was taken back: "Nothing on the board" / "The first round was taken back."
- **Actions**: scoring (addressed to the round on screen); "End round N now" (bordered, large; `canRunRounds`; disabled until played; **no confirmation**); "Start round N+1" (prominent, `canRunRounds`); empty state "Start round 1"; options menu incl. "Rounds and standings" and "Pairing rules…"; Finish ("Finish this friendly?").
- **Demo switch**: `-rekkert-demo friendly` (pinned id, golden point, one set), `-rekkert-demo-friendly-players 2..5`, `-rekkert-demo-friendly-rounds N`, `-rekkert-demo-friendly-apart [N]` (unkept notice), `-rekkert-demo-undo-draw` (empty state), `-rekkert-demo-rounds-sheet`, `-rekkert-demo-pairing-rules`.

### Friendly rounds and standings sheet (`FriendlyRoundsSheet` in `App/Sources/Views/FriendlyMatchView.swift`)
- **Reached from**: options menu → "Rounds and standings".
- **Shows**: "Standings" section once anything is played: rank, name (leader semibold), "N won", "G games"; then each played round, newest first: "Round N" with per-side colour dot, names, games (coloured); "Stopped part-way"; "Sitting out: …"; empty overlay "Nothing played yet" / "Rounds show up here as they are played."
- **Actions**: "Done". Read-only.
- **Demo switch**: `-rekkert-demo friendly -rekkert-demo-friendly-rounds 3 -rekkert-demo-rounds-sheet`.

### Warm-up (`App/Sources/Views/WarmupView.swift`)
- **Reached from**: any mode started with a warm-up (`warmingUpSince` set).
- **Shows**: nav title = mode name; "Warm-up" label (`figure.run`); elapsed timer 88pt rounded semibold (shrink 0.5); while a workout runs: "Heart rate is on your watch" (pulsing pink heart) / "Workout paused".
- **Actions**: "Start game" (prominent, large; `canRunRounds`) → `endWarmup`; guests see "The game starts when the host starts it."; toolbar: badges, TV/Board (regular), options menu, End → "Call this off?" Discard / Keep warming up. No Undo, no Full screen.
- **Demo switch**: `-rekkert-demo <mode> -rekkert-demo-warmup`.

### Full screen scoreboard (`App/Sources/Views/FullscreenScoreView.swift`)
- **Reached from**: "Full screen" toolbar button on Traditional/Points/Winner court/Friendly and on the tournament court sheet (that round/court). Not from Warm-up or the courts list.
- **Shows**:
  - Black background; two halves (3pt gap; black, or grey 0.3 in blackout), left/right per layout (mirror XOR ends swapped, follows court turnovers live).
  - Each half: team colour (or **black in blackout**); team name at top (rounded semibold, min(h×6%, 34pt), shrink 0.5; white 0.9, or **team colour in blackout**), padded below the Dynamic Island; server name capsule under it on the serving half (only if different from team name; reserved height on both halves); huge number (heavy rounded, min(w×42%, h×78%), shrink 0.2, numeric transition).
  - **Service boxes**: each half drawn as two stacked service boxes the height of the screen (court runs up/down); serving team's lit box gets a thick white frame, the other box darkened 0.28; non-serving half: both boxes thin white 0.3 outlines. Which box is on top depends on the half's position (left half: ad on top; right half: deuce on top), so flipping flips it.
  - Bottom bar: close (`xmark`), blackout toggle (`moon` / `moon.fill`), detail capsule ("6-4  3-2   ·   Set 2" for game modes, else the detail line), Undo.
  - Friendly between rounds: "Up next" panel (names in team colours, "vs", next bench) above the bar.
  - No board: "Nothing to show".
- **Actions**:
  - Tap anywhere on a half → point to that team (ignored if locked) **and** reveals the controls.
  - Controls fade to 0.4 opacity after 4s (never fully hidden); any tap brings them back.
  - Close → dismiss; blackout toggle (persisted per phone); Undo (court-scoped when opened for a court; disabled when nothing to undo).
  - Friendly between rounds: "Start round N+1" (white capsule; `canRunRounds`). **Deliberately no end-round control** (a stray tap on a propped-up phone must never end a round).
  - Not available here: sudden-death side picker, serve swaps, options menu, long-press undo, End.
- **Platform/size notes**: forces brightness to 1 and holds the screen awake (restored on dismiss/background); status bar and home indicator hidden; forced dark scheme. Sizes are proportional to the screen (works portrait and landscape; horizontal padding ≥5% of width so "40 40" doesn't read "4040"). Bottom-bar fonts hard-coded 17pt/13pt rounded (no Dynamic Type), shrink 0.6. A11y: control buttons labelled ("Leave full screen", "Black out the colours"/"Bring the colours back", "Undo"); service boxes labelled "<Player> serving from the deuce court" (hidden when not serving). **Halves are tap gestures, not buttons** (no button trait/hint for VoiceOver). Inherits the court palette when opened from a court sheet.
- **Demo switch**: `-rekkert-demo-fullscreen` (opens over Traditional/Points/Winner court/Friendly), `-rekkert-demo-blackout`, `-rekkert-demo-landscape`.

### Tournament container (`App/Sources/Views/TournamentView.swift`)
- **Reached from**: americano / mexicano / ladder (winner-court tournament) sessions.
- **Shows**: tab bar: "Courts" (`sportscourt`), "Standings" (`list.number`), "Rounds" (`clock.arrow.circlepath`).
- **Actions**: switch tabs.
- **Demo switch**: `-rekkert-demo americano|mexicano|ladder`.

### Courts list (`CourtListView` in `App/Sources/Views/TournamentView.swift`)
- **Reached from**: Courts tab.
- **Shows**:
  - Large nav title = tournament name or format name.
  - Countdown section (timed ladder, latest round, not ended/cancelled): `timer` icon, countdown (title2 bold; orange "+overtime" past end), "Paused", or orange bold "Time" when the round alarm has gone off.
  - Round section header: round switcher "‹ Round N of M ›" (icon-only chevrons).
  - One row per court (`CourtRow`): court swatch (12pt) + "Court N"; orange "Deciding point" when a ladder court awaits it; `lock.fill` when confirmed; per side: colour dot (court palette), "A & B" with **server in bold**, score: americano/mexicano points (title3 bold, coloured); ladder: earlier sets' games (secondary) + current games large/coloured, then `arrow.up` (coloured)/`arrow.down` once decided, or the point in play (e.g. "30") while live. Cancelled round rows at 0.5 opacity.
  - Round footer by state: "This round was cancelled. Nothing in it counts." / ladder text (timed or not, ended or not, all settled or deciders pending) / "This round is finished. Reopen it to change a score." / "Tap a court to set its score, or open the scoreboard to count point by point." / "Tap a court to follow its score."
  - "Sitting out" section: names; hint footer when changeable.
  - Management section header: plan progress ("3 rounds planned · 2 to go", "· this is the last one", "All 3 planned rounds played", "Full rotation · N partnerships to go", …); footer: "A court needs four players — this tournament has N." or the browsing-an-earlier-round note.
  - Empty states: "No round has been drawn yet."; "No tournament".
- **Actions**:
  - Tap a court row → `CourtScoreboardView` sheet (disabled for cancelled rounds).
  - Browse rounds with the chevrons; browsing pins the view until you return to the latest.
  - Timer (`canRunRounds`): Pause / Resume; "Add time" menu: 1 / 2 / 5 min.
  - "Change who sits out" → `SitOutPickerView` (`canRunRounds`, latest round, nothing played yet).
  - Management buttons (conditional):
    - Plan reached + host + results + latest: "Finish tournament" first, semibold.
    - Ladder latest round: "End round N" → confirm "End round N?" (destructive "End round", "Keep playing", message about deciding points); "Draw round N+1" (disabled until allowed); "Cancel this round" (destructive) → confirm.
    - Cancelled latest round: "Draw the next round", "Restore this round".
    - Confirmed round: "Reopen this round".
    - Earlier round: "Back to the current round".
    - Americano/mexicano latest: "Finish round and draw the next" / "Play another round" (disabled until every court is done; confirms the round and draws); "Cancel this round" → confirm "Cancel round N?" (destructive "Cancel round", "Keep round", message "Its scores won't count, and nobody gets sit-out points for it.").
    - No rounds: "Draw the first round" (`dice`; disabled under 4 players).
    - Host: "Finish tournament" / "Discard tournament" (destructive) → confirm. Guest: "Leave" (**no confirmation**).
  - End confirmation: "Finish the tournament?" / "Discard this tournament?"; with an unfinished later round: "Leave out round N and save", "Save with round N as it stands" + message; else "Save to history"; no results: "Discard"; "Keep playing".
  - Finish offer (auto, once per planned-length milestone, host only, held back while a court sheet, sit-out sheet or the board cover is up): "That's the planned round" / "That's the N planned rounds" / "Everyone has partnered everyone" → "Finish tournament", "Play another round", "Not yet".
  - Toolbar: leading `ConnectionBadge`, `SharingBadge`, `WorkoutBadge`, `TVButton` (**always**, also on phone); trailing `BoardButton` (regular only), Undo (global last), "Tournament options" menu: sharing rows, "I'm playing as" picker (Nobody + players; drives watch buzz and following), "How Rekkert works".
  - **Not here**: Full screen, swap colours/sides, serve swaps, call the score, workout start/stop — all only inside each court sheet's options menu.
- **Demo switch**: `-rekkert-demo americano|mexicano|ladder`, `-rekkert-demo-courts 1..8`, `-rekkert-demo-length N|full`, `-rekkert-demo-rounds` (two confirmed rounds), `-rekkert-demo-score-round`, `-rekkert-demo-finish-offer`, `-rekkert-demo-browse-round N`, `-rekkert-demo-open-court R,C`, `-rekkert-demo-sit-outs [Name]`, `-rekkert-demo-minutes N` (ladder), `-rekkert-demo-split` (ladder).

### Tournament court sheet (`App/Sources/Views/CourtScoreboardView.swift`)
- **Reached from**: tapping a court row on the Courts list.
- **Shows**:
  - Inline title "Round R · Court C"; whole sheet painted in that court's colour pair.
  - Scoreboard component (court swatch + "Court N" header; detail; round clock or countdown).
  - Americano/mexicano entry panel (`canScore` only): two rows (colour dot, names, number field tinted in team colour 0.12, stepper 0–999); "Or pick a result" horizontal chips "16–0" … "0–16" for total-points target (current result tinted accent); locked → "This round is finished. Reopen it to change the score."
  - Ladder: deciding-point/sudden-death picker; timed ladder latest round: "Games" panel with the same field + stepper rows (hand-entered games, also after the whistle); settled → "This court is settled." (lock).
  - "Court not in play" empty state.
- **Actions**: tap/long-press scoring (court-scoped); type a score (commits on submit, keyboard "Set", or Done; stepper taps commit at once); quick-pick a result; side picker; toolbar leading: Undo (court-scoped), Full screen (this court); trailing: options menu (court-scoped), Done (commits draft, dismisses). Swipe-down dismiss **drops an uncommitted typed draft**.
- **Platform/size notes**: number pad keyboard; field 64pt wide; no badges/End in this sheet.
- **Demo switch**: `-rekkert-demo-open-court R,C` (e.g. `0,1`).

### Standings tab (`App/Sources/Views/StandingsView.swift`)
- **Reached from**: Standings tab.
- **Shows**: rank (secondary), name, subtitle — americano/mexicano: "N played · K sat out (+comp) · ±diff"; ladder: "Court N"/"Sat out" · "W of P won" · "±diff"; value: total points (ladder: rounds won), title3 bold. Empty "No tournament".
- **Actions**: none (read-only).
- **Demo switch**: `-rekkert-demo americano -rekkert-demo-rounds`.

### Rounds tab (`App/Sources/Views/RoundsView.swift`)
- **Reached from**: Rounds tab.
- **Shows**: every round newest first; header "Round N" / "Round N · Cancelled"; per court: both pairings ("A & B") and "a–b" (points or ladder games), greyed when cancelled; "Out: names". No court labels or colours.
- **Actions**: none (read-only, rows not tappable).
- **Demo switch**: `-rekkert-demo americano -rekkert-demo-rounds`.

### Sit-out picker (`App/Sources/Views/SitOutPickerView.swift`)
- **Reached from**: Courts list → "Change who sits out".
- **Shows**: inline title "Who sits out?"; header "Round N"; every player with checkmark when picked and a note ("Drawn to sit out", "Hasn't sat out yet", "Sat out last round (N× in all)", "Sat out N×"); footer explaining fairness (1 vs several benched); "Sitting out" preview with "Picked"/"Chosen fairly"; or "Play has started in this round, so it can't be drawn again."
- **Actions**: tap players to pick (fixed ladder pairs pick both; full bench disables others, or replaces when bench = one unit); "Cancel"; "Redraw" (disabled unless the bench would change) → redraws the round and dismisses.
- **Demo switch**: `-rekkert-demo americano -rekkert-demo-sit-outs <Name>`.

### Play together section (`App/Sources/Views/SharingSection.swift`)
- **Reached from**: Home (not in play; included because the in-play sharing rows mirror it). `SharedWithLine` sits on Home and New session; `stepOffConfirmation` on Home/New session.
- **Shows**: header "Play together"; footer about sharing lasting until stopped or 30 idle minutes. Host: "Sharing on <code>" / "n of limit on · until you stop". Guest: "On X's sharing" / "Waiting for X's next match". Neither: "Share" / "Join a match" / "Join again" (kept code). `SharedWithLine`: "Shared with N on <code>".
- **Actions**: Share (hosts + code sheet); host row → code sheet; "Stop sharing" (destructive) → confirm "Stop sharing? Everyone else stops following your matches."; guest "Leave" → confirm "Leave X's sharing?" (+ " Your watch leaves too." on phones that pair a watch); "Join a match" → join sheet; "Join again" → joins at once. Step-off confirm: "Start your own match? This takes you off X's sharing." → "Start anyway" / "Cancel".
- **Platform/size notes**: a11y reads codes digit by digit.
- **Demo switch**: `-rekkert-demo-share-empty <code>`, `-rekkert-share-host <code>`, `-rekkert-share-join <code>`.

### TV button and TV guide (`App/Sources/Board/TVGuide.swift`)
- **Reached from**: `TVButton` (`airplay.video`) in the leading toolbar (regular width; always on the Courts list) → root sheet; on compact width via options menu "Show on a TV".
- **Shows**: button tinted accent when the board is on a TV (a11y "The board is on a TV" / "Show the board on a TV"). Sheet "Show on a TV": connected → "The board is on the TV" + how to stop; not connected → steps 1 "Open Control Center" (with "Swipe up from the bottom edge." on Home-button phones, else "Swipe down from the top-right corner."), 2 "Tap Screen Mirroring", 3 "Pick your Apple TV" + footer (HDMI works too).
- **Actions**: Done; sheet detents medium/large. No in-app AirPlay picker.
- **Demo switch**: `-rekkert-demo-tv-guide`.

### External display board (`App/Sources/Board/BoardScene.swift`)
- **Reached from**: Screen Mirroring / HDMI. Before iOS 27 via `BoardSceneDelegate` (Info.plist external-display scene); iOS 27+ via `sceneAccessory` `ExternalNonInteractiveAccessory`.
- **Shows**: `BoardRoot` → `BoardView` built from `TVBoard.make(state, lastResult, display)`, palette from `display.areColorsSwapped`, forced dark.
- **Actions**: none (non-interactive). Sets `isBoardOnTV` (lights TVButton, holds the phone awake while connected).
- **Demo switch**: `-rekkert-demo-tv-shot` (writes the TV window to `tmp/tv.png` every 2s).

### Board on this device (`App/Sources/Board/BoardCover.swift`)
- **Reached from**: `BoardButton` "Board" (`tv`) in the trailing toolbar, **regular width only** (iPad, large iPhones in landscape).
- **Shows**: the same `BoardRoot` full screen; close button (`xmark`, bottom-leading, fades to 0.4 after 4s). Status bar and home indicator hidden; screen kept awake.
- **Actions**: tap anywhere reveals the close button (no scoring); close. A11y "Close the board".
- **Demo switch**: `-rekkert-demo-board`.

### TV board frame (`App/Sources/Board/BoardView.swift`, `BoardStandings.swift`)
- **Reached from**: external display and board cover.
- **Shows**:
  - Header (all but idle): mode symbol; "Mode · Title" (or title alone); detail (orange in a single-match sudden death); countdown capsule (orange "+overtime") or elapsed-clock capsule.
  - Idle (no session, no last result): `sportscourt`, "Rekkert", "The score shows up here as soon as a match starts."
  - Waiting (tournament, no round): `dice` "Waiting for the draw" + standings column in landscape.
  - Warm-up: `figure.run`, "Warming up", "The score shows up here once the game starts."; header detail "Warm-up" + clock.
  - Result (after a session ends, `lastResult`): outcome icon (trophy / equal / flag) in the winner's colour; headline ("Blue win", "All square", "Jonas wins"); score line; detail; "Final standings" panel.
  - `BoardStandings`: title, rows (rank, name, ±diff detail, value), fits as many as the height allows then "+N more".
- **Platform/size notes**: laid out for 1080p and scaled by `unit = min(longSide/1920, shortSide/1080)`; landscape when width ≥ 1.15 × height; all fonts `metrics.font(points)` rounded, **Dynamic Type ignored by design**; margins 40u.
- **Demo switch**: `-rekkert-demo-board` (+ `-rekkert-demo <mode>`, `-rekkert-demo-warmup`, `-rekkert-demo-finished`).

### TV board, single match (`App/Sources/Board/BoardMatchView.swift`)
- **Reached from**: Traditional, Points, Winner court, Friendly on the board.
- **Shows**: two big rounded halves in team colours (side by side in landscape, stacked in portrait), left = mirror XOR ends swapped; team name (64u, only when it differs from the players) + trophy when winner; player chips (serving player: white chip, black text, `tennisball.fill`; others: dark chip), row or column via ViewThatFits; huge points (min(w×46%, h×50%), shrink 0.3); tally: earlier sets' games (white 0.6) + current games boxed; winner court "N rounds won" (sets hidden); finished match: number becomes sets won (or games of a one-set match). Standings column (26% width) in landscape for friendlies. Bottom band: friendly between rounds "Up next A vs B · Sitting out: …" (names coloured) or "Sitting out: …".
- **Platform/size notes**: **no serve-side (deuce/ad) indicator on the TV**; `TVBoard.Court.servingCourt` is carried but never drawn. Serving shown only by the server's chip.

### TV board, tournament courts (`App/Sources/Board/BoardCourtsView.swift`)
- **Reached from**: tournament with a drawn round.
- **Shows**: grid of court cards, column count chosen for the largest card at 2:1; each card: "Court N" + status ("N to play", "Deciding point") or done checkmark; two halves in **that court's colour pair**: player names (server heavy + tennis ball), points, checkmark on winner, ladder games line "sets  games". Standings beside (landscape, only if width ≥ 900pt, 26%) or below (portrait, 30% height). "Sitting out: …" under the grid. Header detail "Round N" / "Round N · cancelled".
- **Platform/size notes**: card left side follows `display.isMirrored` only (ladder courts' own changeovers are ignored here). Up to 8 courts.
- **Demo switch**: `-rekkert-demo americano -rekkert-demo-courts 8 -rekkert-demo-board`.

### Live Activity lifecycle (`App/Sources/LiveScoreActivity.swift`)
- **Reached from**: automatic while any session is live, if Settings "Score on the Lock Screen" (UserDefaults `liveActivity`, default on) and iOS allow Live Activities.
- **Shows**: `LiveScore` content (kind, title, mode symbol, detail, round, clock start, countdown, boards, top-3 leaders, left side, colours swapped, result).
- **Actions** (system-driven): updates on every change of state/last result/display (deduped, queued); a new session ends the old activity at once; finishing → final content with result, lingers 15 min; discarding or switching off → removed at once; survivors re-adopted after relaunch. No push, no buttons/intents.
- **Demo switch**: none (Xcode previews: `LiveScore.match`, `LiveScore.americano`).

### Lock Screen / Dynamic Island expanded (`Widgets/Sources/LiveScoreViews.swift`, `ScoreLiveActivity.swift`)
- **Reached from**: Lock Screen banner; long-press of the Dynamic Island (expanded uses the bottom region with the same header + body).
- **Shows**:
  - Header: mode symbol, title (1 line), detail (orange in sudden death), "·" + countdown (**stops at 0:00, no overtime**) or elapsed clock (fixed-width stand-ins so the timer doesn't swallow the row).
  - Result (once over): trophy label "<headline> · <score>".
  - Two-team modes (`Scorebug`): one row per side, left side first: 4×24 colour bar, team name, serving dot, winner checkmark, completed sets' games (secondary), current games (semibold), points (title2 bold).
  - Tournament: ≤3 courts → rows "Court N | A names (coloured) | 12–9 | B names (coloured) | ✓"; >3 courts → chips "1 12–9 ✓" four per row; hidden once over; ladder courts show games (or last set) instead of points. Then leaders "1. Ada 45 · 2. Kim 41 · 3. Sam 38".
  - Warm-up: header only ("Warm-up" + clock).
- **Actions**: tap opens the app (system default). None else.
- **Platform/size notes**: Scorebug/compact use court-0 colours; tournament rows use per-court colours; colour swap respected; blackout not. No serve side, no server name.

### Dynamic Island compact / minimal (`Widgets/Sources/ScoreLiveActivity.swift`)
- **Shows**: compact — match: left side's points (coloured, bold) | right side's points; tournament: "R3" | countdown or clock (44pt) or "done/total" courts; warm-up: mode symbol | clock. Minimal — tournament "R3"; match games "3–2" (or points); else symbol (caption2 semibold, shrink 0.5).
- **Actions**: none.

### Apple Watch Smart Stack (`LiveScoreSmall`, `.supplementalActivityFamilies([.small])`)
- **Shows**: top line (tournament title, else detail) + timing; then result (2 lines) or tournament court lines "12–9  16–5" or the two points side by side in team colours + games pair.
- **Actions**: none.

---

### Team colours and palette (`Shared/TeamColors.swift`)
- **Base colours**: asset colours `TeamA` (blue: light sRGB 0.129/0.424/0.902, dark 0.290/0.588/1.000) and `TeamB` (orange: light 0.914/0.451/0.078, dark 1.000/0.573/0.208). Duplicated in `App/Resources`, `WatchApp/Resources`, `Widgets/Resources` asset catalogs. `Color.team(side)` is unused; `Color.teamA` appears only in the ServeSideBadge preview — everything else goes through `TeamPalette`.
- **`TeamPalette`** (`isSwapped`, `court`): 8 fixed pairs indexed by `court % 8` so every device agrees: 0 blue/orange (assets), 1 purple/green, 2 pink/teal, 3 red/indigo, 4 brown/mint, 5 gold/cyan, 6 magenta/olive, 7 navy/coral. Pairs 1–7 are fixed RGB (no dark-mode variants). Rule: none lighter than the orange, so white digits read on all. `color(side)` = pair.a for A unless swapped; `name(side)` gives the colour word (watch "I'm the blue team").
- **Where chosen**: environment `\.teamPalette`, set at `RootView` (phone), `WatchRootView` (watch), `BoardRoot` (TV/board cover) from `display.areColorsSwapped`; widgets build it from `LiveScore.colorsSwapped`. Non-tournament modes always use court 0. Per-court pairs via `base.court(index)`: `CourtScoreboardView` (whole sheet incl. its full screen), `CourtRow`, `BoardCourtCard`, widget `CourtsSummary`, `WatchCourtPage`. `CourtSwatch(index:size:)` draws a court's two colours as a split rounded square (10pt default, 12 in CourtRow, 8 on watch/compact).
- **Swapping**: options menu "Swap colours" → `toggleTeamColors` → `DisplayPreferences.areColorsSwapped` (absolute value, revision-ordered, persisted, published to the other device). Followed by phone, watch, TV board, Live Activity. Separate from "Swap sides" (`isMirrored`, position only, acted on by the phone alone). Both reset to default when a new match is configured or resumed. Demo `-rekkert-demo-swap-colours`.
- **Blackout**: `FullscreenPreferences.isBlackout` (UserDefaults `fullscreenBlackout`, this phone only, not synced), toggled by the moon button in full screen. Only `FullscreenScoreView` reacts: halves black, team names in team colour, gap grey 0.3, chrome/panels white 0.16 instead of black 0.45/0.6; numbers and service-box outlines stay white; up-next names stay coloured. Demo `-rekkert-demo-blackout`.
- **Other palette consumers**: winner-court tally numbers, friendly "Up next" names, FriendlyRoundsSheet dots/games, court-sheet entry dots and field tint, CourtRow dots/scores/arrows, TV result icon, TV up-next names, Scorebug bars, compact island points, Smart Stack points. Out of scope but also painted: MatchResultView, HistoryDetailView, MatchTimelineSection, NewSessionView, EditNamesView, HelpPicture.

### Shared drawing
- **Compiled into phone + watch** (`Shared/**` in both targets): `ScoreboardView` (phone full; watch `compact: true` with heart-rate `badge` and link `notice`), `ScoreButton` (watch: `takesTaps` off when the whole page scores), `ServeSideBadge`/`ServeSideSlot` (watch sets `nearTeam` to the wearer's team; phone leaves A), `ScoreboardLayout` (`.phone` factory; watch has its own rules in `WatchSidePreferences`), `RoundCountdownText` (also TV header), `TeamPalette`/`CourtSwatch`, `scaledFont` (watch compact header and watch views), `CommitLabel` (phone Settings, watch menus).
- **Compiled into the widget extension**: only `Shared/TeamColors.swift` (+ its own TeamA/TeamB assets). The widget has its own drawing (`Scorebug`, `CourtsSummary`, `LeadersLine`, `LiveCountdown` which stops at zero, unlike `RoundCountdownText`).
- **Phone only**: `FullscreenScoreView` (own drawing, does not use ScoreButton), the TV board (`BoardView`, `BoardMatchView`, `BoardCourtsView`, `BoardStandings`), shared by the external display and the iPad board cover through `BoardRoot`.
- **Shared view models in RekkertCore** (all surfaces read the same truth): `ScoreboardSnapshot` (phone/watch scoreboards, also the source for `TVBoard` and `LiveScore`), `TVBoard` (TV + board cover), `LiveScore` (Lock Screen/Island/Smart Stack), `SessionResult` (TV result, phone/watch result screens), `PairingText` (friendly notices).
- **Not shared, worth unifying in a redesign**: the TV board shows no serve side; the full screen draws service boxes its own way; the phone shows the small badge; the Live Activity shows only a serving dot.

---

## Part 3 — Apple Watch


Scope: `WatchApp/Sources/**` + `Shared/**` (the watch target compiles all of `Shared/`, `Project.swift:161`). Deployment target watchOS 10.0 (`Project.swift:133`); RekkertKit `platforms: .watchOS(.v10)`.

Global facts that apply to every screen:
- **No SwiftUI availability gates in any watch view.** The only `#available` checks are in `WorkoutController.swift` (watchOS 11: effort score write; watchOS 27: preferred HR zones + zone times) and `Shared/RoundAlarmFollower.swift` (watchOS 26 `Observations`, else `observationChanges` fallback), and `Shared/HealthTypes.swift` (watchOS 11 effort type). All view APIs used are watchOS 10 (`containerBackground(for: .tabView)`, `.tabViewStyle(.verticalPage)`, `symbolEffect(.pulse)`, `contentTransition(.numericText())`, `defaultScrollAnchor`, `Button(_:systemImage:)`, `.rect(cornerRadius:)`, two-arg `onChange`).
- **SF Symbol risk:** "Swap player" uses `person.2.arrow.trianglehead.counterclockwise` (SF Symbols 6 → watchOS 11+). On watchOS 10 the icon most likely renders blank. All other symbols are SF Symbols ≤ 4.
- **Screen sizes:** no per-size code (no `screenBounds`, no `ViewThatFits`, no size classes). Everything relies on `lineLimit` + `minimumScaleFactor`, `frame(maxHeight: .infinity)`, and one `GeometryReader` (zone bar). Comments reference "a 40 mm face" (workout page, `WorkoutFormat.energy(active:total:)` drops the unit to fit).
- **Text sizing:** two systems mixed. `scaledFont(size:weight:)` (`Shared/ScaledFont.swift`, `@ScaledMetric` relative to `.caption2`, FR-031) grows with Dynamic Type; many other spots are fixed `.system(size:)` and do not grow. Listed per screen below.
- **Team colours:** `TeamPalette` (`Shared/TeamColors.swift`) via `@Environment(\.teamPalette)`; root sets `TeamPalette(isSwapped: model.store.display.areColorsSwapped)`. 8 colour pairs by court index (court 0 = asset colours `TeamA` blue / `TeamB` orange, light+dark variants in `WatchApp/Resources/Assets.xcassets`; then purple/green, pink/teal, red/indigo, brown/mint, gold/cyan, magenta/olive, navy/coral). White digits on all of them.
- **Near team:** `@Environment(\.nearTeam)` (`Shared/ServeSideBadge.swift`), default `.a`; court page sets it per board (see Court page).
- **Haptics played by views:** `.click` (most buttons), `.retry` (undo), `.start`/`.stop` (workout, start game), `.success` (menu confirmations, effort Done). Point buzzes are not view-driven (see WatchHaptics notes at end).
- **Demo switches** (`WatchApp/Sources/Views/WatchDemoLaunch.swift`, DEBUG only): `-rekkert-demo-watch-page menu|standings|controls|workout|presets|code|follow-phone`, `-rekkert-demo-watch-sides fixed|followPhone|manual`, `-rekkert-demo-watch-mine orange|blue`, `-rekkert-demo-watch-join CODE`, `-rekkert-demo-watch-link reconnecting|down`, `-rekkert-demo-health-explainer`. Shared seeding in `Shared/AppModel.swift` `seedDemoIfRequested()` also runs on the watch: `-rekkert-demo traditional|winnercourt|points|friendly|americano|mexicano|ladder` (+ `-rekkert-demo-warmup`, `-courts N`, `-length`, `-minutes N`, `-friendly-players N`, `-friendly-rounds N`, `-split`, `-sit-outs`, `-friendly-apart [N]`, `-swap-sides oddGames|everySet`), `-rekkert-demo-points N`, `-rounds`, `-score-round`, `-swap-colours`, `-swap-player`, `-finished`, `-undo-draw`, `-deuce`, `-presets`, `-workout`, `-workout-paused`, `-effort`, `-buzz [everyPoint|byTeam]`, `-workout-follow ...`, `-late-tap N`, `-late-finish N`, `-late-next N`, `-late-answer stay|leave|... N`. **There is no demo switch for tap-anywhere** (`haptics.tapAnywhere`); only phone Settings or tests set it.

---

### Root / page deck (`WatchApp/Sources/Views/WatchRootView.swift`, `WatchApp/Sources/RekkertWatchApp.swift`)
- **Reached from**: app launch (`RekkertWatchApp` → `WatchRootView` with `AppModel` from `WatchAppDelegate`; `model.start()` both in delegate and `.task`; `becameActive()` on scene `.active`). Also launched by a workout started from the phone (`handle(_ workoutConfiguration:)`) and by tapping the "follow match" notification (category `AppModel.followMatchCategory` → `standIn.followThePhone()`).
- **Shows** — which deck, by state (horizontal `.tabViewStyle(.page)`; fixed tags workout 1002, standings 1000, menu 1001, presets 1003, courts by court index / 0):
  - Warm-up (`state.warmingUpSince != nil`): [Workout page if tracking] · Warm-up page · Menu.
  - No match, `store.lastResult` set: **Result view alone, no deck** (no workout page, no menu).
  - No match, no result: [Workout] · Idle · Presets.
  - Traditional / winner court / point count: [Workout] · Court page (court 0) · Menu.
  - Friendly: [Workout] · Court page (round = `session.currentIndex`, court 0) · Menu.
  - Tournament with current round: [Workout] · one Court page per match in round (tag = court index) · Standings · Menu. Auto-selects the wearer's court (`store.me`) on appear, round change and `me` change.
  - Tournament without current round: **No-round view alone, no deck** (no menu, no workout page, so no Finish/Discard/Leave from the watch).
  - Workout page only in the deck while `workout.isTracking`; selection snaps back to 0 when it ends or when state flips between nil/non-nil.
  - Alerts/sheets owned here: (1) "\<host\> started a new match" (`betweenMatches.newMatch`) — OK / Leave (destructive) → `standIn.answer(.ok/.leave)`; strong buzz on arrival via `haptics.newMatch()` (if buzz mode ≠ off). (2) "Start a workout?" / "It's saved to Apple Health." (`follower.isAskingToStart`, shown after the new-match alert clears, polling 600 ms) — Start (`.start` haptic, `answerStart(true)`) / Not now. (3) Host stopped sharing: "\<host\> stopped sharing" / "The host stopped sharing" / idle variant "\<host\>'s sharing ended after 30 minutes without a match."; message "Your copy of the match is saved in History on your iPhone."; OK. (4) Own hosting idle stop: "Sharing stopped after 30 minutes without a match." OK. (5) Effort sheet (`workout.askingForEffort`; dismiss = skip). (6) Health explainer sheet (`workout.explaining`; dismiss = Not now).
- **Actions**: horizontal swipe between pages; alert buttons above.
- **watchOS notes**: none version-specific. Page dots drawn by system at top-trailing of vertical page (ScoreboardView reserves 10 pt for them).
- **Demo switch**: `-rekkert-demo-watch-page presets|menu|standings|workout|code` sets selection (`openDemoPage()`); `code` → menu + code sheet; `-rekkert-demo-health-explainer` → `workout.pretendExplaining()`.

### Court page — scoreboard (vertical page 0) (`WatchApp/Sources/Views/WatchCourtPage.swift` + `Shared/ScoreboardView.swift`, `Shared/ScoreButton.swift`, `Shared/ServeSideBadge.swift`, `Shared/RoundCountdownText.swift`, `Shared/TeamColors.swift`)
- **Reached from**: the default page of the deck during a match (horizontal page tag 0 / court index). Internally a vertical `TabView(.verticalPage)`: page 0 scoreboard, page 1 controls; resets to page 0 on round change. `ProgressView` if no snapshot.
- **Shows**:
  - Background: `containerBackground` = left team colour gradient at 0.25 opacity (per-court palette).
  - Header line (compact, `scaledFont(11)`): court swatch (8 pt, both colours of court, only when `courtLabel` ≠ nil i.e. tournament courts) · workout badge (only while tracking: pulsing pink `heart.fill` 9 pt + bpm 11 pt semibold; grey `pause.fill` when paused; black 40% capsule; is a button → workout page) · centre text = `notice ?? snapshot.detail` · round timer · 10 pt clear spacer for page dots.
    - `detail` examples: "Set N", "Set N · sudden death", "Tiebreak to 7", "Super tiebreak to 10", "\<team\> won", "Round N", "Round N · sudden death", "Round N · N to play", "Round N · deciding point", "Round N · \<names\> won", "Round N · stopped", "… · set N". Orange when sudden death, else secondary.
    - `notice` (yellow, replaces detail; priority): demo link override → first `standIn.statuses` line other than `.onTheHostsPhone` (guest: "Bluetooth is off on your iPhone", "Rekkert can't use Bluetooth on your iPhone", "Host out of reach since HH:MM", "Open Rekkert on your iPhone", "Your iPhone's app was closed: following on the watch", "Looking for the match…", "iPhone out of reach") → phone on another shared match ("Your iPhone is on \<host\>'s match") → **own match while hosting: "Sharing · N of M" / "Sharing · N on"**. So a sharing host never sees the detail line (set/tiebreak/sudden death text) on the watch board.
    - Timer: ladder countdown (`RoundCountdownText`: counts down; past end "+m:ss" in orange) or elapsed `Text(timerInterval:)` from `clockStart` (round or session); system-drawn so it runs on a dimmed wrist.
  - Two score halves (`ScoreButton`, order from `layout.order`): team colour fill; team name 11 pt semibold white 85% (min scale 0.5; tournament shows player names); serve slot above number for the far team, below for the near team (height 10): `ServeSideBadge` two half-court pills, lit half = serve court as seen from the wearer's end (mirrored for the far team) + server's name 10 pt semibold when line-up known and ≠ team name; number 54 pt bold rounded white (min scale 0.4, numeric transition). Dimmed to 55% opacity when `snapshot.isLocked`. (Non-compact serving dot is phone-only.)
  - Games line (when `snapshot.games` ≠ nil, traditional/winner court): completed sets secondary + current set semibold, 12 pt mono, ordered as shown, horizontal scroll anchored trailing, hidden indicators.
  - Undo button bottom-leading overlay (hidden in tap-anywhere): `arrow.uturn.backward` 12 pt in 30×30 black-40% circle; 35% opacity + disabled when nothing to undo.
  - Sudden-death row (when `snapshot.isSuddenDeath`): "Receivers pick" 10 pt semibold orange + "Right" (deuce) / "Left" (ad) mini bordered buttons 12 pt; chosen side tinted orange; disabled if `!canScore`.
  - Animated `.snappy` turn when layout mirrors (changeover / sides).
- **Actions**:
  - Normal mode: tap a half → point for that team (`store.tap(round:court:team:)`; `.click` haptic only if `haptics.clicksOnTap` = buzz off or "only when someone else scores"); long-press a half → undo; undo corner button → undo (`.retry` haptic; per-court undo in tournaments, `undoLast()` otherwise). Halves are not buttons when `!store.canScore` (guest without scoring access) — also removes long-press undo there.
  - **Tap-anywhere mode** (`model.store.haptics.tapAnywhere`, set on phone): halves become non-interactive faces; whole page: single tap → near team's point, double tap → other team's point (single tap waits out the double-tap window), long press → undo; undo button removed. Ignored when locked; `score()` still guards `canScore`.
  - Sudden-death Right/Left → `chooseServeSide(court)` (tournament: per round/court).
  - Workout badge tap → jumps to workout page.
  - Vertical swipe / Digital Crown → controls page.
  - No destructive action on this page (finish/discard/end round live on Menu behind dialogs).
- **watchOS notes**: fixed sizes: number 54, team name 11, server name 10, games 12, badge 9/11, undo icon 12, "Receivers pick" 10, Right/Left 12. Only the header uses `scaledFont`. A11y: half label "\<team\>, \<value\>[, \<player\> serving]"; hint "Double tap to add a point" / "Scoring is closed" (normal mode only; tap-anywhere has no hint or custom action); serve badge label e.g. "Ada serving from your right, the deuce court" / "… their ad court"; undo "Undo"; workout badge "Workout paused" / "Workout running, N beats per minute", hint "Opens the workout".
- **Demo switch**: `-rekkert-demo-watch-link reconnecting|down` (notice), `-rekkert-demo-watch-page follow-phone` (notice "Your iPhone is on a shared match"), `-rekkert-demo-watch-sides …`, `-rekkert-demo-watch-mine orange|blue` (near team), plus shared `-rekkert-demo …`, `-deuce`, `-swap-colours`, `-swap-player`, `-swap-sides`, `-workout[-paused]`, `-minutes`.

### Court page — controls (vertical page 1) (`WatchApp/Sources/Views/WatchCourtPage.swift`)
- **Reached from**: swipe up / Digital Crown down from the scoreboard.
- **Shows** (scroll view): `WatchPhonesMatchBanner` (see below); court label with 8 pt swatch (11 pt semibold secondary, tournament only); buttons (footnote); "Fix score" section (americano/mexicano only, not ladder, not locked, `canScore`): "Fix score" 11 pt + one `Stepper` 0…99 per side with 6 pt colour dot and current points.
- **Actions**:
  - "Swap serve" (`arrow.left.arrow.right`, `canScore`) → `swapServingTeam(round:court:)`.
  - "Swap player" (`person.2.arrow.trianglehead.counterclockwise`, `canScore && snapshot.canSwapServingPlayer`) → `swapServingPlayer(round:court:)`.
  - "Swap colours" (`circle.lefthalf.filled`, always) → `store.toggleTeamColors()` — **synced to the phone** (DisplayPreferences.areColorsSwapped).
  - "I'm the \<other colour\> team" (`person.fill`, only when not already answered by tournament `me` on this court) → `sides.chooseOtherSide(board:)` — watch-local, per session/round/court; hint "You are the \<colour\> team".
  - Fix score steppers → `setScore(round:court:points:)` (no confirmation; Crown drives focused stepper).
  - All with `.click` haptic.
- **watchOS notes**: fixed 11 pt texts; buttons footnote. Possible blank "Swap player" icon on watchOS 10.
- **Demo switch**: `-rekkert-demo-watch-page controls` (opens on page 1), `-rekkert-demo-watch-page follow-phone` (banner), `-rekkert-demo-swap-player`.

### Phone's-match banner (`WatchPhonesMatchBanner` in `WatchApp/Sources/Views/WatchRootView.swift`)
- **Reached from**: top of Idle page and of the court controls page.
- **Shows**: only when `standIn.phonesMatchElsewhere` ≠ nil: "Your iPhone is on \<host\>'s match" / "… a shared match" (footnote semibold); then by case: `.canFollow` → button; `.phoneOutOfReach` → "iPhone out of reach" 10 pt scaled; `.phoneCannotReachHost` → "Your iPhone can't reach the host" 10 pt scaled.
- **Actions**: "Get on it" (`arrow.right.circle`, prominent, `.click`) → `standIn.followThePhone()`.
- **watchOS notes**: none.
- **Demo switch**: `-rekkert-demo-watch-page follow-phone`.

### Menu (`WatchApp/Sources/Views/WatchMenuView.swift`)
- **Reached from**: right-most page of the match/warm-up deck (swipe left from the court/standings).
- **Shows** (scroll column, footnote bordered rows, leading-aligned labels): title `state.title ?? "Rekkert"` (headline, 2 lines); tournament plan progress (footnote secondary); status block (`scaledFont(11)`): "iPhone connected" green / "iPhone out of reach" secondary + each other `standIn.statuses` line with `applewatch.radiowaves.left.and.right`, green for "On the host's iPhone", orange otherwise; then rows below; `CommitLabel` (build commit, caption2 mono tertiary).
- **Actions** (in order, with conditions):
  - Sharing (only own match: `state != nil && canEndSession`): sharing on → "Code" (`qrcode`) sheet · "Who's on" (`person.2`) sheet · "Stop sharing" (red, confirm "Stop sharing? Everyone else stops following your matches." → `standIn.stopHosting()`); off → "Share" (`square.and.arrow.up`, `.click`, `standIn.startHosting()` + opens Code sheet).
  - `WatchWorkoutButton` (Pause/Resume + Start/Stop workout).
  - Winner court: "End round" (orange; `canRunRounds`, not warm-up) → confirm.
  - Tournament ladder (`canRunRounds`, not warm-up, round live): if timed: "Pause"/"Resume" round clock, "Add 2 min" (`snoozeRound(minutes: 2)`); if not done: "End round" (orange) → confirm "End the round on every court?".
  - Tournament: "Finish & save" (red) here when planned rounds reached (`finishesFirst`); "Next round"/"Another round" (blue; `canRunRounds`, not warm-up; disabled on ladder until `canDrawNextRound`) → confirm (non-ladder also marks round confirmed); "Me: \<name\>/Not set" (`person.crop.circle`) → sheet list "Nobody" + players → `store.setMe` (hint "Only your court buzzes, and your team follows you each round").
  - Friendly (`canRunRounds`, not warm-up): round finished → "Next round" (blue) → confirm "Draw the next round?"; else "End round" (orange, disabled until played) → confirm "Stop this round where it stands?".
  - "Sides: Static|Follow phone|Manual" (`lock`/`iphone.radiowaves.left.and.right`/`hand.tap`) cycles `sides.mode` (watch-local); hints "Blue stays on the left" / "Turns over whenever the phone does" / "Turns over only when you say so".
  - "Swap sides" (`rectangle.2.swap`) → `sides.flip` (forces Manual, watch-local, per session).
  - "Buzz: Off|Every point|You and them" (`hand.tap`) cycles `store.setHaptics(mode:)` — **synced with phone**; hint = mode explanation.
  - "Swap phone sides" (`rectangle.2.swap`) → `store.toggleScoreboardMirrored()` (moves the phone board only; synced DisplayPreferences.isMirrored).
  - "Undo" (not in warm-up; disabled when `!canUndo`; `.retry`) → global `store.undoLast()` (not per-court, even in tournaments).
  - Own match (`canEndSession`): "Finish & save" (red, when has results and not shown above) → confirm "Finish and save?"; "Discard"/"Call it off" (red, `trash`) → confirm "Call this off without saving?". Otherwise (someone else's match): "Leave" → confirm "Leave \<host\>'s sharing? Your iPhone leaves too." → `sharing.leave()`.
  - "Join again" (`canJoinAgain`) → `standIn.joinAgain()` + Join sheet; "Join a match" (`person.2`) → Join sheet.
  - Confirm dialogs: question titles listed above plus "End this round?", "Finish the round and draw the next?", "Everyone has partnered everyone. Play another round?", "The planned rounds are played. Play another?"; confirm labels End round / Next round / Finish / Discard (Finish/Discard destructive) + Cancel; `.success` haptic on perform.
  - Keeps all destructive/ending actions off the score page (design intent in file header).
- **watchOS notes**: all text Dynamic Type except status block (`scaledFont`). A11y hints as listed. Tints: orange end round, blue next round, red finish/discard/stop sharing, pink stop workout; plain rows untinted on purpose.
- **Demo switch**: `-rekkert-demo-watch-page menu`, `-rekkert-demo-watch-page code` (opens Code sheet), `-rekkert-demo-watch-sides …`, `-rekkert-demo-buzz …`.

### Code sheet (`WatchApp/Sources/Views/WatchCodeView.swift`)
- **Reached from**: Menu "Code"/"Share" (wrapped in `NavigationStack`), Idle sharing card "Code"/"Share" (**not** wrapped, so its "Code" title does not show there).
- **Shows**: sharing with code → code read-out 80 pt semibold rounded mono (min scale 0.2, 1 line); QR image on white rounded card (padding 8, no interpolation); "Scan with the Camera to join" footnote. Else trouble: "Can't reach your iPhone" / "Your iPhone is on someone else's sharing" (`iphone.slash`). Else `ProgressView` + "Sharing…".
- **Actions**: dismiss only.
- **watchOS notes**: fixed 80 pt. A11y: code label `code.digitByDigit`; QR hidden.
- **Demo switch**: `-rekkert-demo-watch-page code`.

### Who's on sheet (`WatchApp/Sources/Views/WatchGuestsView.swift`)
- **Reached from**: Menu "Who's on" (host sharing).
- **Shows**: nav title "N of M on" / "Who's on"; empty "Nobody has joined yet"; rows: name or "Phone N" (footnote semibold, 2 lines) + state 11 pt scaled tinted: "In step" green, "Catching up" secondary, "Out of reach since HH:MM" orange.
- **Actions**: scroll/dismiss.
- **watchOS notes**: row a11y combined "\<name\>, \<state\>".
- **Demo switch**: none.

### Standings page (`WatchStandingsView` in `WatchApp/Sources/Views/WatchCourtPage.swift`)
- **Reached from**: tournament deck, between the last court and the Menu.
- **Shows**: "Standings" headline; rows: rank (caption2 mono secondary, 16 pt column), player name (footnote, 1 line); ladder: current court "C\<n\>"/"–" (caption2) + rounds won (footnote bold mono); else total points (footnote bold mono).
- **Actions**: scroll only.
- **watchOS notes**: Dynamic Type fonts; no explicit a11y.
- **Demo switch**: `-rekkert-demo-watch-page standings` (+ `-rekkert-demo americano|mexicano|ladder`, `-rounds`).

### No-round view (`WatchNoRoundView` in `WatchApp/Sources/Views/WatchRootView.swift`)
- **Reached from**: tournament with no current round (replaces the whole deck).
- **Shows**: `sportscourt` icon; tournament name or format name; "Needs four players — add them on your iPhone." (fewer than one playable court) or "No round drawn yet."
- **Actions**: "Draw round" (prominent, `canRunRounds`) → `store.nextRound()`. Nothing else reachable (no menu, workout page, finish/discard/leave).
- **watchOS notes**: caption2/headline.
- **Demo switch**: none direct.

### Warm-up page (`WatchApp/Sources/Views/WatchWarmupPage.swift`)
- **Reached from**: centre page of the warm-up deck (match configured with warm-up).
- **Shows**: "Warm-up" label (`figure.run`, footnote semibold secondary); elapsed warm-up timer 28 pt semibold rounded yellow (system timer); `WatchHeartRate` if a workout is tracking.
- **Actions**: "Start game" (`play.fill`, prominent, `canRunRounds`) → `.start` haptic + `store.endWarmup()`. Menu during warm-up hides End/Next round and Undo.
- **watchOS notes**: fixed 28 pt. A11y "Warm-up time".
- **Demo switch**: `-rekkert-demo-warmup` with `-rekkert-demo …`.

### Workout page (`WatchApp/Sources/Views/WatchWorkoutPage.swift`)
- **Reached from**: left-most deck page while a workout is tracking; also via the scoreboard heart badge.
- **Shows** (non-scrolling, pink gradient background 0.2): elapsed 28 pt rounded (yellow running via system timer; secondary + static string when paused; "0:00" before start); `WatchHeartRate` (pulsing heart 13 pt, bpm 28 pt rounded, "BPM" 11 pt, "––" until first sample, pink); zone bar (if zones known): 5 pt capsules per zone (blue→red ramp), current lit, widths ∝ time in zone on watchOS 27+, equal widths below; "Zone N · lo–hi" + time in current zone 11 pt; figures: "Active / Total" kcal (or "Active" until basal arrives), "Average" bpm, "Highest" bpm (icons 10 pt, titles 11 pt, values 12 pt semibold); "Saving to Apple Health" 10 pt scaled.
- **Actions**: none (read-only by design; pause/stop live on Menu/Idle).
- **watchOS notes**: zone times watchOS 27+ only (fallback equal widths); preferred zones watchOS 27 else estimated from age/resting HR. Fixed sizes 28/13/11/10/12. A11y: "Workout time[, paused]", "N beats per minute" / "Heart rate, waiting for a reading", energy "N active, N total kilocalories", zone row combined.
- **Demo switch**: `-rekkert-demo-watch-page workout` + `-rekkert-demo-workout` / `-rekkert-demo-workout-paused`.

### Workout button (component) (`WatchApp/Sources/Views/WatchWorkoutButton.swift`)
- **Reached from**: Menu (row style), Idle (centred), Result (only while tracking and not being asked to stop).
- **Shows**: absent when Health unavailable; while tracking: "Pause workout"/"Resume workout" (`pause.circle`/`play.circle`, untinted) above "Stop workout" (`stop.circle`, pink); idle: "Start workout" (`figure.tennis`) + "Saves to Apple Health" 10 pt scaled; failure line 10 pt scaled ("Another workout is running", "Turn on Apple Health access for Rekkert in Settings on your iPhone.", "Couldn't start").
- **Actions**: start/stop/pause/resume, no confirmation; `.start`/`.stop` haptics.
- **watchOS notes**: none.
- **Demo switch**: `-rekkert-demo-workout[-paused]`.

### Workout follow card (component) (`WatchApp/Sources/Views/WatchWorkoutFollowCard.swift`)
- **Reached from**: top of Idle and inside Result (after match end with workout-on-match-end cue).
- **Shows**: `follower.stopsAt` → "Stopping workout in" + countdown (12 pt); `follower.isAskingToStop` → "Stop the workout?" (12 pt semibold).
- **Actions**: "Stop workout" (pink, `.stop`) → `answerStop(true)`; "Keep going" (`figure.tennis`, `.click`) → `keepGoing()`.
- **watchOS notes**: fixed 12 pt.
- **Demo switch**: `-rekkert-demo-workout-follow ask|automatic|start:…,end:…` + `-rekkert-demo-finished`.

### Effort sheet (`WatchApp/Sources/Views/WatchEffortSheet.swift`, `Shared/WorkoutEffortStyle.swift`)
- **Reached from**: modal from root when a finished workout awaits a rating.
- **Shows**: nav title "Effort"; score 44 pt bold rounded coloured by band (easy green, moderate yellow, hard orange, all-out red; "–" none); band title or "Turn the crown"; 10-capsule `EffortScale` (height 10, lit up to score).
- **Actions**: Digital Crown 0…10 step 1 (low sensitivity, crown haptics); tap a capsule to pick; "Skip" (`xmark`, cancellation) → `skipEffort()`; "Done" (`checkmark`, tinted, disabled until picked, `.success`) → `rate(score)`; swipe-dismiss = skip.
- **watchOS notes**: on watchOS 10 the rating is not written to Apple Health (`#available(watchOS 11)` in WorkoutController), only sent to phone history. Fixed 44 pt. A11y: scale is adjustable "Effort", value "N · Title"/"Not rated".
- **Demo switch**: `-rekkert-demo-effort`.

### Health explainer sheet (`WatchApp/Sources/Views/WatchHealthExplainer.swift`, `Shared/AppleHealthMark.swift`)
- **Reached from**: modal from root before Health authorization (first start / prepare).
- **Shows**: Apple Health mark (icon + "Apple Health", never inside a control); "Rekkert works with Apple Health"; explanatory paragraph.
- **Actions**: "Continue" (prominent) → `answerExplainer(true)`; "Not now" → false; dismiss = Not now.
- **watchOS notes**: Dynamic Type fonts; mark a11y "Apple Health".
- **Demo switch**: `-rekkert-demo-health-explainer`.

### Idle / start page (`WatchIdleView` in `WatchApp/Sources/Views/WatchRootView.swift`)
- **Reached from**: centre of the no-match deck.
- **Shows** (scroll, top→bottom): workout follow card; phone's-match banner; sharing card (below); "No room on this match" + advice ("The host already has N others on. One of them has to leave first.") when the phone was turned away; connection label "iPhone connected" (green) / "iPhone not reachable" (10 pt scaled); buttons; `CommitLabel`.
- **Actions**: "OK" (dismiss turned-away); "Quick match" (`bolt`) → default traditional; "Join a match" (`person.2`) → Join sheet; "Join again" (`canJoinAgain`, `.click`) → `joinAgain()` + Join sheet; workout button. Starting own match while the phone is a guest asks first: "This takes your iPhone off \<host\>'s sharing." → "Start anyway" (destructive) / Cancel. Between-matches dialog (no result screen, `betweenMatches.ask`): host "Keep sharing?" → Keep sharing / Stop sharing (destructive); guest "Stay for \<host\>'s next match?" → Stay / Leave (destructive); message "Nobody on yet"/"N of M on"/"\<host\> is keeping it shared.".
- **watchOS notes**: footnote buttons; 10/11 pt scaled.
- **Demo switch**: `-rekkert-demo-watch-join CODE` (opens Join sheet), `-rekkert-demo-watch-page follow-phone`, `-rekkert-demo-late-answer …`.

### Sharing card (component on Idle) (`WatchApp/Sources/Views/WatchSharingCard.swift`)
- **Shows**: guest waiting between host's matches → "On \<host\>'s sharing"/"On a shared match" (13 pt semibold scaled) + "Waiting for the next match" (11 pt scaled); host sharing → "Sharing · N of M" (13 pt semibold scaled); not sharing → Share button; "Can't reach your iPhone" orange 11 pt (non-guest trouble).
- **Actions**: guest "Leave" (destructive) → confirm "Leave \<host\>'s sharing? Your iPhone leaves too." → `sharing.leave()`; host "Code" → Code sheet; "Stop sharing" (destructive) → confirm → `standIn.stopHosting()`; "Share" (`person.2.wave.2`) → `startHosting()` + Code sheet. (Dialogs here have no explicit Cancel; system supplies it.)
- **watchOS notes**: Code sheet without `NavigationStack` here.
- **Demo switch**: none.

### Presets page (`WatchPresetsView` in `WatchApp/Sources/Views/WatchRootView.swift`)
- **Reached from**: swipe right of Idle (no-match deck).
- **Shows**: "Sharing · N of M" (11 pt scaled) when hosting; "Presets" headline + one bordered row per preset: name (footnote semibold) + configuration summary (10 pt fixed, 1 line); empty: `list.bullet`, "No presets yet", "Save a preset on your iPhone and it shows up here, ready to start." (10 pt fixed).
- **Actions**: tap preset → `store.start(preset)` (same take-phone-off confirmation as Quick match). Presets edited only on phone.
- **watchOS notes**: fixed 10 pt.
- **Demo switch**: `-rekkert-demo-watch-page presets` + `-rekkert-demo-presets`.

### Join sheet (`WatchApp/Sources/Views/WatchJoinView.swift`)
- **Reached from**: Idle "Join a match"/"Join again", Menu "Join a match"/"Join again".
- **Shows**: nav title "Join"; by `model.joining`: `.off` → code display "···-···"/typed (title3 mono, tertiary when empty), 3×3 keypad + blank/0/delete (min height 32, quaternary keys), "Join" (prominent, disabled until 6 digits), hint 10 pt scaled "Six digits, as the host reads them out." / "No iPhone here — your watch looks for the host's iPhone itself."; `.searching` → spinner "Looking for the match…"; `.joined` → "Joined. Waiting for the match…"; `.failed` → icon + title ("No match on \<code\> nearby", "Code not accepted", "iPhone cannot look", "iPhone did not hear", "No room on this match", "Bluetooth is off on your iPhone", "Rekkert can't use Bluetooth", "Update Rekkert to join") + advice 10 pt scaled.
- **Actions**: digit keys (auto-submit at 6 digits, `.click`); delete; Join; Cancel (searching/joined) → `stopJoining()` + dismiss; "Try again" → reset. If the wrist is hosting: confirm "Joining another match stops sharing for everyone on yours." → Join (destructive)/Cancel. Auto-dismiss when a session lands; closing → `joinScreenClosed()`.
- **watchOS notes**: custom keypad because watchOS has no number keyboard. A11y: code "Code" with value digits spaced / "None typed"; delete "Delete".
- **Demo switch**: `-rekkert-demo-watch-join CODE`.

### Result view (`WatchApp/Sources/Views/WatchResultView.swift`)
- **Reached from**: replaces everything after a match ends (`store.lastResult`), until Done.
- **Shows**: symbol `trophy.fill`/`equal.circle.fill`/`flag.checkered` tinted winner colour (grey otherwise); headline (min scale 0.6); score 26 pt heavy rounded tinted; detail 11 pt; workout follow card; end-of-match question (below) or Done; standings ("Standings" 11 pt, rows 12 pt mono: rank, name, value); rounds ("Rounds" 11 pt; per round title + score, then each team with 5 pt colour dot, 11 pt). Colours from court-0 palette.
- **Actions**: "Done" (prominent, tinted) → `acknowledgeResult()`; "Undo last point"/"Back to it" (`resultRewind && canScore`, `.retry`) → `undoResult()`; workout button if still tracking. No page swipes (no deck).
- **watchOS notes**: fixed 26/11/12 pt.
- **Demo switch**: `-rekkert-demo-finished` (+ `-rekkert-demo-undo-draw`, `-late-finish N`).

### End-of-match question (component in Result) (`WatchApp/Sources/Views/WatchEndOfMatchQuestion.swift`)
- **Shows**: host "Keep sharing?" + "Nobody on yet"/"N of M on"/"N on" (11 pt scaled); "Can't reach your iPhone" orange; guest "Stay for \<host\>'s next match?" + "\<host\> is keeping it shared.".
- **Actions**: host Keep sharing (prominent) / Stop sharing (destructive); guest Stay / Leave (destructive) → `standIn.answer(...)`.
- **watchOS notes**: a11y contain.
- **Demo switch**: `-rekkert-demo-late-answer …`, `-rekkert-demo-late-finish N`.

### Non-visual UI behaviour that a redesign must keep
- `WatchHaptics` (`WatchApp/Sources/WatchHaptics.swift`): point buzz per `HapticPreferences.buzz(forTeam:mine:scoredHere:)` — 1 tap (yours / every point) or 2 taps 320 ms apart (theirs, "You and them"); strength light `.click`/medium `.start`/strong `.notification`; tournament `me` limits buzz to own court; reach cue buzz once going out of reach and once back (`ReachCue`, 15 s patience) when mode ≠ off; strong buzz on host's new match; `clicksOnTap` decides whether the scoreboard's own tap clicks.
- `RoundAlarmFollower` (`Shared/RoundAlarmFollower.swift`): ladder round time up → `.notification` haptic + local notification "Time" / "Round N is up. Finish the point, then end the round."; on-screen only via orange "+m:ss" in the header.
- `WatchSidePreferences` (`WatchApp/Sources/WatchSidePreferences.swift`): watch-local UserDefaults `watchSideMode` (fixed/followPhone/manual, default fixed), `watchSidesFlippedFor` (session uuid), `watchSidesChosen` (per session:round:court near team). `.fixed` = blue on the left (`isMirrored = display.areColorsSwapped`); `.followPhone` = `display.isMirrored != endsSwapped`; `.manual` = fixed XOR flipped-for-this-session. Near team default = blue side.
- Friendly pairing rules, sit-outs/bench and rule notices are phone-only; the watch shows only the board for court 0 of the current round.

---

### Phone → watch settings channel

**Types (RekkertCore, Codable value types, last-writer-wins by counter):**
- `HapticPreferences` — `Packages/RekkertKit/Sources/RekkertCore/Persistence/HapticPreferences.swift`. Fields: `mode: HapticMode` (off/everyPoint/byTeam), `onlyWhenSomeoneElseScores`, `strength: HapticStrength`, `tapAnywhere`, `workoutOnMatchStart/End: WorkoutCue`, `me: Me?` (session-scoped tournament identity), `revision: UInt64`, `updatedAt`, private `schema` (`currentSchema = 2`; hand-rolled decoder caps schema by fields present so old builds that re-save without new fields lose). `setting(...)` bumps revision; `adopting(_:)` = higher revision → higher schema → later `updatedAt`. Never reset between matches.
- `DisplayPreferences` — `Packages/RekkertKit/Sources/RekkertCore/Persistence/DisplayPreferences.swift`. Fields: `isMirrored` (phone board only), `areColorsSwapped` (both devices), `revision`, `updatedAt`; `blueSide`; `adopting(_:)` by revision then `updatedAt`. **Reset to default (`reset()`, revision+1, published) on every new match** by `MatchStore.resetDisplayForNewMatch()`, called from `configure(_:warmup:)` (MatchStore.swift ~285) and `resume(_:from:)` (~899).

**Owner / API:** `MatchStore` (`Packages/RekkertKit/Sources/RekkertSync/MatchStore.swift`) holds `public private(set) var display` / `haptics` (loaded from `SessionStore.loadDisplay()`/`loadHaptics()` = `display.json`/`haptics.json`, `SessionStore.swift:416-440`). Setters: `setScoreboardMirrored`, `toggleScoreboardMirrored`, `setTeamColorsSwapped`, `toggleTeamColors`, `setHaptics(mode:onlyWhenSomeoneElseScores:strength:tapAnywhere:workoutOnMatchStart:workoutOnMatchEnd:)`, `setMe(_:)`. Each goes through `apply(_:publish:)` (~985-1001): save to disk → `transport.queue(encode(.haptics/.display))` → `sendLive(...)`. Phone UI: `App/Sources/Views/SettingsView.swift` (Buzz picker, only-others toggle, strength, "Tap anywhere to score" under "Watch", workout cues; shown only when `AppModel.canPairWatch`), `App/Sources/Views/MatchOptionsMenu.swift:101` ("Swap colours"). Watch UI writes the same store (Menu "Buzz", court "Swap colours", "Swap phone sides", "Me") — channel is bidirectional.

**Envelope:** `Wire` enum, `Packages/RekkertKit/Sources/RekkertCore/Sync/Wire.swift:197` — `case display(DisplayPreferences)` (:243), `case haptics(HapticPreferences)` (:256). Same envelope as match traffic (`hello`, `events`, `snapshot`, …) but **separate cases; never inside the match log or snapshot**.

**Routing / scope (the "never with a shared match" guarantee):** `Shared/AppModel.swift:68-76` builds one `FanOutTransport` on both devices: `WatchConnectivityTransport` attached `as: .pairedDevice`; `LocalNetworkTransport` and `BluetoothTransport` attached `as: .sharedSession` (the watch's own Bluetooth path for standalone following is also `.sharedSession`). `FanOutTransport.Scope` (`Packages/RekkertKit/Sources/RekkertSync/FanOutTransport.swift:13-63`): `.pairedDevice` carries everything and is the only durable child; `.sharedSession.carries` is an **exhaustive switch** returning false for `.presets, .display, .role, .workout, .left, .haptics, .sharing, .displaced`, and `admits(_:)` applies the same filter to inbound packets from non-paired children. `queue` only reaches durable children (`:315-319`); `sendLive` filters by `carries` (`:210-212`). Adding a new `Wire` case will not compile until it is classified in that switch.

**WatchConnectivity mechanics** (`Packages/RekkertKit/Sources/RekkertSync/WatchConnectivityTransport.swift`): `sendLive` → `WCSession.sendMessage` (only when reachable, reply = hello); `queue` → `WCSession.transferUserInfo` (durable FIFO; held until activation; > 60 KB goes as `transferFile`); `publishSnapshot` → `updateApplicationContext` (≤ 250 KB else file) — **application context is used only for `Wire.snapshot` (the match log)**. So preferences travel over sendMessage + transferUserInfo, the same two WC channels that carry match `events`, but not the application context that carries the match snapshot. Size limits in `WatchPayloadRoute.swift`.

**Resend / receive:** `shareDisplay()` / `shareHaptics()` (MatchStore.swift ~2780-2790) send live only when `hasBeenSet` (revision > 0), on `synchronise()` (activation, foreground via `AppModel.becameActive()`, reachability) and whenever a hello arrives from the paired device (~2049-2056). Inbound handler `case .display` / `case .haptics` (~2181-2192): `adopting` → `apply(publish: false)` (+ `identifyAsMe()` for haptics). A watch with no phone in reach keeps its last persisted copy.

**Watch consumers:** `WatchRootView` → `.environment(\.teamPalette, TeamPalette(isSwapped: model.store.display.areColorsSwapped))`; `WatchSidePreferences.layout/nearTeam` read `store.display`; `WatchCourtPage.tapsAnywhere` = `store.haptics.tapAnywhere`; `WatchHaptics.preferences/display` closures (`Shared/AppModel.swift:197-205`); `WorkoutFollower(cues: { store.haptics })`.

**Device-local precedents (never travel):** watch `WatchSidePreferences` (UserDefaults), phone `App/Sources/FullscreenPreferences.swift` (UserDefaults `fullscreenBlackout`).

**Implications for a per-device "look" preference that the watch follows from its own phone:**
- Do not put it in `DisplayPreferences`: it is reset every new match and its `areColorsSwapped` is a per-match choice.
- Either (a) a new field on `HapticPreferences` (already pair-only, never reset, durable via transferUserInfo, re-sent on reconnect; requires bumping `currentSchema` and the schema-capping logic in `init(from:)`; name/semantics mismatch), or (b) a new `Wire` case (e.g. `.look(...)`) with its own `MatchStore` property, `SessionStore` load/save, `apply`/`share…` on reconnect, added to the `false` list in `Scope.sharedSession` (compile-enforced) and handled in the inbound switch. Older builds fail to decode an unknown `Wire` case and drop it.
- Neither path touches `Wire.snapshot`/`MatchLog`/presets, so nothing rides with a shared match as long as it stays out of those.
