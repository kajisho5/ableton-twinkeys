#if os(macOS)
import SwiftUI
import TwinKeysCore

/// Settings > Live.
struct LiveSettings: View {
    @ObservedObject var model: AppModel
    @State private var installError: String?
    private var t: Strings { model.state.t }

    var body: some View {
        Section(t.liveSection) {
            StatusLine(text: model.state.liveConnected ? t.liveConnected : t.liveNotConnected,
                       tone: model.state.liveConnected ? .normal : .quiet, mark: model.state.liveConnected ? true : nil, bold: true)
            if model.state.bridgeNeedsRestart {
                StatusLine(text: t.bridgeNeedsRestart, tone: .warning, mark: false)
            }
            Text(t.liveHowTo).font(.system(size: Theme.caption)).foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button(model.state.bridgeInstalled ? t.updateBridge : t.installBridge) { installError = model.installBridge() }
                    .buttonStyle(TKButtonStyle(kind: model.state.bridgeInstalled ? .normal : .primary))
                Button(t.showBridgeFolder) { model.revealBridgeFolder() }.buttonStyle(TKButtonStyle())
            }
            if let installError {
                StatusLine(text: installError, tone: .warning, mark: false)
            }
        }
    }
}

/// Settings > iPhone Remote: iPhones and iPads (TwinKeys Remote, 2.0).
struct RemoteSettings: View {
    @ObservedObject var model: AppModel
    private var t: Strings { model.state.t }

    var body: some View {
        Section(t.remoteSection) {
            CheckLine(title: t.remoteEnabled, help: t.remoteHelp,
                      isOn: Binding(get: { model.state.remoteEnabled }, set: { model.setRemoteEnabled($0) }))
            Text(t.allowedDevices).font(.system(size: Theme.caption, weight: .semibold)).foregroundStyle(Theme.textSecondary)
            if model.state.approvedDevices.isEmpty {
                Text(t.noAllowedDevices).font(.system(size: Theme.caption)).foregroundStyle(Theme.textSecondary)
            }
            ForEach(model.state.approvedDevices) { d in
                HStack {
                    Text(d.name).lineLimit(1).truncationMode(.middle).help(d.name)
                    Spacer()
                    Text(d.approvedAt, style: .date).font(.system(size: Theme.caption)).foregroundStyle(Theme.textSecondary)
                    Button(t.removeDevice) { model.removeDevice(d.id) }.buttonStyle(TKButtonStyle())
                }
            }
            if model.state.remoteClients > 0 {
                StatusLine(text: t.remoteConnected(model.state.remoteClients), mark: true)
            }
        }
    }
}
#endif
