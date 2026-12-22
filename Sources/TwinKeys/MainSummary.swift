#if os(macOS)
import Foundation
import TwinKeysCore

/// How a piece of status text looks: plain, less important, or in need of attention (yellow).
enum Tone: Equatable { case normal, quiet, warning }

/// The one sentence at the top of the main window.
struct SummaryLine: Equatable {
    var text: String
    var detail = ""
    /// ✓ (all known and fine), × (needs attention), nil (nothing to say yet).
    var mark: Bool?
    var isWarning: Bool { mark == false }
}

/// One Mac's side of a row in the main table.
struct TableCell: Equatable {
    var text: String
    var tone: Tone = .normal
    var mark: Bool?
    /// Second line: how a cue went.
    var note = ""
    var noteTone: Tone = .quiet
    var noteMark: Bool?
    /// The last cue's name is the largest text in the table.
    var big = false

    /// A side that needs attention.
    static func bad(_ s: String) -> TableCell { TableCell(text: s, tone: .warning, mark: false) }
    static func quiet(_ s: String) -> TableCell { TableCell(text: s, tone: .quiet) }

    var isWarning: Bool { tone == .warning || noteTone == .warning }
    var spoken: String { note.isEmpty ? text : "\(text), \(note)" }
}

/// What the main window says about the two Macs. Only what is known: anything the other Mac has
/// not told is "unknown", never assumed.
extension ViewState {
    var isLinked: Bool { if case .connected = link { return true }; return false }

    /// The other Mac was linked and has gone silent.
    var peerIsSilent: Bool { !isLinked && peerLostSeconds != nil }

    var peerName: String {
        switch link {
        case .notConnected: return t.linkOtherMac
        case let .connecting(name, _), let .connected(name, _): return name
        }
    }

    // MARK: The sentence

    var summary: SummaryLine {
        switch link {
        case .notConnected:
            if !isPaired { return SummaryLine(text: t.setUpPairingTitle, detail: t.pairingNeeded) }
            return SummaryLine(text: peers.isEmpty ? t.lookingForMac : t.chooseOtherMac,
                               detail: pairingCode.map { t.sameCodeOnly($0) } ?? "")
        case let .connecting(name, attempt):
            let retry = attempt > 1 ? t.retrying(attempt) : t.waitingForAnswer
            if let s = peerLostSeconds {
                return SummaryLine(text: sendKeys ? t.otherSilent(s) : t.mainSilent(s), detail: t.retryingShort(attempt), mark: false)
            }
            return SummaryLine(text: t.connecting(name), detail: retry, mark: attempt > 1 ? false : nil)
        case .connected:
            if let p = linkedProblem { return SummaryLine(text: p, mark: false) }
            return SummaryLine(text: everythingConfirmed ? t.bothReady : t.bothLinked, mark: true)
        }
    }

    /// The first thing that is known to be wrong while linked.
    private var linkedProblem: String? {
        if case .missing? = lastCue?.delivery { return t.lastCueNotConfirmed }
        if !sendKeys && !receiveNotes { return t.thisMacIsOff }
        if setDiff != nil { return t.setsDiffer }
        // Without TwinKeysBridge on this Mac, Live is simply not checked (cues still work).
        if target.drivesLive, liveConnected || bridgeInstalled {
            if !liveConnected { return t.thisLiveNotConnected }
            if backupLiveConnected == false { return t.otherLiveNotConnected }
        }
        if target.drivesQLab {
            if qlabCell(mine: true).isWarning { return t.checkThisQLab }
            if qlabDiff != nil { return t.qlabListsDiffer }
            if qlabCell(mine: false).isWarning { return t.checkOtherQLab }
        }
        return nil
    }

    /// Everything this window can check was checked and is fine on both Macs.
    private var everythingConfirmed: Bool {
        if target.drivesLive, !liveConnected || backupLiveConnected != true || !setsMatch { return false }
        if target.drivesQLab {
            guard qlab.state == .ready, peerQLab?.state == .ready, qlabBackup?.sameCues == true,
                  qlabBackup?.samePlayhead == true else { return false }
        }
        guard midiPortReady, problems.isEmpty, cuesFlow, !cueKeysLeaking else { return false }
        if sendKeys, !cueKeys.isEmpty, keyProblem != nil { return false }
        if deskSettings.enabled, deskCell(mine: true).tone != .normal || deskCell(mine: false).tone != .normal { return false }
        return true
    }

