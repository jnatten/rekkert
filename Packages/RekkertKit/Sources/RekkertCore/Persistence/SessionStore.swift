import Foundation

public struct ActiveSession: Codable, Sendable, Hashable {
    public var log: MatchLog
    public var outbox: Outbox
    /// Sessions that have been finished or replaced here. A counterpart that has not caught
    /// up yet will keep offering them back, and without this they would be adopted again.
    public var retired: [UUID]
    /// The retired sessions that were thrown away rather than kept, so a counterpart told of
    /// the ending later is told to throw it away too.
    public var discarded: [UUID]
    /// Which end of a shared session this is, so a guest that relaunches mid-match does not
    /// come back holding the whistle.
    public var role: SessionRole
    /// What the other half of the pair last said it was, so a watch relaunched with its phone out
    /// of reach does not take the host's match for its own.
    public var pairedRole: SessionRole
    /// The session this device was last somebody else's guest on. A watch drops its own role at
    /// launch, and this is what still says the match on it is not the pair's to end.
    public var guestOf: UUID?
    /// A match stepped off on purpose, and one the pair stepped off together. Both are still
    /// offered back by whoever is on them — a watch hands its last snapshot over again every
    /// time it wakes — so they have to outlive the app.
    public var leftSessionID: UUID?
    public var counterpartLeftSessionID: UUID?
    /// The other half of the pair, as its hello named it. The first packets after a cold start
    /// come off the pair's persisted channels before any hello, and whether a match is the
    /// pair's own has to be answered on them.
    public var pairedDevice: DeviceID?
    /// The sharing protocol the pair last said it speaks.
    public var pairedProtocol: Int?
    public var access: ShareAccessTable?
    public var guests: [GuestCard]
    public var identity: String?
    public var betweenMatches: BetweenMatches

    public init(
        log: MatchLog,
        outbox: Outbox = Outbox(),
        retired: [UUID] = [],
        discarded: [UUID] = [],
        role: SessionRole = .solo,
        pairedRole: SessionRole = .solo,
        guestOf: UUID? = nil,
        leftSessionID: UUID? = nil,
        counterpartLeftSessionID: UUID? = nil,
        pairedDevice: DeviceID? = nil,
        pairedProtocol: Int? = nil,
        access: ShareAccessTable? = nil,
        guests: [GuestCard] = [],
        identity: String? = nil,
        betweenMatches: BetweenMatches = BetweenMatches()
    ) {
        self.log = log
        self.outbox = outbox
        self.retired = retired
        self.discarded = discarded
        self.role = role
        self.pairedRole = pairedRole
        self.guestOf = guestOf
        self.leftSessionID = leftSessionID
        self.counterpartLeftSessionID = counterpartLeftSessionID
        self.pairedDevice = pairedDevice
        self.pairedProtocol = pairedProtocol
        self.access = access
        self.guests = guests
        self.identity = identity
        self.betweenMatches = betweenMatches
    }

    private enum CodingKeys: String, CodingKey {
        case log, outbox, retired, discarded, role, pairedRole, guestOf, leftSessionID, counterpartLeftSessionID, pairedDevice
        case pairedProtocol, access, guests, identity, betweenMatches
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        log = try container.decode(MatchLog.self, forKey: .log)
        outbox = try container.decode(Outbox.self, forKey: .outbox)
        retired = try container.decodeIfPresent([UUID].self, forKey: .retired) ?? []
        discarded = try container.decodeIfPresent([UUID].self, forKey: .discarded) ?? []
        role = try container.decodeIfPresent(SessionRole.self, forKey: .role) ?? .solo
        pairedRole = try container.decodeIfPresent(SessionRole.self, forKey: .pairedRole) ?? .solo
        guestOf = try container.decodeIfPresent(UUID.self, forKey: .guestOf)
        leftSessionID = try container.decodeIfPresent(UUID.self, forKey: .leftSessionID)
        counterpartLeftSessionID = try container.decodeIfPresent(UUID.self, forKey: .counterpartLeftSessionID)
        pairedDevice = try container.decodeIfPresent(DeviceID.self, forKey: .pairedDevice)
        pairedProtocol = try container.decodeIfPresent(Int.self, forKey: .pairedProtocol)
        access = try container.decodeIfPresent(ShareAccessTable.self, forKey: .access)
        guests = try container.decodeIfPresent([GuestCard].self, forKey: .guests) ?? []
        identity = try container.decodeIfPresent(String.self, forKey: .identity)
        betweenMatches = try container.decodeIfPresent(BetweenMatches.self, forKey: .betweenMatches) ?? BetweenMatches()
    }
}

