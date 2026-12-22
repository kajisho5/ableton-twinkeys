#if os(macOS)
import SwiftUI
import TwinKeysCore

/// The window before connecting: which Mac to connect to, and what to do when it is not there.
struct SetupView: View {
    let state: ViewState
    let actions: ViewActions
    let showHelp: () -> Void
    private var t: Strings { state.t }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !state.isPaired { pairing; Hairline().padding(.horizontal, Theme.outerPadding) }
            MacList(state: state, actions: actions, showHelp: showHelp, openSheet: { actions.setSheet($0) })
            Notices(state: state, actions: actions)
                .padding(.horizontal, Theme.outerPadding)
            thisMac
        }
        .padding(.bottom, 14)
    }

    private var pairing: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { pairingButton; pairingHint }
            VStack(alignment: .leading, spacing: 6) { pairingButton; pairingHint }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
    }

    private var pairingButton: some View {
        Button(t.setUpPairing) { actions.setSheet(.pairing) }.buttonStyle(TKButtonStyle(kind: .primary))
    }

    private var pairingHint: some View {
        Text(t.pairingNeededHint).foregroundStyle(Theme.textSecondary)
    }

    /// What is already going on with this Mac alone (nothing in a first setup).
    @ViewBuilder private var thisMac: some View {
        let qlab = state.target.drivesQLab, phones = state.remoteClients > 0
        if state.lastCue != nil || qlab || state.deskSettings.enabled || phones {
            VStack(alignment: .leading, spacing: 0) {
                Text(t.thisMac).font(.system(size: Theme.cellText, weight: .bold))
                    .padding(.horizontal, 24).padding(.top, 18).padding(.bottom, 4)
                    .accessibilityAddTraits(.isHeader)
                if let c = state.lastCue { wide(t.lastCue, sub: t.cueCountShort(c.label, c.count), state.cueCell(mine: true)) }
                if qlab {
                    wide("QLab", state.qlabCell(mine: true))
                    if let cell = state.qlabLastCell(mine: true) { wide(t.rowQLabLast, cell) }
                }
                if state.deskSettings.enabled {
                    wide(t.deskRow(state.deskSettings.model.shortName), state.deskCell(mine: true))
                }
                if phones {
                    Hairline().padding(.horizontal, Theme.outerPadding)
                    RemoteRow(state: state, actions: actions)
                }
            }
        }
    }

    private func wide(_ label: String, sub: String = "", _ cell: TableCell) -> some View {
        VStack(spacing: 0) {
            Hairline().padding(.horizontal, Theme.outerPadding)
            WideRow(label: label, sub: sub, cell: cell)
        }
    }
}

/// The Macs on this network and what to do when the other one is not listed. Before connecting it
/// fills the window; while linked it opens from "Another Mac…".
struct MacList: View {
    let state: ViewState
    let actions: ViewActions
    let showHelp: () -> Void
    let openSheet: (AppSheet) -> Void
    private var t: Strings { state.t }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(sorted) { p in
                row(p)
                Hairline().padding(.horizontal, Theme.outerPadding)
            }
            notListed
        }
    }

    /// The Mac connected to last time comes first.
    private var sorted: [PeerInfo] {
        state.peers.filter { $0.id == state.lastPeerID } + state.peers.filter { $0.id != state.lastPeerID }
    }

    private func row(_ p: PeerInfo) -> some View {
        let isLinked = state.linkedPeerID == p.id
        let d = detail(p, isLinked: isLinked)
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(p.name).font(.system(size: Theme.columnTitle, weight: .bold)).lineLimit(2).truncationMode(.middle).help(p.name)
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    if d.warning { StatusMark(ok: false) }
                    Text(d.text).font(.system(size: Theme.body)).fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(d.warning ? Theme.warning : Theme.textSecondary)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 8)
            if isLinked {
                Button(t.disconnect, action: actions.disconnect)
                    .buttonStyle(TKButtonStyle())
                    .accessibilityLabel(t.disconnectFrom(p.name))
                    .help(t.disconnectHelp)
            } else {
                Button { actions.connect(p.id) } label: { Text(t.connect).frame(minWidth: 56) }
                    .buttonStyle(TKButtonStyle(kind: isSuggested(p) ? .primary : .normal))
                    .disabled(!p.isCompatible || !state.isPaired)
                    .accessibilityLabel(t.connectTo(p.name))
            }
        }
        .padding(.leading, 24)
        .padding(.trailing, Theme.outerPadding)
        .padding(.vertical, 10)
        .frame(minHeight: 66)
    }

    private func isSuggested(_ p: PeerInfo) -> Bool {
        state.linkedPeerID == nil && (state.peers.count == 1 || p.id == state.lastPeerID)
    }

    private func detail(_ p: PeerInfo, isLinked: Bool) -> NoticeLine {
        let mismatch = state.mismatchedPeers.contains(p.id) && !isLinked
        var parts: [String] = []
        if mismatch { parts.append(t.codeMismatch) }
        if !p.isCompatible { parts.append(t.incompatible) }
        if isLinked {
            switch state.link {
            case let .connected(_, ms): parts.append(t.connectedShort); parts.append(t.delay(state.latencyText(ms)))
            case .connecting: parts.append(t.connectingShort)
            case .notConnected: break
            }
        } else if parts.isEmpty {
            parts.append(p.id == state.lastPeerID ? t.connectedLastTime : t.onSameNetwork)
        }
        if let os = p.osDisplayName { parts.append(os) }     // a Windows PC (TwinKeys for Windows)
        if p.isCompatible, !isLinked || state.linkedPeerListed { parts.append(t.role(sends: p.sends, receives: p.receives)) }
        return NoticeLine(text: parts.joined(separator: t.s(" · ", "・")), warning: mismatch || !p.isCompatible)
    }

    private var notListed: some View {
        let none = state.peers.isEmpty
        return VStack(alignment: .leading, spacing: 6) {
            Text(none ? t.noPeersTitle : t.notListedTitle).font(.system(size: Theme.cellText, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                if denied { StatusMark(ok: false) }
                Text(denied ? t.noPeersDenied : none ? t.noPeersBody : t.notListedBody)
                    .font(.system(size: Theme.body))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(denied ? Theme.warning : Theme.textSecondary)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { ipButton; pairingButton; helpButton }
                VStack(alignment: .leading, spacing: 8) { ipButton; pairingButton; helpButton }
            }
            .padding(.top, 4)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
    }

    private var denied: Bool { state.localNetwork == .denied }

    private var ipButton: some View {
        Button(t.connectByIP) { openSheet(.connectByIP) }.buttonStyle(TKButtonStyle()).help(t.connectByIPHint)
    }

    /// Without a code there is a larger button for it at the top.
    @ViewBuilder private var pairingButton: some View {
        if state.isPaired { Button(t.changePairing) { openSheet(.pairing) }.buttonStyle(TKButtonStyle()) }
    }

    private var helpButton: some View {
        Button(t.howToFix, action: showHelp).buttonStyle(TKButtonStyle())
    }
}
#endif
