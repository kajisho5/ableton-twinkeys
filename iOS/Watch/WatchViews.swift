import SwiftUI

/// Three pages, swiped left and right: GO, choose the next scene, All Notes Off (docs/design-review-2026-12.md).
/// The parts are in WatchParts.swift.
struct WatchRootView: View {
    @EnvironmentObject var model: WatchModel
    @State private var page: Int = {
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-page"), i + 1 < a.count { return ["go": 0, "scenes": 1, "panic": 2][a[i + 1]] ?? 0 }
        return 0
    }()

    var body: some View {
        TabView(selection: $page) {
            if model.qlab {
                // QLab mode (QLabWatchViews.swift): GO, the cue list, PANIC (both Macs).
                QLabGoPage().tag(0)
                QLabCuesPage().tag(1)
                QLabPanicPage().tag(2)
            } else {
                GoPage(active: page == 0).tag(0)
                ScenesPage().tag(1)
                PanicPage().tag(2)
            }
        }
        .tabViewStyle(.page)
        .background(Color.black)
    }
}

// MARK: 1. GO

/// Playing scene and time left on top; GO plays the next scene. The Digital Crown moves "next" up and
/// down (only chooses, never plays).
struct GoPage: View {
    @EnvironmentObject var model: WatchModel
    let active: Bool
    @State private var crown = 0.0
    @FocusState private var focused: Bool

    /// `active`: this page is the one shown (it then takes the crown).
    init(active: Bool) { self.active = active }

    var body: some View {
        VStack(spacing: 5) {
            // No line for Live: the iPhone does not send the length of the scene (WatchState has only `left`).
            NowBlock(title: model.playingIndex.map { "\($0 + 1) \(model.sceneName($0))" },
                     nothing: L.s("Nothing playing", "再生中のシーンはありません")) { model.leftNow($0) }
                .layoutPriority(1)
            goButton
            GoFoot().layoutPriority(1)
        }
        .padding(.horizontal, 4)
        .focusable(true)
        .focused($focused)
        .focusEffectDisabled()
        .digitalCrownRotation($crown, from: 0, through: Double(max(model.names.count - 1, 1)), by: 1,
                              sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
        .onChange(of: crown) { _, value in
            // Only while this page is shown (the crown scrolls the list on the next page).
            guard active else { return }
            let i = min(max(Int(value.rounded()), 0), max(model.names.count - 1, 0))
            if i != model.nextIndex { model.choose(i) }
        }
        .onChange(of: model.nextIndex) { _, i in
            if let i, Int(crown.rounded()) != i { crown = Double(i) }
        }
        .onChange(of: active) { _, on in
            if on, let i = model.nextIndex { crown = Double(i) }
            focused = on
        }
        .onAppear {
            if let i = model.nextIndex { crown = Double(i) }
            focused = active
        }
    }

    private var goButton: some View {
        Button { model.go() } label: {
            GoFace(next: model.nextIndex.map { "\($0 + 1) \(model.sceneName($0))" } ?? L.s("End of the scene list", "シーンの最後です"),
                   enabled: model.canGo)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(model.nextIndex.map { L.s("GO: play scene \($0 + 1) \(model.sceneName($0))",
                                                     "GO：シーン \($0 + 1) \(model.sceneName($0)) を再生") } ?? "GO")
        .accessibilityHint(L.s("Digital Crown: back / next", "デジタルクラウンで前・次"))
    }
}

// MARK: 2. Choose the next scene

/// Every scene, with the playing and the next one marked. A tap makes it next (does not play).
struct ScenesPage: View {
    @EnvironmentObject var model: WatchModel

    var body: some View {
        // The crown's hint was below GO, where the two Macs are now.
        ListPage(title: L.s("Scenes", "シーン"), spoken: L.s("Choose scene", "シーンを選ぶ"), first: model.nextIndex,
                 hint: L.s("Tap to make it Next (does not play). On the GO page, the Digital Crown goes back / next.",
                           "タップで「次」に選ぶ（鳴らさない）。GO の画面ではデジタルクラウンで前・次")) {
            ForEach(model.names.indices, id: \.self) { i in row(i).id(i) }
        }
    }

    private func row(_ i: Int) -> some View {
        let playing = i == model.playingIndex, next = i == model.nextIndex
        return Button { model.choose(i, now: true) } label: {
            ListRow(number: "\(i + 1)", name: model.sceneName(i), playing: playing, next: next)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L.s("Scene \(i + 1) \(model.sceneName(i))", "シーン \(i + 1) \(model.sceneName(i))")
                            + (playing ? L.s(", playing", "、再生中") : "") + (next ? L.s(", next", "、次") : ""))
    }
}

// MARK: 3. All Notes Off

/// Both Macs, the red All Notes Off key (both Macs) and the last cue.
struct PanicPage: View {
    @EnvironmentObject var model: WatchModel

    var body: some View {
        StopPage(title: L.s("All Notes Off", "全ノート\nオフ"), detail: L.s("Stops every note on both Macs", "2台の音を止めます"),
                 spoken: L.s("All Notes Off", "全ノートオフ"), spokenHint: L.s("Stops every note on both Macs", "2台の Mac の音をすべて止めます"),
                 action: { model.allNotesOff() }) {
            VStack(spacing: 1) {
                Text(cueLine).font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(model.state?.lastCueOK == false ? TK.warn : TK.text)
                Text(L.s("Swipe left / right to switch", "左右にスワイプで切替")).font(.system(size: 12)).foregroundStyle(TK.sub)
            }
            .lineLimit(1).minimumScaleFactor(0.6)
        }
    }

    private var cueLine: String {
        guard let c = model.state?.lastCue else { return L.s("Last cue: none yet", "直前：まだありません") }
        let mark: String
        switch model.state?.lastCueOK {
        case true?: mark = " ✓"
        case false?: mark = " ✗"
        case nil: mark = ""
        }
        return L.s("Last: \(c)\(mark)", "直前：\(c)\(mark)")
    }
}
