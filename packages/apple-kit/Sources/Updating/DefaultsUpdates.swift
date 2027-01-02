import Foundation
import Releases

/// What the app keeps of its own updates, in its preferences, on this
/// device alone: what was chosen, what the feed last gave of each kind as
/// it was held, when it was last asked, and the version that was to be
/// installed at a quit. None of it is a person's, and none is told to a
/// server.
///
/// What is read back is read strictly: a word that is none of a choice's
/// is no choice, and an answer is handed on as bytes, to be held to its
/// signature again by whoever takes it.
public final class DefaultsUpdates: UpdateKeeping, @unchecked Sendable {
    static let choice = "updates.choice"
    static let answer = "updates.answer."
    static let asked = "updates.asked"
    static let quit = "updates.quit"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func choice() -> UpdateChoice? {
        guard let kept = defaults.dictionary(forKey: Self.choice),
              let check = (kept["check"] as? String).flatMap(UpdateCheck.init(rawValue:)),
              let channel = (kept["channel"] as? String).flatMap(UpdateChannel.init(rawValue:)),
              let fetches = kept["fetches"] as? Bool, let installs = kept["installsAtQuit"] as? Bool else { return nil }
        return UpdateChoice(check: check, channel: channel, fetches: fetches, installsAtQuit: installs)
    }

    public func keep(_ choice: UpdateChoice) {
        defaults.set(["check": choice.check.rawValue, "channel": choice.channel.rawValue, "fetches": choice.fetches,
                      "installsAtQuit": choice.installsAtQuit] as [String: Any], forKey: Self.choice)
    }

    public func answer(of kind: UpdateChannel) -> Data? {
        // Never more than an answer is: what is larger was not kept by this.
        defaults.data(forKey: Self.answer + kind.rawValue).flatMap { $0.count <= UpdateFeed.answerMost ? $0 : nil }
    }

    public func keep(_ answer: Data?, of kind: UpdateChannel) {
        guard let answer, answer.count <= UpdateFeed.answerMost else { return defaults.removeObject(forKey: Self.answer + kind.rawValue) }
        defaults.set(answer, forKey: Self.answer + kind.rawValue)
    }

    public func asked() -> UpdateAsk? {
        guard let kept = defaults.dictionary(forKey: Self.asked), let at = kept["at"] as? Date, let heard = kept["heard"] as? Bool else { return nil }
        return UpdateAsk(at: at, heard: heard)
    }

    public func keep(_ asked: UpdateAsk) {
        defaults.set(["at": asked.at, "heard": asked.heard] as [String: Any], forKey: Self.asked)
    }

    public func quit() -> QuitInstall? {
        guard let kept = defaults.dictionary(forKey: Self.quit),
              let version = (kept["version"] as? String).flatMap(ReleaseVersion.init), !version.isNone else { return nil }
        return QuitInstall(version: version, answer: (kept["answer"] as? String).flatMap(InstallAnswer.init(word:)))
    }

    public func keep(_ quit: QuitInstall?) {
        guard let quit else { return defaults.removeObject(forKey: Self.quit) }
        var kept: [String: Any] = ["version": quit.version.description]
        if let answer = quit.answer { kept["answer"] = answer.word }
        defaults.set(kept, forKey: Self.quit)
    }
}
