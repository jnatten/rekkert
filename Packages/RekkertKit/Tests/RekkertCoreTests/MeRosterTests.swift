import Foundation
import Testing
@testable import RekkertCore

private func match(_ a: TeamInfo, _ b: TeamInfo) -> SessionState {
    .traditional(TraditionalSession(rules: TraditionalRules(), teams: BySide(a: a, b: b)))
}

@Suite("Who the wearer is")
struct MeRosterTests {
    @Test func aTournamentListsItsPlayersAfterNobody() throws {
        let t = courtsTournament()
        let options = MeRoster.options(in: .tournament(t))
        #expect(options.first?.choice == nil)
        #expect(options.first?.title == "Nobody")
        #expect(options.dropFirst().map(\.choice) == t.players.map { .player($0.id) })
        #expect(options.dropFirst().map(\.title) == t.players.map(\.name))
    }

    @Test func aFriendlyListsItsPlayers() {
        let friendly = makeFriendly(players: 5)
        let options = MeRoster.options(in: .friendly(friendly))
        #expect(options.map(\.title) == ["Nobody", "P0", "P1", "P2", "P3", "P4"])
    }

    @Test func aMatchWithNoNamesOffersTheTeams() {
        let options = MeRoster.options(in: match(.home, .away))
        #expect(options.map(\.choice) == [nil, .side(.a, name: nil), .side(.b, name: nil)])
        #expect(options.map(\.title) == ["Nobody", "Us", "Them"])
        #expect(options.map(\.side) == [nil, .a, .b])
    }

    @Test func aMatchWithNamesOffersThePlayers() {
        let state = match(TeamInfo(name: "Us", players: ["Ada", "Bob"]), TeamInfo(name: "Them", players: ["Cy", "Di"]))
        let options = MeRoster.options(in: state)
        #expect(options.map(\.title) == ["Nobody", "Ada", "Bob", "Cy", "Di"])
        #expect(options[3].choice == .side(.b, name: "Cy"))
    }

    @Test func aHalfNamedMatchOffersThePlayersThenTheTeam() {
        let state = match(.home, TeamInfo(name: "Them", players: ["Cy", ""]))
        let options = MeRoster.options(in: state)
        #expect(options.map(\.title) == ["Nobody", "Cy", "Us"])
        #expect(options.map(\.choice) == [nil, .side(.b, name: "Cy"), .side(.a, name: nil)])
    }

    @Test func aTournamentPlayerIsOnTheirOwnCourtOnly() throws {
        let t = try drawingRound(courtsTournament())
        let state = SessionState.tournament(t)
        let match = try #require(t.rounds.first?.matches.first)
        let player = try #require(match.teams.a.first)
        #expect(MeRoster.side(of: .player(player), in: state, round: 0, court: match.courtIndex) == .a)
        let other = try #require(t.rounds.first?.matches.first { $0.courtIndex != match.courtIndex })
        #expect(MeRoster.side(of: .player(player), in: state, round: 0, court: other.courtIndex) == nil)
    }

    @Test func aFriendlyPlayerIsFollowedRoundByRound() throws {
        let friendly = try draw(makeFriendly(players: 5), rounds: 5)
        let state = SessionState.friendly(friendly)
        let player = friendly.players[0].id
        for round in friendly.rounds {
            let expected: TeamSide? = round.teams.a.contains(player) ? .a : round.teams.b.contains(player) ? .b : nil
            #expect(MeRoster.side(of: .player(player), in: state, round: round.index, court: 0) == expected)
            if round.sitOuts.contains(player) {
                #expect(MeRoster.side(of: .player(player), in: state, round: round.index, court: 0) == nil)
            }
        }
        #expect(friendly.rounds.contains { $0.sitOuts.contains(player) }, "five players: everyone sits out once in five rounds")
        #expect(Set(friendly.rounds.compactMap { round in round.teams.a.contains(player) ? TeamSide.a : round.teams.b.contains(player) ? .b : nil }).count > 0)
    }

    @Test func aFixedTeamIsTheTeam() {
        let state = match(.home, .away)
        #expect(MeRoster.side(of: .side(.b, name: nil), in: state, round: 0, court: 0) == .b)
        #expect(MeRoster.side(of: .side(.a, name: "Ada"), in: state, round: 3, court: 0) == .a)
        #expect(MeRoster.side(of: .side(.a, name: nil), in: .friendly(makeFriendly(players: 4)), round: 0, court: 0) == nil)
    }

