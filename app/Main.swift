// CQ MixPad Tutorial (Mantra): the mixer taught by voice, diagrams and the hand, offline. Marko, 24.10.2026: "Teach me
// my mixer", "make a Swift app called CQ Tutorial", "you show me diagrams, and you show me inside my CQ Mix Pad what
// you changed and when you changed that", "The goal is to rerun and skip steps of this tutorial without being connected
// to the internet ... the whole tutorial as a software-only Swift." The Santoshi concert is the case study.
// This window sits on the MacBook's screen; CQ MixPad and Live stay on the BenQ, where the hand works with its ring.
import SwiftUI
import AppKit

// v22 (30.10.2026, Marko: "If permissions are not set, it needs to have text in the top right: Permissions"): PERMISSIONS
// in amber on the first row while one is missing; a click opens that page in System Settings
// v25 (23.11.2026): AbletonOSC moved to UDP 11010/11011, Suno Bridge owns 11000
// v26 (29.11.2026): lesson 29, "Voice first": the voice-priority EQ in Live (Pro-Q 4 on GIT2, side chain from DIDI)
// shown by the hand in Live through Macro Recorder under the input guard (Demo.swift, content/demo/live_demo.py);
// Escape stops everything; the keys work while Live is in front; asks to update at start (Updater.swift)
// v27 (29.11.2026): a step held up by a dialog says so (CHECK), "You took over" only when the guard says ABORTED;
// the hand never waits silently for macOS's Automation question
// v28 (29.11.2026): the hand finds the track names as OCR reads them ("D GIT2"), the device's buttons by their row of
// colour (not by the word's height), and a jump to a later step opens what it needs first
let VERSION = 28
let APP_NAME = "CQ MixPad Tutorial (Mantra)"
let GREEN = Color(red: 0x33/255, green: 0xD1/255, blue: 0x7A/255)
let GREY = Color(red: 0x7A/255, green: 0x80/255, blue: 0x87/255)
let AMBER = Color(red: 0xE8/255, green: 0xA3/255, blue: 0x3D/255)
let INK = Color(red: 0x0B/255, green: 0x0D/255, blue: 0x10/255)
let CARD = Color(red: 0x14/255, green: 0x1A/255, blue: 0x21/255)

struct Word: View {
    let text: String; let on: Bool; let action: () -> Void
    // v24: every word an Accessibility button (MANTRA_MANIFEST swift-apps.md, 31.10.2026): identifier "on", "off", "top"
    var value: String? = nil
    var body: some View {
        Text(text).font(.system(size: 13, weight: .bold, design: .monospaced)).foregroundColor(on ? GREEN : GREY)
            .padding(.horizontal, 6).padding(.vertical, 4).contentShape(Rectangle()).onTapGesture(perform: action)
            .axButton(text.capitalized, id: text.lowercased(), value: value) { DispatchQueue.main.async(execute: action) }
    }
}
extension View {
    func axButton(_ label: String, id: String, value: String? = nil, _ action: @escaping () -> Void) -> some View {
        accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityIdentifier(id)
            .accessibilityValue(value ?? "")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, action)
    }
}
// TOP (Marko, 31.10.2026: "Each needs to have the same user interface elements. On, off and top."): green = the
// tutorial's window stays above every other window; remembered in UserDefaults "onTop" and applied at launch
func floatWindows(_ on: Bool) {
    for w in NSApp.windows where w.title.contains("CQ MixPad Tutorial") { w.level = on ? .floating : .normal }
}
struct CloseX: View {
    @State private var window: NSWindow?
    var body: some View {
        Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundColor(GREY)
            .frame(width: 28, height: 28).contentShape(Rectangle())
            .background(WindowReader { window = $0 })
            .onTapGesture { (window ?? NSApp.keyWindow)?.performClose(nil) }
            .axButton("Close window", id: "close") { (window ?? NSApp.keyWindow)?.performClose(nil) }
            .help("close this window; the app stays on")
    }
}
struct WindowReader: NSViewRepresentable {
    let found: (NSWindow?) -> Void
    func makeNSView(context: Context) -> NSView { let v = NSView(); DispatchQueue.main.async { found(v.window) }; return v }
    func updateNSView(_ v: NSView, context: Context) {}
}
struct Key: View {
    let symbol: String, label: String, action: () -> Void
    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: symbol).font(.system(size: 22, weight: .bold)).foregroundColor(.white)
            Text(label).font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundColor(GREY)
        }
        .frame(width: 82, height: 58).background(CARD).cornerRadius(8).contentShape(Rectangle()).onTapGesture(perform: action)
    }
}

