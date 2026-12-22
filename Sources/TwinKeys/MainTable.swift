#if os(macOS)
import SwiftUI
import TwinKeysCore

/// The two Macs side by side, the sending (main) Mac on the left.
struct MainTable: View {
    let state: ViewState
    let actions: ViewActions
    private var t: Strings { state.t }
    private var mineFirst: Bool { state.sendKeys }

    var body: some View {
        VStack(spacing: 0) {
            titles
            line
            if state.lastCue != nil || !state.cueKeys.isEmpty { cueRow; line }
            row(t.rowLive, state.liveCell(mine: true), state.liveCell(mine: false))
            line
            if state.target.drivesQLab {
                row("QLab", state.qlabCell(mine: true), state.qlabCell(mine: false))
                line
                if let mine = state.qlabLastCell(mine: true), let other = state.qlabLastCell(mine: false) {
                    row(t.rowQLabLast, mine, other)
                    line
                }
            }
            if state.deskSettings.enabled {
                row(t.deskRow(state.deskSettings.model.shortName), state.deskCell(mine: true), state.deskCell(mine: false))
                line
            }
            RemoteRow(state: state, actions: actions)
            line
            CueKeyRow(state: state, actions: actions)
        }
        .padding(.top, 2)
    }

    private var line: some View { Hairline().padding(.horizontal, Theme.outerPadding) }

    // MARK: Column titles

    private var titles: some View {
        let mine = title(t.thisMac, state.myRole, silent: false)
        let other = title(state.peerName, state.peerRole, silent: state.peerIsSilent)
        return TableRow(label: "") {
            if mineFirst { mine; other } else { other; mine }
        }
        .frame(minHeight: 70)
    }

    private func title(_ name: String, _ role: String, silent: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name).font(.system(size: Theme.columnTitle, weight: .bold)).lineLimit(2).truncationMode(.middle)
                .help(name)
            Text(role).font(.system(size: Theme.body, weight: silent ? .semibold : .regular))
                .foregroundStyle(silent ? Theme.warning : Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(silent ? Theme.warning : Theme.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Rows

    @ViewBuilder private var cueRow: some View {
        if let c = state.lastCue {
            row(t.lastCue, sub: t.cueCountShort(c.label, c.count), state.cueCell(mine: true), state.cueCell(mine: false))
                .frame(minHeight: 74)
                .help(t.cueCount(c.count))
        } else {
            WideRow(label: t.lastCue, cell: .quiet(!state.sendKeys && state.receiveNotes ? t.noCueReceivedYet : t.noCueYet))
        }
    }

    private func row(_ label: String, sub: String = "", _ mine: TableCell, _ other: TableCell) -> some View {
        TableRow(label: label, sub: sub) {
            CellView(cell: mineFirst ? mine : other)
            CellView(cell: mineFirst ? other : mine)
        }
        // One element per row: "Live. This Mac: Running. Backup Stage Mac: Running".
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t.rowSpoken(label, sub, t.thisMac, mine.spoken, state.peerName, other.spoken))
    }
}

/// Row name on the left, then the cells.
struct TableRow<Cells: View>: View {
    let label: String
    var sub = ""
    @ViewBuilder let cells: Cells

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(label).font(.system(size: Theme.body))
                if !sub.isEmpty { Text(sub).font(.system(size: Theme.caption)).monospacedDigit() }
            }
            .foregroundStyle(Theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: Theme.labelColumn - 10, alignment: .leading)
            cells
        }
        .padding(.vertical, 8)
        .frame(minHeight: 42)
        .padding(.leading, 24)
        .padding(.trailing, Theme.outerPadding)
    }
}

/// A row about both Macs together, or about this Mac alone.
struct WideRow: View {
    let label: String
    var sub = ""
    let cell: TableCell

    var body: some View {
        TableRow(label: label, sub: sub) { CellView(cell: cell) }
            .accessibilityElement(children: .combine)
    }
}

struct CellView: View {
    let cell: TableCell

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !cell.text.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    if let mark = cell.mark { StatusMark(ok: mark) }
                    Text(cell.text)
                        .font(.system(size: cell.big ? Theme.headline : Theme.cellText,
                                      weight: cell.big ? .bold : cell.tone == .warning ? .semibold : .regular))
                        .lineLimit(cell.big ? 2 : 4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(cell.tone.color)
                .help(cell.text)
            }
            if !cell.note.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    if let mark = cell.noteMark { StatusMark(ok: mark) }
                    Text(cell.note).font(.system(size: 12.5)).fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(cell.noteTone.color)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The iPhones and their Apple Watch. Clicking opens Settings, where the allowed devices are.
struct RemoteRow: View {
    let state: ViewState
    let actions: ViewActions
    private var t: Strings { state.t }

    var body: some View {
        SettingsButton(open: actions.openSettings) {
            WideRow(label: t.rowRemote, cell: state.remoteCell).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(t.linkOpensSettings)
        .help(t.linkOpensSettings)
    }
}

/// The cue keys, whether pressing them works, and the switch for sending.
struct CueKeyRow: View {
    let state: ViewState
    let actions: ViewActions
    private var t: Strings { state.t }

    var body: some View {
        TableRow(label: t.cueKeysTitle) {
            VStack(alignment: .leading, spacing: 6) {
                if state.cueKeys.isEmpty {
                    CellView(cell: .quiet(t.cueKeysNone))
                } else {
                    keys
                    CellView(cell: TableCell(text: "", note: state.keyLine.text, noteTone: state.keyLine.tone, noteMark: state.keyLine.mark))
                }
                if state.sendKeys && !state.keyCapture {
                    Button(t.keyCaptureMenuOn) { actions.setKeyCapture(true) }
                        .buttonStyle(TKButtonStyle())
                        .help(t.keyCaptureHelp)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .contain)
            Toggle(t.sendMyKeys, isOn: Binding(get: { state.sendKeys }, set: actions.setSendKeys))
                .toggleStyle(TKSwitchStyle())
                .accessibilityHint(t.sendMyKeysHint)
                .help(t.sendMyKeys)
        }
        .padding(.vertical, 5)
    }

    /// Many keys (A–Z, 0–9…): as many as fit, and a count.
    private var keys: some View {
        ViewThatFits(in: .horizontal) {
            caps(10); caps(8); caps(6); caps(4); caps(2)
        }
        .help(t.cueKeysChange)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state.cueKeys.map { $0.memo.isEmpty ? $0.label : "\($0.label) \($0.memo)" }.joined(separator: ", "))
    }

    private func caps(_ n: Int) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(state.cueKeys.prefix(n))) { k in
                KeyCap(label: k.label).fixedSize().help(k.memo.isEmpty ? noteName(k.note) : k.memo)
            }
            if state.cueKeys.count > n {
                Text("+\(state.cueKeys.count - n)").font(.system(size: Theme.caption, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary).fixedSize()
            }
        }
    }
}
#endif
