import SwiftUI
import TwinKeysCore

/// Session: the scenes as the script. Upright iPhone: a list whose playing scene opens into its clips
/// (a tap on a name opens any other). Wider screens: scene names at the left, clips by track beside them.
struct SessionView: View {
    enum Style { case list, grid, bigGrid }
    @EnvironmentObject var model: RemoteModel
    var style: Style
    @State private var search = ""
    /// Rows opened and closed by hand (the playing scene is open by itself).
    @State private var opened: Set<Int> = []
    @State private var closed: Set<Int> = []
    /// How far the clips are scrolled sideways (the track names above them follow).
    @State private var shift: CGFloat = 0

    var body: some View {
        ScrollViewReader { proxy in
            Group {
                if style == .list { list(proxy) } else { grid(proxy) }
            }
            .onChange(of: model.live.song.selectedScene) { _, s in
                if model.followSelection { withAnimation { proxy.scrollTo("scene-\(s)", anchor: .center) } }
            }
            .onAppear {
                if model.followSelection, model.live.song.selectedScene > 3 { proxy.scrollTo("scene-\(model.live.song.selectedScene)", anchor: .center) }
            }
        }
    }

    private func jump(_ proxy: ScrollViewProxy) {
        let q = search.trimmingCharacters(in: .whitespaces)
        let to: Int?
        if let n = Int(q), n >= 1, n <= model.live.scenes.count { to = n - 1 } else {
            to = model.live.scenes.first { $0.name.localizedCaseInsensitiveContains(q) }?.index
        }
        if let to { withAnimation { proxy.scrollTo("scene-\(to)", anchor: .center) } }
    }

    private func finder(_ proxy: ScrollViewProxy) -> some View {
        HStack(spacing: 8) {
            FindField(prompt: L.s("Number or name", "番号か名前"), text: $search).onSubmit { jump(proxy) }
            FollowKey(isOn: $model.followSelection, hint: L.s("Follows the scene selected in Live", "Live で選んでいるシーンに付いていきます"))
        }
    }

    /// The scene is over: it stands before the one playing (or before the next one).
    private func isPast(_ sc: LiveScene) -> Bool {
        let at = model.live.scenes.first { $0.playing }?.index ?? model.live.song.selectedScene
        return sc.index < at && sc.index != model.live.song.selectedScene
    }

    private func name(_ sc: LiveScene) -> String { sc.name.isEmpty ? L.s("Scene \(sc.index + 1)", "シーン \(sc.index + 1)") : sc.name }

    private func clip(_ t: Int, _ s: Int) -> LiveClip {
        let c = model.live.clips
        return t < c.count && s < c[t].count ? c[t][s] : LiveClip(scene: s, hasClip: false)
    }

    private func clipLabel(_ c: LiveClip, _ track: LiveTrack) -> String {
        c.hasClip ? "\(track.name) \(c.name)\(c.isPlaying ? L.s(", playing", "、再生中") : c.isTriggered ? L.s(", waiting to start", "、開始待ち") : "")"
            : L.s("\(track.name): empty slot, stops the track", "\(track.name)：空のスロット（トラックを停止）")
    }

    // MARK: List (upright iPhone)

