import SwiftUI
import TwinKeysCore

// MARK: - Mixer

/// The whole column is the fader: drag anywhere in it. The dashed line is 0 dB. `compact`: beside the
/// script on an iPad, volumes only.
/// Volume, Pan, Send A and Send B are shown on the same faders (one at a time).
struct MixerView: View {
    @EnvironmentObject var model: RemoteModel
    var compact = false
    /// Landscape iPhone: the Volume / Pan / Send A / Send B buttons stand at the right of the faders.
    var sideModes = false
    enum Mode: String, CaseIterable {
        case volume, pan, sendA, sendB
        var title: String {
            switch self {
            case .volume: return L.s("Volume", "音量")
            case .pan: return L.s("Pan", "パン")
            case .sendA: return L.s("Send A", "センド A")
            case .sendB: return L.s("Send B", "センド B")
            }
        }
        /// Index in `LiveTrack.sends` (Live's first two sends), nil for volume and pan.
        var send: Int? {
            switch self {
            case .sendA: return 0
            case .sendB: return 1
            case .volume, .pan: return nil
            }
        }
    }
    @State private var mode: Mode = .volume
    /// Fader position when the current drag started (per track), and the mode it started in.
    @State private var dragStart: [Int: (mode: Mode, value: Double, at: CGPoint)] = [:]

