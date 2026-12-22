#if os(macOS)
import Foundation
import TwinKeysCore

/// Text for the main window (docs/design-review-2026-12.md): one sentence and the two Macs side by side.
extension Strings {
    // MARK: The sentence at the top
    var bothReady: String { s("Both Macs are ready", "2台ともそろっています") }
    var bothLinked: String { s("The two Macs are connected", "2台がつながっています") }
    func mainSilent(_ sec: Int) -> String { s("The main Mac does not answer (\(sec) s)", "メインの Mac が応答しません（\(sec) 秒）") }
    func otherSilent(_ sec: Int) -> String { s("The other Mac does not answer (\(sec) s)", "もう1台の Mac が応答しません（\(sec) 秒）") }
    var lastCueNotConfirmed: String { s("The last cue was not confirmed", "直前のキューが届いた確認がありません") }
    var thisMacIsOff: String { s("This Mac neither sends nor receives", "この Mac は送信も受信もオフです") }
    var setsDiffer: String { s("The two Live sets differ", "2台の Live のセットが違います") }
    var thisLiveNotConnected: String { s("Live on this Mac is not connected", "この Mac の Live につながっていません") }
    var otherLiveNotConnected: String { s("Live on the other Mac is not connected", "もう1台の Live につながっていません") }
    var checkThisQLab: String { s("Check QLab on this Mac", "この Mac の QLab を確かめてください") }
    var checkOtherQLab: String { s("Check QLab on the other Mac", "もう1台の QLab を確かめてください") }
    var qlabListsDiffer: String { s("The two QLab cue lists differ", "2台の QLab のキューが違います") }

    var thisLiveRuns: String { s("Live on this Mac is running.", "この Mac の Live は動いています。") }
    var thisLiveUnknown: String { s("Whether Live on this Mac is running cannot be checked.", "この Mac の Live は確かめられません。") }
    var thisQLabRuns: String { s("QLab on this Mac is running.", "この Mac の QLab は動いています。") }

    // MARK: Columns
    var thisMac: String { s("This Mac", "この Mac") }
    var roleMain: String { s("Main", "メイン") }
    var roleMainSilent: String { s("Main (no answer)", "メイン（応答なし）") }
    /// The Mac this one took over from, while it is away.
    var roleFormerMain: String { s("Main before", "元のメイン") }
    var roleFormerMainSilent: String { s("Main before (no answer)", "元のメイン（応答なし）") }
    var noAnswerWord: String { s("No answer", "応答なし") }
    var roleUnknown: String { s("Role unknown", "役割は不明") }
    func role(sends: Bool, receives: Bool) -> String {
        switch (sends, receives) {
        case (true, true): return s("Sends and receives", "送信と受信")
        case (true, false): return roleMain
        case (false, true): return s("Backup", "バックアップ")
        case (false, false): return s("Sending and receiving off", "送信も受信もオフ")
        }
    }
    func delay(_ ms: String) -> String { s("delay\u{A0}\(ms)", "遅延\u{A0}\(ms)") }

