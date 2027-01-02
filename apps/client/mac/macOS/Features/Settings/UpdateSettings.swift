import Phrasebook
import Presentation
import Releases
import SwiftUI

/// A newer version of the app itself, in the settings: which version
/// this is, what is out, where its file stands, the button that installs
/// it, what somebody chose, and when the update feed was last asked.
///
/// It draws what the kit's model says, each line where the model has
/// one, and decides nothing: whether anybody is asked, what is fetched
/// and when a press may install are the model's. What is chosen here is
/// this Mac's own: it is told to no server and follows no person.
struct UpdateSettings: View {
    @Environment(\.phrases) private var phrases
    let model: UpdatesModel

    var body: some View {
        let page = phrases.updates
        Section {
            Text(model.standing)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("settings.updates.standing")
            if let news = model.news {
                note(news)
                    .accessibilityIdentifier("settings.updates.news")
            }
            if let byHand = model.byHand { note(byHand) }
            if let file = model.file {
                note(file)
                    .accessibilityIdentifier("settings.updates.file")
            }
            if let fetch = model.fetchButton {
                Button(fetch) { Task { await model.fetchNow() } }
                    .accessibilityIdentifier("settings.updates.fetch")
            }
            // Dimmed while something plays, and once a press handed the
            // newer version over: never hidden while a version is ready.
            if let install = model.installButton {
                Button(install) { Task { await model.install() } }
                    .disabled(!model.canInstall)
                    .accessibilityIdentifier("settings.updates.install")
                if let why = model.installNote { note(why) }
            }
            if let problem = model.problem {
                note(problem)
                    .accessibilityIdentifier("settings.updates.problem")
            }
            if model.hasChoices {
                Picker(page.checkForUpdates, selection: chosen(\.check)) {
                    Text(page.allReleases).tag(UpdateCheck.all)
                    Text(page.securityFixesOnly).tag(UpdateCheck.security)
                    Text(page.off).tag(UpdateCheck.off)
                }
                .accessibilityIdentifier("settings.updates.check")
                Picker(page.channel, selection: chosen(\.channel)) {
                    Text(page.stable).tag(UpdateChannel.stable)
                    Text(page.beta).tag(UpdateChannel.beta)
                }
                .accessibilityIdentifier("settings.updates.channel")
                // The two boxes, only where something installs here.
                if model.installsHere {
                    Toggle(page.fetchByItself, isOn: chosen(\.fetches))
                        .accessibilityIdentifier("settings.updates.fetches")
                    Toggle(page.installWhenQuit, isOn: chosen(\.installsAtQuit))
                        .accessibilityIdentifier("settings.updates.atquit")
                }
            }
            if let asking = model.asking {
                note(asking)
                    .accessibilityIdentifier("settings.updates.asking")
                Button(page.askNow) { Task { await model.askNow() } }
                    .disabled(!model.canAskNow)
                    .accessibilityIdentifier("settings.updates.asknow")
                // What the feed's host learns of this Mac by being asked.
                note(page.whatTheFeedSees)
            }
        } header: {
            HStack(alignment: .firstTextBaseline) {
                Text(page.updates)
                Spacer(minLength: 12)
                // That a version is out, beside the part's name.
                if let label = model.label {
                    Text(label)
                        .font(.callout)
                        .foregroundStyle(model.isAFault ? Brand.fault : Color.secondary)
                        .accessibilityIdentifier("settings.updates.label")
                }
            }
        }
    }

    /// One member of what was chosen, to show and to change: a change is
    /// the model's to keep and to act on.
    private func chosen<Value>(_ member: WritableKeyPath<UpdateChoice, Value>) -> Binding<Value> {
        Binding(get: { model.choice[keyPath: member] }, set: { value in
            var choice = model.choice
            choice[keyPath: member] = value
            Task { await model.choose(choice) }
        })
    }

    /// What a line says, in small print.
    private func note(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
