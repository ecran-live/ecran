import Testing
@testable import Presentation

@Suite struct LeavingTheAppTests {
    @Test func aPictureThatMovesIsPaused() {
        #expect(LeavingTheApp.verdict(failed: false, atEnd: false, startIsOver: true, pauseAsked: false) == .pauses)
    }

    @Test func aPlayStillAtItsStartWaitsThere() {
        #expect(LeavingTheApp.verdict(failed: false, atEnd: false, startIsOver: false, pauseAsked: false) == .waitsAtItsStart)
    }

    @Test func aPauseOfSomebodysOwnIsLeftAsItIs() {
        #expect(LeavingTheApp.verdict(failed: false, atEnd: false, startIsOver: true, pauseAsked: true)
            == .nothing("the play was paused already"))
        #expect(LeavingTheApp.verdict(failed: false, atEnd: false, startIsOver: false, pauseAsked: true)
            == .nothing("the play was paused already"))
    }

    @Test func nothingIsPausedAtTheEndOrAfterAFailure() {
        #expect(LeavingTheApp.verdict(failed: false, atEnd: true, startIsOver: true, pauseAsked: false)
            == .nothing("the file was at its end"))
        #expect(LeavingTheApp.verdict(failed: true, atEnd: false, startIsOver: true, pauseAsked: false)
            == .nothing("the play had failed"))
    }
}
