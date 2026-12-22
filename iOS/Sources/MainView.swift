import SwiftUI
import TwinKeysCore

enum Pane: String, CaseIterable, Identifiable {
    case go, session, mixer, list, cues, settings
    var id: String { rawValue }
    var title: String {
        switch self {
        case .list: return L.s("List", "一覧")
        case .session: return L.s("Session", "セッション")
        case .mixer: return L.s("Mixer", "ミキサー")
        case .cues: return L.s("Keys", "キー")
        case .go: return "GO"
        case .settings: return L.s("Settings", "設定")
        }
    }
}

/// Main screen (docs/design-review-2026-12.md). The layout follows the space available (see `LayoutClass`):
/// an iPhone shows one pane at a time; an iPad shows the script, GO, the keys and the mixer together.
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

    private struct Tab: Identifiable {
        var pane: Pane
        var title: String
        var id: Pane { pane }
    }

    /// The panes for what the Mac drives (docs/design-qlab.md 4.2): QLab only hides Session and Mixer behind
    /// the cue list; both adds the list. On an iPad the panes of the show are one tab, "Show".
    private func tabs(_ lc: LayoutClass) -> [Tab] {
        func t(_ p: Pane) -> Tab { Tab(pane: p, title: p.title) }
        switch lc {
        case .narrowPortrait, .narrowLandscape:
            if model.qlabOnly { return [t(.go), t(.list), t(.cues), t(.settings)] }
            if model.qlabOn { return [t(.go), t(.session), t(.mixer), t(.list), t(.cues), t(.settings)] }
            return [t(.go), t(.session), t(.mixer), t(.cues), t(.settings)]
        case .medium, .wide:
            var all = [Tab(pane: .go, title: L.s("Show", "本番"))]
            if !model.qlabOnly { all.append(t(.mixer)) }
            if model.qlabOn && !model.qlabOnly { all.append(t(.list)) }
            if lc == .medium { all.append(t(.cues)) }
            return all + [t(.settings)]
        }
    }

    var body: some View {
        GeometryReader { geo in
            let lc = LayoutClass.of(geo.size)
            let tabs = tabs(lc)
            // A pane this layout or mode does not have gives way to the first one.
            let shown = tabs.contains { $0.pane == pane } ? pane : .go
            VStack(spacing: 0) {
                TopBar(layout: lc, openConnection: openConnection)
                if model.wasConnected, !model.isConnected || model.lostAt != nil { MainLostBanner(low: lc == .narrowLandscape) }
                if model.switchedToBackup && model.isConnected { SwitchedBanner() }
                if model.isConnected, let d = model.status?.setDiff { SetDiffBanner(diff: d) }
                if let r = model.lastResult { ResultBanner(error: r) }
                if lc == .narrowLandscape {
                    HStack(spacing: 0) {
                        content(shown, lc).frame(maxWidth: .infinity, maxHeight: .infinity)
                        rail(tabs, shown)
                    }
                } else {
                    content(shown, lc).frame(maxWidth: .infinity, maxHeight: .infinity)
                    tabBar(tabs, shown)
                }
            }
        }
        .background(TK.ground.ignoresSafeArea())
        // Switching samples in Settings shows the other sample's first screen.
        .onChange(of: model.trialTarget) { _, _ in
            if model.trialMode { pane = .go }
        }
    }

    @ViewBuilder private func content(_ p: Pane, _ lc: LayoutClass) -> some View {
        switch p {
        case .go:
            if lc == .wide || lc == .medium { ShowBoard() } else { GoView() }
        case .session: SessionView(style: lc == .narrowPortrait ? .list : .grid)
        case .mixer: MixerView(sideModes: lc == .narrowLandscape)
        case .list: QLabCueListView()
        case .cues: CuesView()
        case .settings: SettingsPane(showConnection: $showConnection).frame(maxWidth: 700)
        }
    }

    /// Settings, at "Connection".
    private func openConnection() {
        pane = .settings
        showConnection = true
    }

    /// Words only, with a line over the one shown.
    private func tabBar(_ tabs: [Tab], _ shown: Pane) -> some View {
        HStack(spacing: 0) {
            ForEach(tabs) { t in
                Button { pane = t.pane } label: {
                    Text(t.title).font(.subheadline.weight(shown == t.pane ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(shown == t.pane ? TK.text : TK.sub)
                        .padding(.horizontal, 4)
                        .frame(maxWidth: 150, minHeight: 50)
                        .overlay(alignment: .top) { if shown == t.pane { Capsule().fill(TK.text).frame(width: 30, height: 3) } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(shown == t.pane ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) { TK.line.frame(height: TK.hairline).allowsHitTesting(false) }
    }

    /// Sideways iPhone: the pane switcher on the right edge, where the right thumb is. The buttons share the
    /// height (a warning under the top bar takes some of it).
    private func rail(_ tabs: [Tab], _ shown: Pane) -> some View {
        VStack(spacing: 0) {
            ForEach(tabs) { t in
                Button { pane = t.pane } label: {
                    Text(t.title).font(.footnote.weight(shown == t.pane ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(shown == t.pane ? TK.text : TK.sub)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: 30, maxHeight: 64)
                        .overlay(alignment: .leading) { if shown == t.pane { Capsule().fill(TK.text).frame(width: 3, height: 26) } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(shown == t.pane ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .frame(width: 84)
        .overlay(alignment: .leading) { TK.line.frame(width: TK.hairline).allowsHitTesting(false) }
    }
}

/// The iPad's show screen. Sideways (the main way to use it): the scenes and their clips, or QLab's cue
/// list, with the cue keys under them, and GO with the mixer at the right. Upright: GO and the mixer below.
struct ShowBoard: View {
    @EnvironmentObject var model: RemoteModel

    var body: some View {
        GeometryReader { geo in
            if geo.size.width > geo.size.height {
                HStack(spacing: 0) {
                    VStack(spacing: 0) {
                        script
                        if !(model.status?.cueKeys ?? []).isEmpty {
                            TK.line.frame(height: TK.hairline)
                            keys(columns: geo.size.width >= 1000 ? 8 : 4)
                        }
                    }
                    TK.line.frame(width: TK.hairline)
                    VStack(spacing: 12) {
                        ShowGoKey().frame(height: geo.size.height * (model.qlabOnly || geo.size.height < 600 ? 0.5 : 0.32))
                        GoStepRow(withStop: model.qlabOn, height: 54)
                        LinkLine().frame(maxWidth: .infinity, alignment: .leading)
                        if model.qlabOnly {
                            QLabSideNotes()
                            Spacer(minLength: 0)
                        } else {
                            MixerView(compact: true)
                        }
                    }
                    .padding(14)
                    .frame(width: min(480, geo.size.width * 0.35))
                }
            } else {
                VStack(spacing: 12) {
                    script.frame(height: geo.size.height * 0.56)
                    TK.line.frame(height: TK.hairline)
                    HStack(alignment: .top, spacing: 14) {
                        VStack(spacing: 12) {
                            ShowGoKey()
                            GoStepRow(withStop: model.qlabOn, height: 54)
                            LinkLine().frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if model.qlabOnly {
                            QLabSideNotes().frame(width: geo.size.width * 0.38)
                        } else {
                            MixerView(compact: true)
                        }
                    }
                    .padding(.horizontal, 14)
                    LastCueLine().padding(.horizontal, 20).padding(.bottom, 10)
                }
            }
        }
    }

    @ViewBuilder private var script: some View {
        if model.qlabOnly { QLabCueListView() } else { SessionView(style: .bigGrid) }
    }

    /// One row of keys; more keys scroll.
    private func keys(columns: Int) -> some View {
        let n = model.status?.cueKeys.count ?? 0
        return ScrollView {
            CueKeyGrid(columns: min(columns, max(1, n)), small: true).padding(12)
        }
        .frame(height: n > columns ? 144 : 80)
    }
}

// MARK: - Top bar

/// Always on top: do both Macs answer, play / stop, the show lock and All Notes Off (PANIC with QLab).
struct TopBar: View {
    @EnvironmentObject var model: RemoteModel
    var layout: LayoutClass
    /// Opens Settings at "Connection" (the Apple Watch mark).
    var openConnection: () -> Void = {}

    var body: some View {
        HStack(spacing: 10) {
            states
            if layout != .narrowPortrait {
                // What does not fit is left out, tempo first; play and stop stay.
                ViewThatFits(in: .horizontal) {
                    middle(stopAll: true, detail: true)
                    middle(stopAll: false, detail: true)
                    middle(stopAll: false, detail: false)
                }
                .padding(.leading, 8)
            }
            Spacer(minLength: 0)
            lockButton
            if model.qlabOn { QLabPanicButton() } else { notesOff }
        }
        .padding(.horizontal, layout == .narrowPortrait ? 14 : 20).padding(.vertical, 7)
        .overlay(alignment: .bottom) { TK.line.frame(height: TK.hairline) }
    }

    @ViewBuilder private func middle(stopAll: Bool, detail: Bool) -> some View {
        if model.qlabOnly {
            if detail { QLabWorkspaceText() } else { Color.clear.frame(width: 0, height: 0) }
        } else {
            HStack(spacing: 8) {
                PlayKey()
                HoldKey(title: L.s("Stop", "停止"), minHeight: 44) { model.run(.stop) }.fixedSize(horizontal: true, vertical: false)
                if stopAll && (layout == .wide || layout == .medium) {
                    HoldKey(title: L.s("Stop all clips", "全クリップ停止"), minHeight: 44) { model.run(.stopAll) }.fixedSize(horizontal: true, vertical: false)
                }
                if detail { TempoText(alignment: .leading).padding(.leading, 6) }
            }
        }
    }

    private var states: some View {
        let both = BothMacs(model)
        let answers = model.isConnected && model.lostAt == nil
        // While the main is silent, the backup is only known to be on the network.
        let backupSpoken = answers ? nil : both.backup ? L.s("found on the network", "見つかっています") : L.s("not found", "見つかりません")
        let main = MacState(name: L.s("Main", "メイン"), ok: both.main)
        let backup = MacState(name: L.s("Backup", "バックアップ"), ok: both.backup, spoken: backupSpoken)
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 10) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) { main; backup }
                    VStack(alignment: .leading, spacing: 2) { main; backup }
                    VStack(alignment: .leading, spacing: 2) { main; backup }.minimumScaleFactor(0.6)
                }
                watchMark
            }
            if model.trialMode { Text(L.s("Sample", "サンプル")).font(.caption).foregroundStyle(TK.sub) }
        }
        .layoutPriority(1)
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: L.s("Connection settings", "接続の設定")) { openConnection() }
    }

    /// The Apple Watch, when one with TwinKeys exists. On an upright iPhone only while it is out of reach
    /// (there is little room). Tap: Settings > Connection.
    @ViewBuilder private var watchMark: some View {
        let level = model.watch?.level ?? .absent
        if level != .absent, level != .reachable || layout != .narrowPortrait {
            Image(systemName: level == .reachable ? "applewatch" : "applewatch.slash")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(level == .reachable ? TK.sub : TK.warn)
                .frame(width: 28, height: 44)
                .contentShape(Rectangle())
                .onTapGesture { openConnection() }
                .accessibilityLabel(level == .reachable ? L.s("Apple Watch connected", "Apple Watch つながっています")
                                                        : L.s("Apple Watch not reachable", "Apple Watch 届きません"))
        }
    }

    private var notesOff: some View {
        Button(action: model.allNotesOff) {
            Text(L.s("All Notes Off", "全ノートオフ")).font(.subheadline.weight(.bold)).lineLimit(2).minimumScaleFactor(0.7)
        }
        .buttonStyle(TKButtonStyle(kind: .stop))
        .accessibilityHint(L.s("Stops every note on both Macs", "2台の Mac の音をすべて止めます"))
    }

    private var lockButton: some View {
        Image(systemName: model.locked ? "lock.fill" : "lock.open")
            .font(.body.weight(.semibold))
            .foregroundStyle(model.locked ? TK.ground : TK.sub)
            .frame(width: 44, height: 44)
            .tkPanel(fill: model.locked ? TK.text : TK.face, stroke: model.locked ? TK.text : TK.line)
            // Locking is a tap; unlocking needs a 1 s press.
            .onTapGesture { if !model.locked { model.locked = true } }
            .onLongPressGesture(minimumDuration: 1) { model.locked = false }
            .accessibilityLabel(model.locked ? L.s("Show lock on (hold to unlock)", "本番ロック中（長押しで解除）") : L.s("Show lock off", "本番ロック オフ"))
            .accessibilityAddTraits(.isButton)
            // Locking is one action; unlocking needs the 1 s hold (VoiceOver: double-tap and hold).
            .accessibilityAction { if !model.locked { model.locked = true } }
    }
}

// MARK: - Bands under the top bar

/// Why the last command did not run (shown for 5 s under the top bar).
struct ResultBanner: View {
    let error: String
    var body: some View {
        Text(text)
            .font(.subheadline.weight(.semibold)).foregroundStyle(TK.warn)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 20).padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(TK.warnGround)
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

    /// Only what differs ("tracks 6 and 5, 2 names").
    private var what: String {
        var parts: [String] = []
        if diff.mainTracks != diff.backupTracks { parts.append(L.s("tracks \(diff.mainTracks) and \(diff.backupTracks)", "トラック \(diff.mainTracks) と \(diff.backupTracks)")) }
        if diff.mainScenes != diff.backupScenes { parts.append(L.s("scenes \(diff.mainScenes) and \(diff.backupScenes)", "シーン \(diff.mainScenes) と \(diff.backupScenes)")) }
        if diff.differences > 0 { parts.append(L.s("\(diff.differences) name(s)", "名前の違い \(diff.differences) か所")) }
        return parts.joined(separator: L.s(", ", "、"))
    }

    var body: some View {
        Button { showing = true } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(L.s("The backup's set is different", "バックアップのセットが違います")).font(.subheadline.weight(.semibold)).foregroundStyle(TK.warn)
                    if !what.isEmpty { Text(what).font(.footnote).foregroundStyle(TK.text) }
                }
                .lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 8)
                Text(L.s("Details", "詳しく")).font(.subheadline.weight(.semibold)).foregroundStyle(TK.text)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(TK.sub).accessibilityHidden(true)
            }
            .padding(.horizontal, 20).padding(.vertical, 4)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(TK.warnGround)
            .contentShape(Rectangle())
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
            .background(TK.ground)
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
            Text(backup).bold().foregroundStyle(main == backup ? TK.text : TK.warn).frame(maxWidth: .infinity, alignment: .leading)
        }
        .lineLimit(2).font(.subheadline)
        .listRowBackground(TK.face)
    }
}

/// 2.3: the main Mac stopped answering. After 3 s: one sentence and one button.
struct MainLostBanner: View {
    @EnvironmentObject var model: RemoteModel
    /// Little height (a sideways iPhone): the button stands beside the text.
    var low = false
    @State private var confirming = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let secs = model.lostAt.map { Int(ctx.date.timeIntervalSince($0)) } ?? 0
            if secs >= 3 {
                let row = low ? AnyLayout(HStackLayout(spacing: 16)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
                row {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L.s("The main Mac is not answering", "メインの Mac が応答しません"))
                            .font(.title3.weight(.bold)).foregroundStyle(TK.warn).lineLimit(1).minimumScaleFactor(0.7)
                        Text(L.s("For \(secs) s. ", "\(secs) 秒前から。") + next)
                            .font(.subheadline).foregroundStyle(TK.text).lineLimit(2).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if model.backupMac != nil, model.canSwitchToBackup {
                        Button { confirming = true } label: {
                            Text(L.s("Switch to the backup", "バックアップに切り替える")).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                                .frame(maxWidth: low ? 230 : .infinity)
                        }
                        .buttonStyle(TKButtonStyle(kind: .warn, radius: 14, minHeight: low ? 48 : 64))
                    }
                }
                .padding(.horizontal, 20).padding(.vertical, low ? 8 : 16)
                .background(TK.warnGround)
            }
        }
        .sheet(isPresented: $confirming) { SwitchConfirmSheet().presentationDetents([.medium, .large]) }
    }

    private var next: String {
        guard model.backupMac != nil else { return L.s("The backup Mac is not found either.", "バックアップの Mac も見つかりません。") }
        // TwinKeys 2.1 on the Macs: switching is done on the backup Mac itself.
        return model.canSwitchToBackup ? L.s("The backup Mac is there.", "バックアップの Mac は見つかっています。")
            : L.s("Switch on the backup Mac itself.", "バックアップの Mac の画面で切り替えてください。")
    }
}

