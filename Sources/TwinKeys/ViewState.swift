#if os(macOS)
import Foundation
import TwinKeysCore

enum PermissionState: Equatable { case granted, denied, unknown }

enum LocalNetworkState: Equatable {
    /// Browsing, nothing found yet.
    case searching
    /// At least one other TwinKeys is visible, so access works.
    case peersVisible
    /// macOS refused local network access (System Settings > Privacy & Security > Local Network).
    case denied
}

enum LinkStatus: Equatable {
    case notConnected
    case connecting(name: String, attempt: Int)
    case connected(name: String, latencyMs: Double?)
}

/// Everything the window shows. Plain values, so the UI can also be rendered
/// from sample data (screenshots) without any hardware.
struct ViewState: Equatable {
    var link: LinkStatus = .notConnected
    var linkedPeerID: String?
    var peers: [PeerInfo] = []
    var sendKeys = true
    var receiveNotes = true
    var keyCapture = true
    var inputMonitoring: PermissionState = .unknown
    var localNetwork: LocalNetworkState = .searching
    var heldNotes: [UInt8] = []
    var midiPortReady = true
    var problems: [AppProblem] = []
    var language: AppLanguage = .system
    /// macOS Secure Input is on (a password field has focus): key events are hidden.
    var secureInput = false
    /// Pairing code is set and in use.
    var isPaired = false
    /// The code shown in Settings ("K7MQ2-WX9TP"), nil if none.
    var pairingCode: String?
    var mismatchedPeers: Set<String> = []
    var listenPort: UInt16?
    var localAddresses: [String] = []
    var lastManualAddress = ""
    var sheet: AppSheet?
    /// The last cue sent (main) or received (backup).
    var lastCue: CueStatus?
    var cueKeys: [CueKey] = CueKey.defaults
    var blockCueKeys = true
    /// The key tap can keep cue keys from other apps right now.
    var cueKeysBlocked = false
    var accessibility: PermissionState = .unknown
    var update: UpdateState = .idle
    var appVersion = ""
    var autoUpdate = true
    /// Live on this Mac answers through the Bridge.
    var liveConnected = false
    /// Live runs an older TwinKeysBridge than the one in this app (restart Live).
    var bridgeNeedsRestart = false
    /// 2.3: this Mac made itself the main; the other Mac (receiving only) has not answered for 3 s.
    var claimsMain = false
    var mainLost = false
    /// Seconds since the linked Mac was last heard, once it has been silent for 3 s (either role).
    var peerLostSeconds: Int?
    /// The linked Mac is in `peers` as it advertises itself (false: its entry is only a placeholder,
    /// so its role is not known).
    var linkedPeerListed = true
    /// The Mac connected to last time (for the list before connecting).
    var lastPeerID: String?
    /// 2.1: the other Mac's Live answers (nil: not linked or not told), and how its set differs.
    var backupLiveConnected: Bool?
    var setDiff: SetDiff?
    /// The two sets were compared and are the same.
    var setsMatch = false
    var bridgeInstalled = false
    var approvedDevices: [ApprovedDevice] = []
    var remoteClients = 0
    var remoteEnabled = true
    /// Connection display: the Apple Watch as this Mac's iPhones report it.
    var remoteWatch: WatchLevel = .absent
    /// The other Mac's iPhones as it told us (nil: not linked, or an older version).
    var peerRemote: RemoteSummary?
    /// Name of the device waiting for Allow / Don't Allow on this Mac.
    var approvalRequest: String?
    /// 2.4 console takeover (experimental): the settings (the same on both Macs), whether the
    /// link runs (feature on and an address set, on both Macs), and its state (nil while it does
    /// not run or the feature is off).
    var deskSettings = DeskSettings()
    var deskActive = false
    var desk: DeskSnapshot?
    /// The table's two Macs: this Mac and the other one (TwinKeys IDs and names; the other Mac's
    /// name is nil until known).
    var deskMeID = DeskSettings.thisMacKey
    var deskOtherID = DeskSettings.otherMacKey
    var deskMeName = ""
    var deskOtherName: String?
    /// The other Mac's own console link as it told us (nil: not linked, or a version without it).
    var peerDesk: DeskPeerStatus?
    /// QLab mode (docs/design-qlab.md): what TwinKeys drives, this Mac's QLab, and the other Mac's.
    var target: QLabTarget = .live
    var qlabSettings = QLabSettings()
    var qlab = QLabEngineSnapshot()
    var qlabPasscodeSet = false
    var qlabBackup: QLabBackupStatus?
    var qlabLast: QLabLastCommand?
    var qlabDiff: QLabCueDiff?
    /// The other Mac's QLab packet (nil: not linked or not told) and whether it understands QLab mode.
    var peerQLab: QLabLinkState?
    var peerUnderstandsQLab: Bool?
    var qlabKeysHash: UInt32 = 0