struct MainView: View {
    @ObservedObject var p: Player
    @State private var tick = 0
    @State private var missing = Permissions.missing
    @AppStorage("onTop") private var onTop = false
    let timer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            // the first row: ON / OFF, the version, ✕ (MANTRA_MANIFEST swift-apps.md)
            HStack(spacing: 0) {
                Text("CQ MIXPAD TUTORIAL").font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundColor(.white).padding(.trailing, 6)
                Word(text: "ON", on: true) {}
                Word(text: "OFF", on: false) { NSApp.terminate(nil) }
                // the speed of the voice, next to ON / OFF (Marko, 24.10.2026: "speed arrows and a display of the speed in a
                // small box with the number inside ... Shortcut ... Apple and arrows up and down"): ⌘↓ slower, ⌘↑ faster
                HStack(spacing: 6) {
                    Text("SPEED").font(.system(size: 11, weight: .bold, design: .monospaced)).foregroundColor(GREY)
                    Image(systemName: "arrow.down").font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                        .frame(width: 24, height: 22).background(CARD).cornerRadius(4).contentShape(Rectangle()).onTapGesture { p.slower() }
                        .help("slower (⌘↓)")
                    Text(String(format: "%.2f", p.rate)).font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(p.rate == 1 ? .white : AMBER)
                        .frame(width: 48, height: 22).overlay(RoundedRectangle(cornerRadius: 4).stroke(GREY, lineWidth: 1))
                    Image(systemName: "arrow.up").font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                        .frame(width: 24, height: 22).background(CARD).cornerRadius(4).contentShape(Rectangle()).onTapGesture { p.faster() }
                        .help("faster (⌘↑)")
                }.padding(.leading, 18)
                Spacer()
                status
                // v22: a permission the hand needs is missing, "PERMISSIONS" at the top right; a click opens its page
                if !missing.isEmpty {
                    Text("PERMISSIONS").font(.system(size: 13, weight: .bold, design: .monospaced)).foregroundColor(AMBER)
                        .padding(.horizontal, 6).padding(.vertical, 4).contentShape(Rectangle()).onTapGesture { Permissions.openMissing() }
                        .axButton("Permissions", id: "permissions") { Permissions.openMissing() }
                        .help("A permission is missing: this opens its page in System Settings")
                }
                Text("v\(VERSION)").font(.system(size: 11, design: .monospaced)).foregroundColor(GREY).padding(.horizontal, 8)
                Word(text: "TOP", on: onTop, action: { onTop.toggle(); floatWindows(onTop) }, value: onTop ? "on" : "off")
                    .help("Always on top: green, the window stays above every other window")
                CloseX()
            }
            .padding(.leading, 20).padding(.trailing, 10).padding(.vertical, 6)
            Divider()
            HStack(alignment: .top, spacing: 0) {
                lessonList.frame(width: 250)
                Divider()
                stage.frame(maxWidth: .infinity)
                Divider()
                stepList.frame(width: 360)
            }
        }
        .background(INK).preferredColorScheme(.dark)
        .onReceive(timer) { _ in
            tick += 1
            // the window notices a permission switched on in System Settings; the word changes only when the state does
            let m = Permissions.missing
            if m != missing { missing = m }
        }
    }

    var status: some View {
        let _ = tick
        let mix = Hand.window("mixpad") != nil, live = Hand.window("live") != nil
        return HStack(spacing: 14) {
            Text("MIXPAD " + (mix ? "●" : "○")).foregroundColor(mix ? GREEN : AMBER)
            Text("LIVE " + (live ? "●" : "○")).foregroundColor(live ? GREEN : AMBER)
            Text("HAND " + (Hand.allowed ? "●" : "○")).foregroundColor(Hand.allowed ? GREEN : AMBER)
            Text("RING " + (Ring.shared.on ? "ON" : "OFF")).foregroundColor(Ring.shared.on ? GREEN : GREY)
                .onTapGesture { Ring.shared.on ? Ring.shared.hide() : Ring.shared.show(); tick += 1 }
        }.font(.system(size: 11, weight: .bold, design: .monospaced))
    }

    var lessonList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text("LESSONS").font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundColor(GREY).padding(.bottom, 4)
                ForEach(p.lessons.indices, id: \.self) { i in
                    Text(p.lessons[i].title).font(.system(size: 13, weight: i == p.lesson ? .bold : .regular, design: .monospaced))
                        .foregroundColor(i == p.lesson ? AMBER : Color(white: 0.85))
                        .frame(maxWidth: .infinity, alignment: .leading).padding(8)
                        .background(i == p.lesson ? CARD : Color.clear).cornerRadius(6)
                        .contentShape(Rectangle()).onTapGesture { p.play(from: i, 0) }
                }
            }.padding(14)
        }
    }

    var stage: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                // the lesson's photo (Nano Banana), when it has one
                if let im = p.lessons.indices.contains(p.lesson) ? p.lessons[p.lesson].image : nil,
                   let ns = NSImage(contentsOf: CONTENT.appendingPathComponent("images/" + im)) {
                    Image(nsImage: ns).resizable().scaledToFill().frame(width: 260, height: 146).clipped().cornerRadius(10)
                }
                Text(p.lessons.indices.contains(p.lesson) ? p.lessons[p.lesson].title : "")
                    .font(.system(size: 22, weight: .bold, design: .monospaced)).foregroundColor(.white)
                Spacer()
            }
            ZStack {
                RoundedRectangle(cornerRadius: 12).fill(Color(white: 0.06))
                if let im = p.image, let ns = NSImage(contentsOf: CONTENT.appendingPathComponent("images/" + im)) {
                    Image(nsImage: ns).resizable().scaledToFit().cornerRadius(10).padding(10)
                } else if let d = p.diagram, let dg = DIAGRAMS[d] {
                    DiagramView(diagram: dg, lights: p.lights).padding(18)
                } else {
                    Text("Press ▶ to begin").font(.system(size: 16, design: .monospaced)).foregroundColor(GREY)
                }
            }
            .frame(maxHeight: .infinity)
            .overlay(alignment: .bottom) {
                // the manual's own words, marked as such
                if let q = p.quote {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(q.kind == "book" ? "FROM THE BOOK" : q.kind == "proq" ? "FROM THE PRO-Q 4 MANUAL" : "FROM THE CQ MANUAL").font(.system(size: 11, weight: .bold, design: .monospaced)).foregroundColor(Color(red: 0.55, green: 0.75, blue: 1.0))
                        Text("“" + q.q + "”").font(.system(size: 20, weight: .medium, design: .serif)).foregroundColor(.white)
                        Text(q.from).font(.system(size: 11, design: .monospaced)).foregroundColor(GREY)
                    }
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(red: 0.07, green: 0.10, blue: 0.16).opacity(0.96))
                    .overlay(Rectangle().frame(width: 4).foregroundColor(Color(red: 0.55, green: 0.75, blue: 1.0)), alignment: .leading)
                    .cornerRadius(8).padding(14)
                }
            }
            if let s = p.source, !p.subtitle.isEmpty {
                let tag: (String, Color) = s == "manual" ? ("FROM THE CQ MANUAL", Color(red: 0.55, green: 0.75, blue: 1.0))
                    : s == "book" ? ("FROM THE BOOK: STEVE SAVAGE, MIXING AND MASTERING IN THE BOX", Color(red: 0.80, green: 0.60, blue: 1.0))
                    : s == "measured" ? ("MEASURED ON YOUR CQ", GREEN)
                    : s == "santoshi" ? ("WHAT WAS DONE FOR SANTOSHI", AMBER)
                    : s == "proq" ? ("FROM THE PRO-Q 4 MANUAL", Color(red: 0.55, green: 0.75, blue: 1.0))
                    : s == "set" ? ("READ IN YOUR LIVE SET, 29.11.2026", GREEN)
                    : s == "done" ? ("WHAT WAS SET UP IN LIVE, 29.11.2026", AMBER)
                    : ("MIXING KNOWLEDGE, NOT FROM THE MANUAL", GREY)
                Text(tag.0).font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundColor(tag.1)
                    .padding(.horizontal, 8).padding(.vertical, 3).overlay(RoundedRectangle(cornerRadius: 4).stroke(tag.1, lineWidth: 1))
            }
            ReadingText(text: p.subtitle, marks: p.marks, time: p.speakTime)
                .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
            if !p.problem.isEmpty {
                Text(p.problem).font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundColor(AMBER)
            }
            HStack(spacing: 10) {
                Key(symbol: "backward.fill", label: "BACK") { p.previous() }
                Key(symbol: "arrow.counterclockwise", label: "AGAIN") { p.replay() }
                Key(symbol: p.playing && !p.paused ? "pause.fill" : "play.fill", label: p.playing && !p.paused ? "PAUSE" : "PLAY") { p.pauseResume() }
                Key(symbol: "forward.fill", label: "SKIP") { p.next() }
                Key(symbol: "stop.fill", label: "STOP") { p.stop() }
                Spacer()
                Text("SPACE play/pause · ←/→ step · ↑/↓ lesson · ⌘↑/⌘↓ speed · ESC stop").font(.system(size: 11, design: .monospaced)).foregroundColor(GREY).padding(.trailing, 12)
                Text(p.autoNext ? "NEXT LESSON: ON" : "NEXT LESSON: OFF").font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(p.autoNext ? GREEN : GREY).onTapGesture { p.autoNext.toggle() }
            }
        }.padding(20)
    }

    var stepList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("STEPS · click one to start there").font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundColor(GREY).padding(14)
            ScrollViewReader { sv in
                ScrollView {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(p.steps.indices, id: \.self) { i in
                            Text(p.steps[i].line).lineLimit(2)
                                .font(.system(size: 11, weight: i == p.step ? .bold : .regular, design: .monospaced))
                                .foregroundColor(i == p.step ? AMBER : (i < p.step ? GREY : Color(white: 0.8)))
                                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 5).padding(.horizontal, 8)
                                .background(i == p.step ? CARD : Color.clear).cornerRadius(5)
                                .contentShape(Rectangle()).onTapGesture { p.play(from: p.lesson, i) }
                                .id(i)
                        }
                    }.padding(.horizontal, 10)
                }
                .onChange(of: p.step) { _, s in withAnimation { sv.scrollTo(s, anchor: .center) } }
            }
            Divider().padding(.vertical, 6)
            Text("WHAT WAS CHANGED, AND WHEN").font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundColor(GREY).padding(.horizontal, 14)
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(p.changes.indices, id: \.self) { i in
                        let c = p.changes[i]
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.when + " · " + c.whereAt).font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundColor(AMBER)
                            Text(c.what).font(.system(size: 11, design: .monospaced)).foregroundColor(Color(white: 0.8)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }.padding(14)
            }.frame(height: 260)
        }
    }
}

