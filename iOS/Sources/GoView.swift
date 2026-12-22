import SwiftUI
import TwinKeysCore

/// GO (docs/design/review-2026-12/all-iphone-1.png, all-iphone-land.png): the script with GO under it, or
/// beside it when the screen is wide. Live: GO launches the scene selected in Live (on both Macs) and
/// moves the selection on. QLab: GO on both QLabs. Back / Next only choose; they never play.
/// Works while the show lock is on.
struct GoView: View {
    @EnvironmentObject var model: RemoteModel
    /// A second GO within this time is ignored (a double tap must not skip a cue).
    static let goGuard: TimeInterval = 0.5

    var body: some View {
        GeometryReader { geo in
            if geo.size.width > geo.size.height {
                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 8) {
                        ShowScript()
                        // Live's Stop is in the bar above when the screen is wide; QLab's is here.
                        GoStepRow(withStop: model.qlabOn).padding(.leading, 12)
                    }
                    ShowGoKey().frame(width: min(420, geo.size.width * 0.44))
                }
                .padding(.trailing, 12).padding(.vertical, 8)
            } else {
                VStack(spacing: 14) {
                    ShowScript()
                    ShowGoKey().frame(height: min(260, max(120, geo.size.height * 0.26))).padding(.horizontal, 20)
                    GoStepRow(withStop: true).padding(.horizontal, 20)
                }
                .padding(.bottom, 12)
            }
        }
    }
}

/// The script of what the Mac drives: QLab's cue list (also for "both", where GO is QLab's) or Live's scenes.
struct ShowScript: View {
    @EnvironmentObject var model: RemoteModel

    var body: some View {
        if model.qlabOn {
            TimelineView(.periodic(from: .now, by: 0.5)) { ctx in qlab(ctx.date) }
        } else {
            liveScript
        }
    }

    // MARK: Live

    private var liveScript: some View {
        let live = model.live
        let playing = live.scenes.first { $0.playing }
        let sel = live.song.selectedScene
        let next = live.scenes.indices.contains(sel) ? live.scenes[sel] : nil
        let from = playing?.index ?? next?.index ?? live.scenes.count
        let after = next.map { $0.index + 1 } ?? live.scenes.count
        return ScriptView(past: live.scenes.prefix(max(0, from)).filter { $0.index != next?.index }.suffix(3).map { item($0) },
                          now: playing.map { [nowItem($0)] } ?? [],
                          next: next.map { item($0) },
                          later: live.scenes.dropFirst(max(0, after)).filter { $0.index != playing?.index }.prefix(6).map { item($0) },
                          nothingNow: L.s("Nothing playing", "再生中のシーンはありません"),
                          nothingNext: L.s("End of the scene list", "シーンの最後です"),
                          detail: "\(String(format: "%.2f", live.song.tempo)) BPM  \(live.song.beat)")
    }

    private func item(_ sc: LiveScene) -> ScriptItem {
        ScriptItem(id: "\(sc.index)", number: "\(sc.index + 1)", name: sc.name.isEmpty ? L.s("Scene \(sc.index + 1)", "シーン \(sc.index + 1)") : sc.name)
    }

    private func nowItem(_ sc: LiveScene) -> ScriptItem {
        var i = item(sc)
        let t = model.live.sceneTime(sc.index)
        i.left = t?.left
        i.played = t?.played
        return i
    }

    // MARK: QLab