    private func list(_ proxy: ScrollViewProxy) -> some View {
        VStack(spacing: 0) {
            finder(proxy).padding(.horizontal, 20).padding(.vertical, 10)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(model.live.scenes) { sc in row(sc).id("scene-\(sc.index)") }
                }
            }
            bottomBar
        }
    }

    private func row(_ sc: LiveScene) -> some View {
        let open = opened.contains(sc.index) || (sc.playing && !closed.contains(sc.index))
        let isNext = sc.index == model.live.song.selectedScene
        let color = sc.playing || isNext ? TK.text : isPast(sc) ? TK.faint : TK.text
        return VStack(spacing: 8) {
            HStack(spacing: 6) {
                Button { toggle(sc, open) } label: {
                    HStack(spacing: 6) {
                        Text("\(sc.index + 1)").font(.callout.weight(sc.playing || isNext ? .semibold : .regular)).monospacedDigit()
                            .foregroundStyle(sc.playing ? TK.text : TK.sub).frame(width: 32)
                        Text(name(sc)).font(sc.playing ? .title3.weight(.semibold) : isNext ? .body.weight(.semibold) : .body)
                            .foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.7)
                        Spacer(minLength: 6)
                        if sc.playing, let t = model.live.sceneTime(sc.index) {
                            Text(timeText(t.left)).font(.title2.weight(.semibold)).monospacedDigit().foregroundStyle(TK.text).fixedSize()
                        } else if sc.playing {
                            Text(L.s("Playing", "再生中")).font(.subheadline).foregroundStyle(TK.sub)
                        } else if isNext {
                            Text(L.s("Next", "次")).font(.subheadline.weight(.semibold)).foregroundStyle(TK.sub)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(open ? L.s("Closes its clips", "クリップを閉じます") : L.s("Shows its clips", "クリップを出します"))
                Button { model.run(.fireScene(sc.index)) } label: {
                    Image(systemName: "play.fill").foregroundStyle(color).frame(width: 46, height: 44)
                        .tkPanel(fill: sc.playing ? TK.key : TK.ground)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L.s("Play scene \(sc.index + 1) \(name(sc))", "シーン \(sc.index + 1) \(name(sc)) を再生"))
            }
            if open { openClips(sc).padding(.bottom, 12) }
        }
        .padding(.leading, 12).padding(.trailing, 20)
        .background(sc.playing ? TK.face : TK.ground)
        .overlay(alignment: .bottom) { if !sc.playing { TK.face.frame(height: TK.hairline).padding(.horizontal, 20) } }
    }

    private func toggle(_ sc: LiveScene, _ open: Bool) {
        if open { opened.remove(sc.index); closed.insert(sc.index) } else { closed.remove(sc.index); opened.insert(sc.index) }
    }

    private func openClips(_ sc: LiveScene) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) {
            ForEach(model.live.tracks) { t in
                let c = clip(t.index, sc.index)
                HStack(spacing: 0) {
                    Button { model.run(c.hasClip ? .fireClip(track: t.index, scene: sc.index) : .stopTrack(t.index)) } label: {
                        HStack(spacing: 9) {
                            Capsule().fill(Color(hex: t.color)).frame(width: 3, height: 26)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(t.name).font(.caption).foregroundStyle(TK.sub)
                                Text(c.hasClip ? c.name : L.s("None", "なし")).font(.subheadline.weight(.semibold))
                                    .foregroundStyle(c.hasClip ? TK.text : TK.faint)
                            }
                            .lineLimit(1)
                            Spacer(minLength: 0)
                            if c.isTriggered && !c.isPlaying { Text(L.s("waits", "待ち")).font(.caption2).foregroundStyle(TK.sub) }
                        }
                        .padding(.leading, 10)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(clipLabel(c, t))
                    if c.isPlaying {
                        Button { model.run(.stopTrack(t.index)) } label: {
                            Image(systemName: "stop.fill").font(.caption).foregroundStyle(TK.text).frame(width: 44, height: 52).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L.s("Stop \(t.name)", "\(t.name) を停止"))
                    }
                }
                .tkPanel(fill: c.isPlaying ? TK.key : TK.ground, stroke: c.isTriggered ? TK.text : TK.line)
            }
        }
        .padding(.leading, 8)
    }

    private var bottomBar: some View {
        HStack(spacing: 8) {
            PlayKey(width: 54)
            HoldKey(title: L.s("Stop", "停止"), minHeight: 46, stacked: true) { model.run(.stop) }.frame(maxWidth: 80)
            HoldKey(title: L.s("Stop all clips", "全クリップ停止"), minHeight: 46, stacked: true) { model.run(.stopAll) }
            TempoText().frame(minWidth: 82, alignment: .trailing)
        }
        .padding(.horizontal, 20).padding(.vertical, 8)
        .overlay(alignment: .top) { TK.line.frame(height: TK.hairline) }
    }

    // MARK: Grid (sideways iPhone, iPad)

    private var big: Bool { style == .bigGrid }
    private var nameWidth: CGFloat { big ? 232 : 182 }
    private var gap: CGFloat { big ? 8 : 6 }
    private func height(_ sc: LiveScene) -> CGFloat { big ? (sc.playing ? 92 : 58) : 46 }

    private func grid(_ proxy: ScrollViewProxy) -> some View {
        GeometryReader { geo in
            let live = model.live
            let n = CGFloat(max(1, live.tracks.count))
            let room = geo.size.width - nameWidth - gap
            // The columns share the width; with many tracks they scroll sideways beside the scene names.
            let cw = min(big ? 190 : 150, max(big ? 96 : 80, ((room - gap * (n - 1)) / n).rounded(.down)))
            VStack(spacing: gap) {
                HStack(spacing: gap) {
                    finder(proxy).frame(width: nameWidth)
                    HStack(spacing: gap) {
                        ForEach(live.tracks) { t in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(t.name).font(.footnote.weight(.semibold)).foregroundStyle(TK.sub).lineLimit(1)
                                Capsule().fill(Color(hex: t.color)).frame(width: 36, height: 3)
                            }
                            .padding(.leading, 6).frame(width: cw, alignment: .leading)
                        }
                    }
                    .offset(x: shift)
                    .frame(width: max(0, room), alignment: .leading)
                    .clipped()
                }
                ScrollView(.vertical) {
                    HStack(alignment: .top, spacing: gap) {
                        VStack(spacing: gap) {
                            ForEach(live.scenes) { sc in sceneKey(sc).id("scene-\(sc.index)") }
                            Text(L.s("Stop one track", "トラックを停止")).font(.footnote).foregroundStyle(TK.sub)
                                .frame(width: nameWidth, height: 40, alignment: .trailing)
                        }
                        ScrollView(.horizontal, showsIndicators: false) {
                            VStack(alignment: .leading, spacing: gap) {
                                ForEach(live.scenes) { sc in
                                    HStack(spacing: gap) {
                                        ForEach(live.tracks) { t in cell(t, sc, width: cw) }
                                    }
                                    .frame(height: height(sc))
                                }
                                HStack(spacing: gap) {
                                    ForEach(live.tracks) { t in
                                        Button { model.run(.stopTrack(t.index)) } label: {
                                            Image(systemName: "stop.fill").font(.caption).foregroundStyle(TK.sub).frame(width: cw, height: 40).tkPanel(fill: TK.ground)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel(L.s("Stop \(t.name)", "\(t.name) を停止"))
                                    }
                                }
                            }
                            .background(GeometryReader { g in
                                Color.clear.preference(key: ShiftKey.self, value: g.frame(in: .named("clips")).minX)
                            })
                        }
                        .coordinateSpace(name: "clips")
                        .onPreferenceChange(ShiftKey.self) { shift = $0 }
                    }
                    if !big {
                        HoldKey(title: L.s("Stop all clips", "全クリップ停止"), minHeight: 44) { model.run(.stopAll) }.padding(.top, 6)
                    }
                }
            }
        }
        .padding(.leading, 12).padding(.trailing, 8).padding(.top, 8)
    }

    private struct ShiftKey: PreferenceKey {
        static let defaultValue: CGFloat = 0
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
    }

    /// The scene's name is its launch key.
    private func sceneKey(_ sc: LiveScene) -> some View {
        let isNext = sc.index == model.live.song.selectedScene
        let color = sc.playing || isNext ? TK.text : isPast(sc) ? TK.faint : TK.text
        let time = sc.playing ? model.live.sceneTime(sc.index) : nil
        return Button { model.run(.fireScene(sc.index)) } label: {
            HStack(alignment: .center, spacing: 8) {
                Text("\(sc.index + 1)").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(sc.playing ? TK.text : TK.sub)
                    .frame(width: 26).minimumScaleFactor(0.6)
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(name(sc)).font((big ? Font.body : .subheadline).weight(sc.playing || isNext ? .semibold : .regular))
                            .foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.75)
                        Spacer(minLength: 2)
                        if isNext && !sc.playing { Text(L.s("Next", "次")).font(.footnote.weight(.semibold)).foregroundStyle(TK.sub) }
                    }
                    if big, let time {
                        Text(timeText(time.left)).font(.title2.weight(.bold)).monospacedDigit().foregroundStyle(TK.text).lineLimit(1)
                        TimeBar(value: time.played)
                    }
                }
            }
            .padding(.leading, 6).padding(.trailing, 10)
            .frame(width: nameWidth, height: height(sc))
            .tkPanel(fill: sc.playing ? TK.key : TK.ground, stroke: sc.playing ? TK.edge : TK.line)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L.s("Play scene \(sc.index + 1) \(name(sc))", "シーン \(sc.index + 1) \(name(sc)) を再生")
                            + (sc.playing ? L.s(", playing", "、再生中") : isNext ? L.s(", next", "、次") : ""))
    }

    private func cell(_ t: LiveTrack, _ sc: LiveScene, width: CGFloat) -> some View {
        let c = clip(t.index, sc.index)
        return Button { model.run(c.hasClip ? .fireClip(track: t.index, scene: sc.index) : .stopTrack(t.index)) } label: {
            Group {
                if c.hasClip {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(c.name).font((big ? Font.subheadline : .caption).weight(.semibold))
                            .foregroundStyle(isPast(sc) && !c.isPlaying ? TK.faint : TK.text).lineLimit(1)
                        if c.isPlaying, let left = model.live.secondsLeft(track: t.index) {
                            Text(timeText(left)).font(big ? .subheadline : .caption).monospacedDigit().foregroundStyle(TK.text).lineLimit(1)
                        } else if c.isTriggered {
                            Text(L.s("waits", "待ち")).font(.caption2).foregroundStyle(TK.sub)
                        }
                    }
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .tkPanel(fill: c.isPlaying ? TK.key : TK.face, stroke: c.isTriggered ? TK.text : c.isPlaying ? TK.edge : TK.line)
                } else {
                    RoundedRectangle(cornerRadius: 2).fill(TK.line).frame(width: 7, height: 7).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: width, height: height(sc))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(clipLabel(c, t))
    }
}

