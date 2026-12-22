#if os(macOS)
import AppKit
import SwiftUI
import TwinKeysCore

/// Renders the main window from sample data to PNG files (light and dark).
/// Used by CI to produce the screenshots in deliverables/. Sample names are fictional.
@MainActor
enum Snapshot {
    static func render(to dir: URL) {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.accessory)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        var connected = ViewState()
        connected.peers = [
            PeerInfo(id: "b", name: "Backup Stage Mac", sends: false, receives: true),
            PeerInfo(id: "c", name: "Spare Mac (Demo)", sends: false, receives: true),
        ]
        connected.linkedPeerID = "b"
        connected.link = .connected(name: "Backup Stage Mac", latencyMs: 2)
        connected.inputMonitoring = .granted
        connected.localNetwork = .peersVisible
        connected.heldNotes = [64, 67, 72]
        connected.isPaired = true
        connected.pairingCode = "K7MQ2-WX9TP"
        connected.lastPeerID = "b"
        // Live answers on both Macs.
        connected.liveConnected = true
        connected.bridgeInstalled = true
        connected.backupLiveConnected = true
        connected.setsMatch = true
        // Remote row: one iPhone with its Apple Watch.
        connected.remoteClients = 1
        connected.remoteWatch = .reachable

        // Pairing set, one visible Mac uses another code.
        var mismatch = connected
        mismatch.linkedPeerID = nil
        mismatch.link = .notConnected
        mismatch.heldNotes = []
        mismatch.backupLiveConnected = nil
        mismatch.mismatchedPeers = ["b"]

        // No pairing code yet.
        var unpaired = mismatch
        unpaired.isPaired = false
        unpaired.pairingCode = nil
        unpaired.mismatchedPeers = []
        unpaired.remoteClients = 0           // no iPhone can connect without a pairing code
        unpaired.remoteWatch = .absent

        // Before connecting (all-mac-main.png, bottom left): two Macs in reach, the keyboard not allowed yet.
        var setup = mismatch
        setup.mismatchedPeers = []
        setup.inputMonitoring = .denied
        setup.remoteClients = 0
        setup.remoteWatch = .absent

        var empty = ViewState()
        empty.inputMonitoring = .denied
        empty.localNetwork = .searching

        // Cue use (1.0.0): last cue delivered, missing, and the backup side.
        var cue = connected
        cue.heldNotes = []
        cue.receiveNotes = false
        cue.accessibility = .granted
        cue.cueKeysBlocked = true
        cue.cueKeys[1].memo = "Next scene"
        cue.lastCue = CueStatus(label: "↓", memo: "Next scene", note: 37, count: 12, delivery: .delivered(ms: 2), peerName: "Backup Stage Mac")
        var cueMissing = cue
        cueMissing.lastCue?.delivery = .missing
        var cueBackup = cue
        cueBackup.sendKeys = false; cueBackup.receiveNotes = true
        cueBackup.link = .connected(name: "Main Stage Mac", latencyMs: 2)
        cueBackup.peers = [PeerInfo(id: "m", name: "Main Stage Mac", sends: true, receives: false)]
        cueBackup.linkedPeerID = "m"
        cueBackup.lastPeerID = "m"
        cueBackup.lastCue = CueStatus(label: "↓", memo: "Next scene", note: 37, count: 12, delivery: .received, peerName: "Main Stage Mac")
        // The backup shows the main Mac's iPhone (it told it with the heartbeat).
        cueBackup.remoteClients = 0
        cueBackup.remoteWatch = .absent
        cueBackup.peerRemote = RemoteSummary(phones: 1, watch: .reachable)
        // The main Mac stopped 12 s ago, seen on the backup.
        var mainLost = cueBackup
        mainLost.link = .connecting(name: "Main Stage Mac", attempt: 4)
        mainLost.mainLost = true
        mainLost.peerLostSeconds = 12
        mainLost.backupLiveConnected = nil
        mainLost.peerRemote = nil
        mainLost.remoteClients = 1
        mainLost.remoteWatch = .reachable
        // The backup stopped, seen on the main Mac.
        var backupLost = cue
        backupLost.link = .connecting(name: "Backup Stage Mac", attempt: 3)
        backupLost.peerLostSeconds = 8
        backupLost.backupLiveConnected = nil
        // Long names (30 characters) must not break the table.
        var longNames = cue
        let longName = "FOH Playback Rack B MacBook Pro"
        longNames.link = .connected(name: longName, latencyMs: 2)
        longNames.peers[0].name = longName
        longNames.lastCue?.memo = "Act 2 Scene 4 Storm and Thunder"
        longNames.cueKeys[1].memo = "Act 2 Scene 4 Storm and Thunder"
        var updateReady = cue
        updateReady.link = .notConnected; updateReady.linkedPeerID = nil; updateReady.lastCue = nil
        updateReady.backupLiveConnected = nil
        updateReady.update = .ready(version: "1.0.1")
        var many = cue
        many.cueKeys = CueKey.adding(CueKey.alphanumericKeyCodes, to: CueKey.defaults)
        var leaking = cue
        leaking.accessibility = .denied; leaking.cueKeysBlocked = false; leaking.lastCue = nil
        // 2.4 console takeover (experimental), on the backup Mac. Only these shots turn it on.
        let (deskReady, deskSwitched, deskMismatch) = deskSamples(backup: cueBackup)