    /// Volume and Pan always; a send only when some track has it (the set has that many return tracks).
    private var modes: [Mode] {
        Mode.allCases.filter { m in
            guard let k = m.send else { return true }
            return model.live.tracks.contains { $0.sends.count > k }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !sideModes && !compact { modePicker }
            if model.mixerLocked {
                Label(L.s("Show lock: the mixer cannot be changed", "本番ロック中はミキサーを変えられません"), systemImage: "lock.fill")
                    .font(.caption).foregroundStyle(TK.sub)
            }
            GeometryReader { g in
                // The master stays at the right; the tracks scroll beside it when they do not fit.
                let n = CGFloat(model.live.tracks.count + 1)
                let side: CGFloat = sideModes ? 98 : 0
                let w = min(110, max(compact ? 46 : 70, (g.size.width - side - (n - 1) * 6) / n))
                HStack(alignment: .top, spacing: 6) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 6) {
                            ForEach(model.live.tracks) { t in strip(t.index, t.name, t.color, t.volume, t.pan, t.sends, t.mute, t.solo, model.live.meters[t.index], width: w) }
                        }
                        .frame(height: g.size.height)
                    }
                    strip(-1, L.s("Master", "マスター"), "#A3A8B0", model.live.master.volume, model.live.master.pan, [], false, false, model.live.masterMeter, width: w)
                        .frame(height: g.size.height)
                    if sideModes {
                        VStack(spacing: 8) { ForEach(modes, id: \.self) { modeButton($0, height: 48) } }.frame(width: 92)
                    }
                }
            }
        }
        .padding(compact ? 0 : 12)
        // The send went away (its return track was deleted in Live): show the volume again.
        .onChange(of: modes) { _, now in if !now.contains(mode) { mode = .volume } }
    }

    private var modePicker: some View {
        HStack(spacing: 6) { ForEach(modes, id: \.self) { modeButton($0, height: 44) } }
    }

    private func modeButton(_ m: Mode, height: CGFloat) -> some View {
        Button { mode = m } label: {
            Text(m.title).font(.subheadline.weight(mode == m ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity)
        }
        .buttonStyle(TKButtonStyle(kind: mode == m ? .on : .plain, minHeight: height, padding: 6))
        .accessibilityAddTraits(mode == m ? .isSelected : [])
    }

    /// Live's volume knob position (0.85 is 0 dB). Shown as "0 dB" there, otherwise as a percentage
    /// of the knob (the exact dB curve stays in Live).
    private func dB(_ v: Double) -> String {
        guard v > 0.001 else { return "-∞" }
        if abs(v - RemoteModel.zeroDB) < 0.005 { return "0 dB" }
        return "\(Int((v * 100).rounded()))%"
    }

    /// Where the fader stands (0...1) in the current mode, or nil when the strip has no such send
    /// (the master, or a track without it).
    private func position(_ vol: Double, _ pan: Double, _ sends: [Double]) -> Double? {
        switch mode {
        case .volume: return vol
        case .pan: return (pan + 1) / 2
        case .sendA, .sendB:
            guard let k = mode.send, k < sends.count else { return nil }
            return sends[k]
        }
    }

    /// The number above a fader. A send is shown as a percentage of its knob, like the volume.
    private func valueText(_ vol: Double, _ pan: Double, _ sends: [Double]) -> String {
        switch mode {
        case .volume: return dB(vol)
        case .pan: return String(format: "%+.0f", pan * 50)
        case .sendA, .sendB:
            guard let v = position(vol, pan, sends) else { return "–" }
            return v > 0.001 ? "\(Int((v * 100).rounded()))%" : "-∞"
        }
    }

    /// Sets the control the faders show now; `v` is the fader position 0...1.
    private func setFader(_ i: Int, _ v: Double, sends: [Double]) {
        switch mode {
        case .volume: model.run(.setVolume(track: i, value: v))
        case .pan: model.run(.setPan(track: i, value: v * 2 - 1))
        case .sendA, .sendB:
            guard let k = mode.send, i >= 0, k < sends.count else { return }
            model.run(.setSend(track: i, send: k, value: v))
        }
    }

    private func strip(_ i: Int, _ name: String, _ color: String, _ vol: Double, _ pan: Double, _ sends: [Double], _ mute: Bool, _ solo: Bool, _ meter: [Double]?, width: CGFloat) -> some View {
        VStack(spacing: 6) {
            Text(valueText(vol, pan, sends)).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(TK.text)
                .lineLimit(1).minimumScaleFactor(0.7)
            GeometryReader { g in
                let h = g.size.height
                let value = position(vol, pan, sends)
                // A console fader and, at its right, the level.
                ZStack(alignment: .bottom) {
                    HStack(alignment: .bottom, spacing: 4) {
                        ZStack(alignment: .bottom) {
                            Capsule().fill(TK.ground).frame(width: 5)
                            faderCap.frame(maxWidth: 34).frame(height: Self.capHeight)
                                .offset(y: -(h - Self.capHeight) * min(1, max(0, value ?? 0)))
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        ZStack(alignment: .bottom) {
                            Rectangle().fill(TK.ground)
                            Rectangle().fill(TK.sub).frame(height: h * min(1, max(0, meter?.max() ?? 0)))
                        }
                        .frame(width: 7)
                    }
                    if mode == .volume {
                        Rectangle().stroke(style: StrokeStyle(lineWidth: 1, dash: [3, 3])).foregroundStyle(TK.faint)
                            .frame(height: 1).offset(y: -((h - Self.capHeight) * RemoteModel.zeroDB + Self.capHeight / 2))
                    }
                }
                .contentShape(Rectangle())
                // Moves from where the fader is (never jumps to the finger), and only for an upward or
                // downward drag, so a sideways swipe to scroll the mixer does not touch any fader.
                .gesture(DragGesture(minimumDistance: 6).onChanged { d in
                    // A drag the system cut off (Notification Center...) never ends: a new touch point is a new drag.
                    if dragStart[i]?.at != d.startLocation {
                        dragStart[i] = nil
                        guard let value, abs(d.translation.height) > abs(d.translation.width) else { return }
                        dragStart[i] = (mode: mode, value: value, at: d.startLocation)
                    }
                    // A drag that began in another mode does nothing more (it must not jump this control).
                    guard let start = dragStart[i], start.mode == mode else { return }
                    setFader(i, min(1, max(0, start.value - d.translation.height / h)), sends: sends)
                }.onEnded { _ in dragStart[i] = nil })
                .opacity(model.mixerLocked || value == nil ? 0.5 : 1)
            }
            .frame(minHeight: 120)
            // The master has none, but its fader is as long as the others (their 0 dB lines meet).
            // One above the other in a narrow strip, so that a finger still finds them.
            let pair = width < 70 ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
            pair {
                toggle("M", mute, warns: true, L.s("Mute \(name)", "\(name) をミュート")) { model.run(.setMute(track: i, on: !mute)) }
                toggle("S", solo, warns: false, L.s("Solo \(name)", "\(name) をソロ")) { model.run(.setSolo(track: i, on: !solo)) }
            }
            .opacity(i >= 0 ? 1 : 0).allowsHitTesting(i >= 0).accessibilityHidden(i < 0)
            Capsule().fill(Color(hex: color)).frame(height: 3)
            Text(name).font(.caption.weight(.semibold)).foregroundStyle(TK.text).lineLimit(1).minimumScaleFactor(0.6)
        }
        .padding(5)
        .frame(width: width)
        .background(RoundedRectangle(cornerRadius: 8).fill(TK.face))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name) \(mode.title) \(valueText(vol, pan, sends))")
        .accessibilityAdjustableAction { dir in
            let step = dir == .increment ? 0.02 : -0.02
            switch mode {
            case .pan:
                model.run(.setPan(track: i, value: min(1, max(-1, pan + step * 2))))
            case .volume:
                // Above the 0 dB cap already (set on the Mac): "up" must not pull the fader down to the cap.
                if step > 0, model.capAtZeroDB, vol >= RemoteModel.zeroDB { return }
                model.run(.setVolume(track: i, value: min(1, max(0, vol + step))))
            case .sendA, .sendB:
                guard let v = position(vol, pan, sends) else { return }
                setFader(i, min(1, max(0, v + step)), sends: sends)
            }
        }
    }

    private static let capHeight: CGFloat = 20

    private var faderCap: some View {
        RoundedRectangle(cornerRadius: 5).fill(Color(tkRGB: 0x474D56))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color(tkRGB: 0x6B727C), lineWidth: TK.hairline))
            .overlay(Rectangle().fill(TK.text).frame(height: 2).padding(.horizontal, 5))
            .accessibilityHidden(true)
    }

    /// Mute is yellow (that track is silent); solo is only bright.
    private func toggle(_ label: String, _ on: Bool, warns: Bool, _ spoken: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: compact ? 38 : 44)
                .foregroundStyle(!on ? TK.text : warns ? TK.warn : TK.ground)
                .tkPanel(radius: 8, fill: !on ? TK.ground : warns ? TK.warnGround : TK.text, stroke: !on ? TK.line : warns ? TK.warn : TK.text)
        }
        .buttonStyle(.plain)
        .disabled(model.mixerLocked)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: - Cues and status