/// Confirm with a 1 s hold (a stray tap must not move the show to the other Mac).
struct SwitchConfirmSheet: View {
    @EnvironmentObject var model: RemoteModel
    @Environment(\.dismiss) private var dismiss
    @State private var holding = false

    var body: some View {
        let name = model.backupMacName ?? L.s("the backup Mac", "バックアップの Mac")
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(L.s("Switch to the backup?", "バックアップに切り替えますか？")).font(.title3.weight(.bold)).foregroundStyle(TK.text)
                Text(L.s("\(name) becomes the main.", "\(name) がメインになります。")).foregroundStyle(TK.text)
                Text(L.s("This iPhone or iPad connects to it, and its keyboard fires the cues.",
                         "この iPhone・iPad もこの Mac につなぎ直し、その Mac のキーボードでキューを出せるようになります。"))
                    .font(.subheadline).foregroundStyle(TK.sub)
                Text(L.s("Hold 1 s to switch", "1秒長押しで切り替え")).font(.title3.weight(.bold)).foregroundStyle(TK.text)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, minHeight: 80)
                    .background(alignment: .leading) {
                        GeometryReader { g in
                            TK.warn.opacity(0.65).frame(width: holding ? g.size.width : 0)
                                .animation(holding ? .linear(duration: 1) : .easeOut(duration: 0.15), value: holding)
                        }
                    }
                    .background(TK.warn.opacity(0.3))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .contentShape(Rectangle())
                    .onLongPressGesture(minimumDuration: 1) { model.switchToBackup(); dismiss() } onPressingChanged: { holding = $0 }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint(L.s("Double-tap and hold to switch", "ダブルタップして長押しで切り替え"))
                    .padding(.top, 18)
                Button { dismiss() } label: {
                    Text(L.s("Cancel", "やめる")).font(.headline).foregroundStyle(TK.text).frame(maxWidth: .infinity, minHeight: 52).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(24)
        }
        .presentationBackground(TK.face)
        .presentationDragIndicator(.visible)
    }
}

/// 2.3: running on the backup Mac after switching.
struct SwitchedBanner: View {
    @EnvironmentObject var model: RemoteModel
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(L.s("Switched to the backup. \(model.status?.mainName ?? "This Mac") is the main.", "バックアップに切り替え中。\(model.status?.mainName ?? "この Mac") がメインです。"))
                .font(.subheadline.weight(.semibold)).foregroundStyle(TK.text)
            Text(L.s("To go back, use Return to Main on the Mac.", "元に戻すときは、Mac の画面で「メインに戻す」を押します。"))
                .font(.footnote).foregroundStyle(TK.sub)
        }
        .lineLimit(2).minimumScaleFactor(0.8)
        .padding(.horizontal, 20).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(TK.face)
        .accessibilityElement(children: .combine)
    }
}
