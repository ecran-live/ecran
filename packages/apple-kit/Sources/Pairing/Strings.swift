// The draft's ways of putting strings together (its section 6.3 and
// appendix A): each part goes with its length before it, so that no two
// lists of parts are written the same.

enum Strings {
    /// A string with its length before it, seven bits a byte, the least
    /// first.
    static func prependLen(_ data: [UInt8]) -> [UInt8] {
        var n = data.count
        var out: [UInt8] = []
        repeat {
            out.append(n < 128 ? UInt8(n) : UInt8(n & 0x7F) | 0x80)
            n >>= 7
        } while n != 0
        return out + data
    }

    /// The parts one after another, each with its length.
    static func lvCat(_ parts: [[UInt8]]) -> [UInt8] {
        parts.flatMap(prependLen)
    }

    /// What the generator is hashed from. The zeros fill the hash's first
    /// block, so that the code's length does not show in how much is hashed.
    static func generator(dsi: [UInt8], prs: [UInt8], ci: [UInt8], sid: [UInt8], blockBytes: Int) -> [UInt8] {
        let zeros = max(0, blockBytes - 1 - prependLen(prs).count - prependLen(dsi).count)
        return lvCat([dsi, prs, [UInt8](repeating: 0, count: zeros), ci, sid])
    }

    /// The two messages as both sides saw them, the one that asks first.
    static func transcript(ya: [UInt8], ada: [UInt8], yb: [UInt8], adb: [UInt8]) -> [UInt8] {
        lvCat([ya, ada]) + lvCat([yb, adb])
    }
}