    // MARK: Rows
    var unknown: String { s("Unknown", "不明") }
    var cannotTell: String { s("Cannot be checked", "確かめられません") }
    var running: String { s("Running", "動いています") }
    var rowLive: String { "Live" }
    var rowRemote: String { s("Remote", "リモコン") }
    var rowQLabLast: String { s("QLab command", "QLab への命令") }
    /// Under "Last cue": the key and how many since connecting.
    func cueCountShort(_ label: String, _ n: Int) -> String { s("\(label)  ·  no. \(n)", "\(label)  ・  \(n) 回目") }
    var cueSent: String { s("Sent", "送りました") }
    var cueReceived: String { s("Received", "受け取りました") }
    var cueHereOnly: String { s("Played on this Mac only", "この Mac だけに出ました") }
    func cueArrived(_ ms: String) -> String { s("Arrived (\(ms))", "届きました（\(ms)）") }
    var waitingShort: String { s("Waiting for an answer…", "返事を待っています…") }
    func nextIs(_ title: String) -> String { s("Next: \(title)", "次は \(title)") }
    func nextDiffers(_ n: String) -> String { s("Next: \(n) (not the same)", "次は \(n)（2台で違います）") }
    var qlabNoNext: String { s("No next cue", "次のキューはありません") }
    var qlabRan: String { s("Ran", "動きました") }
    var qlabOtherCannot: String { s("TwinKeys there cannot drive QLab (older version or Windows)", "相手の TwinKeys は QLab を動かせません（古いバージョンか Windows）") }
    var qlabOtherOff: String { s("Not driven there (set to Ableton Live)", "動かしていません（設定が Ableton Live）") }
    var qlabOtherViewOnly: String { s("Can show, but cannot GO", "見るだけで、GO できません") }
    var deskFixedUnconfirmedShort: String { s("Raises to set levels (arrival unknown)", "決めた高さに上げます（届くかは不明）") }
    func deskRow(_ model: String) -> String { s("Console \(model)", "卓 \(model)") }
    var noPhoneAccepting: String { s("No iPhone (accepting)", "iPhone なし（受け付けはオン）") }
    var remoteOff: String { s("Off", "受け付けはオフ") }
    var watchNotReachable: String { s("Apple Watch (not reachable)", "Apple Watch（届きません）") }

    /// One table row for VoiceOver.
    func rowSpoken(_ row: String, _ sub: String, _ a: String, _ aText: String, _ b: String, _ bText: String) -> String {
        let head = sub.isEmpty ? row : "\(row), \(sub)"
        return s("\(head). \(a): \(aText). \(b): \(bText)", "\(head)。\(a)：\(aText)。\(b)：\(bText)")
    }

    // MARK: Cue keys row
    var keysWork: String { s("They work whichever app is in front", "どのアプリが前にあっても効きます") }
    var keysReceiveOnly: String { s("Pressing them here does nothing (this Mac only receives)", "この Mac では、押しても出ません（受けるだけ）") }
    var keysNotSent: String { s("Pressing them here does nothing (sending is off)", "この Mac では、押しても出ません（送信がオフ）") }
    var keysCaptureOff: String { s("Key capture is off: pressing them does nothing", "キー入力がオフなので、押しても出ません") }
    var keysNeedPermission: String { s("Input Monitoring is not allowed: pressing them does nothing", "「入力監視」が許可されていないので、押しても出ません") }
    var keysPaused: String { s("Paused while a password field is in use", "パスワードの入力中なので、止めています") }
    var captureOffTitle: String { s("Key capture is off", "キー入力がオフです") }

    // MARK: Bottom bar
    var otherMacButton: String { s("Another Mac…", "別の Mac…") }

    // MARK: Before connecting
    var setUpPairingTitle: String { s("Set a pairing code", "合言葉を決めてください") }
    var chooseOtherMac: String { s("Choose the other Mac", "もう1台の Mac を選んでください") }
    var lookingForMac: String { s("Looking for the other Mac…", "もう1台の Mac を探しています…") }
    func sameCodeOnly(_ code: String) -> String {
        s("Only Macs with the same pairing code (\(code)) connect.", "同じ合言葉（\(code)）の Mac だけがつながります。")
    }
    var connectedLastTime: String { s("Connected last time", "前回つないだ Mac") }
    var connectedShort: String { s("Connected", "つながっています") }
    var onSameNetwork: String { s("On this network", "同じネットワークにいます") }
    var notListedTitle: String { s("If the other Mac is not listed", "見つからないとき") }
    var notListedBody: String {
        s("Open TwinKeys on both Macs and connect them to the same network.",
          "両方の Mac で TwinKeys を開き、同じネットワークにつないでください。")
    }
    var changePairing: String { s("Change Pairing Code…", "合言葉を変える…") }

    // MARK: Settings
    var generalSection: String { s("General", "一般") }
    var livePage: String { "Live" }
    var remotePage: String { s("iPhone Remote", "iPhone リモコン") }
    var sendReceiveTitle: String { s("Sending and receiving", "送信と受信") }
    var permissionsTitle: String { s("Permissions on this Mac", "この Mac の許可") }
}
#endif
