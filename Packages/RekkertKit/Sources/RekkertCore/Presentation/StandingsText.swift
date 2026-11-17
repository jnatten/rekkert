extension Standing {
    /// The figure a player is ranked by: points, or rounds won on a ladder.
    public func figure(isLadder: Bool) -> Int {
        isLadder ? roundsWon : total
    }

    /// The line under a player's name in the standings.
    public func summary(isLadder: Bool) -> String {
        let difference = differential >= 0 ? "+\(differential)" : "\(differential)"
        if isLadder {
            return [court.map { "Court \($0 + 1)" } ?? "Sat out", "\(roundsWon) of \(roundsPlayed) won", difference]
                .joined(separator: " · ")
        }
        var parts = ["\(roundsPlayed) played"]
        if sitOuts > 0 { parts.append("\(sitOuts) sat out (+\(compensation))") }
        parts.append(difference)
        return parts.joined(separator: " · ")
    }
}

extension FriendlySession {
    /// The rounds a friendly's summary lists: those where anything was played.
    public var playedRounds: [FriendlyRound] { rounds.filter(\.wasPlayed) }
}
