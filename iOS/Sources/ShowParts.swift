import SwiftUI
import TwinKeysCore

// Parts of the show screens (docs/design-review-2026-12.md): the script, GO, the hold keys and the
// words for the two Macs. Used by GO, the wide iPad screen and QLab mode.

/// "0:26" (the script shows no minus sign; VoiceOver says "left").
func timeText(_ seconds: Double) -> String {
    let t = formatTimeLeft(max(0, seconds))
    return t.hasPrefix("-") ? String(t.dropFirst()) : t
}

/// Do cues reach both Macs? `problem` says in one sentence what does not work (nil: all is well).
struct BothMacs {
    var main: Bool
    var backup: Bool
    var problem: String?

    @MainActor init(_ model: RemoteModel) {
        guard model.isConnected, model.lostAt == nil else {
            // The main does not answer: "backup" is then whether that Mac is seen on the network.
            main = false
            backup = model.backupMac != nil
            // The band under the top bar says that it does not answer; this says how old the script is.
            problem = L.s("The last state from the main Mac", "メインから最後に届いた状態です")
            return
        }
        let st = model.status
        let q = model.qlabOn ? model.qlabStatus : nil
        let linked = st?.backupLinked ?? false
        let mainLive = model.qlabOnly || st?.mainLiveConnected == true
        let backupLive = model.qlabOnly || st?.backupLiveConnected == true
        let mainQLab = !model.qlabOn || q?.state.canControl == true
        let backupQLab = !model.qlabOn || q?.backup?.state.canControl == true
        main = mainLive && mainQLab
        backup = linked && backupLive && backupQLab
        if !mainLive {
            problem = L.s("The main Mac's Live is not answering", "メインの Live が応答しません")
        } else if !mainQLab {
            problem = L.s("The main Mac's QLab is not connected", "メインの QLab につながっていません")
        } else if !linked {
            problem = L.s("The backup Mac is not linked", "バックアップの Mac とつながっていません")
        } else if !backupLive {
            problem = L.s("The backup's Live is not answering", "バックアップの Live が応答しません")
        } else if !backupQLab {
            problem = q?.backup?.supported == false
                ? L.s("The backup's TwinKeys cannot drive QLab", "バックアップの TwinKeys は QLab を動かせません")
                : L.s("The backup's QLab is not connected", "バックアップの QLab につながっていません")
        } else {
            problem = nil
        }
    }
}

/// The line under the row that plays: what is wrong, or that both Macs are there.
struct LinkLine: View {
    @EnvironmentObject var model: RemoteModel
    var body: some View {
        let link = BothMacs(model)
        if let p = link.problem {
            Text(p).font(.footnote.weight(.semibold)).foregroundStyle(TK.warn).lineLimit(2).minimumScaleFactor(0.8)
        } else if model.qlabOn, let b = model.qlabStatus?.backup, b.samePlayhead == false {
            Text(L.s("The backup stands by on \(b.playheadNumber ?? "—")", "バックアップの次のキューは \(b.playheadNumber ?? "—") です"))
                .font(.footnote.weight(.semibold)).foregroundStyle(TK.warn).lineLimit(2).minimumScaleFactor(0.8)
        } else {
            let ms = model.status?.latencyMs.map { L.s(" (\(Int($0.rounded())) ms)", "（\(Int($0.rounded())) ms）") } ?? ""
            Text(L.s("Both Macs connected", "2台ともつながっています") + ms).font(.footnote).foregroundStyle(TK.sub).lineLimit(1).minimumScaleFactor(0.8)
        }
    }
}

// MARK: - The script

struct ScriptItem: Identifiable {
    var id: String
    var number: String
    var name: String
    /// Seconds left and the share played (0...1), when known.
    var left: Double? = nil
    var played: Double? = nil
    /// At the right of the row when there is no time ("loop", "0:12").
    var note: String? = nil
}

