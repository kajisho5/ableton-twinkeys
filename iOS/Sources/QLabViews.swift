import SwiftUI
import TwinKeysCore

// QLab mode on the iPhone and iPad (docs/design-qlab.md 4.2), in the look of docs/design-review-2026-12.md.
// GO is the same screen as Live's (GoView.swift).

extension QLabCueType {
    /// The kind of cue in words.
    var word: String {
        switch self {
        case .audio: return L.s("Audio", "オーディオ")
        case .fade: return L.s("Fade", "フェード")
        case .group: return L.s("Group", "グループ")
        case .memo: return L.s("Memo", "メモ")
        case .network: return L.s("Network", "ネットワーク")
        default: return short
        }
    }
}

/// The cue list (in place of Session and Mixer in QLab mode). A tap moves the playhead there on both
/// Macs (never GO); under the show lock it takes a 0.5 s press.
struct QLabCueListView: View {
    @EnvironmentObject var model: RemoteModel
    @State private var search = ""
    @State private var follow = true

    private var cues: [QLabCue] {
        let q = search.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return model.qlabCues }
        return model.qlabCues.filter { $0.number.localizedCaseInsensitiveContains(q) || $0.name.localizedCaseInsensitiveContains(q) }
    }

    var body: some View {
        GeometryReader { geo in
            // On an iPhone the kind of cue gives way to its name.
            let roomy = geo.size.width > 600
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    FindField(prompt: L.s("Number or name", "番号か名前"), text: $search)
                    FollowKey(isOn: $follow, hint: L.s("Follows the playhead", "再生位置に付いていきます"))
                }
                .frame(maxWidth: roomy ? 420 : .infinity)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 6)
                Text(model.locked ? L.s("Hold a cue 0.5 s to make it next. It does not play.", "本番ロック中は、0.5秒の長押しで次のキューにします。鳴りません。")
                                  : L.s("Tap a cue to make it next. It does not play.", "タップしたキューを次にします。鳴りません。"))
                    .font(.footnote).foregroundStyle(TK.sub).lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.bottom, 8)
                ScrollViewReader { proxy in
                    ScrollView {
                        TimelineView(.periodic(from: .now, by: 0.5)) { ctx in
                            LazyVStack(spacing: 0) {
                                ForEach(cues) { c in row(c, now: ctx.date, roomy: roomy).id(c.uniqueID) }
                            }
                        }
                    }
                    .onAppear { scroll(proxy) }
                    .onChange(of: model.qlabStatus?.playheadID) { _, _ in scroll(proxy) }
                }
            }
        }
    }

    private func scroll(_ proxy: ScrollViewProxy) {
        guard follow, search.isEmpty, let id = model.qlabStatus?.playheadID else { return }
        withAnimation { proxy.scrollTo(id, anchor: .center) }
    }

    private func row(_ c: QLabCue, now: Date, roomy: Bool) -> some View {
        let running = model.qlabStatus?.running.first { $0.uniqueID == c.uniqueID }
        let isNext = model.qlabStatus?.playheadID == c.uniqueID
        let index = model.qlabCues.firstIndex { $0.uniqueID == c.uniqueID } ?? 0
        let nextIndex = model.qlabCues.firstIndex { $0.uniqueID == model.qlabStatus?.playheadID } ?? Int.max
        let done = running == nil && !isNext && index < nextIndex
        let left = running.flatMap { model.qlabLeft($0, now: now) }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(c.number.isEmpty ? "–" : c.number).font(.callout.weight(running != nil || isNext ? .semibold : .regular)).monospacedDigit()
                    .foregroundStyle(running != nil ? TK.text : TK.sub).lineLimit(1).minimumScaleFactor(0.6).frame(width: 46)
                Text(c.name.isEmpty ? L.s("(no name)", "（名前なし）") : c.name)
                    .font(running != nil || isNext ? .body.weight(.semibold) : .body)
                    .foregroundStyle(done ? TK.faint : TK.text).lineLimit(1).minimumScaleFactor(0.75)
                    .padding(.leading, CGFloat(min(c.depth, 4)) * 16)
                Spacer(minLength: 6)
                if roomy { Text(c.type.word).font(.subheadline).foregroundStyle(done ? TK.faint : TK.sub).lineLimit(1).frame(width: 110, alignment: .leading) }
                Group {
                    if let left {
                        Text(timeText(left)).font(.title3.weight(.semibold)).foregroundStyle(TK.text)
                    } else if let r = running {
                        Text(r.paused ? L.s("Paused", "一時停止中") : L.s("Running", "動作中")).font(.subheadline).foregroundStyle(TK.text)
                    } else {
                        Text((isNext ? L.s("Next", "次") + "  " : "") + (c.duration.map { $0 > 0 ? formatQLabDuration($0) : L.s("Loop", "ループ") } ?? ""))
                            .font(.subheadline.weight(isNext ? .semibold : .regular)).foregroundStyle(done ? TK.faint : TK.sub)
                    }
                }
                .monospacedDigit().lineLimit(1).fixedSize()
            }
            if let left, let d = running?.duration, d > 0 { TimeBar(value: 1 - left / d).padding(.leading, 54) }
        }
        .padding(.leading, 10).padding(.trailing, 20).padding(.vertical, 8)
        .frame(minHeight: 50)
        .background(running != nil ? TK.face : TK.ground)
        .overlay {
            if isNext { RoundedRectangle(cornerRadius: 8).strokeBorder(TK.edge, lineWidth: 1.5).padding(.horizontal, 6) }
        }
        .overlay(alignment: .bottom) { if running == nil && !isNext { TK.face.frame(height: TK.hairline).padding(.horizontal, 20) } }
        .contentShape(Rectangle())
        // A tap moves the playhead (both Macs); under the show lock a 0.5 s press (no slip of the finger).
        .onTapGesture { if !model.locked { move(c) } }
        .onLongPressGesture(minimumDuration: 0.5) { if model.locked { move(c) } }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(L.s("Moves the playhead here on both Macs (does not GO)", "2台とも再生位置をここへ移します（GO はしません）"))
    }

    private func move(_ c: QLabCue) {
        guard !c.number.isEmpty else { model.lastResult = "qlab_no_number"; return }
        model.qlab(QLabCommand(action: .setPlayhead, cueNumber: c.number))
    }
}