struct CuesView: View {
    @EnvironmentObject var model: RemoteModel

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    LastCueLine().padding(.horizontal, 20).padding(.vertical, 12).background(TK.face)
                    VStack(alignment: .leading, spacing: 14) {
                        CueKeyGrid(columns: geo.size.width > 640 ? 4 : 2)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L.s("A key does what it does on the Mac. What moves in Live depends on your MIDI Map.",
                                     "押すと、Mac でそのキーを押したのと同じです。何が動くかは Live の MIDI マップで決まります。"))
                            if (model.status?.cueKeys ?? []).contains(where: { $0.memo.isEmpty }) {
                                Text(L.s("Write memos on the Mac: Settings > Cue Keys.", "メモは Mac の「設定」>「キューのキー」で書けます。"))
                            }
                        }
                        .font(.footnote).foregroundStyle(TK.sub)
                        // With QLab the bar above has PANIC; Live's notes are stopped here.
                        if model.qlabOnly {
                            Button(action: model.allNotesOff) {
                                Text(L.s("All Notes Off (both Macs)", "全ノートオフ（2台とも）")).font(.headline).frame(maxWidth: .infinity)
                            }
                            .buttonStyle(TKButtonStyle(kind: .stop, minHeight: 56))
                        }
                        macs
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.bottom, 16)
            }
        }
    }

    private var macs: some View {
        let st = model.status
        return VStack(alignment: .leading, spacing: 0) {
            row(L.s("Main", "メイン"), st?.mainName, L.s("Live is not answering", "Live が応答しません"), st?.mainLiveConnected == true || model.qlabOnly)
            TK.line.frame(height: TK.hairline)
            row(L.s("Backup", "バックアップ"), st?.backupName,
                st?.backupLinked != true ? L.s("Not linked", "つながっていません") : L.s("Live is not answering", "Live が応答しません"),
                st?.backupLinked == true && (st?.backupLiveConnected == true || model.qlabOnly))
        }
    }

    private func row(_ title: String, _ name: String?, _ trouble: String, _ ok: Bool) -> some View {
        HStack(spacing: 10) {
            MacState(name: title, ok: ok)
            Text(name ?? "—").font(.subheadline).foregroundStyle(TK.sub).lineLimit(1)
            Spacer(minLength: 8)
            if !ok { Text(trouble).font(.footnote.weight(.semibold)).foregroundStyle(TK.warn).lineLimit(1).minimumScaleFactor(0.8) }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}

/// The cue keys: what each does (its memo) first, the key itself under it.
struct CueKeyGrid: View {
    @EnvironmentObject var model: RemoteModel
    var columns: Int
    /// Under the script on an iPad: lower keys.
    var small = false

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
            ForEach(model.status?.cueKeys ?? []) { k in
                Button { model.cue(k.keycode) } label: { label(k) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(k.memo.isEmpty ? k.label : "\(k.memo), \(k.label)")
            }
        }
    }

    private func label(_ k: RemoteStatus.CueKeySummary) -> some View {
        VStack(alignment: .leading, spacing: small ? 3 : 8) {
            Text(k.memo.isEmpty ? L.s("No memo", "メモなし") : k.memo).font(small ? .footnote.weight(.semibold) : .title3.weight(.semibold))
                .foregroundStyle(k.memo.isEmpty ? TK.faint : TK.text).lineLimit(small ? 1 : 2).minimumScaleFactor(0.7)
                .multilineTextAlignment(.leading)
            Text(k.label).font(small ? .footnote : .body).foregroundStyle(TK.sub).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, small ? 10 : 16).padding(.vertical, small ? 8 : 12)
        .frame(maxWidth: .infinity, minHeight: small ? 56 : 88, alignment: .leading)
        .tkPanel(radius: small ? 10 : 14, fill: k.memo.isEmpty ? TK.face : TK.key)
        .contentShape(Rectangle())
    }
}

