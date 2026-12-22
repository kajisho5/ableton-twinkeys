#if os(macOS)
import SwiftUI
import TwinKeysCore

/// The main window (docs/design/review-2026-12/all-mac-main.png): before connecting, the Macs to
/// choose from; after that, one sentence and the two Macs side by side.
struct ContentView: View {
    let state: ViewState
    let actions: ViewActions
    @State private var showingHelp = false
    @State private var showingMacs = false
    private var t: Strings { state.t }
    private var isSetup: Bool { state.link == .notConnected }

    var body: some View {
        VStack(spacing: 0) {
            MainHeader(state: state, actions: actions)
            Hairline()
            ScrollView {
                if isSetup {
                    SetupView(state: state, actions: actions, showHelp: { showingHelp = true })
                } else {
                    VStack(spacing: 0) {
                        Notices(state: state, actions: actions)
                            .padding(.horizontal, Theme.outerPadding)
                        MainTable(state: state, actions: actions)
                    }
                }
            }
            Hairline()
            footer
        }
        .frame(minWidth: Theme.minWindow.width, minHeight: Theme.minWindow.height)
        .background(Theme.windowBackground)
        .foregroundStyle(Theme.textPrimary)
        .font(.system(size: Theme.body))
        .sheet(isPresented: $showingHelp) { HelpView(t: t, onClose: { showingHelp = false }, actions: actions) }
        .sheet(isPresented: Binding(get: { state.sheet == .pairing }, set: { if !$0 { actions.setSheet(nil) } })) {
            PairingSheet(state: state, actions: actions)
        }
        .sheet(isPresented: Binding(get: { state.sheet == .connectByIP }, set: { if !$0 { actions.setSheet(nil) } })) {
            ConnectByIPSheet(state: state, actions: actions)
        }
    }

    // MARK: Bottom bar

    private var footer: some View {
        HStack(spacing: 8) {
            if !isSetup {
                Button(t.disconnect, action: actions.disconnect)
                    .buttonStyle(TKButtonStyle())
                    .accessibilityLabel(t.disconnectFrom(state.peerName))
                    .help(t.disconnectHelp)
                Button(t.otherMacButton) { showingMacs = true }
                    .buttonStyle(TKButtonStyle())
                    .popover(isPresented: $showingMacs, arrowEdge: .top) { otherMacs }
            }
            Spacer(minLength: 8)
            SettingsButton(open: actions.openSettings) { Text(t.settingsMenu) }
                .buttonStyle(TKButtonStyle())
        }
        .padding(.horizontal, Theme.outerPadding)
        .padding(.vertical, 14)
        .background(Theme.groupBackground)
    }

    /// While linked, the list of Macs is out of the way until asked for. A popover, not a sheet:
    /// cue keys keep working while it is open.
    private var otherMacs: some View {
        // The popover closes before a sheet opens over the window.
        let list = MacList(state: state, actions: actions, showHelp: { closeMacs { showingHelp = true } },
                           openSheet: { s in closeMacs { actions.setSheet(s) } })
            .padding(.vertical, 8)
        return ViewThatFits(in: .vertical) { list; ScrollView { list } }
            .frame(width: 440)
            .frame(maxHeight: 480)
            .background(Theme.windowBackground)
            .foregroundStyle(Theme.textPrimary)
    }

    private func closeMacs(then open: @escaping () -> Void) {
        showingMacs = false
        DispatchQueue.main.async(execute: open)
    }
}

/// Always visible: how things are in one sentence, and All Notes Off in the same place.
struct MainHeader: View {
    let state: ViewState
    let actions: ViewActions
    private var t: Strings { state.t }

    var body: some View {
        let line = state.summary
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                sentence(line)
                Spacer(minLength: 0)
                Button(t.allNotesOff, action: actions.panic)
                    .buttonStyle(TKButtonStyle(kind: .stop))
                    .help(t.allNotesOffHelp)
                    .accessibilityHint(t.allNotesOffHint)
            }
            if state.mainLost && !state.claimsMain { takeover }
        }
        .padding(.leading, 24)
        .padding(.trailing, Theme.outerPadding)
        .padding(.vertical, 13)
        .background(line.isWarning ? Theme.warningBackground : Theme.windowBackground)
    }

    private func sentence(_ line: SummaryLine) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if let mark = line.mark { StatusMark(ok: mark, size: 14) }
            VStack(alignment: .leading, spacing: 3) {
                Text(line.text)
                    .font(.system(size: line.isWarning ? 18 : Theme.headline, weight: .bold))
                    .monospacedDigit()
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                if !line.detail.isEmpty {
                    Text(line.detail).font(.system(size: Theme.body))
                        .foregroundStyle(line.isWarning ? Theme.textPrimary : Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .foregroundStyle(line.isWarning ? Theme.warning : Theme.textPrimary)
        .frame(minHeight: 32)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(t.statusLabel(line.text, line.detail))
    }

    /// 2.3: the main Mac stopped answering; this (receiving) Mac can take over (asks first).
    private var takeover: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 12) { takeoverText; Spacer(minLength: 0); becomeMain }
            VStack(alignment: .leading, spacing: 8) { takeoverText; becomeMain }
        }
        .padding(.leading, 20)
    }

    private var takeoverText: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(state.takeoverLine)
            Text(t.mainLostMessage)
        }
        .font(.system(size: Theme.body))
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private var becomeMain: some View {
        Button(t.becomeMainButton, action: actions.becomeMain).buttonStyle(TKButtonStyle(kind: .primary))
    }
}