    @Test func titlesSayWhoOrNot() throws {
        let t = courtsTournament()
        #expect(MeRoster.title(nil, in: .tournament(t)) == "Me: Not set")
        #expect(MeRoster.title(.player(t.players[2].id), in: .tournament(t)) == "Me: P2")
        #expect(MeRoster.title(.side(.b, name: nil), in: match(.home, .away)) == "Me: Them")
        #expect(MeRoster.title(.side(.a, name: "Ada"), in: match(.home, .away)) == "Me: Ada")
        #expect(MeRoster.title(.player(PlayerID()), in: .tournament(t)) == "Me: Not set", "a player the match does not know")
    }

    @Test func onlyAPlayerGivesAName() {
        let t = courtsTournament()
        #expect(MeRoster.name(.player(t.players[1].id), in: .tournament(t)) == "P1")
        #expect(MeRoster.name(.side(.a, name: "Ada"), in: match(.home, .away)) == "Ada")
        #expect(MeRoster.name(.side(.a, name: nil), in: match(.home, .away)) == nil)
    }

    @Test func aNameTypedOnJoiningIsFoundInAnyMatch() {
        let t = courtsTournament()
        #expect(MeRoster.choice(named: "P3", in: .tournament(t)) == .player(t.players[3].id))
        let friendly = makeFriendly(players: 4)
        #expect(MeRoster.choice(named: "P1", in: .friendly(friendly)) == .player(friendly.players[1].id))
        let named = match(TeamInfo(name: "Us", players: ["Ada", "Bob"]), TeamInfo(name: "Them", players: ["Cy"]))
        #expect(MeRoster.choice(named: "Cy", in: named) == .side(.b, name: "Cy"))
        #expect(MeRoster.choice(named: "Zed", in: named) == nil)
        #expect(MeRoster.choice(named: "Us", in: named) == nil, "a team's name is not a player's")
    }

    @Test func aTournamentBuzzesOnlyTheWearersCourt() throws {
        let t = try drawingRound(courtsTournament())
        let state = SessionState.tournament(t)
        let match = try #require(t.rounds.first?.matches.first)
        let player = try #require(match.teams.b.first)
        let other = try #require(t.rounds.first?.matches.first { $0.courtIndex != match.courtIndex })
        #expect(MeRoster.buzzSide(round: 0, court: match.courtIndex, me: .player(player), in: state, fallback: .a) == .b)
        #expect(MeRoster.buzzSide(round: 0, court: other.courtIndex, me: .player(player), in: state, fallback: .a) == nil)
        #expect(MeRoster.buzzSide(round: 0, court: other.courtIndex, me: nil, in: state, fallback: .a) == .a)
    }

    @Test func aFriendlyBuzzFollowsMeAndFallsBackWhileSittingOut() throws {
        let friendly = try draw(makeFriendly(players: 5), rounds: 5)
        let state = SessionState.friendly(friendly)
        let player = friendly.players[0].id
        for round in friendly.rounds {
            let buzz = MeRoster.buzzSide(round: round.index, court: 0, me: .player(player), in: state, fallback: .a)
            if round.teams.b.contains(player) { #expect(buzz == .b) }
            if round.teams.a.contains(player) { #expect(buzz == .a) }
            if round.sitOuts.contains(player) { #expect(buzz == .a, "sitting out: the board's near team") }
        }
    }

    @Test func aFixedTeamBuzzesForTheTeam() {
        #expect(MeRoster.buzzSide(round: 0, court: 0, me: .side(.b, name: nil), in: match(.home, .away), fallback: .a) == .b)
        #expect(MeRoster.buzzSide(round: 0, court: 0, me: nil, in: match(.home, .away), fallback: .a) == .a)
    }

    @Test func aPlayerWhoLeftIsStillMeAndSaidToBeGone() {
        var t = courtsTournament()
        let gone = t.players[1].id
        t.absences = [TournamentAbsence(player: gone, from: 0)]
        let state = SessionState.tournament(t)
        #expect(MeRoster.title(.player(gone), in: state) == "Me: P1 · left")
        let option = MeRoster.options(in: state).first { $0.choice == .player(gone) }
        #expect(option?.title == "P1 · left", "still there to pick")
        #expect(MeRoster.name(.player(gone), in: state) == "P1", "but Who's on keeps the plain name")

        t.absences = [TournamentAbsence(player: gone, from: 0, until: 1)]
        #expect(MeRoster.title(.player(gone), in: .tournament(t)) == "Me: P1", "back again")
    }
}