    /// One Mac sends and the other receives.
    private var cuesFlow: Bool {
        switch lastCue?.delivery {
        case .delivered?, .received?: return true
        default: break
        }
        guard linkedPeerListed, let p = peers.first(where: { $0.id == linkedPeerID }) else { return false }
        return (sendKeys && p.receives) || (p.sends && receiveNotes)
    }

    // MARK: Column titles

    var myRole: String { claimsMain ? t.roleMain : t.role(sends: sendKeys, receives: receiveNotes) }

    /// The other Mac's role, system and delay. Its role is what it advertises on the network.
    var peerRole: String {
        if peerIsSilent { return claimsMain ? t.roleFormerMainSilent : sendKeys ? t.noAnswerWord : t.roleMainSilent }
        var parts: [String] = []
        let p = peers.first { $0.id == linkedPeerID }
        // What it last advertised ("main") is out of date once this Mac took over.
        if claimsMain && !isLinked { parts.append(t.roleFormerMain) } else if linkedPeerListed, let p { parts.append(t.role(sends: p.sends, receives: p.receives)) } else { parts.append(t.roleUnknown) }
        if let os = p?.osDisplayName { parts.append(os) }
        switch link {
        case let .connected(_, ms): parts.append(t.delay(latencyText(ms)))
        case .connecting: parts.append(t.connectingShort)
        case .notConnected: break
        }
        return parts.joined(separator: t.s(" · ", "・"))
    }

    // MARK: Rows

    private var unknown: TableCell { TableCell(text: t.unknown, tone: peerIsSilent ? .warning : .quiet) }

    func cueCell(mine: Bool) -> TableCell {
        guard let c = lastCue else { return .quiet("") }
        let name = c.memo.isEmpty ? noteName(c.note) : c.memo
        var cell = TableCell(text: name, noteMark: true, big: true)
        func problem(_ text: String, _ note: String, _ tone: Tone) -> TableCell {
            TableCell(text: text, tone: tone, mark: tone == .warning ? false : nil, note: note)
        }
        if c.delivery == .received {
            // This Mac received it, so the other one sent it.
            if mine { cell.note = t.cueReceived; return cell }
            if !isLinked { return problem(t.cannotTell, "", peerIsSilent ? .warning : .quiet) }
            cell.note = t.cueSent
            return cell
        }
        if mine { cell.note = c.delivery == .notConnected ? t.cueHereOnly : t.cueSent; return cell }
        switch c.delivery {
        case let .delivered(ms): cell.note = t.cueArrived(latencyText(ms)); return cell
        case .waiting:
            cell.tone = .quiet; cell.noteMark = nil; cell.note = t.waitingShort
            return cell
        case .missing: return problem(t.notConfirmed, t.notConfirmedDetail, .warning)
        case .unconfirmed: return problem(t.cannotConfirm, t.cannotConfirmDetail, .quiet)
        case .notConnected, .received: return problem(t.cueNotConnected, t.cueNotConnectedDetail, .quiet)
        }
    }

    func liveCell(mine: Bool) -> TableCell {
        let on: Bool? = mine ? liveConnected : backupLiveConnected
        guard let on else { return unknown }
        if on { return TableCell(text: t.running) }
        // Live is not used in QLab-only mode; this Mac's Live is only checked with TwinKeysBridge.
        if !target.drivesLive { return .quiet(t.deskChipNotConnected) }
        return mine && !bridgeInstalled ? .quiet(t.cannotTell) : .bad(t.deskChipNotConnected)
    }

    func qlabCell(mine: Bool) -> TableCell {
        if mine {
            if qlab.state == .authorizing { return .quiet(t.qlabState(qlab, port: qlabSettings.port)) }
            guard qlab.state == .ready else { return .bad(t.qlabState(qlab, port: qlabSettings.port)) }
            return TableCell(text: qlab.playheadCue.map { t.nextIs($0.title) } ?? t.qlabNoNext)
        }
        if peerUnderstandsQLab == false { return .bad(t.qlabOtherCannot) }
        guard let p = peerQLab else { return unknown }
        if p.state == .off { return .bad(t.qlabOtherOff) }
        if p.state == .viewOnly { return .bad(t.qlabOtherViewOnly) }
        guard p.state == .ready else { return .bad(t.deskChipNotConnected) }
        guard let n = p.playhead, !n.isEmpty else { return TableCell(text: t.qlabNoNext) }
        // The other Mac tells the number only. The name is known while the two lists are the same.
        let same = qlabBackup?.samePlayhead == true && qlabBackup?.sameCues == true
        if same, let mine = qlab.playheadCue { return TableCell(text: t.nextIs(mine.title)) }
        return qlabBackup?.samePlayhead == false ? .bad(t.nextDiffers(n)) : TableCell(text: t.nextIs(n))
    }