/// Beside GO on an iPad: is the backup's QLab the same, and did the last command reach both.
struct QLabSideNotes: View {
    @EnvironmentObject var model: RemoteModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(L.s("The backup's QLab", "バックアップの QLab")).font(.footnote).foregroundStyle(TK.sub)
                if let b = model.qlabStatus?.backup, b.supported {
                    line(b.sameCues != false, b.sameCues == true ? L.s("Same cue list (\(b.cueCount))", "キューの一覧が同じ（\(b.cueCount) 個）")
                        : b.sameCues == false ? L.s("The cue list is different", "キューの一覧が違います") : L.s("Comparing the cue lists", "キューの一覧を確かめています"),
                         sure: b.sameCues != nil)
                    line(b.samePlayhead != false, b.samePlayhead == true ? L.s("Same next cue (\(b.playheadNumber ?? "–"))", "次のキューが同じ（\(b.playheadNumber ?? "–")）")
                        : b.samePlayhead == false ? L.s("Its next cue is \(b.playheadNumber ?? "–")", "次のキューが \(b.playheadNumber ?? "–") です") : L.s("Next cue not known", "次のキューは不明です"),
                         sure: b.samePlayhead != nil)
                    if !b.showMode { line(false, L.s("Not in Show Mode", "本番モードではありません"), sure: true) }
                } else {
                    line(false, model.qlabStatus?.backup == nil ? L.s("No backup linked", "バックアップ未接続")
                        : L.s("The backup's TwinKeys cannot drive QLab", "バックアップの TwinKeys は QLab を動かせません"), sure: true)
                }
            }
            if let l = model.qlabStatus?.last {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L.s("Last command", "直前の操作")).font(.footnote).foregroundStyle(TK.sub)
                    Text([l.action == .go || l.action == .goCue ? "GO" : l.action.name, l.number ?? "", l.name ?? ""].filter { !$0.isEmpty }.joined(separator: " "))
                        .font(.headline).foregroundStyle(TK.text).lineLimit(2)
                    line(l.main == "delivered", L.s("Main", "メイン"), sure: true)
                    line(l.backup == "delivered" || l.backup == "corrected" || l.backup == "waiting", L.s("Backup", "バックアップ"), sure: l.backup != "waiting")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func line(_ ok: Bool, _ text: String, sure: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: !sure ? "ellipsis" : ok ? "checkmark" : "xmark").font(.footnote.weight(.bold)).frame(width: 16)
            Text(text).font(.subheadline.weight(.semibold)).lineLimit(2)
        }
        .foregroundStyle(!ok ? TK.warn : sure ? TK.text : TK.sub)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityValue(!sure ? L.s("checking", "確認中") : ok ? "OK" : L.s("needs attention", "確認が必要"))
    }
}

/// In the top bar: the workspace and list, and how many cues run. Cut when long: it must never push PANIC
/// or the show lock off the screen.
struct QLabWorkspaceText: View {
    @EnvironmentObject var model: RemoteModel
    var body: some View {
        let st = model.qlabStatus
        let n = st?.running.count ?? 0
        VStack(alignment: .leading, spacing: 1) {
            Text(st?.workspaceName ?? "—").font(.footnote.weight(.semibold)).foregroundStyle(TK.text)
            Text(L.s("\(st?.listName ?? "—"), \(n) running", "\(st?.listName ?? "—")、\(n) 個が動作中")).font(.footnote).foregroundStyle(TK.sub)
        }
        .lineLimit(1).truncationMode(.middle)
        .frame(width: 190, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// PANIC (both Macs): QLab's panic; pressed again during the fade, QLab stops at once.
struct QLabPanicButton: View {
    @EnvironmentObject var model: RemoteModel
    var body: some View {
        Button { model.qlab(QLabCommand(action: .panic)); if model.target == .both { model.allNotesOff() } } label: {
            Text(model.target == .both ? L.s("All Notes Off + PANIC", "全ノートオフ＋PANIC") : L.s("PANIC (both)", "PANIC（2台）"))
                .font(.subheadline.weight(.bold)).lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.center)
        }
        .buttonStyle(TKButtonStyle(kind: .stop))
        .accessibilityHint(L.s("Panic on both Macs' QLab. Press again to stop at once.", "2台の QLab を Panic。もう一度押すとすぐ止まります"))
    }
}