/// The script around now: rows already played, the one (or ones) playing, the next one, and what follows.
struct ScriptView: View {
    var past: [ScriptItem]
    var now: [ScriptItem]
    var next: ScriptItem?
    var later: [ScriptItem]
    /// Shown when nothing plays, and when nothing stands by.
    var nothingNow: String
    var nothingNext: String
    /// Tempo and position (Live), at the right under the row that plays.
    var detail: String? = nil

    var body: some View {
        // As many rows as the height allows; what plays and what is next always stay.
        ViewThatFits(in: .vertical) {
            rows(3, 6); rows(2, 5); rows(2, 4); rows(2, 3); rows(1, 3); rows(1, 2); rows(1, 1); rows(0, 1); rows(0, 0)
            ScrollView { rows(0, 0) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func rows(_ before: Int, _ after: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(past.suffix(before)) { quiet($0, TK.faint) }
            nowBlock
            nextRow
            ForEach(later.prefix(after)) { quiet($0, TK.sub) }
        }
    }

    private func number(_ n: String, _ style: Font.TextStyle, _ color: Color) -> some View {
        Text(n).font(.system(style, weight: .semibold)).monospacedDigit().foregroundStyle(color)
            .lineLimit(1).minimumScaleFactor(0.6).frame(width: 42)
    }

    private func quiet(_ i: ScriptItem, _ color: Color) -> some View {
        HStack(spacing: 6) {
            number(i.number, .subheadline, color)
            Text(i.name).font(.callout).foregroundStyle(color).lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    private var nowBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let first = now.first {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    number(first.number, .title3, TK.text)
                    Text(first.name).font(.title2.weight(.semibold)).foregroundStyle(TK.text).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 8)
                    if let left = first.left {
                        Text(timeText(left)).font(.system(.largeTitle, weight: .bold)).monospacedDigit().foregroundStyle(TK.text)
                            .lineLimit(1).fixedSize()
                            .accessibilityLabel(L.s("\(timeText(left)) left", "残り \(timeText(left))"))
                    } else if let note = first.note {
                        Text(note).font(.subheadline).foregroundStyle(TK.sub).lineLimit(1)
                    }
                }
                .accessibilityElement(children: .combine)
                if let played = first.played { TimeBar(value: played).padding(.leading, 48) }
            } else {
                Text(nothingNow).font(.title3.weight(.semibold)).foregroundStyle(TK.sub).padding(.leading, 48)
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                LinkLine()
                Spacer(minLength: 4)
                if let detail { Text(detail).font(.footnote).monospacedDigit().foregroundStyle(TK.sub).lineLimit(1).fixedSize() }
            }
            .padding(.leading, 48)
            ForEach(now.dropFirst().prefix(2)) { o in
                HStack(spacing: 6) {
                    number(o.number, .subheadline, TK.text)
                    Text(o.name).font(.callout.weight(.semibold)).foregroundStyle(TK.text).lineLimit(1)
                    Spacer(minLength: 8)
                    Text(o.left.map(timeText) ?? o.note ?? "").font(.callout).monospacedDigit().foregroundStyle(TK.sub).lineLimit(1)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.leading, 10).padding(.trailing, 20).padding(.vertical, 12)
        .background(TK.face)
    }

    private var nextRow: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if let n = next {
                    number(n.number, .title3, TK.text)
                    Text(n.name).font(.title3.weight(.semibold)).foregroundStyle(TK.text).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 8)
                    Text(L.s("Next", "次") + (n.note.map { "  \($0)" } ?? "")).font(.subheadline.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(TK.sub).lineLimit(1).fixedSize()
                } else {
                    Text(nothingNext).font(.headline).foregroundStyle(TK.sub).padding(.leading, 48)
                    Spacer(minLength: 0)
                }
            }
            .padding(.leading, 10).padding(.trailing, 20).padding(.vertical, 13)
            .accessibilityElement(children: .combine)
            TK.line.frame(height: TK.hairline).padding(.horizontal, 20)
        }
    }
}

// MARK: - Keys

/// GO, with what it plays and where it goes written on it.
struct GoKey: View {
    /// "4 SE Rain"; nil: nothing to play.
    var title: String?
    var enabled: Bool
    var action: () -> Void
    @EnvironmentObject var model: RemoteModel

