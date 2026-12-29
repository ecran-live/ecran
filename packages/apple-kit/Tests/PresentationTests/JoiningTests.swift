import Domain
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

/// The pages that find a server and pair with it.
@MainActor
@Suite struct JoiningTests {
    private struct Finder: ServerFinding {
        let lists: [[FoundServer]]
        func servers() -> AsyncStream<[FoundServer]> {
            AsyncStream { stream in
                lists.forEach { stream.yield($0) }
                stream.finish()
            }
        }
    }

    /// A server that is what the test says it is, and the steps it says.
    private struct Pairing: ServerPairing {
        var fault: JoiningFault?
        var steps: [PairingStep] = []
        let asked = Recorder<ServerAddress>()
        func look(at address: ServerAddress) async throws {
            asked.add(address)
            if let fault { throw fault }
        }
        func pair(at address: ServerAddress, named name: String?) -> AsyncStream<PairingStep> {
            AsyncStream { stream in
                steps.forEach { stream.yield($0) }
                stream.finish()
            }
        }
    }

    private let home = try! ServerAddress(typed: "10.0.0.2")

    private func finding(_ lists: [[FoundServer]] = [], _ pairing: Pairing = Pairing(), _ phrases: Phrasebook = .english) -> FindServerModel {
        FindServerModel(finder: Finder(lists: lists), pairing: pairing, log: RecordingLog(), phrases: phrases, settle: {})
    }

    @Test func theListIsWhatTheNetworkLastSaid() async {
        let first = FoundServer(name: "Ecran", address: home), second = FoundServer(name: "Ecran (2)", address: nil)
        let model = finding([[], [first], [first, second]])
        await model.look()
        #expect(model.servers == [first, second])
    }

    @Test func aServerPressedIsAskedWhatItIsAndThenTaken() async {
        let pairing = Pairing(), model = finding([], pairing)
        let chosen = await model.choose(FoundServer(name: "Ecran", address: home))
        #expect(chosen == .init(address: home, name: "Ecran") && chosen?.called == "Ecran")
        #expect(pairing.asked.all == [home])
        #expect(model.problem == nil && model.asking == nil)
    }

    @Test func oneThatLostItsPowerIsStillInTheListAndSaysSoWhenPressed() async {
        let pairing = Pairing(), model = finding([], pairing)
        #expect(await model.choose(FoundServer(name: "Ecran", address: nil)) == nil)
        #expect(model.problem == "No Ecran server answers at Ecran.")
        #expect(pairing.asked.all.isEmpty)
    }

    @Test func anAddressTypedIsTakenWithWhatWasLeftOut() async {
        let model = finding()
        let chosen = await model.choose(typed: " 10.0.0.2 ")
        #expect(chosen?.address.text == "http://10.0.0.2:32726" && chosen?.called == "10.0.0.2")
    }

    @Test func anAddressThatCannotBeAskedSaysWhatItNeedsAndNobodyIsAsked() async {
        let pairing = Pairing(), model = finding([], pairing)
        #expect(await model.choose(typed: "two words") == nil)
        #expect(model.problem == Phrasebook.english.setup.notAnAddress)
        #expect(await model.choose(typed: "server.example.com") == nil)
        #expect(model.problem == "server.example.com is not on your home network. An address outside it has to begin with https://")
        #expect(pairing.asked.all.isEmpty)
        // The next one that is taken takes the word away.
        #expect(await model.choose(typed: "10.0.0.2") != nil)
        #expect(model.problem == nil)
    }

    @Test(arguments: [AppLanguage.english, .romanian])
    func eachThingThatCanBeWrongIsSaidInItsOwnWords(language: AppLanguage) async {
        let book = Phrasebook.of(language)
        let said: [(JoiningFault, String)] = [(.noServer, book.setup.noServer(at: "10.0.0.2")), (.speaksAnother, book.setup.speaksAnother(at: "10.0.0.2")),
                                              (.notByThatName, book.setup.notByThatName("10.0.0.2"))]
        #expect(Set(said.map(\.1)).count == 3)
        for (fault, sentence) in said {
            let model = finding([], Pairing(fault: fault), book)
            #expect(await model.choose(typed: "10.0.0.2") == nil)
            #expect(model.problem == sentence)
        }
    }

    // MARK: the code

    private func pairs(_ steps: [PairingStep]) -> PairModel {
        PairModel(server: .init(address: home, name: "Ecran"), pairing: Pairing(steps: steps), log: RecordingLog())
    }

    @Test func theCodeIsShownInTwoGroupsBesideWhereItIsTyped() async {
        let model = pairs([.code("48291357", afterAnother: false)])
        #expect(model.code == nil)
        #expect(await model.run() == nil)
        #expect(model.code == "4829 1357" && model.status == "Waiting for the code to be typed")
        #expect(model.opens == "http://10.0.0.2:32726")
        #expect(model.picture?.absoluteString == "http://10.0.0.2:32726/devices/pair")
    }

    @Test func aNewCodeSaysWhyAndAServerThatIsSilentIsSaidOverIt() async {
        let model = pairs([.code("48291357", afterAnother: false), .code("55667788", afterAnother: true)])
        _ = await model.run()
        #expect(model.code == "5566 7788" && model.status == "The server was given another code. Here is a new one.")
        let silent = pairs([.code("48291357", afterAnother: true), .answering(false)])
        _ = await silent.run()
        #expect(!silent.isAnswering && silent.status == "Ecran is not answering. This page keeps asking.")
        let back = pairs([.code("48291357", afterAnother: false), .answering(false), .answering(true)])
        _ = await back.run()
        #expect(back.isAnswering && back.status == "Waiting for the code to be typed")
    }

    @Test func theServerJoinedIsHandedOnAndTheCodeIsNotInTheLog() async {
        let link = ServerLink(host: "10.0.0.2", kept: "a made-up way back"), log = RecordingLog()
        let model = PairModel(server: .init(address: home, name: nil),
                              pairing: Pairing(steps: [.code("48291357", afterAnother: false), .joined(link)]), log: log)
        #expect(await model.run() == link)
        #expect(!log.lines.isEmpty && log.lines.allSatisfy { !$0.contains("4829") })
    }
}
