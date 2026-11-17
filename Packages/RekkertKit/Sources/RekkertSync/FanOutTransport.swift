import Foundation
import RekkertCore

/// One `PeerTransport` made of several, so `MatchStore` goes on talking to "the peer" while
/// the peer is in fact a watch and a handful of other people's phones.
///
/// It deliberately keeps no per-peer sync state and makes no delivery promise to the children
/// it broadcasts to. What makes that safe is that the log never forgets: a peer that missed a
/// push asks for what it is missing the next time it says hello, and is answered from the log
/// rather than from anybody's outbox.
nonisolated public final class FanOutTransport: PeerTransport, @unchecked Sendable {
    /// What a child is allowed to carry and what its answers mean.
    public struct Scope: Sendable {
        /// Whether `queue` reaches it. Only a channel that survives the counterpart not
        /// running is worth those bytes.
        public var isDurable: Bool
        /// Whether the counterpart is this device's own watch or phone. Its packets are marked
        /// as such on the way in, because they repeat what this device already holds rather
        /// than offering anything, and a join must not conclude on one.
        public var isPairedDevice: Bool
        /// Personal things — saved setups, which side is blue — are dropped rather than sent
        /// to a phone that belongs to somebody else, where adopting them would overwrite
        /// what is already on it.
        public var carries: @Sendable (Wire) -> Bool

        public init(
            isDurable: Bool,
            isPairedDevice: Bool = false,
            carries: @escaping @Sendable (Wire) -> Bool = { _ in true }
        ) {
            self.isDurable = isDurable
            self.isPairedDevice = isPairedDevice
            self.carries = carries
        }

        /// This device's own watch: the whole conversation, and the only durable channel.
        public static let pairedDevice = Scope(isDurable: true, isPairedDevice: true)

        /// The same line drawn on the way in. A phone that is not this one's pair has no business
        /// telling it to step off a match, whose saved setups to keep, or when to buzz — and a
        /// build that drew the line differently, or ignores it, must not be listened to.
        /// Anything that does not read as a `Wire` at all goes through, to be answered as such.
        func admits(_ payload: Data) -> Bool {
            guard !isPairedDevice, let wire = try? Wire.decode(payload) else { return true }
            return carries(wire)
        }

        /// Somebody else's phone: the match, and nothing personal.
        public static let sharedSession = Scope(isDurable: false) { wire in
            switch wire {
            case .hello, .events, .snapshot, .retired, .access, .guestCard, .sharingStopped, .noRoom, .needsUpdate, .clock: true
            // Saved setups and which side is blue belong to whoever's phone this is. The
            // whistle is between a phone and its own watch, and says nothing to anyone else.
            // Neither does what somebody's heart is doing: a workout is between a wrist and
            // the phone in the same pocket, and goes no further. Nor does stepping off: a
            // guest leaving is telling its own watch, not the host. Nor how hard somebody
            // likes their own wrist tapped.
            // And least of all the code to a match: a peer that was handed it could let
            // anybody else in. It goes between a phone and the wrist in the same pocket,
            // and stops there.
            // What was played on somebody's own wrist is for their own phone's history.
            // Which look somebody likes is theirs and their watch's.
            case .presets, .display, .role, .workout, .left, .haptics, .sharing, .displaced, .appearance: false
            }
        }
    }

    public let inbound: AsyncStream<InboundPacket>
    public let reachability: AsyncStream<Bool>

    private struct Child {
        let token: ObjectIdentifier
        let transport: any PeerTransport
        let scope: Scope
        let drain: Task<Void, Never>
        let watch: Task<Void, Never>
        let links: Task<Void, Never>
    }

    private let packets: AsyncStream<InboundPacket>.Continuation
    private let reachabilityUpdates: AsyncStream<Bool>.Continuation
    private let linkUpdates = Broadcast<LinkChange>()
    public var linkChanges: AsyncStream<LinkChange> { linkUpdates.stream() }
    private let lock = NSLock()
    private var children: [ObjectIdentifier: Child] = [:]
    /// Handed to each child as it arrives, the way an application context greets a watch that
    /// has just woken: a peer joining mid-match sees the score without waiting for its own
    /// round trip to come back.
    private var lastSnapshot: Data?
    /// Per durable child, the events its queue already holds.
    private var queued: [ObjectIdentifier: QueueLedger] = [:]
    private var holdsSession = false

    /// How long any one child is waited on. The network and the radio give up on a quiet peer
    /// after four seconds of their own; WatchConnectivity does not promise to answer at all, and
    /// every child is waited on before anybody's acknowledgement is folded.
    private let childTimeout: Duration
    private let sleep: @Sendable (Duration) async -> Void

    public init(
        childTimeout: Duration = .seconds(4),
        sleep: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) }
    ) {
        self.childTimeout = childTimeout
        self.sleep = sleep
        var packetContinuation: AsyncStream<InboundPacket>.Continuation!
        inbound = AsyncStream { packetContinuation = $0 }
        packets = packetContinuation

        var reachabilityContinuation: AsyncStream<Bool>.Continuation!
        reachability = AsyncStream { reachabilityContinuation = $0 }
        reachabilityUpdates = reachabilityContinuation
    }

    @discardableResult
    public func attach(_ transport: any PeerTransport, as scope: Scope) -> ObjectIdentifier {
        let token = ObjectIdentifier(transport as AnyObject)
        let inbound = transport.inbound
        let changes = transport.reachability
        let drain = Task { [weak self] in
            for await packet in inbound {
                guard let self else { return }
                guard scope.admits(packet.payload) else { continue }
                self.packets.yield(InboundPacket(
                    payload: packet.payload, reply: packet.reply, isFromPairedDevice: scope.isPairedDevice,
                    link: packet.link
                ))
            }
        }
        let watch = Task { [weak self] in
            for await _ in changes {
                self?.reachabilityChanged()
            }
        }
        let linkChanges = transport.linkChanges
        let links = Task { [weak self] in
            for await change in linkChanges { self?.linkUpdates.yield(change) }
        }
        lock.withLock {
            children[token] = Child(
                token: token, transport: transport, scope: scope, drain: drain, watch: watch, links: links
            )
        }
        transport.activate()
        if let snapshot = lock.withLock({ lastSnapshot }), !(scope.isPairedDevice && lock.withLock({ holdsSession })) {
            transport.publishSnapshot(Self.snapshot(snapshot, for: scope))
        }
        reachabilityChanged()
        return token
    }

    public func detach(_ token: ObjectIdentifier) {
        let child = lock.withLock { () -> Child? in
            queued[token] = nil
            return children.removeValue(forKey: token)
        }
        child?.drain.cancel()
        child?.watch.cancel()
        child?.links.cancel()
        reachabilityChanged()
    }

    public var reachableCount: Int {
        lock.withLock { children.values.count { $0.transport.isReachable } }
    }

    public var isReachable: Bool {
        lock.withLock { children.values.contains { $0.transport.isReachable } }
    }

    public var isPairReachable: Bool {
        lock.withLock { children.values.contains { $0.scope.isPairedDevice && $0.transport.isReachable } }
    }

    public func activate() {
        for child in snapshotOfChildren() { child.transport.activate() }
    }

    public func radio(of link: LinkID) -> LinkRadio? {
        snapshotOfChildren().first { $0.transport.links.contains(link) }?.transport.radio(of: link)
    }

    public var links: [LinkID] {
        snapshotOfChildren().flatMap(\.transport.links)
    }

    public var isReachableBesideLinks: Bool {
        snapshotOfChildren().contains { $0.transport.links.isEmpty && $0.transport.isReachable }
    }

    public func sendLive(_ payload: Data) async -> Data? {
        await sendLive(payload, to: snapshotOfChildren())
    }

    public func sendLiveBesideLinks(_ payload: Data) async -> Data? {
        await sendLive(payload, to: snapshotOfChildren().filter(\.transport.links.isEmpty))
    }

    /// Answered by that phone alone, so nobody else's silence holds its acknowledgement back.
    public func sendLive(_ payload: Data, on link: LinkID) async -> Data? {
        guard let wire = try? Wire.decode(payload),
              let child = snapshotOfChildren().first(where: { $0.scope.carries(wire) && $0.transport.links.contains(link) })
        else { return nil }
        let transport = child.transport
        guard let reply = await Self.answer(within: childTimeout, sleep: sleep, { await transport.sendLive(payload, on: link) }),
              child.scope.admits(reply)
        else { return nil }
        return reply
    }

    private func sendLive(_ payload: Data, to children: [Child]) async -> Data? {
        guard let wire = try? Wire.decode(payload) else { return nil }
        let recipients = children.filter { $0.scope.carries(wire) && !isHeld($0, wire) }
        // Only a child that was there counts towards "everybody answered". One that is not
        // connected was never really sent to, and holding the acknowledgement for it would
        // stop a phone with no watch paired from ever draining its outbox.
        let present = recipients.filter(\.transport.isReachable).count
        guard present > 0 else { return nil }

        // Asking the time has an answer rather than an acknowledgement, and the asker needs it back.
        if case .clock = wire {
            for child in recipients where child.transport.isReachable {
                let transport = child.transport
                if let reply = await Self.answer(within: childTimeout, sleep: sleep, { await transport.sendLive(payload) }),
                   child.scope.admits(reply) { return reply }
            }
            return nil
        }

        let timeout = childTimeout
        let packets = packets
        let sleep = sleep
        let acknowledgements = await withTaskGroup(of: Data?.self) { group in
            for child in recipients {
                group.addTask {
                    let transport = child.transport
                    let reply = await Self.answer(within: timeout, sleep: sleep, { await transport.sendLive(payload) })
                    // A live send that did not land still has to reach a channel that
                    // survives the counterpart not running, or attaching a second child
                    // would quietly switch the watch's durable fallback off.
                    if reply == nil, child.scope.isDurable, Self.keepsOverDelay(wire) {
                        self.keep(payload, wire, on: child)
                    }
                    guard let reply, child.scope.admits(reply) else { return nil }
                    // Answers that were not acknowledgements — a snapshot, a retirement notice —
                    // reach the store as packets the moment they arrive, marked with where they
                    // came from, since the store cannot tell. Not after the slowest child.
                    guard case .hello? = try? Wire.decode(reply) else {
                        packets.yield(InboundPacket(payload: reply, isFromPairedDevice: child.scope.isPairedDevice))
                        return nil
                    }
                    return reply
                }
            }
            var collected: [Data?] = []
            for await answer in group { collected.append(answer) }
            return collected
        }

        // The whole room folded together, the watch included. Letting the watch answer for
        // everybody — it is the one with a durable queue behind it — meant a guest whose reply
        // timed out was acknowledged past, and the outbox forgot the event it never got.
        return ReplyFold.fold(acknowledgements, expected: present).acknowledgement
    }

    /// A child's answer, or nothing once it has had its time. The send is left to finish on its
    /// own: one parked on a continuation the framework never resumes cannot be cancelled.
    private static func answer(
        within timeout: Duration, sleep: @escaping @Sendable (Duration) async -> Void,
        _ send: @escaping @Sendable () async -> Data?
    ) async -> Data? {
        await withCheckedContinuation { continuation in
            let once = ResumeOnce(continuation)
            Task { once.resume(await send()) }
            Task {
                await sleep(timeout)
                once.resume(nil)
            }
        }
    }

    /// Whether a live send that missed its moment is still worth delivering late.
    static func keepsOverDelay(_ wire: Wire) -> Bool {
        switch wire {
        case .events, .snapshot, .retired, .left, .role, .presets, .display, .haptics, .appearance, .displaced,
             .access, .sharingStopped: true
        case .workout(.finished), .workout(.series), .workout(.rated): true
        case .workout(.stop), .workout(.pause), .workout(.resume), .workout(.running),
             .workout(.paused), .workout(.idle), .workout(.skipped): false
        case .hello, .sharing, .guestCard, .noRoom, .needsUpdate, .clock: false
        }
    }

    public func refuse(_ link: LinkID) {
        for child in snapshotOfChildren() { child.transport.refuse(link) }
    }

    public func publishSnapshot(_ payload: Data) {
        guard let wire = try? Wire.decode(payload) else { return }
        lock.withLock { lastSnapshot = payload }
        for child in snapshotOfChildren() where child.scope.carries(wire) && !isHeld(child, wire) {
            child.transport.publishSnapshot(Self.snapshot(payload, for: child.scope))
        }
    }

    /// The role, and a guest's copy of the host's list, are for this device's own watch or phone.
    /// Another phone is told the match, and the host's list with it.
    private static func snapshot(_ payload: Data, for scope: Scope) -> Data {
        guard !scope.isPairedDevice, case .snapshot(let log, let role?, let access, _)? = try? Wire.decode(payload),
              let plain = try? Wire.snapshot(log, access: role == .host ? access : nil).encoded()
        else { return payload }
        return plain
    }

    public func queue(_ payload: Data) {
        guard let wire = try? Wire.decode(payload) else { return }
        for child in snapshotOfChildren() where child.scope.isDurable && child.scope.carries(wire) && !isHeld(child, wire) {
            keep(payload, wire, on: child)
        }
    }

    /// Onto a child's durable queue, holding back the events it already has there: a live send
    /// of the whole outbox that did not land is mostly what went the last time.
    private func keep(_ payload: Data, _ wire: Wire, on child: Child) {
        guard case .events(let session, let events, _, _) = wire else { return child.transport.queue(payload) }
        let fresh = lock.withLock { queued[child.token, default: QueueLedger()].admitting(events, in: session) }
        guard !fresh.isEmpty else { return }
        let trimmed = fresh.count == events.count ? payload : (try? Wire.events(sessionID: session, events: fresh).encoded())
        if let trimmed { child.transport.queue(trimmed) }
    }

    /// Cleared when a session ends, so a phone attaching afterwards is not handed the
    /// farewell and does not file a result for a match it never played.
    ///
    /// Every child's copy too. The network and the radio each keep their own for the phones
    /// that dial in to them, and those arrive as links inside a child rather than as children.
    public func holdSessionFromPair(_ holding: Bool) {
        lock.withLock { holdsSession = holding }
    }

    private func isHeld(_ child: Child, _ wire: Wire) -> Bool {
        guard child.scope.isPairedDevice, lock.withLock({ holdsSession }) else { return false }
        switch wire {
        case .events, .snapshot: return true
        default: return false
        }
    }

    public func forgetSnapshot() {
        lock.withLock { lastSnapshot = nil }
        for child in snapshotOfChildren() { child.transport.forgetSnapshot() }
    }

    private func snapshotOfChildren() -> [Child] {
        lock.withLock { Array(children.values) }
    }

    /// Yields on *any* child's change rather than only when the aggregate flips.
    ///
    /// One peer coming back is a reason to run anti-entropy even while another was there the
    /// whole time — and the aggregate would not have moved, so nothing would have asked. The
    /// store decides how much that is worth: a full round only when the device as a whole came
    /// or went, a hello otherwise.
    private func reachabilityChanged() {
        reachabilityUpdates.yield(isReachable)
    }
}