// MARK: - Settings

struct SettingsPane: View {
    @EnvironmentObject var model: RemoteModel
    /// Set by the Apple Watch mark in the top bar: scroll to "Connection" (once).
    var showConnection: Binding<Bool> = .constant(false)

    var body: some View {
        ScrollViewReader { proxy in
            form
                .onAppear { scrollToConnection(proxy) }
                .onChange(of: showConnection.wrappedValue) { _, _ in scrollToConnection(proxy) }
        }
    }

    private func scrollToConnection(_ proxy: ScrollViewProxy) {
        guard showConnection.wrappedValue else { return }
        showConnection.wrappedValue = false
        // On the next turn: the form has its rows by then.
        DispatchQueue.main.async { withAnimation { proxy.scrollTo(Self.connectionID, anchor: .top) } }
    }

    private static let connectionID = "connection"

    private var form: some View {
        Form {
            if model.trialMode {
                // docs/design-qlab-demo.md 3: which sample, switch to the other one, end.
                Section {
                    LabeledContent(L.s("Sample shown", "見ているサンプル"), value: model.trialTarget == .qlab ? "QLab" : "Live")
                        .accessibilityElement(children: .combine)
                    Button(model.trialTarget == .qlab ? L.s("Switch to the Live sample", "Live のサンプルに切り替える")
                                                      : L.s("Switch to the QLab sample", "QLab のサンプルに切り替える")) { model.switchTrial() }
                    Button(L.s("End the sample and connect to a Mac", "サンプルを終わって Mac につなぐ")) { model.endTrial() }
                } header: {
                    Text(L.s("Sample", "サンプル"))
                } footer: {
                    Text(L.s("You are looking at made-up data. Nothing is sent to a Mac.", "架空のデータを表示しています。Mac には何も送っていません。"))
                }
                .listRowBackground(TK.face)
            }
            Section(L.s("Show safety", "本番の安全")) {
                // Turning the lock off only with the 1 s hold on the lock button.
                Toggle(L.s("Show lock", "本番ロック"), isOn: $model.locked).disabled(model.locked)
                Toggle(L.s("Faders stop at 0 dB", "フェーダーの上限を 0dB にする"), isOn: $model.capAtZeroDB)
                Toggle(L.s("Follow the selection in Live", "Live の選択に追従"), isOn: $model.followSelection)
            }
            .listRowBackground(TK.face)
            Section {
                lockToggle(.tempo, L.s("Tempo", "テンポ"))
                lockToggle(.mixer, L.s("Mixer (volume, pan, sends, M/S)", "ミキサー（音量・パン・センド・M/S）"))
                lockToggle(.launches, L.s("Clip and scene launches", "クリップ・シーンの再生"),
                           note: L.s("When on, only GO and the cues are left", "オンにすると GO とキューだけになります"))
                lockToggle(.stops, L.s("Stop and Stop all clips", "停止・全クリップ停止"))
                lockToggle(.cues, L.s("Cue buttons", "キューのボタン"))
            } header: {
                Text(L.s("What the show lock stops", "本番ロックで止めるもの"))
            } footer: {
                Text(L.s("All Notes Off and unlocking (1 s hold) are never stopped. Change these while the lock is off.",
                         "全ノートオフと「ロックの解除（1 秒長押し）」は止めません。ロック中は変えられません。"))
            }
            .listRowBackground(TK.face)
            connectionSection
            Section(L.s("About", "このアプリについて")) {
                Link(L.s("Privacy policy", "プライバシーポリシー"), destination: Self.site(L.ja ? "ja/privacy/" : "privacy/"))
                Link(L.s("Help and support", "使い方・サポート"), destination: Self.site(L.ja ? "ja/support/" : "support/"))
                Text(L.s("TwinKeys Remote by Shogo Kajiyama / SEVENTHWELL. Unofficial tool, not affiliated with Ableton.",
                         "TwinKeys Remote（制作 Shogo Kajiyama / SEVENTHWELL）。非公式のツールで、Ableton 社とは関係ありません。"))
                    .font(.footnote).foregroundStyle(TK.sub)
            }
            .listRowBackground(TK.face)
        }
        // The same ground and rows as the other panes.
        .scrollContentBackground(.hidden)
        .background(TK.ground)
    }

