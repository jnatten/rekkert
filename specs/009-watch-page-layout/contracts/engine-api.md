# Contract: Engine and Store API

The public surface the watch and phone views call. Everything in `RekkertCore` is pure and
covered by device-free tests. `MatchStore` additions publish over the pair transport as the
existing preference setters do. Shapes are given as Swift signatures for precision, and the
bodies are the implementer's.

## RekkertCore

### `WatchMenu` (Presentation/WatchMenu.swift)

```swift
extension WatchMenu {
    public enum Action: Sendable, Hashable, Identifiable {
        case nextRound(isAnother: Bool)
        case endRound
        case pause, resume
        case addTime(minutes: Int)
        case finish
        case discard, callOff, leave

        public var id: String { get }
        public var title: String { get }            // "Next round", "Another round", "End round", "Pause", …
        public var confirmation: Confirmation? { get } // nil: pause, resume, addTime, leave (asks its own)
        public var endsSession: Bool { get }        // finish, discard, callOff
    }

    /// The new look's match actions: enabled only, in the fixed order of FR-010.
    public var actions: [Action] { get }
}
```

Invariants (tested):

- The index of any two actions in `actions` follows the order
  `nextRound < endRound < pause/resume < addTime < finish < discard/callOff/leave`.
- No action that `roundActions` holds as `isEnabled == false` appears.
- `finish` appears at most once.
- `roundActions`, `endings`, `question(_:)` and `roundSettledByNext` are unchanged.

### `WatchCourt` (Presentation/WatchCourt.swift)

```swift
extension WatchCourt {
    /// The new look's warning: link trouble, or the phone on another match. Never the
    /// sharing count.
    public static func linkTrouble(
        linkTrouble: String?,
        isPhoneOnAnotherMatch: Bool,
        phonesHostName: String?
    ) -> String?
}
```

### `ScoreboardSnapshot` (Presentation/ScoreboardSnapshot.swift)

```swift
extension ScoreboardSnapshot {
    /// The court status, short enough for a 40 mm header. `detail` is unchanged.
    public var compactDetail: String
}
```

### `DisplayPreferences` (Persistence/DisplayPreferences.swift)

```swift
extension DisplayPreferences {
    public var swappedCourts: [Int]                       // stored, see data-model.md
    public func isSwapped(court: Int) -> Bool
    public func blueSide(court: Int) -> TeamSide
    public func setting(court: Int, swapped: Bool, at date: Date = Date()) -> DisplayPreferences
}
```

### `HapticPreferences` and Me (Persistence/HapticPreferences.swift, Presentation/MeRoster.swift)

```swift
public struct MySide: Codable, Sendable, Hashable {
    public var session: UUID
    public var side: TeamSide
    public var name: String?
}

extension HapticPreferences {
    public var mySide: MySide?
    public func choosing(side: MySide?, at date: Date = Date()) -> HapticPreferences // clears `me`
    // `choosing(me:)` now also clears `mySide`.
}

public enum MeChoice: Sendable, Hashable {
    case player(PlayerID)
    case side(TeamSide, name: String?)
}

public enum MeRoster {
    public struct Option: Sendable, Hashable, Identifiable {
        public var choice: MeChoice?      // nil is "Nobody"
        public var title: String
        public var side: TeamSide?        // for a colour swatch, when known
    }
    public static func options(in state: SessionState) -> [Option]
    public static func side(of choice: MeChoice, in state: SessionState, round: Int, court: Int) -> TeamSide?
    public static func title(_ choice: MeChoice?, in state: SessionState) -> String
    public static func name(_ choice: MeChoice, in state: SessionState) -> String?
    public static func choice(named name: String, in state: SessionState) -> MeChoice?
    /// The side the wearer counts as theirs for a point, or nil for no buzz at all.
    public static func buzzSide(round: Int, court: Int, me: MeChoice?, in state: SessionState, fallback: TeamSide) -> TeamSide?
}
```

`WatchMenu.me(_:in:)` and `WatchMenu.meHint` stay for the classic look. The new look reads
`MeRoster.title`. Its hint is "Your end of the court, and your points when the watch buzzes".
In a tournament it appends "Only your court buzzes".

### `WatchStart` (Presentation/WatchStart.swift)

```swift
public struct WatchStart: Sendable, Hashable {
    public enum Share: Sendable, Hashable { case share, sharing(String), guest(hostName: String?) }
    public enum Workout: Sendable, Hashable { case start, stop }
    public enum Join: Sendable, Hashable { case join, getOnPhonesMatch, joinAgain }

    public let share: Share
    public let workout: Workout?          // nil when Health is unavailable
    public let join: Join
    public let status: String?            // at most one short line

    public init(
        isGuest: Bool,
        hostName: String?,
        sharingCountLine: String?,        // non-nil while hosting and sharing
        canFollowPhone: Bool,
        canJoinAgain: Bool,
        isPhoneReachable: Bool,
        cannotReachPhoneForHosting: Bool,
        workoutAvailable: Bool,
        workoutTracking: Bool
    )
}
```

### `LiveScore` (Presentation/LiveScore.swift)

```swift
extension LiveScore { public var swappedCourts: [Int] }   // decodeIfPresent ?? []
```

## RekkertSync — `MatchStore`

```swift
extension MatchStore {
    // Colours
    public func setCourtColorsSwapped(_ court: Int, _ swapped: Bool)  // absolute; no-op if unchanged
    public func toggleCourtColors(_ court: Int)

    // Me
    public var meChoice: MeChoice? { get }        // current session only
    public func setMe(_ choice: MeChoice?)        // publishes; then identifyAsMe()
    // `setMe(_ player: PlayerID?)` stays, as `setMe(player.map(MeChoice.player))`.
    // `identify(as:)` and `reidentify()` use `MeRoster.choice(named:in:)` in every format.
    // `identifyAsMe()` renames to `MeRoster.name(…)` in every format; a bare team renames nothing.
}
```

Behaviour pinned by tests:

- `setCourtColorsSwapped` sends the whole `DisplayPreferences`. A second delivery of the same
  value changes nothing.
- `setMe(.side(…))` stores `mySide` and clears `me`, and the reverse. The paired device
  adopts it by revision.
- `meChoice` is nil once the session changes.

## Watch app (thin shells, no rules)

| Type | Reads | Calls |
|---|---|---|
| `WatchBoard.playingAs` | `MeRoster.side(of: store.meChoice, …)` | — |
| `WatchBoard.layout` / `nearTeam` | `sides.layout(court:…, courtIndex:)`, `display.blueSide(court:)` | — |
| `WatchHaptics.heard` | `MeRoster.buzzSide`; plays nothing when it returns nil | — |
| `WatchSidePreferences.layout(court:display:session:courtIndex:)` | `display.isSwapped(court:)` | — |
| `TeamPalette(display:)`, `RefreshedPalette(display:)` | `areColorsSwapped`, `swappedCourts` | — |
