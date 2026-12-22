#if os(macOS)
import SwiftUI
import TwinKeysCore

// 2.4 console takeover (experimental): docs/design-v2.4-ql.md, docs/design/review-2026-12/all-mac-desk.png.

/// The window's banner after a takeover or restore (or when the console could not be moved).
struct DeskBanner: View {
    let desk: DeskSnapshot
    let t: Strings
    let onRestore: () -> Void
    let onDismiss: () -> Void

    static func shows(_ d: DeskSnapshot) -> Bool { d.move != nil || d.refusal != nil || d.canRestore }

    var body: some View {
        Notice(title: title, lines: lines, warning: hasProblem) { button }
    }

    @ViewBuilder private var button: some View {
        if desk.canRestore {
            Button(t.deskRestore, action: onRestore).buttonStyle(TKButtonStyle())
        } else if canHide {
            Button(t.deskHide, action: onDismiss).buttonStyle(TKButtonStyle())
        }
    }

    /// Not while the faders move or are being read back.
    private var canHide: Bool {
        guard let m = desk.move else { return true }
        return !m.running && m.check != DeskCheck.waiting
    }

    private var title: String {
        if let r = desk.refusal { return t.deskRefused(r) }
        guard let m = desk.move else { return t.deskSwitched(0) }
        switch m.kind {
        case .takeover: return m.running ? t.deskSwitching(m.fade) : t.deskSwitched(m.fade)
        case .restore: return m.running ? t.deskRestoring : t.deskRestored(m.fade)
        }
    }

    private var lines: [NoticeLine] {
        guard desk.refusal == nil, let m = desk.move else { return [] }
        var out: [NoticeLine] = []
        if m.kind == .takeover && !m.readLevels { out.append(NoticeLine(text: t.deskFixedUsed, warning: false)) }
        switch m.check {
        case .waiting: if !m.running { out.append(NoticeLine(text: t.deskCheckWaiting, warning: false)) }
        case .ok: out.append(NoticeLine(text: t.deskCheckOK, warning: false))
        case .notPossible: out.append(NoticeLine(text: t.deskCheckNotPossible, warning: false))
        case .interrupted: out.append(NoticeLine(text: t.deskCheckInterrupted, warning: true))
        case let .mismatches(list): out += list.map { NoticeLine(text: t.deskMismatch($0), warning: true) }
        }
        return out
    }

    private var hasProblem: Bool {
        if desk.refusal != nil { return true }
        guard let check = desk.move?.check else { return false }
        if case .interrupted = check { return true }
        if case .mismatches = check { return true }
        return false
    }
}

/// What Settings > Console (Yamaha) can ask the app to do.
struct DeskSettingsActions {
    var update: (DeskSettings) -> Void = { _ in }
    /// Asks first before switching to automatic.
    var setTrigger: (DeskTrigger) -> Void = { _ in }
    var check: () -> Void = {}
}

