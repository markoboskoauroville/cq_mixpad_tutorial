// THE HAND IN LIVE (v26, 29.11.2026): one action of the lesson "Voice first" is done by content/demo/live_demo.py,
// through Macro Recorder (the only hand on this Mac) and under its input guard:
//     guard run --no-restore --what "CQ MixPad Tutorial: <action>" -- /usr/bin/python3 live_demo.py <action words>
// --no-restore keeps Live in front afterwards (Live hides a plug-in window as soon as another app is in front).
// Exit 0 done, 2 "CHECK: ..." (the player pauses and asks), 130 Marko took over (TAKE OVER, Escape held): stop at once.
import Foundation
import AppKit

enum Demo {
    private static var current: Process?
    private static let lock = NSLock()
    static var script: String { CONTENT.appendingPathComponent("demo/live_demo.py").path }
    static var guardTool: String { NSHomeDirectory() + "/.local/bin/guard" }

    /// runs one action and waits for it; returns the exit code and the last line it printed
    static func run(_ action: String) -> (Int32, String) {
        guard FileManager.default.isExecutableFile(atPath: guardTool) else {
            return (2, "CHECK: Macro Recorder's guard is not on this Mac (~/.local/bin/guard): the hand cannot move.")
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: guardTool)
        p.arguments = ["run", "--no-restore", "--what", "CQ MixPad Tutorial: " + action, "--", "/usr/bin/python3", script]
            + action.split(separator: " ").map(String.init)
        var env = ProcessInfo.processInfo.environment
        let home = NSHomeDirectory()
        env["PATH"] = home + "/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
        env["GUARD_OWNER"] = "CQ MixPad Tutorial"
        p.environment = env
        let out = Pipe()
        p.standardOutput = out
        // the guard's own words ("guard: ABORTED", ...) go to a file: they tell a takeover from a lease that ran out
        let said = NSTemporaryDirectory() + "cqtut-guard-\(getpid()).txt"
        FileManager.default.createFile(atPath: said, contents: nil)
        p.standardError = FileHandle(forWritingAtPath: said) ?? FileHandle.nullDevice
        do { try p.run() } catch { return (2, "CHECK: the hand could not start (\(error.localizedDescription)).") }
        lock.lock(); current = p; lock.unlock()
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        lock.lock(); if current === p { current = nil }; lock.unlock()
        let last = String(decoding: data, as: UTF8.self).split(separator: "\n").last.map(String.init) ?? ""
        let guardSaid = (try? String(contentsOfFile: said, encoding: .utf8)) ?? ""
        var code = p.terminationStatus
        if code == 3 || code == 4 { code = 2 }               // no guard, or queued too long behind another holder
        // v27: 130 only when Marko took over (TAKE OVER, Escape held). On 29.11.2026 a permission question in front
        // held the first step until the guard's 90 s cap, and the tutorial wrongly said "You took over".
        let tookOver = guardSaid.contains("ABORTED") || last.hasPrefix("ABORTED")
        if (code == 130 || p.terminationReason == .uncaughtSignal) && !tookOver {
            return (2, "CHECK: the hand did not finish in time. Is a dialog or a permission question in front? Answer it, then press PLAY.")
        }
        if p.terminationReason == .uncaughtSignal { code = 130 }
        return (code, last.isEmpty ? "CHECK: the hand gave no answer (exit \(p.terminationStatus))." : last)
    }

    /// the running action is stopped at once (STOP, Escape, a jump to another step); the guard drops with its holder
    static func cancel() {
        lock.lock(); let p = current; current = nil; lock.unlock()
        if let p = p, p.isRunning { p.terminate() }
    }
}

// THE KEYS WHILE LIVE IS IN FRONT (v26): during the lesson Live must stay in front, so the tutorial's own window does
// not have the keyboard. While that lesson plays, Space, the arrows and Escape (no modifier) are taken by the tutorial
// before any other app sees them: Space must never reach Live (it would start his song). Escape stops everything.
// v29 (15.12.2026, MANTRA_MANIFEST modules/input-taps.md): its own thread, and on ONLY while that lesson plays and another
// app is in front (`follow`); until v28 every key of the Mac passed through the main thread as long as the app was open.
enum DemoKeys {
    private static var watch: Timer?
    private static let tap = TapGuard("cq tutorial keys", types: [.keyDown], log: { NSLog("[tap] %@", $0) }) { _, event in
        guard event.flags.intersection([.maskCommand, .maskAlternate, .maskControl, .maskShift]).isEmpty else { return false }
        let code = event.getIntegerValueField(.keyboardEventKeycode)
        guard [49, 123, 124, 125, 126, 53].contains(code) else { return false }
        if event.getIntegerValueField(.keyboardEventAutorepeat) == 0 { DispatchQueue.main.async { act(code) } }
        return true
    }
    private static func act(_ code: Int64) {
        switch code {
        case 49: PLAYER.pauseResume()
        case 123: PLAYER.previous()
        case 124: PLAYER.next()
        case 126: PLAYER.nextLesson()
        case 125: PLAYER.previousLesson()
        default: PLAYER.log("ESCAPE: stopped by Marko"); PLAYER.stop()
        }
        follow()
    }
    /// main thread: at the start, and looked at five times a second
    static func install() {
        if watch == nil {
            let t = Timer(timeInterval: 0.2, repeats: true) { _ in follow() }
            RunLoop.main.add(t, forMode: .common); watch = t
        }
        follow()
    }
    private static func follow() {
        let want = PLAYER.demoLive && !NSRunningApplication.current.isActive
        if want && !tap.made && AXIsProcessTrusted() { tap.start() }
        if tap.made { tap.enable(want) }
    }
}