    /// The last QLab command pressed on this Mac (nil: none yet).
    func qlabLastCell(mine: Bool) -> TableCell? {
        guard let l = qlabLast else { return nil }
        var c = TableCell(text: t.qlabLastLine(l))
        let code = mine ? l.main : l.backup
        switch code {
        case "delivered": c.noteMark = true; c.note = t.qlabRan
        case "waiting": c.note = t.waitingShort
        default:
            c.note = mine ? t.qlabMainResult(code) : t.qlabBackupResult(code)
            // Not a fault: nothing to reach, or nothing was sent.
            let quiet = mine ? code == "qlab_double" : ["corrected", "notLinked", "unsupported", "notSent"].contains(code)
            if !quiet { c.noteTone = .warning; c.noteMark = false }
        }
        return c
    }

    func deskCell(mine: Bool) -> TableCell {
        if mine {
            switch desk?.status {
            case nil, .notReachable?: return .bad(t.deskChipNotConnected)
            case .connecting?, .checking?: return .quiet(t.deskChipChecking)
            case .reading?: return TableCell(text: t.deskChipReading)
            case .stale?: return .bad(t.deskChipStale)
            case let .fixedLevels(unconfirmed)?: return .bad(unconfirmed ? t.deskFixedUnconfirmedShort : t.deskChipFixed)
            case .cannotRead?: return .bad(t.deskChipCannotMove)
            }
        }
        switch peerDesk {
        case nil: return unknown
        case .off?: return .quiet(t.valueOff)
        case .notConnected?: return .bad(t.deskChipNotConnected)
        case .checking?: return .quiet(t.deskChipChecking)
        case .reading?: return TableCell(text: t.deskChipReading)
        case .stale?: return .bad(t.deskChipStale)
        case .fixedLevels?: return .bad(t.deskChipFixed)
        case .cannotRead?: return .bad(t.deskChipCannotMove)
        }
    }

    /// The iPhones and their Apple Watch, for both Macs together.
    var remoteCell: TableCell {
        var items: [String] = []
        var level = remoteWatch
        if remoteClients > 0 {
            items.append(t.linkPhones(remoteClients))
        } else if !sendKeys, let p = peerRemote, p.phones > 0 {
            // The backup shows the main Mac's iPhones when it has none of its own.
            items.append(t.linkPhonesOnMain(p.phones))
            level = p.watch
        } else {
            return .quiet(remoteEnabled && isPaired ? t.noPhoneAccepting : t.remoteOff)
        }
        switch level {
        case .absent: break
        case .reachable: items.append("Apple Watch")
        case .notReachable: items.append(t.watchNotReachable)
        }
        var cell = TableCell(text: items.joined(separator: t.s(", ", "、")))
        if level == .notReachable { cell.tone = .warning; cell.mark = false }
        return cell
    }

    // MARK: Cue keys

    enum KeyProblem { case captureOff, needsPermission, paused }

    /// Why pressing a cue key does nothing on a Mac that sends (nil: it works).
    var keyProblem: KeyProblem? {
        if !keyCapture { return .captureOff }
        if inputMonitoring != .granted { return .needsPermission }
        return secureInput ? .paused : nil
    }

    var keyLine: TableCell {
        if !sendKeys { return .quiet(receiveNotes ? t.keysReceiveOnly : t.keysNotSent) }
        switch keyProblem {
        case .captureOff?: return .bad(t.keysCaptureOff)
        case .needsPermission?:
            return inputMonitoring == .unknown ? .quiet(t.inputMonitoringChecking) : .bad(t.keysNeedPermission)
        case .paused?: return .bad(t.keysPaused)
        case nil: return .quiet(t.keysWork)
        }
    }

    // MARK: When the main Mac has stopped

    /// What still works on this Mac, under "The main Mac does not answer".
    var takeoverLine: String {
        var parts: [String] = []
        if target.drivesLive { parts.append(liveConnected ? t.thisLiveRuns : bridgeInstalled ? t.thisLiveNotConnected + t.s(".", "。") : t.thisLiveUnknown) }
        if target.drivesQLab { parts.append(qlab.state == .ready ? t.thisQLabRuns : t.checkThisQLab + t.s(".", "。")) }
        return parts.joined(separator: t.s(" ", ""))
    }
}
#endif