public struct HistoryRecord: Codable, Sendable, Hashable, Identifiable {
    public var id: UUID
    public var finishedAt: Date
    public var title: String
    public var state: SessionState
    /// When the session was first configured, kept so a match can be lined up against a
    /// workout that was running at the time. Absent on anything filed before workouts
    /// existed, which `playedFrom` stands in for.
    public var startedAt: Date?
    /// When the last of it was played. A session can be filed long after — displaced by
    /// another one, or found on a phone that was off — and it is this, not the filing, that
    /// says which workout it belongs to. Absent on anything filed before event times existed.
    public var playedUntil: Date?
    public var note: String?

    public init(
        id: UUID = UUID(),
        finishedAt: Date = Date(),
        title: String,
        state: SessionState,
        startedAt: Date? = nil,
        playedUntil: Date? = nil,
        note: String? = nil
    ) {
        self.id = id
        self.finishedAt = finishedAt
        self.title = title
        self.state = state
        self.startedAt = startedAt
        self.playedUntil = playedUntil
        self.note = note
    }

    /// Trimmed, and gone altogether when nothing is left.
    public func noted(_ note: String) -> HistoryRecord {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        var record = self
        record.note = trimmed.isEmpty ? nil : trimmed
        return record
    }

    /// The stretch of time this was played over. A record from before start times were kept
    /// collapses to the instant it finished, which still lands inside a workout that was
    /// running then.
    public var playedFrom: Date { startedAt ?? finishedAt }
    public var playedTo: Date { playedUntil ?? finishedAt }

    private enum CodingKeys: String, CodingKey { case id, finishedAt, title, state, startedAt, playedUntil, note }

    /// Hand-rolled so that a record written before `startedAt` existed still decodes.
    /// `history()` drops what it cannot read without a word, so a synthesised decoder
    /// gaining a field would quietly empty the history.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        finishedAt = try container.decode(Date.self, forKey: .finishedAt)
        title = try container.decode(String.self, forKey: .title)
        state = try container.decode(SessionState.self, forKey: .state)
        startedAt = try container.decodeIfPresent(Date.self, forKey: .startedAt)
        playedUntil = try container.decodeIfPresent(Date.self, forKey: .playedUntil)
        note = try container.decodeIfPresent(String.self, forKey: .note)
    }
}

/// Atomic Codable JSON on disk. The active session is what makes an interrupted match
/// resume; history is archived once a session finishes.
public struct SessionStore: Sendable {
    public let directory: URL

    private var activeURL: URL { directory.appending(path: "active.json") }
    private var historyDirectory: URL { directory.appending(path: "history", directoryHint: .isDirectory) }
    private var workoutsDirectory: URL { directory.appending(path: "workouts", directoryHint: .isDirectory) }

    public init(directory: URL) {
        self.directory = directory
    }