    var t: Strings { Strings(language) }

    var canToggleConnection: Bool { linkedPeerID != nil || (isPaired && peers.count == 1 && peers[0].isCompatible) }
    var connectMenuTitle: String {
        if linkedPeerID != nil { return t.disconnect }
        if peers.count == 1 { return t.connectTo(peers[0].name) }
        return t.connect
    }

    var keyCaptureActive: Bool { keyCapture && sendKeys && inputMonitoring == .granted }

    /// Cue keys are set to stay away from other apps but still reach them (no Accessibility).
    var cueKeysLeaking: Bool { blockCueKeys && !cueKeys.isEmpty && keyCaptureActive && !cueKeysBlocked }

    /// "Restart Now" is offered only while not connected: never during a show.
    var canRestartForUpdate: Bool {
        if case .ready = update, linkedPeerID == nil { return true }
        return false
    }

    var headline: String {
        switch link {
        case .notConnected: return t.notConnected
        case let .connecting(name, _): return t.connecting(name)
        case let .connected(name, _): return t.connected(name)
        }
    }

    var detail: String {
        let roles: String
        switch (sendKeys, receiveNotes) {
        case (true, true): roles = t.sendingAndReceiving
        case (true, false): roles = t.sending
        case (false, true): roles = t.receiving
        case (false, false): roles = t.bothOff
        }
        switch link {
        case .notConnected:
            if !isPaired { return t.needsPairingDetail }
            return peers.isEmpty ? t.searching : t.chooseMac
        case let .connecting(_, attempt):
            return attempt > 1 ? t.retrying(attempt) : t.waitingForAnswer
        case let .connected(_, latency):
            let live = backupLiveConnected.map { $0 ? t.peerLiveOK : t.peerLiveNo }
            return t.latencyLine(latencyText(latency), live.map { "\(roles)  ·  \($0)" } ?? roles)
        }
    }

    func latencyText(_ ms: Double?) -> String {
        guard let ms else { return t.measuring }
        // No line break between the number and its unit.
        return ms < 1 ? "<1\u{A0}ms" : "\(Int(ms.rounded()))\u{A0}ms"
    }
}

/// What the window can ask the app to do.
struct ViewActions {
    var connect: (String) -> Void = { _ in }
    var disconnect: () -> Void = {}
    var panic: () -> Void = {}
    var setSendKeys: (Bool) -> Void = { _ in }
    var setReceiveNotes: (Bool) -> Void = { _ in }
    var setKeyCapture: (Bool) -> Void = { _ in }
    var openInputMonitoringSettings: () -> Void = {}
    var openLocalNetworkSettings: () -> Void = {}
    var recheckPermissions: () -> Void = {}
    var setSheet: (AppSheet?) -> Void = { _ in }
    var makeNewPairingCode: () -> Void = {}
    /// Returns false if the code is not valid.
    var savePairingCode: (String) -> Bool = { _ in false }
    var copyPairingCode: () -> Void = {}
    /// Returns false if the address is not valid.
    var connectByAddress: (String) -> Bool = { _ in false }
    var openAccessibilitySettings: () -> Void = {}
    var restartForUpdate: () -> Void = {}
    var openReleasePage: () -> Void = {}
    /// 2.3: make this Mac the main (after confirming) / give the role back.
    var becomeMain: () -> Void = {}
    var handOverMain: () -> Void = {}
    /// Opens the Settings window (macOS 13; from macOS 14 the window uses SettingsLink).
    var openSettings: () -> Void = {}
    /// 2.4: "Restore the console" (asks first) and closing the console banner.
    var restoreDesk: () -> Void = {}
    var dismissDeskBanner: () -> Void = {}
}

enum AppSheet: Equatable { case pairing, connectByIP, help }
#endif