    var body: some View {
        let link = BothMacs(model)
        Button(action: action) {
            VStack(spacing: 4) {
                Text("GO").font(.system(size: 76, weight: .heavy)).lineLimit(1).minimumScaleFactor(0.4)
                    .foregroundStyle(enabled ? TK.text : TK.faint)
                Text(caption(link)).font(.callout.weight(.semibold)).multilineTextAlignment(.center)
                    .foregroundStyle(enabled && link.main && !link.backup ? TK.warn : TK.sub)
                    .lineLimit(2).minimumScaleFactor(0.7)
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .goKey(enabled: enabled, radius: 18)
            .contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(GoPressStyle())
        .disabled(!enabled)
        .accessibilityLabel(title == nil ? "GO" : "GO: \(caption(link))")
    }

    private func caption(_ link: BothMacs) -> String {
        guard model.isConnected, model.lostAt == nil else {
            return L.s("Cannot be pressed until the Mac answers", "つながるまで押せません")
        }
        guard let title else { return L.s("Nothing stands by", "次はありません") }
        guard enabled, link.main else { return title }
        return link.backup ? L.s("Plays \(title)", "\(title) を再生") : L.s("Plays \(title) on the main only", "\(title) を、メインだけで再生")
    }

    private struct GoPressStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
        }
    }
}

/// A key that needs a long press (a touch by accident must not stop the show).
struct HoldKey: View {
    let title: String
    var minHeight: CGFloat = 48
    /// "Stop" over "hold" instead of "Stop (hold)" on one line.
    var stacked = false
    var spoken: String? = nil
    let action: () -> Void

    var body: some View {
        Group {
            if stacked {
                VStack(spacing: 0) {
                    Text(title).font(.subheadline.weight(.semibold))
                    Text(L.s("hold", "長押し")).font(.caption2).foregroundStyle(TK.sub)
                }
            } else {
                Text(L.s("\(title) (hold)", "\(title)（長押し）")).font(.subheadline.weight(.semibold))
            }
        }
        .foregroundStyle(TK.text).lineLimit(1).minimumScaleFactor(0.7)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, minHeight: minHeight)
        .tkPanel()
        .contentShape(Rectangle())
        .onLongPressGesture(minimumDuration: 0.5, perform: action)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L.s("\(spoken ?? title) (long press)", "\(spoken ?? title)（長押し）"))
        .accessibilityAddTraits(.isButton)
        // No one-tap accessibility action: with VoiceOver, double-tap and hold (same safety as the touch).
        .accessibilityHint(L.s("Double-tap and hold", "ダブルタップして長押し"))
    }
}

/// The key pressed last and whether it reached both Macs.
struct LastCueLine: View {
    @EnvironmentObject var model: RemoteModel
    var body: some View {
        let c = model.status?.lastCue
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L.s("Last cue", "直前のキュー")).font(.caption).foregroundStyle(TK.sub)
                Text(c.map { $0.memo.isEmpty ? $0.label : $0.memo } ?? L.s("None yet", "まだありません"))
                    .font(.title3.weight(.semibold)).foregroundStyle(c == nil ? TK.sub : TK.text).lineLimit(1).minimumScaleFactor(0.7)
                if let c {
                    Text(L.s("\(c.label) key, no. \(c.count) since connecting", "\(c.label) キー、接続してから \(c.count) 回目"))
                        .font(.caption).foregroundStyle(TK.sub).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if let d = c?.delivery {
                let ok = d == "delivered", wait = d == "waiting"
                Label(ok ? L.s("Reached both Macs", "2台に届きました") : wait ? L.s("Checking", "確認中")
                        : d == "notConnected" ? L.s("Backup not linked", "バックアップ未接続") : L.s("Not confirmed on the backup", "バックアップに届いた確認なし"),
                      systemImage: ok ? "checkmark" : wait ? "ellipsis" : "xmark")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(ok ? TK.text : wait ? TK.sub : TK.warn)
                    .lineLimit(2).minimumScaleFactor(0.7)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