    public static func applicationSupport(
        bundleFolder: String = "Rekkert",
        fileManager: FileManager = .default
    ) throws -> SessionStore {
        let base = try fileManager.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: true
        )
        return SessionStore(directory: base.appending(path: bundleFolder, directoryHint: .isDirectory))
    }

    // MARK: - Active session

    /// A session written by an older build may no longer decode. Rather than failing every
    /// launch on the same file, it is set aside once and the app starts clean.
    public func loadActive() throws -> ActiveSession? {
        guard let data = try? Data(contentsOf: activeURL) else { return nil }
        do {
            return try decoder.decode(ActiveSession.self, from: data)
        } catch {
            let quarantine = directory.appending(path: "active-unreadable.json")
            try? FileManager.default.removeItem(at: quarantine)
            try? FileManager.default.moveItem(at: activeURL, to: quarantine)
            return nil
        }
    }

    public func save(_ session: ActiveSession) throws {
        try write(try encoder.encode(session), to: activeURL)
    }

    public func clearActive() throws {
        try? FileManager.default.removeItem(at: activeURL)
    }

    // MARK: - Farewells

    private var farewellsDirectory: URL { directory.appending(path: "farewells", directoryHint: .isDirectory) }

    /// The log a session ended on, kept so a counterpart that missed the ending can be
    /// handed it later. Only the last few: the retired list outlives them, and a session old
    /// enough to have fallen off is one nobody is still scoring into.
    public static let farewellsKept = 3

    public func save(farewell log: MatchLog) throws {
        try write(
            try encoder.encode(log),
            to: farewellsDirectory.appending(path: "\(log.sessionID.uuidString).json")
        )
        for stale in farewells().dropFirst(Self.farewellsKept) {
            try? FileManager.default.removeItem(
                at: farewellsDirectory.appending(path: "\(stale.sessionID.uuidString).json")
            )
        }
    }

    /// Most recently saved first. Not by when the match started: a long one joined late ends
    /// after matches that started later, and would be the first let go of.
    public func farewells() -> [MatchLog] {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: farewellsDirectory, includingPropertiesForKeys: [.contentModificationDateKey]
        )) ?? []
        return urls
            .filter { $0.pathExtension == "json" }
            .sorted { modified($0) > modified($1) }
            .compactMap { try? decoder.decode(MatchLog.self, from: Data(contentsOf: $0)) }
    }

    // MARK: - History

    public func archive(_ record: HistoryRecord) throws {
        try write(
            try encoder.encode(record),
            to: historyDirectory.appending(path: "\(record.id.uuidString).json")
        )
    }

    public func history() throws -> [HistoryRecord] {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: historyDirectory, includingPropertiesForKeys: nil
        )) ?? []
        return urls
            .filter { $0.pathExtension == "json" }
            .compactMap { try? decoder.decode(HistoryRecord.self, from: Data(contentsOf: $0)) }
            .sorted { $0.finishedAt > $1.finishedAt }
    }

    /// One record, without decoding the rest of the shelf — what a screen showing a single
    /// match needs on every redraw.
    public func historyRecord(_ id: UUID) -> HistoryRecord? {
        guard let data = try? Data(contentsOf: historyDirectory.appending(path: "\(id.uuidString).json"))
        else { return nil }
        return try? decoder.decode(HistoryRecord.self, from: data)
    }

    public func deleteHistory(_ id: UUID) throws {
        try? FileManager.default.removeItem(at: historyDirectory.appending(path: "\(id.uuidString).json"))
        try? FileManager.default.removeItem(at: timelinesDirectory.appending(path: "\(id.uuidString).json"))
    }

    // MARK: - Timelines

    /// Beside the history rather than inside its records: the list decodes every record on
    /// every redraw, and a timeline is only ever wanted one match at a time.
    private var timelinesDirectory: URL { directory.appending(path: "timelines", directoryHint: .isDirectory) }
    private var carriesDirectory: URL { timelinesDirectory.appending(path: "carry", directoryHint: .isDirectory) }

    public static let carriesKept = 3

    public func archive(_ timeline: MatchTimeline, for id: UUID) throws {
        try write(try encoder.encode(timeline), to: timelinesDirectory.appending(path: "\(id.uuidString).json"))
    }

    public func timeline(_ id: UUID) -> MatchTimeline? {
        guard let data = try? Data(contentsOf: timelinesDirectory.appending(path: "\(id.uuidString).json"))
        else { return nil }
        return try? decoder.decode(MatchTimeline.self, from: data)
    }

    /// Kept like farewells, the last few and no more: a carry is read whenever the session it
    /// carries into is filed, however many times that is, and never deleted by it.
    public func save(carry: TimelineCarry) throws {
        try write(try encoder.encode(carry), to: carriesDirectory.appending(path: "\(carry.sessionID.uuidString).json"))
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: carriesDirectory, includingPropertiesForKeys: [.contentModificationDateKey]
        )) ?? []
        let newestFirst = urls.sorted { modified($0) > modified($1) }
        for stale in newestFirst.dropFirst(Self.carriesKept) {
            try? FileManager.default.removeItem(at: stale)
        }
    }

    public func carry(for sessionID: UUID) -> TimelineCarry? {
        guard let data = try? Data(contentsOf: carriesDirectory.appending(path: "\(sessionID.uuidString).json"))
        else { return nil }
        return try? decoder.decode(TimelineCarry.self, from: data)
    }

    private func modified(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }

    // MARK: - Workouts

    public func archive(_ workout: WorkoutRecord) throws {
        try write(
            try encoder.encode(workout),
            to: workoutsDirectory.appending(path: "\(workout.id.uuidString).json")
        )
    }

    /// Whether there is anything at all, without decoding it. The start screen asks on every
    /// redraw purely to decide whether a row exists, and reading the whole shelf for that is
    /// a cost `history()` already pays and this need not.
    public func hasWorkouts() -> Bool {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: workoutsDirectory, includingPropertiesForKeys: nil
        )) ?? []
        return urls.contains { $0.pathExtension == "json" }
    }

    public func workouts() throws -> [WorkoutRecord] {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: workoutsDirectory, includingPropertiesForKeys: nil
        )) ?? []
        return urls
            .filter { $0.pathExtension == "json" }
            .compactMap { try? decoder.decode(WorkoutRecord.self, from: Data(contentsOf: $0)) }
            .sorted { $0.startedAt > $1.startedAt }
    }

    public func workout(_ id: UUID) -> WorkoutRecord? {
        guard let data = try? Data(contentsOf: workoutsDirectory.appending(path: "\(id.uuidString).json"))
        else { return nil }
        return try? decoder.decode(WorkoutRecord.self, from: data)
    }

    public func deleteWorkout(_ id: UUID) throws {
        try? FileManager.default.removeItem(at: workoutsDirectory.appending(path: "\(id.uuidString).json"))
        try? FileManager.default.removeItem(at: seriesDirectory.appending(path: "\(id.uuidString).json"))
    }

    /// Beside the workouts rather than inside them, for the same reason timelines are beside
    /// the history: the list reads every workout, and only one screen reads a series.
    private var seriesDirectory: URL { directory.appending(path: "workoutSeries", directoryHint: .isDirectory) }

    public func archive(_ series: WorkoutSeries) throws {
        try write(try encoder.encode(series), to: seriesDirectory.appending(path: "\(series.workoutID.uuidString).json"))
    }

    public func series(_ workoutID: UUID) -> WorkoutSeries? {
        guard let data = try? Data(contentsOf: seriesDirectory.appending(path: "\(workoutID.uuidString).json"))
        else { return nil }
        return try? decoder.decode(WorkoutSeries.self, from: data)
    }

    // MARK: - Player roster

    private var rosterURL: URL { directory.appending(path: "players.json") }

    public func loadRoster() -> PlayerRoster {
        guard let data = try? Data(contentsOf: rosterURL),
              let roster = try? decoder.decode(PlayerRoster.self, from: data)
        else { return PlayerRoster() }
        return roster
    }

    public func save(_ roster: PlayerRoster) throws {
        try write(try encoder.encode(roster), to: rosterURL)
    }

    // MARK: - People

    private var linksURL: URL { directory.appending(path: "people.json") }

    public func loadLinks() -> PlayerLinks {
        guard let data = try? Data(contentsOf: linksURL),
              let links = try? decoder.decode(PlayerLinks.self, from: data)
        else { return PlayerLinks() }
        return links
    }

    public func save(_ links: PlayerLinks) throws {
        try write(try encoder.encode(links), to: linksURL)
    }

    // MARK: - Presets

    private var presetsURL: URL { directory.appending(path: "presets.json") }

    public func loadPresets() -> PresetLibrary {
        guard let data = try? Data(contentsOf: presetsURL),
              let library = try? decoder.decode(PresetLibrary.self, from: data)
        else { return PresetLibrary() }
        return library
    }

    public func save(_ library: PresetLibrary) throws {
        try write(try encoder.encode(library), to: presetsURL)
    }

    // MARK: - Display

    private var displayURL: URL { directory.appending(path: "display.json") }

    public func loadDisplay() -> DisplayPreferences {
        guard let data = try? Data(contentsOf: displayURL),
              let preferences = try? decoder.decode(DisplayPreferences.self, from: data)
        else { return DisplayPreferences() }
        return preferences
    }

    public func save(_ preferences: DisplayPreferences) throws {
        try write(try encoder.encode(preferences), to: displayURL)
    }

    private var hapticsURL: URL { directory.appending(path: "haptics.json") }

    public func loadHaptics() -> HapticPreferences {
        guard let data = try? Data(contentsOf: hapticsURL),
              let preferences = try? decoder.decode(HapticPreferences.self, from: data)
        else { return HapticPreferences() }
        return preferences
    }

    public func save(_ preferences: HapticPreferences) throws {
        try write(try encoder.encode(preferences), to: hapticsURL)
    }

    private var appearanceURL: URL { directory.appending(path: "appearance.json") }

    public func loadAppearance() -> AppearancePreference {
        guard let data = try? Data(contentsOf: appearanceURL),
              let preferences = try? decoder.decode(AppearancePreference.self, from: data)
        else { return AppearancePreference() }
        return preferences
    }

    public func save(_ preferences: AppearancePreference) throws {
        try write(try encoder.encode(preferences), to: appearanceURL)
    }

    private var shareAccessURL: URL { directory.appending(path: "share-access.json") }

    public func loadShareAccess() -> ShareAccess {
        guard let data = try? Data(contentsOf: shareAccessURL),
              let access = try? decoder.decode(ShareAccess.self, from: data)
        else { return .full }
        return access
    }

    public func save(_ access: ShareAccess) throws {
        try write(try encoder.encode(access), to: shareAccessURL)
    }

    // MARK: - Plumbing

    private var encoder: JSONEncoder { JSONCoding.encoder }
    private var decoder: JSONDecoder { JSONCoding.decoder }

    private func write(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try data.write(to: url, options: .atomic)
    }
}