    // MARK: Connection (docs/design-links.md)

    private var connectionSection: some View {
        Section(L.s("Connection", "接続")) {
            linkRow("desktopcomputer", L.s("Mac (main)", "Mac（メイン）"), model.status?.mainName ?? "—", mainState)
                .id(Self.connectionID)
            linkRow("desktopcomputer", L.s("Backup", "バックアップ"), model.status?.backupName ?? model.backupMacName ?? "—", backupState)
            if model.qlabOn, let q = model.qlabStatus {
                linkRow("list.bullet.rectangle", "QLab", "\(q.workspaceName ?? "—")（\(model.status?.mainName ?? "Mac")）",
                        q.state.canControl ? (text: connectedText, color: TK.text) : (text: L.s("Not connected", "つながっていません"), color: TK.warn))
            }
            linkRow("applewatch", "Apple Watch", L.s("TwinKeys (Watch)", "TwinKeys（Watch）"), watchState)
            linkRow("iphone", L.s("Pairing code", "合言葉"), model.pairingCode, nil)
            Button(L.s("Connect to another Mac (for example the backup)", "別の Mac につなぐ（バックアップなど）")) { model.chooseAnotherMac() }
                .disabled(model.locked)
        }
        .listRowBackground(TK.face)
    }

    private typealias LinkState = (text: String, color: Color)

    private var connectedText: String { "✓ " + L.s("Connected", "つながっています") }

    private var mainState: LinkState {
        if model.isConnected { return (text: connectedText, color: TK.text) }
        return (text: L.s("Not connected", "つながっていません"), color: TK.warn)
    }

    /// As the top bar: the backup's link and its own Live.
    private var backupState: LinkState? {
        guard model.isConnected, let st = model.status else { return nil }
        guard st.backupLinked else { return (text: L.s("Backup not linked", "バックアップ未接続"), color: TK.warn) }
        guard st.backupLiveConnected else { return (text: L.s("Live ✗ no answer", "Live ✗ 応答なし"), color: TK.warn) }
        let ms = st.latencyMs.map { " \(Int($0.rounded())) ms" } ?? ""
        return (text: "✓ Live ✓" + ms, color: TK.text)
    }

    private var watchState: LinkState {
        guard let w = model.watch, w.paired else { return (text: L.s("Not paired", "ペアリングされていません"), color: TK.sub) }
        guard w.appInstalled else {
            return (text: L.s("Not installed (install it from the Watch app)", "入っていません（Watch の App で入れられます）"), color: TK.sub)
        }
        guard w.reachable else {
            return (text: L.s("Not reachable (open TwinKeys on the watch)", "届きません（Watch で TwinKeys を開いてください）"), color: TK.warn)
        }
        return (text: connectedText, color: TK.text)
    }

    private func linkRow(_ symbol: String, _ title: String, _ detail: String, _ state: LinkState?) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(TK.sub)
                .frame(width: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.bold()).foregroundStyle(TK.text)
                Text(detail).font(.caption).foregroundStyle(TK.sub).lineLimit(1)
            }
            Spacer(minLength: 8)
            if let state {
                Text(state.text)
                    .font(.subheadline.bold())
                    .foregroundStyle(state.color)
                    .multilineTextAlignment(.trailing)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private static func site(_ path: String) -> URL {
        URL(string: "https://kajisho5.github.io/ableton-twinkeys/" + path)!
    }

    private func lockToggle(_ part: LockScope, _ title: String, note: String? = nil) -> some View {
        Toggle(isOn: Binding(get: { model.lockScope.contains(part) },
                             set: { on in if on { model.lockScope.insert(part) } else { model.lockScope.remove(part) } })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let note { Text(note).font(.caption).foregroundStyle(TK.sub) }
            }
        }
        .disabled(model.locked)
    }
}
