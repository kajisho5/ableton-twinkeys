import Foundation
import SwiftUI
import WatchConnectivity
import WatchKit

/// The watch's side of the link to the iPhone app (WatchLink.swift there).
/// State arrives as `WatchState`; commands go out with `sendMessage` only while the iPhone is reachable.
@MainActor
final class WatchModel: NSObject, ObservableObject {
    @Published private(set) var state: WatchState?
    @Published private(set) var reachable = false
    /// A short message after a command did not go through (hidden after a few seconds).
    @Published private(set) var notice: String?
    /// The next scene chosen on the watch (crown or list) until the iPhone shows it as selected.
    @Published private(set) var choice: Int?
    private var choiceAt = Date.distantPast
    private var choiceSent = true
    private var sendChoiceTask: Task<Void, Never>?
    private var noticeTask: Task<Void, Never>?
    /// The time the countdown of `state.left` starts from.
    private var leftBase = Date()
    private var lastGo = Date.distantPast
    /// The iPhone's last command problem already shown as a notice.
    private var shownProblem: String?
    let demo: Bool

    init(demo: Bool) {
        self.demo = demo
        super.init()
        if demo {
            state = Self.demoState()
            reachable = true
            return
        }
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    // MARK: What the pages show

    var names: [String] { state?.names ?? [] }

    /// The scene GO plays next (nil: none, e.g. after the last scene).
    var nextIndex: Int? {
        guard let st = state else { return nil }
        let i = choice ?? st.selected
        return i >= 0 && i < st.names.count ? i : nil
    }

    var playingIndex: Int? {
        guard let p = state?.playing, p >= 0, p < names.count else { return nil }
        return p
    }

    func sceneName(_ i: Int) -> String {
        let n = i >= 0 && i < names.count ? names[i] : ""
        return n.isEmpty ? L.s("Scene \(i + 1)", "シーン \(i + 1)") : n
    }

    /// Why GO and the list cannot work now (nil: they can).
    var problem: String? {
        if !reachable { return L.s("Can't reach the iPhone", "iPhone に届きません") }
        guard let st = state else { return L.s("Open TwinKeys Remote on the iPhone", "iPhone で TwinKeys Remote を開いてください") }
        if !st.connected { return L.s("iPhone is not connected to the Mac", "iPhone が Mac につながっていません") }
        return nil
    }

    var canGo: Bool { problem == nil && nextIndex != nil }

    /// Seconds left of the playing scene now (counted down on the watch between states).
    func leftNow(_ now: Date) -> Double? {
        guard let st = state, let left = st.left else { return nil }
        guard st.running else { return left }
        return max(0, left - now.timeIntervalSince(leftBase))
    }

    // MARK: Actions (each press is felt on the wrist)

    /// GO: plays the scene shown as next; the one after it becomes next. A second GO within 0.5 s is ignored.
    func go() {
        guard Date().timeIntervalSince(lastGo) >= WatchWire.goGuard else { return }
        guard canGo, let i = nextIndex else {
            haptic(.failure)
            show(problem ?? L.s("End of the scene list", "シーンの最後です"))
            return
        }
        lastGo = Date()
        haptic(.click)
        // A scene just chosen with the crown is sent first (messages arrive in the order sent).
        if choice != nil, !choiceSent { sendChoiceTask?.cancel(); sendChoice() }
        send(.go(scene: i)) { [weak self] ok, err in
            guard let self else { return }
            if ok {
                self.haptic(.success)
                // Show the following scene at once (the iPhone selects it; Live reports it a moment later).
                if i + 1 < self.names.count { self.setChoice(i + 1, sent: true) } else { self.choice = nil }
            } else {
                self.failed(err)
            }
        }
    }

    /// Makes scene `i` the next one (does not play). From the crown: sent when the crown rests a moment.
    func choose(_ i: Int, now: Bool = false) {
        guard i >= 0, i < names.count else { return }
        if i == nextIndex && (choice == nil || choiceSent) {
            if now { haptic(.click) }
            return
        }
        if now { haptic(.click) }
        guard problem == nil else {
            if now { haptic(.failure); show(problem ?? "") }
            return
        }
        setChoice(i, sent: false)
        sendChoiceTask?.cancel()
        if now { sendChoice(); return }
        sendChoiceTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            self?.sendChoice()
        }
    }

