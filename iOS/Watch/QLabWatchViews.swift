import SwiftUI

// QLab mode on the Apple Watch (docs/design-qlab.md 4.3, docs/design-review-2026-12.md): the same three
// pages as for Live, swiped left and right. The parts are in WatchParts.swift.

// MARK: 1. GO

struct QLabGoPage: View {
    @EnvironmentObject var model: WatchModel

    var body: some View {
        VStack(spacing: 5) {
            NowBlock(title: model.state?.qlabNow, nothing: L.s("No cue running", "動いているキューはありません"),
                     total: model.state?.qlabTotal) { model.qlabLeftNow($0) }
                .layoutPriority(1)
            Button { model.qlabGo() } label: {
                GoFace(next: model.state?.qlabNext ?? L.s("Nothing standing by", "待機中のキューはありません"), enabled: model.canQLabGo)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.state?.qlabNext.map { L.s("GO: QLab cue \($0)", "GO：QLab のキュー \($0)") } ?? "GO")
            GoFoot().layoutPriority(1)
        }
        .padding(.horizontal, 4)
    }
}

// MARK: 2. The cue list

struct QLabCuesPage: View {
    @EnvironmentObject var model: WatchModel

    var body: some View {
        let cues = model.state?.qlabCues ?? []
        ListPage(title: L.s("Cues", "キュー"), spoken: L.s("Cues", "キュー"), first: cues.firstIndex(where: \.next),
                 hint: L.s("Tap to move the playhead", "タップで再生位置を移す")) {
            ForEach(Array(cues.enumerated()), id: \.offset) { i, c in row(c).id(i) }
        }
    }

    private func row(_ c: WatchQLabCue) -> some View {
        Button { model.qlabMove(c.number) } label: {
            ListRow(number: c.number.isEmpty ? "—" : c.number, name: c.name, playing: c.running, next: c.next)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L.s("Cue \(c.number) \(c.name)", "キュー \(c.number) \(c.name)")
                            + (c.running ? L.s(", running", "、動いています") : "") + (c.next ? L.s(", next", "、次") : ""))
    }
}

// MARK: 3. PANIC (both Macs)

struct QLabPanicPage: View {
    @EnvironmentObject var model: WatchModel

    var body: some View {
        StopPage(title: "PANIC", detail: L.s("Stop QLab on both Macs", "QLab を2台とも止める"),
                 spoken: L.s("PANIC. Stop QLab on both Macs", "PANIC、QLab を2台とも止める"), action: { model.qlabPanic() }) {
            Text(L.s("Again: stop at once", "もう一度で即停止"))
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(TK.text)
                .lineLimit(1).minimumScaleFactor(0.6)
        }
    }
}
