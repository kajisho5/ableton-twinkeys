import SwiftUI
import TwinKeysCore

enum Pane: String, CaseIterable, Identifiable {
    case session, mixer, list, cues, go, settings
    var id: String { rawValue }
    var title: String {
        switch self {
        case .list: return L.s("List", "一覧")
        case .session: return L.s("Session", "セッション")
        case .mixer: return L.s("Mixer", "ミキサー")
        case .cues: return L.s("Cues", "キュー")
        case .go: return "GO"
        case .settings: return L.s("Settings", "設定")
        }
    }
    var symbol: String {
        switch self {
        case .session: return "square.grid.3x3.fill"
        case .list: return "list.bullet.rectangle"
        case .mixer: return "slider.vertical.3"
        case .cues: return "bolt.fill"
        case .go: return "play.circle"
        case .settings: return "gearshape"
        }
    }
}

/// Main screen. The layout follows the space available (see `LayoutClass`).
struct MainView: View {
    @EnvironmentObject var model: RemoteModel
    /// Kept in the model: the pane must stay where it was after the link drops and comes back
    /// (Session has launch buttons where GO has none).
    private var pane: Pane {
        get { model.pane }
        nonmutating set { model.pane = newValue }
    }
    /// The Apple Watch mark in the top bar asks Settings to scroll to "Connection".
    @State private var showConnection = false

    /// The panes for what the Mac drives (docs/design-qlab.md 4.2): QLab only hides Session and
    /// Mixer behind the cue list; both adds the list; Ableton Live is as before.
    private var panes: [Pane] {
        if model.qlabOnly { return [.list, .cues, .go, .settings] }
        if model.qlabOn { return [.session, .mixer, .list, .cues, .go, .settings] }
        return [.session, .mixer, .cues, .go, .settings]
    }

    /// The pane shown: a pane the mode hides gives way to the cue list (or Session back in Live mode).
    private var shown: Pane {
        if panes.contains(pane) { return pane }
        return model.qlabOnly ? .list : .session
    }