    func allNotesOff() {
        haptic(.click)
        send(.allNotesOff) { [weak self] ok, err in
            guard let self else { return }
            if ok { self.haptic(.success) } else { self.failed(err) }
        }
    }

    // MARK: QLab mode (docs/design-qlab.md 4.3)

    var qlab: Bool { state?.qlab ?? false }

    /// Seconds left of the running QLab cue now.
    func qlabLeftNow(_ now: Date) -> Double? {
        guard let st = state, let left = st.qlabLeft else { return nil }
        guard st.running else { return left }
        return max(0, left - now.timeIntervalSince(leftBase))
    }

    var canQLabGo: Bool { problem == nil && state?.qlabNextNumber != nil }

    /// GO the cue shown as next on both Macs' QLab (a second GO within 0.5 s is ignored).
    func qlabGo() {
        guard Date().timeIntervalSince(lastGo) >= WatchWire.goGuard else { return }
        guard canQLabGo else { haptic(.failure); show(problem ?? L.s("Nothing standing by", "待機中のキューはありません")); return }
        lastGo = Date()
        haptic(.click)
        send(.qlabGo(expect: state?.qlabNextNumber)) { [weak self] ok, err in
            if ok { self?.haptic(.success) } else { self?.failed(err) }
        }
    }

    func qlabPanic() {
        haptic(.click)
        send(.qlabPanic) { [weak self] ok, err in if ok { self?.haptic(.success) } else { self?.failed(err) } }
    }

    func qlabMove(_ number: String) {
        guard problem == nil else { haptic(.failure); show(problem ?? ""); return }
        haptic(.click)
        send(.qlabPlayhead(number: number)) { [weak self] ok, err in if !ok { self?.failed(err) } }
    }

    /// Ask the iPhone for the current state (the app opened or the iPhone became reachable).
    func refresh() {
        guard !demo else { return }
        send(.refresh) { _, _ in }
    }

    // MARK: Inside

    private func setChoice(_ i: Int, sent: Bool) {
        choice = i
        choiceAt = Date()
        choiceSent = sent
    }

    private func sendChoice() {
        guard let c = choice, !choiceSent else { return }
        choiceSent = true
        choiceAt = Date()
        send(.select(scene: c)) { [weak self] ok, err in
            guard let self, !ok else { return }
            if self.choice == c { self.choice = nil }
            self.failed(err)
        }
    }

    private func failed(_ code: String?) {
        guard code != "guard" else { return }    // a double tap the iPhone ignored
        haptic(.failure)
        show(Self.text(for: code ?? "unreachable"))
    }