// MARK: - Small parts

struct FindField: View {
    let prompt: String
    @Binding var text: String
    var body: some View {
        TextField(prompt, text: $text)
            .textFieldStyle(.plain).font(.subheadline).foregroundStyle(TK.text)
            .autocorrectionDisabled().submitLabel(.search)
            .padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 40).tkPanel(radius: 8)
    }
}

/// "Following": the list keeps the selected scene (or the playhead) in view.
struct FollowKey: View {
    @Binding var isOn: Bool
    let hint: String
    var body: some View {
        Button { isOn.toggle() } label: {
            Text(isOn ? L.s("Following", "追従中") : L.s("Follow", "追従")).font(.footnote.weight(.semibold)).lineLimit(1).fixedSize()
        }
        .buttonStyle(TKButtonStyle(kind: isOn ? .on : .plain, radius: 8, minHeight: 40, padding: 10))
        .accessibilityLabel(L.s("Follow", "追従"))
        .accessibilityHint(hint)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

struct PlayKey: View {
    @EnvironmentObject var model: RemoteModel
    var width: CGFloat = 46
    var body: some View {
        let on = model.live.song.playing
        Button { model.run(.play) } label: {
            Image(systemName: "play.fill").foregroundStyle(TK.text).frame(width: width, height: 44)
                .tkPanel(fill: on ? TK.key : TK.face, stroke: on ? TK.edge : TK.line)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L.s("Play", "再生"))
        .accessibilityValue(on ? L.s("Live is playing", "Live は再生中") : L.s("Live is stopped", "Live は停止中"))
    }
}

struct TempoText: View {
    @EnvironmentObject var model: RemoteModel
    var alignment: HorizontalAlignment = .trailing
    var body: some View {
        VStack(alignment: alignment, spacing: 1) {
            Text("\(String(format: "%.2f", model.live.song.tempo)) BPM").font(.footnote.weight(.semibold)).foregroundStyle(TK.text)
            Text(model.live.song.beat).font(.footnote).foregroundStyle(TK.sub)
        }
        .monospacedDigit().lineLimit(1).fixedSize()
        .accessibilityElement(children: .combine)
    }
}
