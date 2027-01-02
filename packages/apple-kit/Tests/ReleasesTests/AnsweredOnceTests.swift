import Foundation
import Testing
@testable import Releases

/// An answer that several may give is given once: whoever waits for the
/// installer waits behind a continuation, which must be resumed exactly
/// once, and a quit that was answered twice would be answered for a quit
/// nobody asked for.
@Suite struct AnsweredOnceTests {
    /// What was given, counted behind a lock.
    private final class Given: @unchecked Sendable {
        private let lock = NSLock()
        private var answers: [Int] = []

        func take(_ answer: Int) { lock.withLock { answers.append(answer) } }
        var all: [Int] { lock.withLock { answers } }
    }

    @Test func theFirstAnswerIsTheAnswerAndWhatComesAfterIsDropped() {
        let given = Given()
        let once = AnsweredOnce<Int> { given.take($0) }
        #expect(once.answer(1))
        #expect(!once.answer(2))
        #expect(!once.answer(3))
        #expect(given.all == [1])
    }

    @Test func manyAtOnceAreOneAnswer() async {
        let given = Given()
        let once = AnsweredOnce<Int> { given.take($0) }
        let firsts = await withTaskGroup(of: Bool.self) { group in
            for number in 0..<64 { group.addTask { once.answer(number) } }
            return await group.reduce(0) { $0 + ($1 ? 1 : 0) }
        }
        #expect(firsts == 1)
        #expect(given.all.count == 1)
    }
}