    private func show(_ text: String) {
        notice = text
        noticeTask?.cancel()
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            self?.notice = nil
        }
    }

    private func haptic(_ type: WKHapticType) {
        WKInterfaceDevice.current().play(type)
    }

    /// Short texts for the iPhone's answers and its last command problem (`WatchState.problem`).
    static func text(for code: String) -> String {
        switch code {
        case "changed": return L.s("Next changed. Check it, then press again.", "「次」が変わりました。確かめてから押してください")
        case "qlab_next_changed": return L.s("QLab's next cue changed. Press again.", "QLab の次のキューが変わりました。もう一度押してください")
        case "qlab_notConnected": return L.s("The main Mac's QLab is not connected", "メインの QLab につながっていません")
        case "qlab_no_number": return L.s("That cue has no number", "番号のないキューです")
        case "qlab_backup_missing", "qlab_backup_noSuchCue", "qlab_backup_notConnected", "qlab_backup_noAnswer", "qlab_backup_denied", "qlab_backup_badPasscode":
            return L.s("Ran on the main Mac, not on the backup", "メインでは動き、バックアップでは動いていません")
        case "qlab_backup_corrected": return L.s("Backup corrected to the same cue", "バックアップを同じキューに直しました")
        case "end": return L.s("End of the scene list", "シーンの最後です")
        case "offline": return L.s("iPhone is not connected to the Mac", "iPhone が Mac につながっていません")
        case "noApp", "unreachable": return L.s("Can't reach TwinKeys Remote. Open it on the iPhone.", "iPhone に届きません。TwinKeys Remote を開いてください")
        case "locked": return L.s("Show lock is on", "本番ロック中です")
        case "structure_changed": return L.s("Live's scenes changed. Press again.", "Live のシーンが変わりました。もう一度押してください")
        case "unconfirmed": return L.s("Not confirmed. Check the sound and “next” before pressing again.", "動いたか確認できません。音と「次」を確かめてください")
        case "not_sent": return L.s("Not sent: the Mac is not answering", "送っていません。Mac が応答していません")
        case "not_confirmed": return L.s("Sent, but the Mac is not answering", "送りましたが、Mac が応答していません")
        case "late": return L.s("Live ran it late. Do not press again.", "Live で遅れて動きました。押し直さないでください")
        case "no_answer": return L.s("No answer from Live. Check Live first.", "Live から返事がありません。Live を確かめてください")
        case "backup_failedLive", "backup_noLive", "backup_missing":
            return L.s("Ran on the main Mac, not on the backup", "メインでは動き、バックアップでは動いていません")
        default: return L.s("Not run (\(code))", "実行できませんでした（\(code)）")
        }
    }

    /// Sends a command; `done` runs on the main actor with the iPhone's answer.
    private func send(_ cmd: WatchCommand, done: @escaping @MainActor @Sendable (Bool, String?) -> Void) {
        if demo { runDemo(cmd); done(true, nil); return }
        let s = WCSession.default
        guard s.activationState == .activated, s.isReachable, let data = WatchWire.encode(cmd) else {
            done(false, "unreachable")
            return
        }
        Self.deliver(data, over: s) { ok, err, st in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    if let st { self.apply(st) }
                    done(ok, err)
                }
            }
        }
    }

    /// Outside the main actor: WatchConnectivity calls the reply and error handlers on its own queue.
    private nonisolated static func deliver(_ data: Data, over session: WCSession,
                                            then: @escaping @Sendable (Bool, String?, WatchState?) -> Void) {
        session.sendMessage([WatchWire.commandKey: data], replyHandler: { reply in
            then(reply[WatchWire.okKey] as? Bool ?? false, reply[WatchWire.errorKey] as? String,
                 WatchWire.decode(WatchState.self, reply[WatchWire.stateKey]))
        }, errorHandler: { error in
            // Only these say that nothing was sent. Any other error (a lost answer) leaves it open: the
            // iPhone may have run it, and "can't reach" would invite a second press that skips a cue.
            let unsent: [WCError.Code] = [.notReachable, .sessionNotActivated, .deviceNotPaired, .watchAppNotInstalled, .sessionNotSupported]
            let code = (error as? WCError)?.code
            then(false, code.map(unsent.contains) == true ? "unreachable" : "unconfirmed", nil)
        })
    }

    fileprivate func apply(_ st: WatchState) {
        // The application context and a message can bring the same state twice, or an older one late.
        if let old = state, !demo, st.stamp < old.stamp, old.stamp - st.stamp < 30 { return }
        let now = Date()
        state = st
        // Count down from the iPhone's clock when it agrees with the watch's, otherwise from arrival.
        let made = Date(timeIntervalSince1970: st.stamp)
        leftBase = abs(now.timeIntervalSince(made)) < 2 ? made : now
        if let c = choice, choiceSent, c == st.selected || now.timeIntervalSince(choiceAt) > 3 { choice = nil }
        if let p = st.problem, p != shownProblem { show(Self.text(for: p)) }
        shownProblem = st.problem
    }

    fileprivate func setReachable(_ r: Bool) {
        let was = reachable
        reachable = r
        if r && !was { refresh() }
    }

    // MARK: Demo (fictional names, as the iPhone app's demo)

    private static func demoState() -> WatchState {
        var st = WatchState()
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-target"), i + 1 < a.count, a[i + 1] != "live" {
            st.target = a[i + 1]
            st.qlabNow = L.s("12 Distant rain", "12 雨の音（遠く）")
            st.qlabNext = L.s("13 Thunder 1", "13 雷鳴 1"); st.qlabNextNumber = "13"
            st.qlabLeft = 68; st.qlabTotal = 200; st.running = true
            st.qlabOK = true
            st.qlabCues = [WatchQLabCue(number: "11.5", name: L.s("Night ambience", "夜の環境音"), running: true), WatchQLabCue(number: "12", name: L.s("Distant rain", "雨の音（遠く）"), running: true),
                           WatchQLabCue(number: "13", name: L.s("Thunder 1", "雷鳴 1"), next: true), WatchQLabCue(number: "14", name: L.s("Rain fade out", "雨 F.O.")),
                           WatchQLabCue(number: "15", name: L.s("Cue to video", "映像へ合図"))]
        }
        st.names = L.ja ? ["客入れ BGM", "開演ベル", "M1 夜明けの駅", "SE 雨", "M2 帰り道", "暗転", "M3 灯台", "カーテンコール"]
            : ["House Music", "Show Bell", "M1 Dawn Station", "SE Rain", "M2 Way Home", "Blackout", "M3 Lighthouse", "Curtain Call"]
        st.playing = 2
        st.selected = 3
        st.left = 26
        st.running = true
        st.connected = true
        st.mainOK = true
        st.backupOK = true
        st.lastCue = L.s("Next scene", "次のシーン")
        st.lastCueOK = true
        st.stamp = Date().timeIntervalSince1970
        return st
    }

    private func runDemo(_ cmd: WatchCommand) {
        guard var st = state else { return }
        switch cmd {
        case let .select(i): st.selected = i
        case let .go(i):
            st.playing = i
            st.left = 95
            if i + 1 < st.names.count { st.selected = i + 1 }
        case .allNotesOff, .refresh: break
        case .qlabGo:
            st.qlabNow = st.qlabNext; st.qlabLeft = 12; st.qlabTotal = 12
            if let i = st.qlabCues.firstIndex(where: \.next) {
                st.qlabCues[i].running = true; st.qlabCues[i].next = false
                if i + 1 < st.qlabCues.count {
                    st.qlabCues[i + 1].next = true
                    st.qlabNext = "\(st.qlabCues[i + 1].number) \(st.qlabCues[i + 1].name)"; st.qlabNextNumber = st.qlabCues[i + 1].number
                } else { st.qlabNext = nil; st.qlabNextNumber = nil }
            }
        case .qlabPanic:
            st.qlabNow = nil; st.qlabLeft = nil
            for i in st.qlabCues.indices { st.qlabCues[i].running = false }
        case let .qlabPlayhead(n):
            for i in st.qlabCues.indices { st.qlabCues[i].next = st.qlabCues[i].number == n }
            if let c = st.qlabCues.first(where: \.next) { st.qlabNext = "\(c.number) \(c.name)"; st.qlabNextNumber = c.number }
        }
        st.stamp = Date().timeIntervalSince1970
        apply(st)
    }
}

extension WatchModel: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let st = WatchWire.decode(WatchState.self, session.receivedApplicationContext[WatchWire.stateKey])
        let r = session.isReachable
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                if let st { self.apply(st) }
                self.setReachable(r)    // asks for the current state when reachable
            }
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let r = session.isReachable
        DispatchQueue.main.async { MainActor.assumeIsolated { self.setReachable(r) } }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let st = WatchWire.decode(WatchState.self, applicationContext[WatchWire.stateKey]) else { return }
        DispatchQueue.main.async { MainActor.assumeIsolated { self.apply(st) } }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let st = WatchWire.decode(WatchState.self, message[WatchWire.stateKey]) else { return }
        DispatchQueue.main.async { MainActor.assumeIsolated { self.apply(st) } }
    }
}