// v22, THE PERMISSIONS the tutorial uses (MANTRA_MANIFEST swift-apps.md, last section): Accessibility for the hand
// (it posts the clicks and raises Live and MixPad), Screen Recording for its look at a spot of their windows
// (screencapture -l in Hand.patch)
enum Permissions {
    static let needed = ["Accessibility", "ScreenCapture"]
    static func allowed(_ p: String) -> Bool {
        switch p {
        case "Accessibility": return AXIsProcessTrusted()
        case "ScreenCapture": return CGPreflightScreenCaptureAccess()
        default: return true
        }
    }
    static var missing: [String] { needed.filter { !allowed($0) } }
    // the system's own request once (it puts the app in the list), then the page of the first one still missing
    static func openMissing() {
        guard let p = missing.first else { return }
        switch p {
        case "Accessibility": _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        case "ScreenCapture": _ = CGRequestScreenCaptureAccess()
        default: break
        }
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_" + p)!)
    }
}

let PLAYER = Player()

final class Delegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ n: Notification) {
        // THE HOT KEYS, in every tutorial (Marko, 24.10.2026; MANTRA_MANIFEST tutorials.md): Space play/pause, ← back
        // (the sentence before, again), → forward (the next step), ↑ the next lesson, ↓ the lesson before
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            // ⌘↑ faster, ⌘↓ slower (the speed of the voice)
            if e.modifierFlags.contains(.command), e.modifierFlags.intersection([.option, .control]).isEmpty {
                if e.keyCode == 126 { PLAYER.faster(); return nil }
                if e.keyCode == 125 { PLAYER.slower(); return nil }
                return e
            }
            guard e.modifierFlags.intersection([.command, .option, .control]).isEmpty else { return e }
            switch e.keyCode {
            case 49: PLAYER.pauseResume()
            case 123: PLAYER.previous()
            case 124: PLAYER.next()
            case 126: PLAYER.nextLesson()
            case 125: PLAYER.previousLesson()
            case 53: PLAYER.stop()                  // v26: Escape stops everything (and puts Live back as it was)
            default: return e
            }
            return nil
        }
        // started from outside, without the mouse (Marko, 24.10.2026: "When it comes to zero, the tutorial starts as a
        // demonstration"): the distributed notification community.auroville.cqtutorial.play starts lesson 1, or the
        // lesson number given as its object; tools/start.swift sends it
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("community.auroville.cqtutorial.play"), object: nil, queue: .main) { n in
            // "2" is lesson 2 from its start, "2.5" lesson 2 from its step 5 (both counted from 1, as the log writes them)
            let p = (n.object as? String ?? "1").split(separator: ".").compactMap { Int($0) }
            let l = min(max(0, (p.first ?? 1) - 1), PLAYER.lessons.count - 1)
            let s = min(max(0, (p.count > 1 ? p[1] : 1) - 1), max(0, PLAYER.lessons[l].steps.count - 1))
            NSApp.activate(ignoringOtherApps: true)
            PLAYER.autoNext = true
            PLAYER.play(from: l, s)
        }
        // a permission dialog comes first (Marko, 25.10.2026: "Our testing and showing of the Ableton Live tutorial should
        // stop until I fill in that password ... continue from the point where we stop"): pause and resume from outside,
        // without a key press; tools/start.swift pause / resume sends them
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("community.auroville.cqtutorial.pause"), object: nil, queue: .main) { _ in
            if PLAYER.playing && !PLAYER.paused { PLAYER.pauseResume(); PLAYER.log("PAUSED from outside (a permission dialog)") }
        }
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("community.auroville.cqtutorial.resume"), object: nil, queue: .main) { _ in
            if PLAYER.playing && PLAYER.paused { PLAYER.pauseResume(); PLAYER.log("RESUMED from outside") }
        }
        // v26: Space, the arrows and Escape also while Live is in front during the Live lesson
        DemoKeys.install()
        // macOS asks once for the hand; Marko answers it (never answered for him). Only when it is truly missing: a
        // permission dialog interrupts him (25.10.2026), so a launch that is already trusted asks nothing
        // v22: never at login (--login): the word PERMISSIONS waits in the window instead
        if !AXIsProcessTrusted() && !CommandLine.arguments.contains("--login") {
            _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        }
        // the window on the MacBook's own screen (not the BenQ, where MixPad and Live are), filling it
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            guard let w = NSApp.windows.first(where: { $0.title.contains("CQ MixPad Tutorial") }) else { return }
            let screen = NSScreen.screens.first { $0.localizedName.contains("Built-in") } ?? NSScreen.screens.last ?? NSScreen.main!
            w.setFrame(screen.visibleFrame, display: true)
            floatWindows(UserDefaults.standard.bool(forKey: "onTop"))   // v24: TOP applied at launch
        }
        // v26: asks to update at start (MANTRA_MANIFEST kits/mac-updater, update-at-start.md)
        Updater.checkAtStart()
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows: Bool) -> Bool { true }
    func applicationWillTerminate(_ n: Notification) {
        // v26: quitting during the Live lesson still closes what the hand opened there (synchronously, before the end)
        PLAYER.halt()
        if PLAYER.usedDemo { PLAYER.usedDemo = false; _ = Demo.run("restore") }
    }
}

@main struct CQMixPadTutorial: App {
    @NSApplicationDelegateAdaptor(Delegate.self) var delegate
    var body: some Scene {
        WindowGroup("CQ MixPad Tutorial (Mantra)") { MainView(p: PLAYER).frame(minWidth: 1100, minHeight: 700) }
    }
}