    var body: some View {
        GeometryReader { geo in
            let lc = LayoutClass.of(geo.size)
            let pane = shown
            VStack(spacing: 0) {
                TopBar(compact: lc == .narrowPortrait, openConnection: openConnection)
                if model.wasConnected, !model.isConnected || model.lostAt != nil { MainLostBanner() }
                if model.switchedToBackup && model.isConnected { SwitchedBanner() }
                if model.isConnected, let d = model.status?.setDiff { SetDiffBanner(diff: d) }
                if let r = model.lastResult { ResultBanner(error: r) }
                switch lc {
                case .narrowPortrait:
                    content(pane, lc).frame(maxWidth: .infinity, maxHeight: .infinity)
                    allTabs
                case .narrowLandscape:
                    HStack(spacing: 0) {
                        content(pane, lc).frame(maxWidth: .infinity, maxHeight: .infinity)
                        rail
                    }
                case .medium where model.qlabOnly:
                    if pane == .go {
                        QLabGoView().frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if pane == .list || pane == .cues {
                        HStack(alignment: .top, spacing: 12) {
                            QLabCueListView(showSide: false).frame(maxWidth: .infinity)
                            CuesView().frame(width: min(300, geo.size.width * 0.4))
                        }
                        .padding(.horizontal, 12)
                    } else {
                        content(pane, lc).frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    tabBar(panes: [.list, .go, .settings])
                case .wide where model.qlabOnly:
                    if pane == .settings {
                        SettingsPane(showConnection: $showConnection).frame(maxWidth: 640)
                    } else if pane == .go {
                        QLabGoView().frame(maxWidth: 1000, maxHeight: .infinity)
                    } else {
                        // GO and the list side by side (design 4.2).
                        HStack(alignment: .top, spacing: 12) {
                            QLabCueListView(showSide: false).frame(maxWidth: .infinity)
                            VStack(spacing: 12) {
                                QLabGoView().frame(height: geo.size.height * 0.62)
                                CuesView(compact: true)
                            }
                            .frame(width: min(420, geo.size.width * 0.36))
                        }
                        .padding(.horizontal, 12)
                    }
                    tabBar(panes: [.list, .go, .settings])
                case .medium:
                    if pane == .go {
                        goView.frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if pane == .list {
                        QLabCueListView().frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if pane == .session || pane == .cues {
                        HStack(alignment: .top, spacing: 12) {
                            SessionView(showSceneColumn: false).frame(maxWidth: .infinity)
                            CuesView().frame(width: min(300, geo.size.width * 0.4))
                        }
                        .padding(.horizontal, 12)
                    } else {
                        content(pane, lc).frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    tabBar(panes: model.qlabOn ? [.session, .mixer, .list, .go, .settings] : [.session, .mixer, .go, .settings])
                case .wide:
                    if pane == .settings {
                        SettingsPane(showConnection: $showConnection).frame(maxWidth: 640)
                    } else if pane == .go {
                        goView.frame(maxWidth: 1000, maxHeight: .infinity)
                    } else if pane == .list {
                        QLabCueListView().frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        HStack(alignment: .top, spacing: 12) {
                            SessionView(showSceneColumn: true).frame(maxWidth: .infinity)
                            VStack(spacing: 12) {
                                MixerView(compact: true).frame(height: geo.size.height * 0.5)
                                CuesView(compact: true)
                            }
                            .frame(width: min(380, geo.size.width * 0.32))
                        }
                        .padding(.horizontal, 12)
                    }
                    tabBar(panes: model.qlabOn ? [.session, .list, .go, .settings] : [.session, .go, .settings])
                }
            }
        }
        .background(Color.tkBG.ignoresSafeArea())
        // The QLab sample opens on GO (docs/design-qlab-demo.md 3); switching samples in Settings shows
        // the other sample's first screen. `-pane` (screenshots) keeps the pane it asks for.
        .onAppear {
            if model.trialMode && model.qlabOnly && !ProcessInfo.processInfo.arguments.contains("-pane") { pane = .go }
        }
        .onChange(of: model.trialTarget) { _, t in
            if model.trialMode { pane = t == .qlab ? .go : .session }
        }
    }

    @ViewBuilder private func content(_ p: Pane, _ lc: LayoutClass) -> some View {
        switch p {
        case .session: SessionView(showSceneColumn: lc == .narrowLandscape)
        case .mixer: MixerView(sideModes: lc == .narrowLandscape)
        case .list: QLabCueListView()
        case .cues: CuesView()
        case .go: goView
        case .settings: SettingsPane(showConnection: $showConnection)
        }
    }

    /// GO for what the Mac drives: QLab (also for "both", where GO is QLab's) or Live's scenes.
    @ViewBuilder private var goView: some View {
        if model.qlabOn { QLabGoView() } else { GoView() }
    }

    /// Settings, at "Connection".
    private func openConnection() {
        pane = .settings
        showConnection = true
    }

    private var allTabs: some View { tabBar(panes: panes) }

    private func tabBar(panes: [Pane]) -> some View {
        HStack {
            ForEach(panes) { p in
                Button { pane = p } label: {
                    VStack(spacing: 3) {
                        LED(on: shown == p, size: 5)
                        Image(systemName: p.symbol).font(.system(size: 18))
                        Text(p.title).font(.caption2.weight(shown == p ? .bold : .regular))
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(shown == p ? TK.accent : TK.dim)
                }
                .accessibilityAddTraits(shown == p ? .isSelected : [])
            }
        }
        .padding(.top, 4)
        .background(TK.top.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { TK.stroke.frame(height: TK.line) }
    }

    /// Landscape iPhone: the pane switcher on the right edge, where the right thumb is.
    /// Five buttons share the height (a warning bar under the top bar takes some of it).
    private var rail: some View {
        VStack(spacing: 4) {
            ForEach(panes) { p in
                Button { pane = p } label: {
                    VStack(spacing: 3) {
                        LED(on: shown == p, size: 5)
                        Image(systemName: p.symbol).font(.system(size: 16))
                        Text(p.title).font(.system(size: 10, weight: shown == p ? .bold : .regular, design: .monospaced))
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(width: 60).frame(minHeight: 40, maxHeight: 56)
                    .foregroundStyle(shown == p ? TK.accent : TK.dim)
                }
                .accessibilityAddTraits(shown == p ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .frame(width: 68)
        .background(TK.top.ignoresSafeArea(edges: .trailing))
        .overlay(alignment: .leading) { TK.stroke.frame(width: TK.line) }
    }
}

/// Always on top: link status, play / stop, tempo, position, All Notes Off and the show lock.
struct TopBar: View {
    @EnvironmentObject var model: RemoteModel
    var compact: Bool
    /// Opens Settings at "Connection" (the Apple Watch mark).
    var openConnection: () -> Void = {}
    @State private var unlockProgress = false

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                statusText
                Spacer(minLength: 4)
                if !compact { if model.qlabOnly { QLabTopBarItems(compact: false) } else { transport } }
                Spacer(minLength: 4)
                if model.qlabOn {
                    QLabPanicButton()
                } else {
                    Button(action: model.allNotesOff) {
                        Text(L.s("All Notes Off", "全ノートオフ")).font(.subheadline.bold()).foregroundStyle(TK.red)
                            .padding(.horizontal, 14).frame(minHeight: 40)
                            .background(NotesOffBackground(radius: 8))
                    }
                    .accessibilityHint(L.s("Stops every note on both Macs", "2台の Mac の音をすべて止めます"))
                }
                lockButton
            }
            if compact { HStack { if model.qlabOnly { QLabTopBarItems(compact: false) } else { transport }; Spacer() } }
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(TK.top.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) { TK.stroke.frame(height: TK.line) }
    }

    private var statusText: some View {
        let st = model.status
        let backupOK = st?.backupLinked ?? false
        // 2.1: the backup's own Live must answer too, or a cue reaches only one Live.
        let backupLive = backupOK && st?.backupLiveConnected == true
        let q = model.qlabOn ? model.qlabStatus : nil
        // QLab mode: both QLabs can GO (this Mac's and the backup's).
        let qlabOK = q.map { $0.state.canControl && ($0.backup?.state.canControl ?? false) } ?? true
        let liveOK = model.qlabOnly ? true : (st?.mainLiveConnected == true && backupLive)
        let allOK = liveOK && qlabOK && (!model.qlabOnly || backupOK)
        let connected = model.isConnected
        let line: String = {
            guard connected else { return L.s("Main Mac: no answer", "メイン切断中") }
            guard backupOK else { return L.s("Backup not linked", "バックアップ未接続") }
            if let q {
                let mine = q.state.canControl ? "QLab ✓" : L.s("QLab ✗ not connected", "QLab ✗ 未接続")
                let theirs = q.backup?.state.canControl == true ? "QLab ✓" : L.s("QLab ✗", "QLab ✗")
                return L.s("Main ", "メイン ") + mine + " · " + L.s("Backup ", "バックアップ ") + theirs
                    + (st?.latencyMs.map { " · \(Int($0.rounded())) ms" } ?? "")
            }
            let live = backupLive ? L.s("Live ✓", "Live ✓") : L.s("Live ✗ no answer", "Live ✗ 応答なし")
            return L.s("Backup ✓", "バックアップ ✓") + " · " + live + (backupLive ? (st?.latencyMs.map { " · \(Int($0.rounded())) ms" } ?? "") : "")
        }()
        // A1: three lamps (decoration: VoiceOver reads the name and the line below, as before).
        let mainLamp = !connected ? TK.red : allOK ? TK.accent : TK.yellow
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 12) {
                // All three when they fit; otherwise the MAIN lamp only (the line below says the rest).
                if compact {
                    lamp("MAIN", mainLamp, on: true)
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) {
                            lamp("MAIN", mainLamp, on: true)
                            lamp("BACKUP", backupOK ? TK.accent : TK.yellow, on: connected)
                            if !model.qlabOnly { lamp("LIVE", liveOK ? TK.accent : TK.yellow, on: connected) }
                            if model.qlabOn { lamp("QLAB", qlabOK ? TK.accent : TK.yellow, on: connected) }
                        }
                        lamp("MAIN", mainLamp, on: true)
                    }
                }
                watchMark
            }
            HStack(spacing: 6) {
                Text((st?.mainName ?? "TwinKeys") + (model.trialMode ? L.s(" · Sample", " · サンプル") : ""))
                    .font(TK.mono(.caption)).foregroundStyle(TK.read).lineLimit(1)
                Text(line).font(.caption).foregroundStyle(!connected ? TK.red : allOK ? TK.dim : TK.yellow).lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: L.s("Connection settings", "接続の設定")) { openConnection() }
    }

    private func lamp(_ name: String, _ color: Color, on: Bool) -> some View {
        HStack(spacing: 5) {
            LED(color: color, on: on, size: 7)
            Text(name).font(TK.mono(.caption)).tracking(1.5).foregroundStyle(on ? TK.read : TK.dim).lineLimit(1)
        }
        .accessibilityHidden(true)
    }

    /// Connection display: the Apple Watch next to the Mac's name (green: reachable, yellow: not
    /// reachable). Not shown without a watch with TwinKeys. Tap: Settings > Connection.
    @ViewBuilder private var watchMark: some View {
        let level = model.watch?.level ?? .absent
        if level != .absent {
            Image(systemName: "applewatch")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(level == .reachable ? TK.accent : TK.yellow)
                .frame(width: 26, height: 22)
                .contentShape(Rectangle())
                .onTapGesture { openConnection() }
                .accessibilityLabel(level == .reachable ? L.s("Apple Watch connected", "Apple Watch つながっています")
                                                        : L.s("Apple Watch not reachable", "Apple Watch 届きません"))
        }
    }

    private var transport: some View {
        HStack(spacing: 8) {
            Button { model.run(.play) } label: {
                let on = model.live.song.playing
                Image(systemName: "play.fill").font(.title3).foregroundStyle(on ? TK.accent : TK.read)
                    .shadow(color: on ? TK.accent.opacity(0.6) : .clear, radius: 4)
                    .frame(width: 54, height: 40)
                    .tkPanel(radius: 8, fill: on ? TK.keyTop : TK.panel, stroke: on ? TK.accent : TK.stroke)
            }
            .accessibilityLabel(L.s("Play", "再生"))
            // Stop needs a long press (a touch by accident does not stop the show).
            Image(systemName: "stop.fill").font(.title3).foregroundStyle(TK.read)
                .frame(width: 54, height: 40)
                .tkPanel(radius: 8)
                .onLongPressGesture(minimumDuration: 0.5) { model.run(.stop) }
                .accessibilityLabel(L.s("Stop (long press)", "停止（長押し）"))
                .accessibilityAddTraits(.isButton)
                // No one-tap accessibility action: with VoiceOver, double-tap and hold (same safety as the touch).
                .accessibilityHint(L.s("Double-tap and hold to stop", "ダブルタップして長押しで停止"))
            DisplayWindow(title: "TEMPO") {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(String(format: "%.2f", model.live.song.tempo)).font(TK.mono(.headline)).monospacedDigit().foregroundStyle(TK.read)
                    Text("BPM").font(.caption2).foregroundStyle(TK.dim)
                }
                .lineLimit(1)
                .fixedSize()  // never truncate the readout: the window grows to fit it
            }
            DisplayWindow(title: "POSITION") {
                Text(model.live.song.beat).font(TK.mono(.headline)).monospacedDigit().foregroundStyle(TK.read).lineLimit(1)
                    .fixedSize()
            }
        }
    }

    private var lockButton: some View {
        Image(systemName: model.locked ? "lock.fill" : "lock.open")
            .font(.title3)
            .frame(width: 44, height: 44)
            .tkPanel(radius: 8, fill: model.locked ? TK.keyTop : TK.panel, stroke: model.locked ? TK.accent : TK.stroke)
            .foregroundStyle(model.locked ? TK.accent : TK.dim)
            // Locking is a tap; unlocking needs a 1 s press.
            .onTapGesture { if !model.locked { model.locked = true } }
            .onLongPressGesture(minimumDuration: 1) { model.locked = false }
            .accessibilityLabel(model.locked ? L.s("Show lock on (hold to unlock)", "本番ロック中（長押しで解除）") : L.s("Show lock off", "本番ロック オフ"))
            .accessibilityAddTraits(.isButton)
            // Locking is one action; unlocking needs the 1 s hold (VoiceOver: double-tap and hold).
            .accessibilityAction { if !model.locked { model.locked = true } }
    }
}

/// Why the last command did not run (shown for 5 s under the top bar).
struct ResultBanner: View {
    let error: String
    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.footnote.weight(.semibold)).foregroundStyle(TK.yellow)
            .frame(maxWidth: .infinity, minHeight: 30).padding(.horizontal, 12)
            .background(TK.yellowGround)
            .overlay(alignment: .bottom) { TK.yellow.opacity(0.6).frame(height: TK.line) }
            .accessibilityAddTraits(.updatesFrequently)
    }
    private var text: String {
        switch error {
        case "structure_changed": return L.s("Live's tracks or scenes changed, so it was not sent. Tap again.",
                                             "Live のトラックやシーンが変わったので、送りませんでした。もう一度押してください。")
        case "locked": return L.s("Show lock is on.", "本番ロック中です。")
        case "not_sent": return L.s("Not sent: the Mac is not answering.", "送っていません。Mac が応答していません。")
        case "not_confirmed": return L.s("Sent, but the Mac is not answering. Check the sound.", "送りましたが、Mac が応答していません。音を確かめてください。")
        // QLab mode (docs/design-qlab.md 10).
        case "qlab_next_changed": return L.s("QLab's next cue changed, so GO was not sent. Check it and press again.",
                                             "QLab の次のキューが変わりました。確かめてから、もう一度押してください。")
        case "qlab_notConnected": return L.s("Not sent: the main Mac's QLab is not connected (nothing went to the backup either).",
                                             "メインの QLab につながっていません（バックアップにも送っていません）。")
        case "qlab_denied": return L.s("QLab can show but not GO: add “control” in QLab's OSC Access.", "QLab の権限が「見る」だけです。OSC Access で「control」を付けてください。")
        case "qlab_badPasscode": return L.s("The main Mac's QLab passcode is wrong.", "メインの Mac の QLab のパスコードが違います。")
        case "qlab_noAnswer": return L.s("The main Mac's QLab did not answer.", "メインの QLab から返事がありません。")
        case "qlab_noSuchCue": return L.s("The main Mac's QLab has no such cue.", "メインの QLab にそのキューがありません。")
        case "qlab_no_number": return L.s("That cue has no number: use Back / Next.", "番号のないキューです。前へ・次へで動かしてください。")
        case "qlab_off": return L.s("The Mac does not drive QLab.", "Mac は QLab を動かす設定ではありません。")
        case "old_mac_qlab": return L.s("That Mac's TwinKeys cannot drive QLab: update it.", "その Mac の TwinKeys は QLab を動かせません。新しくしてください。")
        case "qlab_backup_corrected": return L.s("Backup: its playhead differed, it played the same cue (corrected).", "バックアップの再生位置が違ったので、同じキューで GO しました（直しました）。")
        case "qlab_backup_missing": return L.s("Ran on the main Mac; no answer from the backup Mac.", "メインでは動きましたが、バックアップから返事がありません。")
        case "qlab_backup_noSuchCue": return L.s("Ran on the main Mac; the backup has no such cue (nothing played there).", "メインでは動きました。バックアップにそのキューがありません（鳴らしていません）。")
        case "qlab_backup_notConnected": return L.s("Ran on the main Mac; the backup's QLab is not connected.", "メインでは動きました。バックアップの QLab につながっていません。")
        case "qlab_backup_noAnswer": return L.s("Ran on the main Mac; the backup's QLab did not answer.", "メインでは動きました。バックアップの QLab から返事がありません。")
        case "qlab_backup_denied", "qlab_backup_badPasscode":
            return L.s("Ran on the main Mac; the backup's QLab refused it (passcode or permissions).", "メインでは動きました。バックアップの QLab が受け付けません（パスコードか権限）。")
        case "old_mac": return L.s("That Mac runs an older TwinKeys: make it the main on the Mac itself.",
                                   "その Mac の TwinKeys が古いため、Mac で「この Mac をメインにする」を押してください。")
        case "late": return L.s("Live ran it after all (late). Do not tap again.", "Live で遅れて動きました。押し直さないでください。")
        case "backup_failedLive": return L.s("Ran on the main Mac, but the backup's Live refused it.", "メインでは動きましたが、バックアップの Live では動きませんでした。")
        case "backup_noLive": return L.s("Ran on the main Mac; the backup's Live did not answer.", "メインでは動きましたが、バックアップの Live から返事がありません。")
        case "backup_missing": return L.s("Ran on the main Mac; no answer from the backup Mac.", "メインでは動きましたが、バックアップの Mac から返事がありません。")
        // Live may still have run it late: check Live's screen before tapping again (no double launch).
        case "no_answer": return L.s("No answer from Live. Check Live before tapping again.",
                                     "Live から返事がありません。Live の画面で動いたか確かめてから押し直してください。")
        default: return L.s("Live did not run it (\(error)).", "Live で実行できませんでした（\(error)）。")
        }
    }
}

/// 2.1: the backup's Live set differs from the main's. Stays under the top bar; tap for the rows.
struct SetDiffBanner: View {
    let diff: SetDiff
    @State private var showing = false
    var body: some View {
        Button { showing = true } label: {
            HStack {
                Label(L.s("Backup's set differs: tracks \(diff.mainTracks) / \(diff.backupTracks) · scenes \(diff.mainScenes) / \(diff.backupScenes) · \(diff.differences) name(s)",
                          "バックアップのセットが違います：トラック \(diff.mainTracks) / \(diff.backupTracks) ・ シーン \(diff.mainScenes) / \(diff.backupScenes) ・ 名前の違い \(diff.differences) か所"),
                      systemImage: "exclamationmark.triangle.fill")
                    .lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 8)
                Text(L.s("Details ›", "詳しく ›"))
            }
            .font(.footnote.weight(.bold))
            .foregroundStyle(TK.yellow)
            .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 34)
            .background(TK.yellowGround)
            .overlay(alignment: .bottom) { TK.yellow.opacity(0.6).frame(height: TK.line) }
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showing) { SetDiffSheet(diff: diff) }
    }
}

struct SetDiffSheet: View {
    let diff: SetDiff
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section {
                    row(L.s("Tracks", "トラックの数"), "\(diff.mainTracks)", "\(diff.backupTracks)")
                    row(L.s("Scenes", "シーンの数"), "\(diff.mainScenes)", "\(diff.backupScenes)")
                } header: { header }
                Section {
                    ForEach(Array(diff.rows.enumerated()), id: \.offset) { _, r in
                        row(r.kind == "track" ? L.s("Track \(r.index + 1)", "トラック \(r.index + 1) の名前") : L.s("Scene \(r.index + 1)", "シーン \(r.index + 1) の名前"),
                            r.main ?? L.s("(none)", "（なし）"), r.backup ?? L.s("(none)", "（なし）"))
                    }
                } footer: {
                    Text((diff.complete ? "" : L.s("Still receiving the backup's names. ", "バックアップの名前を受け取り中です。"))
                         + L.s("Open the same set file on both Macs to clear this. Nothing is changed automatically during a show.",
                               "セットのファイルを2台で同じにすると消えます。本番中は確かめるだけで、自動で直すことはしません。"))
                }
            }
            .scrollContentBackground(.hidden)
            .background(TK.bg)
            .navigationTitle(L.s("Main and backup sets", "メインとバックアップの Live のセット"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L.s("Done", "閉じる")) { dismiss() } } }
        }
    }
    private var header: some View {
        HStack {
            Text(L.s("Item", "項目")).frame(maxWidth: .infinity, alignment: .leading)
            Text(L.s("Main", "メイン")).frame(maxWidth: .infinity, alignment: .leading)
            Text(L.s("Backup", "バックアップ")).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    private func row(_ item: String, _ main: String, _ backup: String) -> some View {
        HStack {
            Text(item).frame(maxWidth: .infinity, alignment: .leading)
            Text(main).bold().frame(maxWidth: .infinity, alignment: .leading)
            Text(backup).bold().foregroundStyle(main == backup ? TK.read : TK.yellow).frame(maxWidth: .infinity, alignment: .leading)
        }
        .lineLimit(2).font(.subheadline)
        .listRowBackground(TK.panel)
    }
}

/// 2.3: the main Mac stopped answering. After 3 s, offer switching to the backup Mac.
struct MainLostBanner: View {
    @EnvironmentObject var model: RemoteModel
    @State private var confirming = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let secs = model.lostAt.map { Int(ctx.date.timeIntervalSince($0)) } ?? 0
            if secs >= 3 {
                HStack(spacing: 10) {
                    LED(color: TK.red, size: 7)
                    Text(L.s("The main Mac is not answering (\(secs) s)", "メインの Mac が応答しません（\(secs) 秒）"))
                        .font(.subheadline.weight(.heavy)).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 8)
                    if model.backupMac != nil, model.canSwitchToBackup {
                        Button { confirming = true } label: {
                            Text(L.s("Switch to the backup", "バックアップに切り替える")).font(.subheadline.bold())
                                .foregroundStyle(.white).padding(.horizontal, 14).frame(minHeight: 34)
                                .background(RoundedRectangle(cornerRadius: 8).fill(TK.redFill))
                        }
                        .buttonStyle(.plain)
                    } else if model.backupMac != nil {
                        // TwinKeys 2.1 on the Macs: switching is done on the backup Mac itself.
                        Text(L.s("Switch on the backup Mac", "バックアップの Mac で切り替えてください")).font(.caption.bold())
                    } else {
                        Text(L.s("Backup Mac not found", "バックアップの Mac が見つかりません")).font(.caption.bold())
                    }
                }
                .foregroundStyle(TK.redSoft)
                .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 42)
                .background(TK.redGround)
                .overlay(alignment: .bottom) { TK.red.frame(height: TK.line) }
            }
        }
        .sheet(isPresented: $confirming) { SwitchConfirmSheet().presentationDetents([.medium]) }
    }
}