/// Settings > Console (Yamaha), laid out as docs/design/review-2026-12/all-mac-desk.png: one
/// assignment per row, the main Mac's channel first, then the backup's, then the level.
struct DeskSettingsPage: View {
    let state: ViewState
    let actions: DeskSettingsActions
    private var t: Strings { state.t }
    private var d: DeskSettings { state.deskSettings }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Group {
                VStack(alignment: .leading, spacing: 8) {
                    modelAndAddress
                    status
                }
                DeskChannelTable(state: state, actions: actions)
                triggerChoice
                fadeChoice
                Toggle(t.deskPullMain, isOn: binding(\.pullMainToMinusInfinity)).toggleStyle(TKCheckboxStyle())
                unreadable
            }
            .disabled(!d.enabled)
            VStack(alignment: .leading, spacing: 4) {
                Toggle(t.deskExperimental, isOn: binding(\.enabled)).toggleStyle(TKCheckboxStyle())
                note(t.deskOnlyFaders)
            }
        }
        .font(.system(size: Theme.body))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func note(_ s: String) -> some View {
        Text(s).font(.system(size: Theme.caption)).foregroundStyle(Theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func binding(_ key: WritableKeyPath<DeskSettings, Bool>) -> Binding<Bool> {
        Binding(get: { d[keyPath: key] }, set: { (v: Bool) in
            var n = d
            n[keyPath: key] = v
            actions.update(n)
        })
    }

    private func heading(_ s: String) -> some View {
        Text(s).font(.system(size: Theme.cellText, weight: .bold)).accessibilityAddTraits(.isHeader)
    }

    // MARK: Model, address, check

    private var modelAndAddress: some View {
        HStack(alignment: .center, spacing: 10) {
            Text(t.deskModel).foregroundStyle(Theme.textSecondary)
            DeskMenu(label: t.deskModel, value: d.model.displayName) {
                Picker(t.deskModel, selection: modelBinding) {
                    ForEach(DeskModel.allCases) { m in Text(m.displayName).tag(m) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            .frame(width: 130)
            Text(t.deskAddress).foregroundStyle(Theme.textSecondary).padding(.leading, 10)
            DeskTextField(text: d.host, placeholder: "192.168.0.128") { (v: String) in
                var n = d
                n.host = v.trimmingCharacters(in: .whitespaces)
                actions.update(n)
            }
            .frame(width: 140)
            .accessibilityLabel(t.deskAddress)
            Button(t.deskCheck, action: actions.check)
                .buttonStyle(TKButtonStyle())
                .disabled(!state.deskActive)
            Spacer(minLength: 0)
        }
    }

    private var modelBinding: Binding<DeskModel> {
        Binding(get: { d.model }, set: { (m: DeskModel) in
            var n = d
            n.model = m
            actions.update(n)
        })
    }

    // MARK: Status

    private struct StatusInfo { var tone: Tone; var text: String; var detail: String?; var mark: Bool? }

    private var status: some View {
        let info = statusInfo
        return VStack(alignment: .leading, spacing: 3) {
            StatusLine(text: info.text, tone: info.tone, mark: info.mark)
            if let detail = info.detail { note(detail) }
            if !d.model.readVerified {
                StatusLine(text: t.deskReadUnverified(d.model.shortName), tone: .warning, mark: false)
            }
            if peerNotConnected {
                StatusLine(text: t.deskPeerNotConnected(otherName), tone: .warning, mark: false)
            }
            note(peerConnected ? t.deskPeerConnected(otherName) + t.s("  ·  ", "・") + t.deskPortNote : t.deskPortNote)
        }
    }

    private var otherName: String { state.deskOtherName ?? t.linkOtherMac }

    /// What the other Mac told about its own console link (nothing while it is not linked or runs
    /// an older version).
    private var peerConnected: Bool { d.enabled && state.peerDesk?.isConnected == true }
    private var peerNotConnected: Bool {
        guard d.enabled, let p = state.peerDesk else { return false }
        return p != .off && !p.isConnected
    }

    private var statusInfo: StatusInfo {
        let m = d.model.shortName
        func quiet(_ s: String) -> StatusInfo { StatusInfo(tone: .quiet, text: s) }
        func bad(_ s: String, _ detail: String? = nil) -> StatusInfo { StatusInfo(tone: .warning, text: s, detail: detail, mark: false) }
        if !d.enabled { return quiet(t.deskStatusOff) }
        if d.host.isEmpty { return quiet(t.deskStatusNoAddress) }
        if !d.hasValidHost { return bad(t.deskStatusBadAddress) }
        guard let snap = state.desk else { return quiet(t.deskStatusConnecting(m)) }
        switch snap.status {
        case .connecting: return quiet(t.deskStatusConnecting(m))
        case .checking: return quiet(t.deskStatusChecking)
        case .reading:
            let mine = t.deskStatusReading(m)
            return peerConnected ? StatusInfo(tone: .normal, text: t.deskBothConnected, detail: mine, mark: true)
                : StatusInfo(tone: .normal, text: mine, mark: true)
        case .stale: return bad(t.deskStatusStale(m))
        case let .fixedLevels(unconfirmed): return bad(t.deskStatusFixed, unconfirmed ? t.deskStatusFixedUnconfirmed : nil)
        case .cannotRead: return bad(t.deskStatusCannotRead)
        case .notReachable: return bad(t.deskStatusNotReachable(m), d.model.supportsOSC ? nil : t.deskStatusQLNoOther)
        }
    }

    // MARK: When levels cannot be read

    private var unreadable: some View {
        VStack(alignment: .leading, spacing: 4) {
            heading(t.deskUnreadableTitle)
            note(t.deskUnreadableLead)
            Toggle(t.deskUseFixed, isOn: binding(\.useFixedLevels)).toggleStyle(TKCheckboxStyle())
            note(t.deskUseFixedNote)
        }
    }

    // MARK: How to switch

    private var triggerChoice: some View {
        VStack(alignment: .leading, spacing: 2) {
            heading(t.deskWhenSwitching).padding(.bottom, 4)
            radio(.confirm, t.deskTriggerConfirm, t.deskTriggerConfirmDetail)
            radio(.automatic, t.deskTriggerAuto, t.deskTriggerAutoDetail)
        }
    }

    private func radio(_ value: DeskTrigger, _ title: String, _ detail: String) -> some View {
        let on = d.trigger == value
        return Button { actions.setTrigger(value) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: on ? "largecircle.fill.circle" : "circle").font(.system(size: 15))
                Text(title).font(.system(size: Theme.cellText, weight: .semibold)).frame(width: 110, alignment: .leading)
                Text(detail).foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(d.enabled ? Theme.textPrimary : Theme.textSecondary)
            .frame(minHeight: Theme.controlHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? AccessibilityTraits.isSelected : AccessibilityTraits())
    }

    // MARK: Fade

    private var fadeChoice: some View {
        VStack(alignment: .leading, spacing: 6) {
            heading(t.deskFade)
            HStack(spacing: 8) {
                ForEach(DeskSettings.fades, id: \.self) { f in fadeButton(f) }
            }
        }
    }

    private func setFade(_ f: Double) {
        var n = d
        n.fade = f
        actions.update(n)
    }

    private func fadeButton(_ f: Double) -> some View {
        let on = d.fade == f
        return Button { setFade(f) } label: {
            Text(t.deskFadeText(f)).frame(minWidth: 64)
        }
        .buttonStyle(TKButtonStyle(kind: on ? .primary : .normal))
        .accessibilityAddTraits(on ? AccessibilityTraits.isSelected : AccessibilityTraits())
    }
}

/// Column widths of the channel table.
private enum DeskColumn {
    static let kind: CGFloat = 80
    static let main: CGFloat = 170
    static let backup: CGFloat = 160
    static let level: CGFloat = 110
    static let number: CGFloat = 46
}

/// The channel table: the main Mac's channel, the backup Mac's channel, and the level now of the
/// main's channel (when levels are read) or the level to raise to (otherwise). The same table is on
/// both Macs.
private struct DeskChannelTable: View {
    let state: ViewState
    let actions: DeskSettingsActions
    private var t: Strings { state.t }
    private var d: DeskSettings { state.deskSettings }
    private var me: String { state.deskMeID }
    private var other: String { state.deskOtherID }
    /// The sounding channel is the main Mac's: this Mac's while it is the main.
    private var main: String { state.sendKeys ? me : other }
    private var backup: String { state.sendKeys ? other : me }
    private func name(_ id: String) -> String { id == me ? state.deskMeName : state.deskOtherName ?? t.linkOtherMac }

    /// Levels are shown only while they are being read.
    private var reading: Bool {
        guard let s = state.desk?.status else { return false }
        return s == .reading || s == .stale
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(t.deskMapping).font(.system(size: Theme.cellText, weight: .bold)).accessibilityAddTraits(.isHeader)
                .padding(.bottom, 6)
            if !d.rows.isEmpty { header; Hairline() }
            ForEach(Array(d.rows.enumerated()), id: \.element.id) { i, row in
                rowView(i, row)
                Hairline()
            }
            HStack(spacing: 14) {
                Button(t.deskAddRow, action: addRow)
                    .buttonStyle(TKButtonStyle())
                    .disabled(d.newRow(me: me, other: other) == nil)
                Text(t.deskRowHint).foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 12)
            ForEach(Array(d.problems(me: me, other: other).enumerated()), id: \.offset) { _, p in
                StatusLine(text: t.deskProblem(p, model: d.model.shortName), tone: .warning, mark: false).padding(.top, 6)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 0) {
            Text(t.deskColumnKind).frame(width: DeskColumn.kind, alignment: .leading)
            column(t.deskColumnMain, name(main)).frame(width: DeskColumn.main, alignment: .leading)
            column(t.deskColumnBackup, name(backup)).frame(width: DeskColumn.backup, alignment: .leading)
            Text(reading ? t.deskColumnLevel : t.deskColumnFixed).frame(width: DeskColumn.level, alignment: .leading)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.textSecondary)
        .padding(.bottom, 6)
        .accessibilityHidden(true)
    }

    private func column(_ title: String, _ mac: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
            Text(mac).font(.system(size: Theme.caption)).lineLimit(1).truncationMode(.middle).padding(.trailing, 8).help(mac)
        }
    }

    private func rowView(_ i: Int, _ row: DeskRow) -> some View {
        let ch = DeskChannel(row.kind, row.channels[main] ?? 0)
        let level = reading ? state.desk?.levels[ch] : nil
        return DeskRowView(index: i, row: row, model: d.model, main: main, backup: backup,
                           mainName: name(main), backupName: name(backup), level: level,
                           fresh: state.desk?.fresh.contains(ch) == true, t: t,
                           onChange: { r in replace(i, r) }, onRemove: { remove(i) })
    }

    private func replace(_ i: Int, _ r: DeskRow) {
        var n = d
        guard n.rows.indices.contains(i) else { return }
        n.rows[i] = r
        actions.update(n)
    }

    private func remove(_ i: Int) {
        var n = d
        guard n.rows.indices.contains(i) else { return }
        n.rows.remove(at: i)
        actions.update(n)
    }

    private func addRow() {
        var n = d
        guard let r = n.newRow(me: me, other: other) else { return }
        n.rows.append(r)
        actions.update(n)
    }
}

private struct DeskRowView: View {
    let index: Int
    let row: DeskRow
    let model: DeskModel
    /// The two Macs' keys in `row.channels`.
    let main: String
    let backup: String
    let mainName: String
    let backupName: String
    /// The main Mac's channel's level as read, or nil: show the fixed level to raise to.
    let level: Int?
    let fresh: Bool
    let t: Strings
    let onChange: (DeskRow) -> Void
    let onRemove: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    private var limit: Int { max(1, model.channelLimit(row.kind)) }

    var body: some View {
        HStack(spacing: 0) {
            kindCell.frame(width: DeskColumn.kind, alignment: .leading)
            HStack(spacing: 8) {
                channelField(main, mainName)
                DeskTextField(text: row.name, placeholder: t.deskNamePlaceholder, quiet: true, onCommit: setName)
                    .accessibilityLabel(t.deskNameFor(index + 1))
            }
            .padding(.trailing, 14)
            .frame(width: DeskColumn.main, alignment: .leading)
            HStack(spacing: 10) {
                channelField(backup, backupName)
                Text(row.name).font(.system(size: Theme.cellText)).lineLimit(1).truncationMode(.tail).help(row.name)
            }
            .padding(.trailing, 14)
            .frame(width: DeskColumn.backup, alignment: .leading)
            levelCell.frame(width: DeskColumn.level, alignment: .leading)
            Spacer(minLength: 0)
            Button(t.deskRemove, action: onRemove)
                .buttonStyle(TKTextButtonStyle())
                .accessibilityLabel(t.deskRemoveRow(index + 1))
        }
        .foregroundStyle(isEnabled ? Theme.textPrimary : Theme.textSecondary)
        .frame(minHeight: 44)
    }

    @ViewBuilder private var kindCell: some View {
        if model.hasStereoIn || row.kind == .stereoIn {
            DeskMenu(label: t.deskColumnKind, value: row.kind == .stereoIn ? t.deskKindStereo : t.deskKindInput, boxed: false) {
                Picker(t.deskColumnKind, selection: Binding(get: { row.kind }, set: setKind)) {
                    Text(t.deskKindInput).tag(DeskChannelKind.input)
                    Text(t.deskKindStereo).tag(DeskChannelKind.stereoIn)
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            .padding(.trailing, 8)
        } else {
            Text(t.deskKindInput).font(.system(size: Theme.cellText))
        }
    }

    private func setName(_ v: String) { var r = row; r.name = String(v.prefix(40)); onChange(r) }

    private func setFixedLevel(_ v: String) {
        guard let x = DeskLevel.parse(v), x > DeskLevel.minusInfinity else { return }
        var r = row
        r.fixedLevel = x
        onChange(r)
    }

    /// Another kind of channel: the numbers are kept within its limit.
    private func setKind(_ k: DeskChannelKind) {
        var r = row
        r.kind = k
        let top = max(1, model.channelLimit(k))
        for key in [main, backup] {
            if let n = r.channels[key] { r.channels[key] = min(top, max(1, n)) }
        }
        onChange(r)
    }

    private func channelField(_ mac: String, _ macName: String) -> some View {
        let top = limit
        return DeskTextField(text: row.channels[mac].map { "\($0)" } ?? "", placeholder: "–", centered: true) { (v: String) in
            guard let x = Int(v.trimmingCharacters(in: .whitespaces)) else { return }
            var r = row
            r.channels[mac] = min(top, max(1, x))
            onChange(r)
        }
        .frame(width: DeskColumn.number)
        .accessibilityLabel(t.deskMacChannel(macName, row: index + 1))
        .help("1–\(top)")
    }

    @ViewBuilder private var levelCell: some View {
        if let level {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(DeskLevel.text(level)).font(.system(size: Theme.cellText, weight: .semibold)).monospacedDigit()
                    .foregroundStyle(fresh && isEnabled ? Theme.textPrimary : Theme.textSecondary)
                if !fresh { Text(t.deskLevelOld).font(.system(size: Theme.caption)).foregroundStyle(Theme.warning) }
            }
            .accessibilityElement(children: .combine)
        } else {
            HStack(spacing: 6) {
                DeskTextField(text: DeskLevel.number(row.fixedLevel), placeholder: "0.0", centered: true, onCommit: setFixedLevel)
                    .frame(width: 64)
                    .accessibilityLabel(t.deskFixedLevelFor(index + 1))
                Text("dB").foregroundStyle(Theme.textSecondary)
            }
        }
    }
}

/// Pop-up button as high as the text fields next to it.
private struct DeskMenu<Items: View>: View {
    let label: String
    let value: String
    var boxed = true
    @ViewBuilder let items: Items

    var body: some View {
        let menu = Menu { items } label: { Text(value).font(.system(size: Theme.cellText)) }
            .menuStyle(.borderlessButton)
            .accessibilityLabel(label)
            .accessibilityValue(value)
        if boxed { menu.modifier(TKFieldBox()) } else { menu.frame(minHeight: Theme.controlHeight) }
    }
}

/// A text field that hands its text over when editing ends (not on every keystroke). An entry
/// that is not taken goes back to the stored value.
private struct DeskTextField: View {
    let text: String
    let placeholder: String
    var centered = false
    var quiet = false
    let onCommit: (String) -> Void
    @State private var value = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField(placeholder, text: $value)
            .textFieldStyle(.plain)
            .font(.system(size: Theme.cellText, weight: centered ? .semibold : .regular))
            .monospacedDigit()
            .multilineTextAlignment(centered ? .center : .leading)
            .focused($focused)
            .modifier(TKFieldBox(focused: focused, quiet: quiet))
            .onAppear { value = text }
            .onChange(of: text) { value = $0 }
            .onChange(of: focused) { if !$0 { commit() } }
            .onSubmit(commit)
            .onDisappear { if value != text { onCommit(value) } }     // Settings closed while typing
    }

    private func commit() {
        guard value != text else { return }
        onCommit(value)
        value = text
    }
}
#endif
