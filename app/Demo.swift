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
enum DemoKeys {
    static var tap: CFMachPort?

    static func install() {
        guard tap == nil, AXIsProcessTrusted() else { return }
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                eventsOfInterest: mask, callback: { _, type, event, _ in
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                if let t = DemoKeys.tap { CGEvent.tapEnable(tap: t, enable: true) }
                return Unmanaged.passUnretained(event)
            }
            // only while the Live lesson plays and another app (Live) is in front; in its own window the keys are local
            guard type == .keyDown, PLAYER.demoLive, !NSRunningApplication.current.isActive else { return Unmanaged.passUnretained(event) }
            let mods = event.flags.intersection([.maskCommand, .maskAlternate, .maskControl, .maskShift])
            guard mods.isEmpty else { return Unmanaged.passUnretained(event) }
            let code = event.getIntegerValueField(.keyboardEventKeycode)
            let again = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
            let act: (() -> Void)?
            switch code {
            case 49: act = { PLAYER.pauseResume() }
            case 123: act = { PLAYER.previous() }
            case 124: act = { PLAYER.next() }
            case 126: act = { PLAYER.nextLesson() }
            case 125: act = { PLAYER.previousLesson() }
            case 53: act = { PLAYER.log("ESCAPE: stopped by Marko"); PLAYER.stop() }
            default: act = nil
            }
            guard let a = act else { return Unmanaged.passUnretained(event) }
            if !again { DispatchQueue.main.async(execute: a) }
            return nil
        }, userInfo: nil)
        if let t = tap {
            CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
            CGEvent.tapEnable(tap: t, enable: true)
        }
    }
}
