import SwiftUI

// Parts of the watch's pages, the same for Live and QLab (docs/design/review-2026-12/all-watch.png).
// Everything has to fit the 41 mm watch (176 pt wide) in both languages.

/// The one yellow sentence that says what is wrong.
struct WarnLine: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .bold)).foregroundStyle(TK.warn)
            .multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity)
    }
}

/// "3 M1 夜明けの駅", "0:26 left" and the line, or why the watch cannot work now (the last scene
/// it heard of may be old then, so it is not shown).
struct NowBlock: View {
    @EnvironmentObject var model: WatchModel
    /// Number and name of what plays (nil: nothing).
    let title: String?
    let nothing: String
    /// The whole length in seconds. The line is drawn only when it is known.
    var total: Double?
    let left: (Date) -> Double?

    var body: some View {
        if let why = model.problem {
            WarnLine(text: why)
        } else if let title {
            TimelineView(.periodic(from: Date(), by: 1)) { context in
                let left = self.left(context.date)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 15, weight: .semibold)).monospacedDigit().foregroundStyle(TK.text)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    if let left {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(Self.time(left)).font(.system(size: 24, weight: .bold)).monospacedDigit().foregroundStyle(TK.text)
                            Text(L.s("left", "残り")).font(.system(size: 13)).foregroundStyle(TK.sub)
                        }
                        .lineLimit(1)
                        if let total, total > 0 { TimeBar(value: 1 - left / total, height: 4) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 6)
            .accessibilityElement(children: .combine)
        } else {
            Text(nothing).font(.system(size: 14, weight: .semibold)).foregroundStyle(TK.sub)
                .lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.center)
        }
    }

    /// "0:26": the word next to it says that it is the time left.
    private static func time(_ seconds: Double) -> String {
        String(WatchState.formatLeft(seconds).drop(while: { $0 == "-" }))
    }
}

/// The face of the GO key: GO and what it plays.
struct GoFace: View {
    let next: String
    let enabled: Bool

    var body: some View {
        // A notice below takes height from the key: then GO gets smaller, the name stays readable.
        ViewThatFits(in: .vertical) {
            face(size: 46, lines: 2)
            face(size: 34, lines: 2)
            face(size: 26, lines: 1)
            face(size: 18, lines: 1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
        .goKey(enabled: enabled, radius: 24)
        .contentShape(RoundedRectangle(cornerRadius: 24))
    }

    private func face(size: CGFloat, lines: Int) -> some View {
        VStack(spacing: 0) {
            Text("GO").font(.system(size: size, weight: .heavy)).lineLimit(1)
                .foregroundStyle(enabled ? TK.text : TK.faint)
            Text(next).font(.system(size: 15, weight: .semibold)).monospacedDigit()
                .foregroundStyle(enabled ? TK.text : TK.faint)
                .multilineTextAlignment(.center).lineLimit(lines).minimumScaleFactor(0.7)
        }
    }
}

/// "✓ Main  ✓ Backup".
struct MacPair: View {
    @EnvironmentObject var model: WatchModel

    var body: some View {
        let st = model.state
        let pair = HStack(spacing: 10) {
            MacState(name: L.s("Main", "メイン"), ok: model.qlab ? st?.connected == true : st?.mainOK == true, style: .footnote, quiet: true)
            MacState(name: L.s("Backup", "バックアップ"), ok: st?.backupOK == true || model.qlab && st?.qlabOK == true, style: .footnote, quiet: true)
        }
        .minimumScaleFactor(0.6)
        if model.qlab {
            pair.accessibilityElement(children: .ignore)
                .accessibilityLabel(st?.qlabOK == true ? L.s("Both Macs and QLabs connected", "2台の Mac と QLab がつながっています")
                                                       : L.s("Not everything is connected", "つながっていないものがあります"))
        } else {
            pair
        }
    }
}

/// Below GO: both Macs, or one yellow sentence. (A problem of the link itself is on top, in `NowBlock`.)
struct GoFoot: View {
    @EnvironmentObject var model: WatchModel

    var body: some View {
        if let notice = model.notice, notice != model.problem {
            WarnLine(text: notice)
        } else if model.problem == nil {
            if let trouble {
                HStack(spacing: 4) {
                    Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).accessibilityHidden(true)
                    Text(trouble).font(.system(size: 13, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
                }
                .foregroundStyle(TK.warn)
                .accessibilityElement(children: .combine)
            } else {
                MacPair()
            }
        }
    }

    private var trouble: String? {
        guard let st = model.state else { return nil }
        if model.qlab {
            if st.qlabOK { return nil }
            // The iPhone does not say which QLab it is.
            return st.backupOK ? L.s("QLab not ready on both Macs", "QLab が2台そろっていません")
                               : L.s("Backup or QLab: no answer", "バックアップか QLab が応答なし")
        }
        switch (st.mainOK, st.backupOK) {
        case (true, true): return nil
        case (true, false): return L.s("Backup: no answer", "バックアップが応答なし")
        case (false, true): return L.s("Main: no answer", "メインが応答なし")
        case (false, false): return L.s("Both Macs: no answer", "2台とも応答なし")
        }
    }
}

/// The list page. The heading (or the warning) stays above the scrolling rows, so that no row ever
/// goes under the clock.
struct ListPage<Rows: View>: View {
    @EnvironmentObject var model: WatchModel
    let title: String
    let spoken: String
    /// The row to show first.
    let first: Int?
    let hint: String
    @ViewBuilder let rows: () -> Rows

    var body: some View {
        VStack(spacing: 4) {
            if let warn = model.notice ?? model.problem {
                WarnLine(text: warn)
            } else {
                Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(TK.sub)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 10)
                    .accessibilityLabel(spoken)
                    .accessibilityAddTraits(.isHeader)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 4) {
                        rows()
                        Text(hint).font(.system(size: 12)).foregroundStyle(TK.sub)
                            .multilineTextAlignment(.center).padding(.top, 2)
                    }
                    .padding(.horizontal, 2)
                }
                .onAppear { if let first { proxy.scrollTo(first, anchor: .center) } }
            }
        }
    }
}