        let shots: [(String, ViewState, CGSize)] = [
            ("main", connected, Theme.mainWindow),
            ("setup", setup, CGSize(width: 600, height: 560)),
            ("main-lost", qlabLost(mainLost), CGSize(width: 600, height: 580)),
            ("backup-lost", backupLost, CGSize(width: 600, height: 560)),
            ("long-names", longNames, Theme.mainWindow),
            ("min-size", empty, Theme.minWindow),
            ("min-size-connected", connected, Theme.minWindow),
            ("pairing-needed", unpaired, CGSize(width: 600, height: 560)),
            ("pairing-mismatch", mismatch, CGSize(width: 600, height: 560)),
            ("cue-main", cue, CGSize(width: 600, height: 600)),
            ("cue-missing", cueMissing, CGSize(width: 600, height: 600)),
            ("cue-backup", cueBackup, CGSize(width: 600, height: 600)),
            ("cue-min-size", cue, Theme.minWindow),
            ("update-ready", updateReady, CGSize(width: 600, height: 600)),
            ("accessibility-needed", leaking, CGSize(width: 600, height: 600)),
            ("cue-many-keys", many, Theme.minWindow),
            ("desk-backup", deskReady, CGSize(width: 600, height: 600)),
            ("desk-switched", deskSwitched, CGSize(width: 600, height: 600)),
            ("desk-mismatch", deskMismatch, CGSize(width: 600, height: 600)),
            ("qlab-main", qlabSample(cue), CGSize(width: 600, height: 600)),
        ]
        for (suffix, language) in [("", AppLanguage.en), ("-ja", .ja)] {
            for (appearanceName, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                for (name, base, size) in shots {
                    var state = base
                    state.language = language
                    if language == .ja, state.lastCue?.memo == "Next scene" { state.lastCue?.memo = "次のシーン" }
                    if language == .ja, state.cueKeys.count > 1, state.cueKeys[1].memo == "Next scene" { state.cueKeys[1].memo = "次のシーン" }
                    let file = dir.appendingPathComponent("\(name)-\(appearanceName)\(suffix).png")
                    renderWindow(state: state, size: size, appearance: appearance, to: file)
                }
            }
        }
        renderMacList(state: cue, to: dir)
        renderHelp(to: dir)
        renderMenuBarIcons(to: dir)
        renderDeskSettings(state: deskReady, to: dir)
        renderQLabSettings(state: qlabSample(cue), to: dir)
        for (suffix, language) in [("", AppLanguage.en), ("-ja", .ja)] {
            for (appearanceName, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                var s = connected
                s.language = language
                s.localAddresses = ["192.168.1.10"]
                s.lastManualAddress = "192.168.1.20"
                renderWindow(view: PairingSheet(state: s, actions: ViewActions()), size: CGSize(width: 440, height: 350),
                             appearance: appearance, title: "TwinKeys",
                             to: dir.appendingPathComponent("sheet-pairing-\(appearanceName)\(suffix).png"))
                renderWindow(view: ConnectByIPSheet(state: s, actions: ViewActions()), size: CGSize(width: 440, height: 270),
                             appearance: appearance, title: "TwinKeys",
                             to: dir.appendingPathComponent("sheet-ip-\(appearanceName)\(suffix).png"))
            }
        }
        renderSettingsPages(to: dir)
    }

    /// Console sample (fictional names, IDs and address), seen on the backup Mac: a QL5 with four
    /// rows, levels read, the main Mac connected to the console too.
    static func deskSamples(backup: ViewState) -> (ViewState, ViewState, ViewState) {
        let me = "00000000-0000-4000-8000-00000000000B", main = "00000000-0000-4000-8000-00000000000A"
        var d = DeskSettings()
        d.enabled = true
        d.model = .ql5
        d.host = "192.168.0.128"
        d.rows = [
            DeskRow(channels: [main: 1, me: 9], name: "Music L"),
            DeskRow(channels: [main: 2, me: 10], name: "Music R"),
            DeskRow(channels: [main: 3, me: 11], name: "SE"),
            DeskRow(kind: .stereoIn, channels: [main: 1, me: 2], name: "Amb"),
        ]
        d.macNames = [me: "Backup Stage Mac", main: "Main Stage Mac"]
        let before: [DeskChannel: Int] = [
            DeskChannel(.input, 1): -600, DeskChannel(.input, 2): -600, DeskChannel(.input, 3): -1000, DeskChannel(.stereoIn, 1): -1200,
            DeskChannel(.input, 9): -32768, DeskChannel(.input, 10): -32768, DeskChannel(.input, 11): -32768, DeskChannel(.stereoIn, 2): -32768,
        ]
        var ready = backup
        ready.deskSettings = d
        ready.deskActive = true
        ready.deskMeID = me
        ready.deskOtherID = main
        ready.deskMeName = "Backup Stage Mac"
        ready.deskOtherName = "Main Stage Mac"
        ready.peerDesk = .reading
        ready.desk = DeskSnapshot(model: .ql5, status: .reading, readiness: .ready(.rcp, readLevels: true),
                                  levels: before, fresh: Set(before.keys))
        var switched = ready
        switched.sendKeys = true; switched.receiveNotes = false
        switched.claimsMain = true
        switched.link = .connecting(name: "Main Stage Mac", attempt: 3)
        switched.linkedPeerID = "m"
        // Nothing is heard from the other Mac.
        switched.peerLostSeconds = 20
        switched.backupLiveConnected = nil
        switched.peerDesk = nil
        switched.peerRemote = nil
        let done = DeskMoveSummary(kind: .takeover, fade: 0.5, running: false, path: .rcp, readLevels: true, rows: 4, check: .ok)
        switched.desk = DeskSnapshot(model: .ql5, status: .reading, readiness: .notReady(.alreadyMoved), levels: before,
                                     fresh: Set(before.keys), move: done, canRestore: true, needsLink: true)
        var mismatch = switched
        var off = done
        off.check = .mismatches([DeskMismatch(channel: DeskChannel(.input, 10), expected: -600, problem: .level(-2000))])
        mismatch.desk?.move = off
        return (ready, switched, mismatch)
    }

    /// QLab mode sample (docs/design/qlab-mac-settings.png; fictional workspace and cue names).
    static func qlabSample(_ base: ViewState) -> ViewState {
        var s = base
        s.target = .qlab
        s.deskMeName = "Main Stage Mac"
        var q = QLabEngineSnapshot()
        q.transportUp = true; q.state = .ready; q.version = "5.6.5"; q.showMode = true; q.listName = "Main"
        q.permissions = [.view, .control]
        let ws = QLabWorkspaceInfo(uniqueID: "W1", displayName: "sample-show")
        q.workspaces = [ws]; q.workspace = ws
        let rows: [(String, String, QLabCueType, Double?)] = [
            ("1", "開演前の確認", .memo, nil), ("2", "客入れ BGM", .audio, 1080), ("10", "第1場", .group, nil),
            ("12", "雨の音（遠く）", .audio, 200), ("13", "雷鳴 1", .audio, 12), ("14", "雨 フェードアウト", .fade, 5)]
        q.cues = rows.map { QLabCue(uniqueID: "u" + $0.0, number: $0.0, name: $0.1, type: $0.2, duration: $0.3) }
        q.allCues = q.cues
        q.playhead = QLabCueRef(uniqueID: "u13", number: "13")
        q.running = [QLabRunningCue(uniqueID: "u12", number: "12", name: "雨の音（遠く）", type: .audio, elapsed: 132, duration: 200, paused: false)]
        s.qlab = q
        s.qlabPasscodeSet = true
        s.qlabLast = QLabLastCommand(action: .go, number: "12", name: "雨の音（遠く）", main: "delivered", backup: "delivered")
        s.peerUnderstandsQLab = true
        s.peerQLab = QLabLinkState(state: .ready, permissions: [.view, .control], showMode: false, target: .qlab, running: 1,
                                   cueCount: q.cues.count, listHash: QLabCueSummary(q.cues).hash,
                                   keysHash: QLabLinkState.keysHash(target: .qlab, keys: s.cueKeys), playhead: "13")
        s.qlabKeysHash = QLabLinkState.keysHash(target: .qlab, keys: s.cueKeys)
        s.qlabBackup = QLabBackupStatus(supported: true, state: .ready, showMode: false, cueCount: q.cues.count, sameCues: true,
                                        playheadNumber: "13", samePlayhead: true, running: 1)
        if let i = s.cueKeys.firstIndex(where: { $0.keycode == KeyNames.returnKey }) { s.cueKeys[i].qlab = QLabKeyAction(nil) }
        return s
    }

    /// The backup's view with QLab: the main Mac's QLab is not known any more.
    static func qlabLost(_ base: ViewState) -> ViewState {
        var s = qlabSample(base)
        s.target = .both
        s.qlabLast = nil                     // the main Mac gave the commands
        s.peerQLab = nil
        s.qlabBackup = nil
        s.peerUnderstandsQLab = nil
        return s
    }

    /// "Another Mac…" while linked.
    static func renderMacList(state: ViewState, to dir: URL) {
        for (suffix, language) in [("", AppLanguage.en), ("-ja", .ja)] {
            for (appearanceName, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                var s = state
                s.language = language
                let view = MacList(state: s, actions: ViewActions(), showHelp: {}, openSheet: { _ in })
                    .frame(width: 440).background(Theme.windowBackground).foregroundStyle(Theme.textPrimary)
                renderWindow(view: view, size: CGSize(width: 440, height: 260), appearance: appearance, title: "TwinKeys",
                             to: dir.appendingPathComponent("other-mac-\(appearanceName)\(suffix).png"))
            }
        }
    }

    static func renderQLabSettings(state: ViewState, to dir: URL) {
        for (suffix, language) in [("", AppLanguage.en), ("-ja", .ja)] {
            for (appearanceName, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                var s = state
                s.language = language
                let view = SettingsFrame(t: Strings(language), page: .constant(.qlab)) { SettingsForm { QLabSettingsSection(state: s) } }
                renderWindow(view: view, size: CGSize(width: SettingsPage.windowSize.width, height: 1300), appearance: appearance, title: "QLab",
                             to: dir.appendingPathComponent("settings-qlab-\(appearanceName)\(suffix).png"))
            }
        }
    }

    /// The other pages of Settings. They need the app's own model (not started, so nothing is
    /// connected) and follow the system language.
    static func renderSettingsPages(to dir: URL) {
        // The model opens a MIDI port and may save settings, so never on somebody's own Mac.
        guard ProcessInfo.processInfo.environment["CI"] != nil else { return }
        let model = AppModel.shared
        let t = model.state.t
        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            for (file, page) in [("cuekeys", SettingsPage.cueKeys), ("live", .live), ("general", .general)] {
                renderWindow(view: SettingsView(model: model, page: page), size: SettingsPage.windowSize, appearance: appearance,
                             title: page.title(t), to: dir.appendingPathComponent("settings-\(file)-\(name).png"))
            }
        }
    }

    /// Settings > Console (Yamaha) with the sample, as in docs/design/review-2026-12/all-mac-desk.png.
    static func renderDeskSettings(state: ViewState, to dir: URL) {
        for (suffix, language) in [("", AppLanguage.en), ("-ja", .ja)] {
            for (appearanceName, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                var s = state
                s.language = language
                let view = SettingsFrame(t: Strings(language), page: .constant(.desk)) { DeskSettingsScroll(state: s, actions: DeskSettingsActions()) }
                renderWindow(view: view, size: CGSize(width: SettingsPage.windowSize.width, height: 900), appearance: appearance, title: Strings(language).deskSection,
                             to: dir.appendingPathComponent("settings-desk-\(appearanceName)\(suffix).png"))
            }
        }
    }

    /// The three menu bar icon states, at 4x on a light and a dark bar.
    static func renderMenuBarIcons(to dir: URL) {
        for (name, bg, fg) in [("light", NSColor(white: 0.93, alpha: 1), NSColor.black), ("dark", NSColor(white: 0.17, alpha: 1), NSColor.white)] {
            let scale: CGFloat = 4, w: CGFloat = 3 * 28 + 8, h: CGFloat = 24
            guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(w * scale), pixelsHigh: Int(h * scale),
                                             bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                             colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { continue }
            rep.size = NSSize(width: w, height: h)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            bg.setFill(); NSRect(x: 0, y: 0, width: w, height: h).fill()
            for (i, kind) in [MenuBarIcon.Kind.connected, .idle, .reconnecting].enumerated() {
                // Tint the template image the way the menu bar does.
                let icon = MenuBarIcon.image(kind)
                let tinted = NSImage(size: icon.size, flipped: false) { r in
                    icon.draw(in: r); fg.set(); r.fill(using: .sourceAtop); return true
                }
                tinted.draw(in: NSRect(x: 8 + CGFloat(i) * 28, y: 4, width: 20, height: 16))
            }
            NSGraphicsContext.restoreGraphicsState()
            if let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: dir.appendingPathComponent("menubar-icons-\(name).png"))
            }
        }
    }

    static func renderHelp(to dir: URL) {
        for (suffix, language) in [("", AppLanguage.en), ("-ja", .ja)] {
            renderWindow(view: HelpWindowView(language: language), size: CGSize(width: 600, height: 680),
                         appearance: .aqua, title: Strings(language).help,
                         to: dir.appendingPathComponent("help-light\(suffix).png"))
        }
    }

    private static func renderWindow(state: ViewState, size: CGSize, appearance: NSAppearance.Name, to file: URL) {
        renderWindow(view: ContentView(state: state, actions: ViewActions()), size: size,
                     appearance: appearance, title: "TwinKeys", to: file)
    }

    private static func renderWindow<V: View>(view: V, size: CGSize, appearance: NSAppearance.Name, title: String, to file: URL) {
        let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: 80, y: 80), size: size),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.title = title
        window.appearance = NSAppearance(named: appearance)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: view)
        window.setContentSize(size)
        window.orderFrontRegardless()
        RunLoop.current.run(until: Date().addingTimeInterval(0.6))

        // The window's frame view includes the title bar. Render at 2x for sharp images.
        guard let frameView = window.contentView?.superview else {
            print("snapshot: could not capture \(file.lastPathComponent)"); return
        }
        let bounds = frameView.bounds
        let scale: CGFloat = 2
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil,
                                         pixelsWide: Int(bounds.width * scale), pixelsHigh: Int(bounds.height * scale),
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        rep.size = bounds.size
        frameView.cacheDisplay(in: bounds, to: rep)
        if let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: file)
            print("snapshot: wrote \(file.path) (\(rep.pixelsWide)x\(rep.pixelsHigh))")
        }
        window.close()
    }
}
#endif