/// Confirm with a 1 s hold (a stray tap must not move the show to the other Mac).
struct SwitchConfirmSheet: View {
    @EnvironmentObject var model: RemoteModel
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let name = model.backupMacName ?? L.s("the backup Mac", "バックアップの Mac")
        VStack(spacing: 14) {
            Text(L.s("Switch to the backup?", "バックアップに切り替えますか？")).font(.title3.bold())
            Text(L.s("\(name) becomes the main.", "\(name) がメインになります。")).foregroundStyle(TK.dim)
            VStack(alignment: .leading, spacing: 4) {
                Text(L.s("· The iPhone connects to \(name)", "・iPhone は \(name) につなぎ直します"))
                Text(L.s("· \(name)'s keyboard fires the cues", "・\(name) のキーボードでキューを出せるようになります"))
            }
            .font(.footnote).foregroundStyle(TK.dim)
            HStack(spacing: 12) {
                Button { dismiss() } label: {
                    Text(L.s("Cancel", "やめる")).font(.headline).foregroundStyle(TK.read).frame(maxWidth: .infinity, minHeight: 52)
                        .tkPanel(radius: 10)
                }
                .buttonStyle(.plain)
                VStack(spacing: 2) {
                    Text(L.s("Hold to switch", "長押しで切り替え")).font(.headline)
                    Text(L.s("1 s", "1 秒")).font(.caption.bold())
                }
                .foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 52)
                .background(RoundedRectangle(cornerRadius: 10).fill(TK.redFill))
                .onLongPressGesture(minimumDuration: 1) { model.switchToBackup(); dismiss() }
                .accessibilityAddTraits(.isButton)
                .accessibilityHint(L.s("Double-tap and hold to switch", "ダブルタップして長押しで切り替え"))
            }
        }
        .padding(20)
        .presentationBackground(TK.bg)
    }
}

/// 2.3: running on the backup Mac after switching.
struct SwitchedBanner: View {
    @EnvironmentObject var model: RemoteModel
    var body: some View {
        Text(L.s("Switched to the backup: \(model.status?.mainName ?? "this Mac") is the main. To go back, use Return to Main on the Mac.",
                 "バックアップに切り替え中：\(model.status?.mainName ?? "この Mac") がメインです。元に戻すときは Mac の画面で「メインに戻す」"))
            .font(.footnote.weight(.bold)).foregroundStyle(TK.blue)
            .lineLimit(2).minimumScaleFactor(0.8)
            .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
            .background(TK.blueGround)
            .overlay(alignment: .bottom) { TK.blue.opacity(0.6).frame(height: TK.line) }
    }
}