/// Boxes for what needs a person: permissions, problems, updates, the role, the console, the sets.
struct Notices: View {
    let state: ViewState
    let actions: ViewActions
    @State private var showingSetRows = false
    private var t: Strings { state.t }

    var body: some View {
        // No spacing of its own: an empty list takes no room.
        VStack(spacing: 0) {
            Group {
                if !state.midiPortReady || !state.problems.isEmpty { problems }
                if state.inputMonitoring != .granted && state.sendKeys { permission }
                if !state.keyCapture && state.sendKeys && state.link == .notConnected { captureOff }
                if state.cueKeysLeaking { cueLeak }
                if state.link != .notConnected && state.localNetwork == .denied { localNetwork }
                if state.claimsMain { claimsMain }
                if let d = state.desk, DeskBanner.shows(d) {
                    DeskBanner(desk: d, t: t, onRestore: actions.restoreDesk, onDismiss: actions.dismissDeskBanner)
                }
                if let d = state.setDiff { setDiff(d) }
                if let d = state.qlabDiff {
                    Notice(title: t.qlabCuesDiffer(d.mainCount, d.backupCount)) { EmptyView() }
                }
                UpdateBanner(state: state, actions: actions)
            }
            .padding(.top, 12)
        }
    }

    private var permission: some View {
        Notice(title: t.needsInputMonitoring, lines: [NoticeLine(text: t.needsInputMonitoringDetail)]) {
            Button(t.checkAgain, action: actions.recheckPermissions)
                .buttonStyle(TKButtonStyle())
            Button(t.openSystemSettings, action: actions.openInputMonitoringSettings)
                .buttonStyle(TKButtonStyle(kind: .primary))
                .accessibilityHint(t.openSystemSettingsHint)
        }
    }

    private var captureOff: some View {
        Notice(title: t.captureOffTitle, lines: [NoticeLine(text: t.keysCaptureOff)]) {
            Button(t.keyCaptureMenuOn) { actions.setKeyCapture(true) }.buttonStyle(TKButtonStyle())
        }
    }

    private var cueLeak: some View {
        Notice(title: t.cueKeysPassThrough) {
            Button(t.openAccessibilitySettings, action: actions.openAccessibilitySettings)
                .buttonStyle(TKButtonStyle(kind: .primary))
        }
    }

    private var localNetwork: some View {
        Notice(title: t.localNetworkNotAllowed, lines: [NoticeLine(text: t.noPeersDenied)]) {
            Button(t.openLocalNetworkSettings, action: actions.openLocalNetworkSettings).buttonStyle(TKButtonStyle())
        }
    }

    private var problems: some View {
        let others = state.problems.filter { $0 != .midiPort }.map { t.problem($0) }
        let title = !state.midiPortReady ? t.midiPortFailed : others.first ?? t.midiPortFailed
        return Notice(title: title, lines: (state.midiPortReady ? Array(others.dropFirst()) : others).map { NoticeLine(text: $0) }) { EmptyView() }
    }

    /// 2.3: this Mac made itself the main.
    private var claimsMain: some View {
        Notice(title: t.thisMacIsMain, lines: [NoticeLine(text: t.thisMacIsMainDetail)], warning: false) {
            Button(t.handOverMain, action: actions.handOverMain).buttonStyle(TKButtonStyle())
                .disabled(!state.isLinked)
                .help(state.isLinked ? "" : t.handOverNeedsLink)
        }
    }

    /// 2.1: the two Macs have different Live sets (only warns; nothing is changed).
    private func setDiff(_ d: SetDiff) -> some View {
        var lines = [NoticeLine(text: t.setDiffSummary(d))]
        if showingSetRows {
            lines += d.rows.map { NoticeLine(text: t.setDiffRow($0)) }
            lines.append(NoticeLine(text: t.setDiffNote))
        }
        return Notice(title: t.setDiffTitle, lines: lines) {
            if !d.rows.isEmpty {
                Button(showingSetRows ? t.setDiffHide : t.setDiffDetails) { showingSetRows.toggle() }
                    .buttonStyle(TKButtonStyle())
            }
        }
    }
}

/// Shown when an update has been downloaded, or one must be fetched by hand.
struct UpdateBanner: View {
    let state: ViewState
    let actions: ViewActions
    private var t: Strings { state.t }

    var body: some View {
        switch state.update {
        case let .ready(v):
            Notice(title: t.updateReady(v), lines: [NoticeLine(text: t.updateReadyDetail)], warning: false) {
                if state.canRestartForUpdate {
                    Button(t.restartNow, action: actions.restartForUpdate).buttonStyle(TKButtonStyle())
                        .help(t.restartNowHelp)
                }
            }
        case let .manual(v, reason):
            Notice(title: t.updateManual(v), lines: [NoticeLine(text: t.updateManualDetail(reason))], warning: false) {
                Button(t.openReleasePage, action: actions.openReleasePage).buttonStyle(TKButtonStyle())
            }
        default:
            EmptyView()
        }
    }
}
#endif
