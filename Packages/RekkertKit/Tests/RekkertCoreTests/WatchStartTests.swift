import Testing
@testable import RekkertCore

private func start(
    isGuest: Bool = false,
    hostName: String? = nil,
    sharing: String? = nil,
    canFollowPhone: Bool = false,
    phonesHostName: String? = nil,
    canJoinAgain: Bool = false,
    isPhoneReachable: Bool = true,
    cannotReachPhoneForHosting: Bool = false,
    workoutAvailable: Bool = true,
    workoutTracking: Bool = false
) -> WatchStart {
    WatchStart(
        isGuest: isGuest,
        hostName: hostName,
        sharingCountLine: sharing,
        canFollowPhone: canFollowPhone,
        phonesHostName: phonesHostName,
        canJoinAgain: canJoinAgain,
        isPhoneReachable: isPhoneReachable,
        cannotReachPhoneForHosting: cannotReachPhoneForHosting,
        workoutAvailable: workoutAvailable,
        workoutTracking: workoutTracking
    )
}

@Suite("The start screen's three buttons")
struct WatchStartTests {
    @Test func idleOffersShareStartAndJoin() {
        let idle = start()
        #expect(idle.share == .share)
        #expect(idle.workout == .start)
        #expect(idle.join == .join)
        #expect(idle.status == nil)
        #expect(idle.share.title == "Share")
        #expect(idle.workout?.title == "Start workout")
        #expect(idle.join.title == "Join a match")
    }

    @Test func aHostSeesHowManyAreOn() {
        let hosting = start(sharing: "3 of 8")
        #expect(hosting.share == .sharing("3 of 8"))
        #expect(hosting.share.title == "Sharing · 3 of 8")
    }

    @Test func aGuestWaitingSaysWhoseSharingItIs() {
        #expect(start(isGuest: true, hostName: "Eve").share == .guest(hostName: "Eve"))
        #expect(start(isGuest: true, hostName: "Eve").share.title == "On Eve's sharing")
        #expect(start(isGuest: true).share == .guest(hostName: nil))
        #expect(start(isGuest: true).share.title == "On a shared match")
        #expect(start(isGuest: true, sharing: "3 of 8").share == .guest(hostName: nil))
    }

    @Test func thePhonesMatchComesBeforeJoiningAgain() {
        #expect(start(canFollowPhone: true, phonesHostName: "Eve", canJoinAgain: true).join == .getOnPhonesMatch(hostName: "Eve"))
        #expect(start(canFollowPhone: true, phonesHostName: "Eve").join.title == "Get on Eve's match")
        #expect(start(canJoinAgain: true).join == .joinAgain)
        #expect(start(canJoinAgain: true).join.title == "Join again")
    }

    @Test func aRunningWorkoutOffersStop() {
        #expect(start(workoutTracking: true).workout == .stop)
        #expect(start(workoutTracking: true).workout?.title == "Stop workout")
    }

    @Test func noHealthNoWorkoutButton() {
        #expect(start(workoutAvailable: false).workout == nil)
        #expect(start(workoutAvailable: false, workoutTracking: true).workout == nil)
    }

    @Test func thePhoneOutOfReachIsTheOneLine() {
        #expect(start(isPhoneReachable: false).status == "iPhone not reachable")
        #expect(start(isPhoneReachable: false, cannotReachPhoneForHosting: true).status == "iPhone not reachable")
    }

    @Test func aHostWhoCannotReachTheirPhoneIsTold() {
        #expect(start(cannotReachPhoneForHosting: true).status == "Can't reach your iPhone")
        #expect(start(isGuest: true, cannotReachPhoneForHosting: true).status == nil)
    }
}
