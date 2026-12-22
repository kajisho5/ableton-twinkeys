import CryptoKit
import Foundation
import Network
import Security
import SwiftUI
import TwinKeysCore
import UIKit

/// Everything the TwinKeys Remote screens show, and the connection to the main Mac.
@MainActor
final class RemoteModel: ObservableObject {
    enum Phase: Equatable {
        case needsCode
        case searching
        case connecting(String)
        case waitingForApproval(code: String)
        case connected(String)
        case denied
        case failed(String)
    }

    struct FoundMac: Identifiable, Equatable {
        let id: String          // Bonjour service name
        let endpoint: NWEndpoint
        static func == (a: FoundMac, b: FoundMac) -> Bool { a.id == b.id }
    }

    @Published var phase: Phase = .needsCode
    @Published var live = LiveState()
    @Published var status: RemoteStatus?
    @Published var macs: [FoundMac] = []
    @Published var pairingCode: String = ""
    /// Show lock: only playback, scenes, clips, cues and All Notes Off work.
    @Published var locked = false { didSet { if locked != oldValue { sendLock() } } }
    /// What the show lock stops (2.3). Changed only while the lock is off.
    @Published var lockScope: LockScope = .standard {
        didSet { UserDefaults.standard.set(Int(lockScope.rawValue), forKey: "lockScope"); if lockScope != oldValue { sendLock() } }
    }
    /// iPhone never moves a fader above 0 dB (Live's volume 0.85).
    @Published var capAtZeroDB = true { didSet { UserDefaults.standard.set(capAtZeroDB, forKey: "capAtZeroDB") } }
    @Published var followSelection = true { didSet { UserDefaults.standard.set(followSelection, forKey: "followSelection") } }
    @Published var lastResult: String? {
        didSet {
            guard lastResult != nil else { return }
            let shown = lastResult
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
                if self?.lastResult == shown { self?.lastResult = nil }
            }
        }
    }
    @Published var lastBackup: String?
    /// QLab mode (docs/design-qlab.md 6.3): the Mac's QLab and the backup's, the cue list shown, and
    /// when the status arrived (running cues count down from then).
    @Published var qlabStatus: QLabStatus?
    @Published var qlabCues: [QLabCue] = []
    @Published var qlabStatusAt = Date()
    /// Ids of QLab commands (their results get QLab texts).
    private var qlabIDs: Set<Int> = []
    /// 2.3: the main screen stays up when the link drops (stale data is better than the pairing
    /// screen mid-show). Set at the first welcome; cleared when choosing another Mac.
    @Published var wasConnected = false
    /// The pane shown on the main screen. `-pane mixer` etc. picks the first one (screenshots on CI).
    @Published var pane: Pane = {
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-pane"), i + 1 < a.count, let p = Pane(rawValue: a[i + 1]) { return p }
        return .go
    }()
    /// When the Mac was last heard, once it has stopped answering (nil while it answers).
    @Published var lostAt: Date?
    /// The iPhone switched to the backup Mac and asked it to be the main.
    @Published var switchedToBackup = false
    /// The backup Mac's name as the main Mac told it (kept for switching when the main is gone).
    @Published var backupMacName: String? = UserDefaults.standard.string(forKey: "backupMac")
    /// Connection display: the Apple Watch as WatchConnectivity reports it (set by WatchLink; nil
    /// without WatchConnectivity). The Mac learns it with every ping, and at once when it changes.
    @Published var watch: RemoteWatchState? = nil {
        didSet { if watch != oldValue { sendWatch() } }
    }
    /// The Mac (Bonjour name) to ask to become the main once it welcomes the iPhone; only that Mac,
    /// and forgotten when the switch fails, is cancelled or another Mac is chosen.
    private var becomeMainFor: String?
    /// What the connected Mac understands (older Macs close the connection on newer messages).
    private var compat = RemoteMacCompat(advertised: nil, legacy: false)
    /// Macs (Bonjour names) that closed the connection on the first 2.2 message: TwinKeys 2.1 or
    /// older. Remembered while the app runs.
    private var legacyMacs: Set<String> = []
    /// Probing a Mac that listed nothing in its welcome: the ping sent after the first new message.
    /// Its pong shows the Mac read that message (2.2.0); a close before it means 2.1.
    private var probePing: Double?

    static let zeroDB = 0.85

    private var browser: NWBrowser?
    private var connection: NWConnection?
    private var session: RemoteSession?
    private var nextID = 0
    private var chosenMac: String?
    private var pingTimer: Timer?
    /// When anything last arrived from the Mac (a dead Wi-Fi link gives no error for minutes).
    private var lastHeard = Date()
    /// Silence after which the Mac counts as not answering: the banner shows and GO is not sent.
    static let silenceLimit: TimeInterval = 3
    /// Silence after which the connection is given up and made again.
    static let dropLimit: TimeInterval = 7
    /// The Mac whose Live and QLab state is shown (another Mac's state must not stay on screen).
    private var stateMac: String?
    /// The last GO, from the iPhone or the watch: one guard for both against double presses.
    private var lastGo = Date.distantPast
    /// Watch commands waiting for the Mac's result: nil error = it ran.
    private var waitingResults: [Int: (String?) -> Void] = [:]
    /// Continuous controls (faders, tempo): the last value sent and when, plus the newest one waiting.
    private var lastContinuous: [String: (value: Double, at: Date)] = [:]
    private var pendingContinuous: [String: LiveCommand] = [:]
    /// Ids of fader / tempo commands (their backup results are not shown one by one).
    private var continuousIDs: Set<Int> = []
    private let queue = DispatchQueue(label: "TwinKeysRemote.net")
    /// Fictional sample data instead of a Mac (`-demo` for screenshots, or "Try with sample data").
    @Published private(set) var demo: Bool
    /// Sample data started from the pairing screen (App Review has no Mac): shown as such, and can be ended.
    @Published private(set) var trialMode = false
    /// Which sample is shown while trying it: Ableton Live (scenes and clips) or QLab (cue list and GO).
    @Published private(set) var trialTarget: QLabTarget = .live
    private var codeBeforeTrial = ""

    init(demo: Bool = false) {
        self.demo = demo
        capAtZeroDB = UserDefaults.standard.object(forKey: "capAtZeroDB") as? Bool ?? true
        if let raw = UserDefaults.standard.object(forKey: "lockScope") as? Int { lockScope = LockScope(rawValue: UInt8(clamping: raw)) }
        followSelection = UserDefaults.standard.object(forKey: "followSelection") as? Bool ?? true
        if demo { loadDemo(target: Self.launchTarget ?? .live); return }
        // `-trial` (screenshots): as after tapping a sample button on the pairing screen
        // (`-trial -target qlab` for the QLab sample).
        if ProcessInfo.processInfo.arguments.contains("-trial") { startTrial(target: Self.launchTarget ?? .live); return }
        if let code = Keychain.load("pairingCode"), Pairing.normalize(code) != nil {
            pairingCode = code
            phase = .searching
        }
    }

    // MARK: Pairing and discovery

    func savePairingCode(_ raw: String) -> Bool {
        guard let n = Pairing.normalize(raw) else { return false }
        pairingCode = Pairing.formatted(n)
        Keychain.save("pairingCode", pairingCode)
        disconnect()
        phase = .searching
        startBrowsing()
        return true
    }

    func startBrowsing() {
        guard !demo, browser == nil else { return }
        let b = NWBrowser(for: .bonjour(type: RemoteProtocol.serviceType, domain: nil), using: .tcp)
        b.browseResultsChangedHandler = { [weak self] results, _ in
            let list = results.compactMap { r -> FoundMac? in
                if case let .service(name, _, _, _) = r.endpoint { return FoundMac(id: name, endpoint: r.endpoint) }
                return nil
            }.sorted { $0.id < $1.id }
            Task { @MainActor in self?.macs = list; self?.autoConnect() }
        }
        b.stateUpdateHandler = { [weak self] st in
            guard case .failed = st else { return }
            Task { @MainActor in
                guard let self, self.browser === b else { return }
                b.cancel(); self.browser = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.startBrowsing() }
            }
        }
        b.start(queue: queue)
        browser = b
    }

    /// Back from the background: look again and check that the link still answers.
    func appBecameActive() {
        guard !demo else { return }
        startBrowsing()
        switch phase {
        case .connected:
            // Suspended for a while: the Mac has closed the link. Connect again now, not after a timeout.
            if Date().timeIntervalSince(lastHeard) > Self.dropLimit { reconnectNow() } else { ping() }
        case .searching: autoConnect()
        case .failed(let why) where why != "code": reconnectNow()
        default: break
        }
    }

    private func reconnectNow() {
        if wasConnected, lostAt == nil { lostAt = lastHeard }
        disconnect()
        phase = .searching
        startBrowsing()
        autoConnect()
    }

    /// Reconnect to the Mac used last time as soon as it is seen.
    private func autoConnect() {
        guard connection == nil, case .searching = phase,
              let last = UserDefaults.standard.string(forKey: "lastMac"),
              let mac = macs.first(where: { $0.id == last }) else { return }
        connect(mac)
    }

    func connect(_ mac: FoundMac) {
        guard let secret = PairingSecret(code: pairingCode) else { phase = .needsCode; return }
        disconnect()
        if becomeMainFor != mac.id { becomeMainFor = nil }
        compat = RemoteMacCompat(advertised: nil, legacy: legacyMacs.contains(mac.id))
        chosenMac = mac.id
        UserDefaults.standard.set(mac.id, forKey: "lastMac")
        phase = .connecting(mac.id)
        let s = RemoteSession(clientWith: secret, deviceKey: Self.deviceKey())
        session = s
        let params = NWParameters.tcp
        if let tcp = params.defaultProtocolStack.transportProtocol as? NWProtocolTCP.Options { tcp.noDelay = true }
        let c = NWConnection(to: mac.endpoint, using: params)
        connection = c
        c.stateUpdateHandler = { [weak self] st in
            Task { @MainActor in
                guard let self, self.connection === c else { return }
                switch st {
                case .ready:
                    self.lastHeard = Date()
                    c.send(content: Data(s.clientHello(deviceID: Self.deviceID(), deviceName: UIDevice.current.name)), completion: .idempotent)
                case let .failed(e):
                    self.fail("\(e)")
                case .cancelled:
                    break
                default: break
                }
            }
        }
        c.start(queue: queue)
        receive(c, s)
        // A Mac that is listed but cannot be reached leaves the connection waiting forever.
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
            guard let self, self.connection === c, case .connecting = self.phase else { return }
            self.fail("timeout")
        }
    }

    func disconnect() {
        // Not `cancel()`: that still delivers what waits to be sent, so a GO pressed while the network was
        // stuck would play seconds later.
        connection?.forceCancel(); connection = nil; session = nil
        let waiting = waitingResults
        waitingResults = [:]
        waiting.values.forEach { $0("unconfirmed") }
        probePing = nil
        pingTimer?.invalidate(); pingTimer = nil
        pendingContinuous = [:]; lastContinuous = [:]
        // Stay awake through a drop in a show: that is when the operator must see the screen.
        UIApplication.shared.isIdleTimerDisabled = wasConnected
    }

    /// Forget the Mac and search again (or after the main Mac failed: pick the backup).
    func chooseAnotherMac() {
        UserDefaults.standard.removeObject(forKey: "lastMac")
        wasConnected = false; lostAt = nil; switchedToBackup = false
        becomeMainFor = nil
        disconnect()
        phase = pairingCode.isEmpty ? .needsCode : .searching
        startBrowsing()
    }

    private func fail(_ why: String) {
        let probing = probePing != nil
        // A switch that did not get through is over: the next welcome must not make a Mac the main.
        becomeMainFor = nil
        disconnect()
        if probing, let m = chosenMac {
            // Closed right after the first 2.2 message: TwinKeys 2.1 on that Mac. Connect again and
            // send it only what it understands.
            legacyMacs.insert(m)
            if switchedToBackup { switchedToBackup = false; lastResult = "old_mac" }
            if let mac = macs.first(where: { $0.id == m }) { connect(mac); return }
        }
        if lostAt == nil, wasConnected { lostAt = lastHeard }
        phase = .failed(why)
        // A wrong pairing code does not fix itself: wait until a new code is saved.
        if why == "code" { return }
        // Try again in a moment (the Mac may be restarting).
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let self, case .failed = self.phase else { return }
            self.phase = .searching
            self.startBrowsing()
            self.autoConnect()
        }
    }

    private nonisolated func receive(_ c: NWConnection, _ s: RemoteSession) {
        c.receive(minimumIncompleteLength: 1, maximumLength: 1 << 20) { [weak self] data, _, complete, error in
            guard let self else { return }
            if let data, !data.isEmpty {
                do {
                    let events = try s.receive(Array(data))
                    // DispatchQueue.main keeps the order of arrival (separate Tasks may not).
                    DispatchQueue.main.async { MainActor.assumeIsolated { for e in events { self.handle(e, c, s) } } }
                } catch {
                    let why = (error as? RemoteError) == .wrongPairingCode ? "code" : "\(error)"
                    DispatchQueue.main.async { MainActor.assumeIsolated { if self.connection === c { self.fail(why) } } }
                    return
                }
            }
            if complete || error != nil {
                DispatchQueue.main.async { MainActor.assumeIsolated { if self.connection === c { self.fail("closed") } } }
                return
            }
            self.receive(c, s)
        }
    }

    private func handle(_ e: RemoteSession.Event, _ c: NWConnection, _ s: RemoteSession) {
        guard connection === c else { return }
        lastHeard = Date()
        if lostAt != nil, case .connected = phase { lostAt = nil }
        switch e {
        case let .serverHello(_, code):
            // First sealed message proves our device key; the Mac then checks the approval.
            send(.ping(Date().timeIntervalSince1970))
            phase = .waitingForApproval(code: code)
        case .clientHello:
            fail("unexpected")
        case let .message(m):
            switch m {
            case let .waitingForApproval(code): phase = .waitingForApproval(code: code)
            case let .welcome(name, features):
                // Another Mac: nothing of the last one may stay. The same Mac: it sends QLab's state again
                // only while it drives QLab, so what is kept would hide that it changed to Live.
                if stateMac != chosenMac { live = LiveState(); status = nil }
                stateMac = chosenMac
                qlabStatus = nil; qlabCues = []
                phase = .connected(name)
                wasConnected = true
                lostAt = nil
                compat = RemoteMacCompat(advertised: features, legacy: chosenMac.map { legacyMacs.contains($0) } ?? false)
                if let target = becomeMainFor {
                    becomeMainFor = nil
                    // Only the Mac the switch was meant for.
                    if target == chosenMac {
                        if compat.understands(RemoteFeature.becomeMain) {
                            switchedToBackup = true
                            nextID += 1
                            send(.becomeMain(id: nextID))
                        } else {
                            lastResult = "old_mac"
                        }
                    }
                }
                UIApplication.shared.isIdleTimerDisabled = true    // keep the screen on during a show
                pingTimer?.invalidate()
                sendLock()
                if compat.needsProbe {
                    // The show lock above is the first 2.2 message; this ping's pong shows it was read.
                    let t = Date().timeIntervalSince1970
                    probePing = t
                    send(.ping(t, watch: watch))
                } else {
                    sendWatch()
                }
                let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated {
                        guard let self else { return }
                        let silent = Date().timeIntervalSince(self.lastHeard)
                        // Every ping is answered: a few seconds of silence mean trouble. The link itself is kept
                        // a little longer, since a short Wi-Fi gap mends without connecting again.
                        if silent > Self.dropLimit { self.fail("timeout"); return }
                        if silent > Self.silenceLimit, self.lostAt == nil { self.lostAt = self.lastHeard }
                        self.ping()
                    }
                }
                // .common: a finger resting on a list must not stop the pings (the Mac would drop the iPhone).
                RunLoop.main.add(timer, forMode: .common)
                pingTimer = timer
            case .denied: phase = .denied; disconnect()
            case let .update(u):
                live.apply(u)
            case let .status(st):
                status = st
                // Remember the backup's name while the main tells it (it is gone once the main is).
                if !switchedToBackup, let b = st.backupName, b != backupMacName {
                    backupMacName = b
                    UserDefaults.standard.set(b, forKey: "backupMac")
                }
            case let .pong(t):
                if let p = probePing, t >= p { probePing = nil }      // a Mac on 2.2.0 or newer
            case let .qlabCues(piece):
                qlabCues = QLabCueList.merge(piece, into: qlabCues)
            case let .qlabStatus(st):
                qlabStatus = st
                qlabStatusAt = Date()
            case let .result(rid, ok, err, backup) where qlabIDs.contains(rid):
                waitingResults.removeValue(forKey: rid)?(ok ? nil : err ?? "qlab_error")
                qlabIDs.remove(rid)
                lastBackup = backup
                if !ok {
                    // A double press merged on the Mac is not a problem worth a banner.
                    if err != "qlab_double" { lastResult = err ?? "qlab_error" }
                } else if ["missing", "noSuchCue", "notConnected", "noAnswer", "denied", "badPasscode", "corrected"].contains(backup) {
                    lastResult = "qlab_backup_" + backup
                }
            case let .result(rid, ok, err, backup):
                waitingResults.removeValue(forKey: rid)?(ok ? nil : err ?? "error")
                lastBackup = backup
                // Fader and tempo moves: no banner per step (the top bar shows the backup's Live).
                if continuousIDs.remove(rid) != nil, ok { break }
                if !ok {
                    lastResult = err ?? "error"
                } else if err == "late" {
                    lastResult = "late"          // ran after "no answer": do not tap again
                } else if ["failedLive", "noLive", "missing"].contains(backup) {
                    lastResult = "backup_" + backup   // ran here, but not on the backup's Live
                } else if lastResult == "no_answer" {
                    lastResult = nil
                }
            default: break
            }
        }
    }

    /// Sends `m`, or its older form to a Mac that does not understand it (TwinKeys 2.1).
    private func send(_ m: RemoteMessage) {
        guard let s = session, let c = connection else { return }
        for x in compat.translate(m, sceneCount: live.scenes.count) {
            guard let bytes = try? s.seal(x) else { continue }
            c.send(content: Data(bytes), completion: .contentProcessed { _ in })
        }
    }

    /// The Mac can be asked to become the main (TwinKeys 2.2.0 or newer).
    var canSwitchToBackup: Bool { compat.understands(RemoteFeature.becomeMain) }

    /// The show lock stops the mixer now (it may lock other things only).
    var mixerLocked: Bool { locked && lockScope.contains(.mixer) }

    /// Pings carry the Apple Watch's state (older Macs read a plain ping).
    private func ping() {
        send(.ping(Date().timeIntervalSince1970, watch: watch))
    }

    /// Tells the Mac about the Apple Watch now (it shows it in its connection row).
    private func sendWatch() {
        guard case .connected = phase, !demo else { return }
        ping()
    }

    // MARK: Actions (respect the show lock)

    var isConnected: Bool { if case .connected = phase { return true }; return demo }

    /// The main screen stays up through drops in a show. (Waiting for approval shows the pairing
    /// screen: it has the 4-digit code.)
    var showsMain: Bool {
        switch phase {
        case .connected: return true
        case .failed(let why): return wasConnected && why != "code"
        case .connecting, .searching: return wasConnected
        default: return false
        }
    }

    /// The Mac answered a moment ago, so what is sent now arrives now. Read from the clock: after the
    /// app was suspended, `phase` still says connected.
    var macAnswers: Bool { demo || (isConnected && Date().timeIntervalSince(lastHeard) <= Self.silenceLimit) }

    /// False, with a failure tap and a banner, when a command would not reach the Mac now.
    private func ready() -> Bool {
        if macAnswers { return true }
        UINotificationFeedbackGenerator().notificationOccurred(.error)
        lastResult = "not_sent"
        return false
    }

    /// All Notes Off, Panic and Stop: tried as long as there is a link, however quiet the Mac is.
    private func readyToStop() -> Bool {
        guard !macAnswers else { return true }
        guard isConnected, session != nil else { return ready() }
        lastResult = "not_confirmed"
        return true
    }

    /// Calls `done` with the Mac's result for the command `id` (nil: it ran), or "unconfirmed" after `limit`.
    private func waitForResult(_ id: Int, limit: TimeInterval, _ done: @escaping (String?) -> Void) {
        waitingResults[id] = done
        DispatchQueue.main.asyncAfter(deadline: .now() + limit) { [weak self] in
            self?.waitingResults.removeValue(forKey: id)?("unconfirmed")
        }
    }

    /// One GO per press, wherever it is pressed: a second within 0.5 s is ignored.
    private func passGoGuard() -> Bool {
        guard Date().timeIntervalSince(lastGo) >= GoView.goGuard else { return false }
        lastGo = Date()
        return true
    }

    func run(_ cmd: LiveCommand) {
        // Locked: say so instead of doing nothing.
        guard !locked || !lockScope.blocks(cmd) else { lastResult = "locked"; return }
        var cmd = cmd
        if capAtZeroDB, case let .setVolume(t, v) = cmd { cmd = .setVolume(track: t, value: min(v, Self.zeroDB)) }
        if demo { applyDemo(cmd); return }
        if let (key, value) = Self.continuousKey(cmd) {
            // Faders move at 60–120 Hz: send at most 20 per second per control, and never the same value twice.
            if let last = lastContinuous[key], abs(last.value - value) < 0.001 { return }
            let wait = 0.05 - Date().timeIntervalSince(lastContinuous[key]?.at ?? .distantPast)
            if wait > 0 {
                let first = pendingContinuous[key] == nil
                pendingContinuous[key] = cmd
                if first {
                    DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [weak self] in
                        guard let self, let c = self.pendingContinuous.removeValue(forKey: key) else { return }
                        self.sendContinuous(c, key, value: Self.continuousKey(c)?.1 ?? value)
                    }
                }
                return
            }
            sendContinuous(cmd, key, value: value)
            return
        }
        guard cmd.isStop ? readyToStop() : ready() else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        nextID += 1
        send(.commandAt(id: nextID, cmd, structure: live.song.structure))
    }

    private func sendContinuous(_ cmd: LiveCommand, _ key: String, value: Double) {
        lastContinuous[key] = (value, Date())
        nextID += 1
        continuousIDs.insert(nextID)
        if continuousIDs.count > 200 { continuousIDs.removeAll() }
        send(.commandAt(id: nextID, cmd, structure: live.song.structure))
    }

    private static func continuousKey(_ cmd: LiveCommand) -> (String, Double)? {
        switch cmd {
        case let .setVolume(t, v): return ("v\(t)", v)
        case let .setPan(t, v): return ("p\(t)", v)
        case let .setSend(t, k, v): return ("send\(k)/\(t)", v)
        case let .setTempo(b): return ("tempo", b)
        default: return nil
        }
    }

    /// GO: launch `scene` on both Macs and select the next one (never stopped by the show lock).
    /// `done` (the watch): nil when it ran, "guard" for an ignored double press, otherwise why not.
    func go(scene: Int, done: ((String?) -> Void)? = nil) {
        guard passGoGuard() else { done?("guard"); return }
        guard ready() else { done?("offline"); return }
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        if demo {
            applyDemo(.fireScene(scene))
            if scene + 1 < live.scenes.count { applyDemo(.selectScene(scene + 1)) }
            done?(nil)
            return
        }
        nextID += 1
        if let done { waitForResult(nextID, limit: 2, done) }
        send(.go(id: nextID, scene: scene, structure: live.song.structure))
    }

    private func sendLock() {
        guard isConnected, !demo else { return }
        send(.lockScope(on: locked, scope: lockScope.rawValue))
    }

    func cue(_ keycode: UInt16) {
        if locked, lockScope.contains(.cues) { lastResult = "locked"; return }
        guard ready() else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        nextID += 1
        send(.cue(id: nextID, keycode: keycode))
    }

    // MARK: QLab mode (docs/design-qlab.md 4.2)

    /// What the Mac drives (Ableton Live for Macs before QLab mode).
    var target: QLabTarget { qlabStatus?.target ?? status?.target ?? .live }

    /// The Mac drives QLab and understands QLab commands: the QLab screens are shown.
    var qlabOn: Bool { target.drivesQLab && (demo || compat.understands(RemoteFeature.qlab)) }

    /// QLab only: Session and Mixer give way to the cue list.
    var qlabOnly: Bool { qlabOn && target == .qlab }

    /// The cue standing by on the main Mac's QLab.
    var qlabNext: QLabCue? {
        guard let id = qlabStatus?.playheadID else { return nil }
        return qlabCues.first { $0.uniqueID == id }
    }

    /// Seconds left of a running cue now (counted down from when the status arrived).
    func qlabLeft(_ r: QLabRunningCue, now: Date) -> Double? {
        guard let d = r.duration, d > 0 else { return nil }
        let e = r.elapsed + (r.paused ? 0 : max(0, now.timeIntervalSince(qlabStatusAt)))
        return max(0, d - e)
    }

    /// GO, Panic, the playhead and Stop on both Macs' QLab. GO, Panic and the playhead work under the
    /// show lock; Stop is held back when the lock stops "Stop".
    func qlab(_ cmd: QLabCommand, done: ((String?) -> Void)? = nil) {
        if cmd.action == .hardStop, locked, lockScope.contains(.stops) { lastResult = "locked"; done?("locked"); return }
        let stops = cmd.action == .panic || cmd.action == .hardStop
        guard stops ? readyToStop() : ready() else { done?("offline"); return }
        switch cmd.action {
        case .go, .goCue: UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case .panic, .hardStop: UINotificationFeedbackGenerator().notificationOccurred(.warning)
        default: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        if demo { applyDemoQLab(cmd); done?(nil); return }
        guard compat.understands(RemoteFeature.qlab) else { lastResult = "old_mac_qlab"; done?("old_mac_qlab"); return }
        nextID += 1
        qlabIDs.insert(nextID)
        if qlabIDs.count > 100 { qlabIDs = [nextID] }
        if let done { waitForResult(nextID, limit: 2, done) }
        send(.qlab(id: nextID, cmd))
    }

    /// GO with the cue the iPhone shows as next (the Mac refuses it if QLab's next changed meanwhile).
    func qlabGo(done: ((String?) -> Void)? = nil) {
        guard passGoGuard() else { done?("guard"); return }
        qlab(QLabCommand(action: .go, expect: qlabNext?.number ?? qlabStatus?.playheadNumber), done: done)
    }

    func allNotesOff() {
        guard readyToStop() else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
        nextID += 1
        send(.allNotesOff(id: nextID))
    }

    // MARK: Switching to the backup (2.3)

    /// The backup Mac, if it is seen on the network (Bonjour) right now. Its name as the main Mac
    /// knows it is cut to 32 bytes, and Bonjour may show it as "Name (2)": matched with both in mind,
    /// never the Mac the iPhone is on now.
    var backupMac: FoundMac? {
        guard let n = backupMacName, let id = RemoteNames.find(n, in: macs.map(\.id), excluding: chosenMac) else { return nil }
        return macs.first { $0.id == id }
    }

    /// Connect to the backup Mac and ask it to be the main (after the main stopped answering).
    func switchToBackup() {
        guard let mac = backupMac else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
        becomeMainFor = mac.id
        connect(mac)
    }

    // MARK: Device identity (kept on this device only)

    static func deviceID() -> String {
        if let id = UserDefaults.standard.string(forKey: "deviceID") { return id }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: "deviceID")
        return id
    }

    static func deviceKey() -> Curve25519.KeyAgreement.PrivateKey {
        let (raw, status) = Keychain.loadDataStatus("deviceKey")
        if let raw, let k = try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: raw) { return k }
        let k = Curve25519.KeyAgreement.PrivateKey()
        // Replace the stored key only when there is none: a passing Keychain error must not
        // throw away the key the Mac already allowed (the iPhone would need approval again).
        if status == errSecItemNotFound { Keychain.saveData("deviceKey", k.rawRepresentation) }
        return k
    }

    // MARK: Demo (screenshots and previews; fictional names)

    /// "Live sample" or "QLab sample" on the pairing screen: nothing is sent anywhere.
    /// `.qlab` opens QLab mode with the sample show; `.live` the Live set.
    func startTrial(target: QLabTarget = .live) {
        disconnect()
        browser?.cancel(); browser = nil; macs = []
        // The user's own code (the sample shows a made-up one), kept across switching samples.
        if !trialMode { codeBeforeTrial = pairingCode }
        demo = true; trialMode = true
        trialTarget = target
        lastResult = nil; lastBackup = nil
        live = LiveState(); status = nil
        qlabStatus = nil; qlabCues = []
        loadDemo(target: target)
        pairingCode = codeBeforeTrial
    }

    /// Settings while trying: switch between the Live and the QLab sample.
    func switchTrial() {
        guard trialMode else { return }
        startTrial(target: trialTarget == .qlab ? .live : .qlab)
    }

    /// Back to the pairing screen (or searching for the Mac with the saved code).
    func endTrial() {
        guard trialMode else { return }
        locked = false
        demo = false; trialMode = false; trialTarget = .live
        live = LiveState(); status = nil; lastResult = nil; lastBackup = nil
        qlabStatus = nil; qlabCues = []
        wasConnected = false; lostAt = nil; switchedToBackup = false
        phase = pairingCode.isEmpty ? .needsCode : .searching
        startBrowsing()
    }

    /// `-target qlab` / `-target both` on launch (screenshots).
    static var launchTarget: QLabTarget? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-target"), i + 1 < a.count else { return nil }
        return QLabTarget(rawValue: a[i + 1])
    }

    private func loadDemo(target: QLabTarget) {
        pairingCode = "K7MQ2-WX9TP"
        phase = .connected("Main Stage Mac")
        // `-demo` (screenshots): the Apple Watch mark shows as connected. Trying it with sample data
        // keeps the real watch state (WatchLink sets it).
        if !trialMode { watch = RemoteWatchState(paired: true, appInstalled: true, reachable: true) }
        var s = LiveState()
        s.song.tempo = 124; s.song.playing = true; s.song.beat = "17.3.1"; s.song.selectedScene = 3
        let names = L.ja ? ["客入れ BGM", "開演ベル", "M1 夜明けの駅", "SE 雨", "M2 帰り道", "暗転", "M3 灯台", "カーテンコール"]
            : ["House Music", "Show Bell", "M1 Dawn Station", "SE Rain", "M2 Way Home", "Blackout", "M3 Lighthouse", "Curtain Call"]
        let colors = ["#E0533D", "#F0A030", "#3FA34D", "#2F7FD8", "#8E5CD6", "#D64F9A", "#E0533D", "#F0A030"]
        s.scenes = names.enumerated().map { LiveScene(index: $0.offset, name: $0.element, color: colors[$0.offset], playing: $0.offset == 2) }
        let tn = ["Music", "SE", "Amb", "Click", "Pad", "FX"]
        // A show as it is really built: each song number (M1, M2...) is one scene, and a scene has clips only
        // on the tracks it uses.
        let clipNames: [[String]] = L.ja
            ? [["客入れ", "", "夜明けの駅", "", "帰り道", "", "灯台", "カーテンコール"],
               ["", "開演ベル", "", "雨", "", "扉", "", "拍手"],
               ["ロビー", "", "駅", "夜の街", "", "", "波", ""],
               ["", "", "クリック", "", "クリック", "", "クリック", ""],
               ["", "", "パッド", "", "パッド", "", "パッド", ""],
               ["", "", "", "雷", "", "", "汽笛", ""]]
            : [["House", "", "Dawn Station", "", "Way Home", "", "Lighthouse", "Curtain Call"],
               ["", "Bell", "", "Rain", "", "Door", "", "Applause"],
               ["Lobby", "", "Station", "Night Street", "", "", "Waves", ""],
               ["", "", "Click", "", "Click", "", "Click", ""],
               ["", "", "Pad", "", "Pad", "", "Pad", ""],
               ["", "", "", "Thunder", "", "", "Ship Horn", ""]]
        // Two return tracks: every track has Send A and Send B.
        let sends: [[Double]] = [[0.45, 0.2], [0.3, 0], [0.6, 0.35], [0, 0], [0.7, 0.5], [0.25, 0.8]]
        s.tracks = tn.enumerated().map { LiveTrack(index: $0.offset, name: $0.element, color: colors[$0.offset], volume: [0.78, 0.7, 0.6, 0, 0.66, 0.5][$0.offset], mute: $0.offset == 3, playingSlot: clipNames[$0.offset][2].isEmpty ? -1 : 2, sends: sends[$0.offset]) }
        s.clips = tn.indices.map { t in names.indices.map { sc in
            let name = clipNames[t][sc]
            return LiveClip(scene: sc, hasClip: !name.isEmpty, name: name, color: colors[t], isPlaying: !name.isEmpty && sc == 2, lengthBeats: 64)
        } }
        s.progress = [0: [12, 64], 2: [12, 64], 3: [12, 64], 4: [12, 64]]
        s.meters = [0: [0.6, 0.62], 2: [0.3, 0.3], 4: [0.5, 0.5]]
        s.masterMeter = [0.7, 0.7]
        live = s
        status = RemoteStatus(mainName: "Main Stage Mac", mainLiveConnected: true, backupName: "Backup Stage Mac", backupLinked: true,
                              backupLiveConnected: true, latencyMs: 2,
                              lastCue: .init(label: "↓", memo: L.s("Next scene", "次のシーン"), count: 12, delivery: "delivered"),
                              cueKeys: [(0x7E, "↑", L.s("Previous scene", "前のシーン")), (0x7D, "↓", L.s("Next scene", "次のシーン")), (0x7B, "←", ""), (0x7C, "→", ""),
                                        (0x31, "Space", L.s("Play", "再生")), (0x24, "Return", L.s("Selected scene", "選んだシーン")),
                                        (0x35, "Esc", L.s("Stop", "停止")), (0x00, "A", L.s("SE Applause", "SE 拍手")), (0x0B, "B", L.s("SE Cheers", "SE 歓声"))]
                                .map { .init(keycode: $0.0, label: $0.1, memo: $0.2) },
                              // `-setdiff` shows the warning for a different backup set (screenshots).
                              setDiff: ProcessInfo.processInfo.arguments.contains("-setdiff")
                                ? SetDiff(mainTracks: 6, backupTracks: 5, mainScenes: 8, backupScenes: 8, differences: 2,
                                          rows: [.init(kind: "track", index: 5, main: "FX", backup: nil),
                                                 .init(kind: "scene", index: 6, main: names[6], backup: names[6] + " v2")],
                                          complete: true)
                                : nil)
        if target.drivesQLab { loadDemoQLab(target) }
        if !trialMode { loadDemoFault() }
    }

    /// `-demo -fault backup` / `-fault main`: how the screens look when a Mac is gone (screenshots).
    private func loadDemoFault() {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-fault"), i + 1 < a.count else { return }
        if a[i + 1] == "backup" {
            status?.backupLinked = false; status?.backupLiveConnected = false; status?.latencyMs = nil
        } else if a[i + 1] == "main" {
            backupMacName = "Backup Stage Mac"
            macs = [FoundMac(id: "Backup Stage Mac", endpoint: .service(name: "Backup Stage Mac", type: RemoteProtocol.serviceType, domain: "local.", interface: nil))]
            wasConnected = true
            lostAt = Date().addingTimeInterval(-12)
        }
    }

    // MARK: QLab sample (`-demo -target qlab`, or "QLab sample"; fictional workspace and cue names)

    private func loadDemoQLab(_ t: QLabTarget) {
        let rows: [(String, String, QLabCueType, Double?, Int)] = [
            ("1", L.s("Pre-show check", "開演前の確認"), .memo, nil, 0), ("2", L.s("House music", "客入れ BGM"), .audio, 1080, 0), ("3", L.s("House music fade out", "客入れ BGM フェードアウト"), .fade, 8, 0),
            ("4", L.s("Show bell", "開演ベル"), .audio, 6, 0), ("10", L.s("Scene 1", "第1場"), .group, nil, 0), ("11", L.s("Birds (morning)", "鳥の声（朝）"), .audio, 90, 1),
            ("11.5", L.s("Night ambience (loop)", "夜の環境音（ループ）"), .audio, 0, 1), ("12", L.s("Distant rain", "雨の音（遠く）"), .audio, 200, 1), ("13", L.s("Thunder 1", "雷鳴 1"), .audio, 12, 1),
            ("14", L.s("Rain fade out", "雨 フェードアウト"), .fade, 5, 1), ("15", L.s("Cue to video", "映像へ合図"), .network, nil, 0), ("20", L.s("Scene 2", "第2場"), .group, nil, 0),
            ("21", L.s("Street crowd", "街のざわめき"), .audio, 150, 1), ("22", L.s("Phone ring", "電話の音"), .audio, 9, 1), ("23", L.s("Crowd fade out", "ざわめき フェードアウト"), .fade, 6, 1),
            ("90", L.s("Thunder (spare)", "雷（予備）"), .audio, 4, 0),
        ]
        qlabCues = rows.map { QLabCue(uniqueID: "C-" + $0.0, number: $0.0, name: $0.1, type: $0.2, duration: $0.3, depth: $0.4) }
        func running(_ n: String, _ e: Double, _ d: Double?) -> QLabRunningCue {
            let c = qlabCues.first { $0.number == n }!
            return QLabRunningCue(uniqueID: c.uniqueID, number: n, name: c.name, type: c.type, elapsed: e, duration: d, paused: false)
        }
        qlabStatus = QLabStatus(target: t, state: .ready, version: "5.6.5", workspaceName: "sample-show", listName: "Main",
                                permissions: [.view, .control], showMode: true, cueCount: qlabCues.count,
                                playheadID: "C-13", playheadNumber: "13",
                                running: [running("12", 132, 200), running("11.5", 80, 300)],
                                backup: QLabBackupStatus(supported: true, state: .ready, showMode: true, cueCount: qlabCues.count,
                                                         sameCues: true, playheadNumber: "13", samePlayhead: true, running: 2),
                                last: QLabLastCommand(action: .go, number: "12", name: L.s("Distant rain", "雨の音（遠く）"), main: "delivered", backup: "delivered"),
                                stamp: Date().timeIntervalSince1970)
        qlabStatusAt = Date()
        status?.target = t
        status?.lastCue = .init(label: "Space", memo: "GO", count: 12, delivery: "delivered")
        // The cue keys as set for QLab on the Mac (Space GO, arrows the playhead, Esc Panic, A a cue).
        status?.cueKeys = [(0x7E, "↑", L.s("Back", "前へ")), (0x7D, "↓", L.s("Next", "次へ")), (0x31, "Space", "GO"), (0x35, "Esc", "Panic"),
                           (0x00, "A", L.s("GO Thunder (spare)", "雷（予備）を GO")), (0x24, "Return", "")].map { .init(keycode: $0.0, label: $0.1, memo: $0.2) }
    }

    private func applyDemoQLab(_ cmd: QLabCommand) {
        guard var st = qlabStatus else { return }
        let i = qlabCues.firstIndex { $0.uniqueID == st.playheadID }
        func move(_ j: Int?) {
            let c = j.flatMap { $0 >= 0 && $0 < qlabCues.count ? qlabCues[$0] : nil }
            st.playheadID = c?.uniqueID; st.playheadNumber = c?.number
            st.backup?.playheadNumber = c?.number
        }
        func start(_ j: Int) {
            let c = qlabCues[j]
            st.running.insert(QLabRunningCue(uniqueID: c.uniqueID, number: c.number, name: c.name, type: c.type,
                                             elapsed: 0, duration: c.duration, paused: false), at: 0)
            st.last = QLabLastCommand(action: .go, number: c.number, name: c.name, main: "delivered", backup: "delivered")
            move(j + 1)
        }
        switch cmd.action {
        case .go: if let i { start(i) }
        case .goCue: if let j = qlabCues.firstIndex(where: { $0.number == cmd.cueNumber }) { start(j) }
        case .playheadNext: move(min((i ?? -1) + 1, qlabCues.count - 1))
        case .playheadPrevious: move(max((i ?? 1) - 1, 0))
        case .setPlayhead: move(qlabCues.firstIndex { $0.number == cmd.cueNumber })
        case .panic, .hardStop: st.running = []
        case .pause, .resume: break
        }
        st.backup?.running = st.running.count
        qlabStatus = st
        qlabStatusAt = Date()
    }

    private func applyDemo(_ cmd: LiveCommand) {
        switch cmd {
        case let .setVolume(t, v) where t >= 0 && t < live.tracks.count: live.tracks[t].volume = v
        case let .setVolume(-1, v): live.master.volume = v
        case let .setSend(t, k, v) where t >= 0 && t < live.tracks.count && k >= 0 && k < live.tracks[t].sends.count: live.tracks[t].sends[k] = v
        case let .setMute(t, on) where t < live.tracks.count: live.tracks[t].mute = on
        case let .setSolo(t, on) where t < live.tracks.count: live.tracks[t].solo = on
        case .play: live.song.playing = true
        case .stop: live.song.playing = false
        case let .selectScene(i) where i >= 0 && i < live.scenes.count: live.song.selectedScene = i
        case let .fireScene(i) where i >= 0 && i < live.scenes.count:
            for k in live.scenes.indices { live.scenes[k].playing = k == i }
        default: break
        }
    }
}

/// Small keychain helper (pairing code and the device key never go to UserDefaults).
enum Keychain {
    static func save(_ key: String, _ value: String) { saveData(key, Data(value.utf8)) }
    static func load(_ key: String) -> String? { loadData(key).flatMap { String(data: $0, encoding: .utf8) } }

    static func saveData(_ key: String, _ data: Data) {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "TwinKeysRemote", kSecAttrAccount as String: key]
        SecItemDelete(q as CFDictionary)
        var add = q
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }

    static func loadData(_ key: String) -> Data? { loadDataStatus(key).0 }

    static func loadDataStatus(_ key: String) -> (Data?, OSStatus) {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "TwinKeysRemote",
                                kSecAttrAccount as String: key, kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var out: AnyObject?
        let st = SecItemCopyMatching(q as CFDictionary, &out)
        return (st == errSecSuccess ? out as? Data : nil, st)
    }
}

private extension LiveCommand {
    /// Makes things stop: worth sending even when the Mac has gone quiet.
    var isStop: Bool {
        switch self {
        case .stop, .stopAll, .stopTrack: return true
        default: return false
        }
    }
}
