// Laptop harness for the app's downloader, without mpv: the `Playback`
// target's `ByteStore` and `Downloader` against any URL (badlink, or a row
// of a real server). From `packages/apple-kit`:
//
//   swift run -c release dltest URL [options]
//
//   --verify FILE     compare the downloaded file with FILE at the end
//   --reader MBPS     a stand-in for mpv: read the file in order at this rate
//   --tail-first      the reader first reads the last 512 KB (an index at the
//                     tail), then starts from byte 0
//   --jump SECS:FRAC  after SECS, the reader jumps to FRAC of the file (a seek
//                     past the downloaded part)
//   --dir DIR         where the local file goes (default: a temp directory)
//   --limit SECS      give up after this long (default 3600)
//
// Prints every downloader note, and one status line a second.
import Foundation
import Playback

setvbuf(stdout, nil, _IOLBF, 0)

var arguments = Array(CommandLine.arguments.dropFirst())
func option(_ name: String) -> String? {
    guard let i = arguments.firstIndex(of: name), i + 1 < arguments.count else { return nil }
    let value = arguments[i + 1]
    arguments.removeSubrange(i...(i + 1))
    return value
}
func flag(_ name: String) -> Bool {
    guard let i = arguments.firstIndex(of: name) else { return false }
    arguments.remove(at: i)
    return true
}

let verify = option("--verify")
let readerMbps = option("--reader").flatMap(Double.init)
let jump = option("--jump").map { $0.split(separator: ":").compactMap { Double($0) } }
let limit = option("--limit").flatMap(Double.init) ?? 3600
let dir = option("--dir").map { URL(fileURLWithPath: $0) }
    ?? FileManager.default.temporaryDirectory.appendingPathComponent("dltest-\(getpid())", isDirectory: true)
let tailFirst = flag("--tail-first")
guard arguments.count == 1, let url = URL(string: arguments[0]) else {
    print("usage: dltest URL [--verify FILE] [--reader MBPS] [--tail-first] [--jump SECS:FRAC] [--dir DIR] [--limit SECS]")
    exit(2)
}

let clock: DateFormatter = {
    let df = DateFormatter()
    df.locale = Locale(identifier: "en_US_POSIX")
    df.timeZone = TimeZone(identifier: "UTC")
    df.dateFormat = "HH:mm:ss.SSS"
    return df
}()
let began = Date()
let printLock = NSLock()
func say(_ kind: String, _ text: String) {
    printLock.lock()
    print("\(kind) \(clock.string(from: Date())) +\(String(format: "%.1f", Date().timeIntervalSince(began)))s \(text)")
    printLock.unlock()
}

ByteStore.removeAll(in: dir)
let store = try ByteStore(directory: dir, name: "dltest.part")
let downloader = Downloader(url: url, store: store, userAgent: "EcranRig-dltest")
var sizeKnown = DispatchSemaphore(value: 0)
var failed = false
downloader.onNote = { say("N", $0) }
downloader.onSize = { size in
    say("N", "size \(size) bytes")
    sizeKnown.signal()
}
downloader.onFailure = { _ in failed = true }
downloader.onComplete = { say("N", "complete") }
downloader.start()

// The stand-in reader: blocking reads through the store, as mpv's callbacks do.
var readerDone = readerMbps == nil
var longestBlock = 0.0
var blocks = 0
if let mbps = readerMbps {
    Thread.detachNewThread {
        sizeKnown.wait()
        guard let size = store.reading().size else { return }
        let chunk = 64 * 1024
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: chunk, alignment: 16)
        func read(at offset: Int64) -> Int {
            let t = Date()
            let n = store.read(into: buffer, count: chunk, at: offset) { false }
            let waited = Date().timeIntervalSince(t)
            if waited > 0.1 {
                blocks += 1
                longestBlock = max(longestBlock, waited)
                say("R", String(format: "read at byte %lld blocked %.1f s", offset, waited))
            }
            return n
        }
        if tailFirst {
            var at = max(0, size - 512 * 1024)
            say("R", "reading the tail from byte \(at)")
            while at < size {
                let n = read(at: at)
                if n <= 0 { break }
                at += Int64(n)
            }
            say("R", "tail read; back to byte 0")
        }
        var at: Int64 = 0
        let started = Date()
        var consumed: Int64 = 0
        var jumped = false
        while at < size {
            if let jump, jump.count == 2, !jumped, Date().timeIntervalSince(started) >= jump[0] {
                jumped = true
                at = Int64(Double(size) * jump[1])
                say("R", "jump to byte \(at)")
            }
            let n = read(at: at)
            if n <= 0 {
                say("R", "read returned \(n) at byte \(at)")
                break
            }
            at += Int64(n)
            consumed += Int64(n)
            // Paced like playback: never ahead of the bitrate.
            let due = Double(consumed) * 8 / (mbps * 1e6)
            let ahead = due - Date().timeIntervalSince(started)
            if ahead > 0 { Thread.sleep(forTimeInterval: ahead) }
        }
        say("R", String(format: "reader done at byte %lld: %d blocked read(s), longest %.1f s", at, blocks, longestBlock))
        readerDone = true
    }
}

func compare(_ a: URL, _ b: String) -> Bool {
    guard let x = FileHandle(forReadingAtPath: a.path), let y = FileHandle(forReadingAtPath: b) else { return false }
    while true {
        let p = x.readData(ofLength: 1 << 20)
        let q = y.readData(ofLength: 1 << 20)
        if p != q { return false }
        if p.isEmpty { return true }
    }
}

var exitCode: Int32 = 0
while true {
    Thread.sleep(forTimeInterval: 1)
    let s = downloader.snapshot()
    let r = store.reading()
    say("S", String(format: "local=%lld size=%@ dl=%@ flow=%.0f phase=%@ wait=\"%@\" conns=%d hangs=%d reader=%lld rb=%d",
                    s.local, s.size.map(String.init) ?? "-", s.downloadPos.map(String.init) ?? "-", s.bytesPerSec,
                    s.phase, s.waitingOn, s.connections, s.hangs, r.readerPos, r.blockedReads))
    if failed {
        exitCode = 1
        break
    }
    if s.complete && (readerDone || readerMbps == nil) { break }
    if Date().timeIntervalSince(began) > limit {
        say("N", "gave up after \(Int(limit)) s")
        exitCode = 3
        break
    }
}
if exitCode == 0, let verify {
    let same = compare(store.fileURL, verify)
    say("N", same ? "VERIFY ok: the local file is identical to \(verify)" : "VERIFY FAILED: the local file differs from \(verify)")
    if !same { exitCode = 4 }
}
downloader.stop()
store.close(delete: true)
exit(exitCode)
