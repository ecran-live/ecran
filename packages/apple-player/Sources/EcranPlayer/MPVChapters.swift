import Domain
import Libmpv

extension MPVCore {
    /// The loaded file's own chapters, from mpv's `chapter-list`, in the
    /// file's order. Empty for a file without any, and until one is loaded.
    func chapters() -> [Chapter] {
        tree("chapter-list") { list in
            list.items.compactMap { item -> Chapter? in
                let chapter = item.fields
                guard let start = chapter["time"]?.double else { return nil }
                let name = chapter["title"]?.string?.trimmingCharacters(in: .whitespacesAndNewlines)
                return Chapter(start: start, name: name?.isEmpty == false ? name : nil)
            }
        } ?? []
    }
}