    private func qlab(_ now: Date) -> some View {
        let cues = model.qlabCues
        let st = model.qlabStatus
        let running = st?.running ?? []
        let ids = Set(running.map(\.uniqueID))
        let next = model.qlabNext
        let nextAt = next.flatMap { n in cues.firstIndex { $0.uniqueID == n.uniqueID } }
        let from = cues.firstIndex { ids.contains($0.uniqueID) } ?? nextAt ?? cues.count
        let after = nextAt.map { $0 + 1 } ?? cues.count
        func item(_ c: QLabCue) -> ScriptItem {
            ScriptItem(id: c.uniqueID, number: c.number.isEmpty ? "–" : c.number, name: c.name.isEmpty ? L.s("(no name)", "（名前なし）") : c.name,
                       note: c.duration.flatMap { $0 > 0 ? formatQLabDuration($0) : nil })
        }
        return ScriptView(past: cues.prefix(from).filter { $0.uniqueID != next?.uniqueID }.suffix(3).map(item),
                          now: running.map { r in
                              let left = model.qlabLeft(r, now: now)
                              let d = r.duration ?? 0
                              return ScriptItem(id: r.uniqueID, number: r.number.isEmpty ? "–" : r.number,
                                                name: r.name.isEmpty ? L.s("(no name)", "（名前なし）") : r.name,
                                                left: d > 0 ? left : nil, played: d > 0 ? left.map { 1 - $0 / d } : nil,
                                                note: r.paused ? L.s("Paused", "一時停止中") : L.s("Running", "動作中"))
                          },
                          next: next.map(item),
                          later: cues.dropFirst(after).filter { !ids.contains($0.uniqueID) }.prefix(6).map(item),
                          nothingNow: L.s("No cue running", "動いているキューはありません"),
                          nothingNext: L.s("Nothing standing by", "待機中のキューはありません"))
    }
}

extension LiveState {
    /// Time left and share played of a playing scene: its clip with the longest time left.
    func sceneTime(_ scene: Int) -> (left: Double, played: Double)? {
        let t = tracks.filter { $0.playingSlot == scene }
            .compactMap { t in secondsLeft(track: t.index).map { (track: t.index, left: $0) } }
            .max { $0.left < $1.left }
        guard let t, let p = progress[t.track], p.count == 2, p[1] > 0 else { return nil }
        return (t.left, p[0] / p[1])
    }
}

/// GO for what the Mac drives.
struct ShowGoKey: View {
    @EnvironmentObject var model: RemoteModel

    var body: some View {
        let answers = model.isConnected && model.lostAt == nil
        if model.qlabOn {
            let next = model.qlabNext
            GoKey(title: next?.title, enabled: answers && next != nil && model.qlabStatus?.state.canControl == true) { model.qlabGo() }
        } else {
            let live = model.live
            let sel = live.song.selectedScene
            let next = live.scenes.indices.contains(sel) ? live.scenes[sel] : nil
            GoKey(title: next.map { "\($0.index + 1) \($0.name)" }, enabled: answers && next != nil) {
                if let next { model.go(scene: next.index) }
            }
        }
    }
}

/// Back and Next (they only choose, on both Macs), and Stop where the bar above has none.
struct GoStepRow: View {
    @EnvironmentObject var model: RemoteModel
    var withStop: Bool
    var height: CGFloat = 48

    var body: some View {
        HStack(spacing: 8) {
            step(L.s("Back", "前へ"), -1)
            step(L.s("Next", "次へ"), 1)
            if withStop {
                HoldKey(title: L.s("Stop", "停止"), minHeight: height,
                        spoken: L.s("Stop on both Macs", "2台とも停止")) {
                    if model.qlabOn { model.qlab(QLabCommand(action: .hardStop)) } else { model.run(.stop) }
                }
                .layoutPriority(1)
            }
        }
    }

    private func step(_ title: String, _ by: Int) -> some View {
        let to = model.live.song.selectedScene + by
        return Button {
            if model.qlabOn {
                model.qlab(QLabCommand(action: by < 0 ? .playheadPrevious : .playheadNext))
            } else {
                model.run(.selectScene(to))
            }
        } label: {
            Text(title).font(.headline).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
        }
        .buttonStyle(TKButtonStyle(minHeight: height, padding: 8))
        .disabled(!model.qlabOn && !model.live.scenes.indices.contains(to))
        .accessibilityHint(L.s("Only chooses, does not play", "選ぶだけで、鳴らしません"))
    }
}