/// One scene or cue. Next: the brightest face with an edge. Playing: a brighter face than the rest.
struct ListRow: View {
    let number: String
    let name: String
    let playing: Bool
    let next: Bool

    var body: some View {
        HStack(spacing: 8) {
            Text(number).font(.system(size: 15, weight: .semibold)).monospacedDigit().foregroundStyle(TK.sub)
                .lineLimit(1).minimumScaleFactor(0.6)
                // QLab's cue numbers are free text: a long one must not push the name out.
                .frame(minWidth: 18, maxWidth: number.count > 6 ? 56 : nil)
                .layoutPriority(2)
            Text(name).font(.system(size: 16, weight: next ? .bold : .medium)).foregroundStyle(TK.text)
                .lineLimit(2).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .layoutPriority(1)
            if playing || next {
                VStack(alignment: .trailing, spacing: 0) {
                    if playing { Text(L.s("Playing", "再生中")).font(.system(size: 12)).foregroundStyle(TK.sub) }
                    if next { Text(L.s("Next", "次")).font(.system(size: 13, weight: .bold)).foregroundStyle(TK.text) }
                }
                .fixedSize()
                .layoutPriority(2)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .tkPanel(radius: 12, fill: next ? TK.key : playing ? TK.face : TK.ground, stroke: next ? TK.edge : .clear)
        .contentShape(RoundedRectangle(cornerRadius: 12))
    }
}

/// The third page: both Macs (with a lock while the iPhone's show lock is on), the big red key, a line below.
struct StopPage<Below: View>: View {
    @EnvironmentObject var model: WatchModel
    let title: String
    let detail: String
    /// For VoiceOver.
    let spoken: String
    var spokenHint = ""
    let action: () -> Void
    @ViewBuilder let below: () -> Below

    var body: some View {
        VStack(spacing: 5) {
            HStack(spacing: 8) {
                if model.problem != nil {
                    MacState(name: "iPhone", ok: false, style: .footnote)
                } else {
                    MacPair()
                }
                if model.state?.locked == true {
                    Image(systemName: "lock.fill").font(.system(size: 13)).foregroundStyle(TK.text)
                        .accessibilityLabel(L.s("Show lock on", "本番ロック中"))
                }
            }
            Button(action: action) {
                VStack(spacing: 4) {
                    Text(title).font(.system(size: 27, weight: .heavy)).foregroundStyle(TK.stop)
                        .lineLimit(2).minimumScaleFactor(0.5)
                    Text(detail).font(.system(size: 13)).foregroundStyle(TK.text)
                        .lineLimit(2).minimumScaleFactor(0.7)
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
                .stopKey(radius: 24)
                .contentShape(RoundedRectangle(cornerRadius: 24))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(spoken)
            .accessibilityHint(spokenHint)
            Group {
                if let notice = model.notice { WarnLine(text: notice) } else { below() }
            }
            .layoutPriority(1)
        }
        .padding(.horizontal, 4)
    }
}
