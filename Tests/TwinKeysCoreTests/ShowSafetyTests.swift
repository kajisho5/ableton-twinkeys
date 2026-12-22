import Foundation
import XCTest
@testable import TwinKeysCore

// Failures during a show found by the review of 2.4.0.

extension CueTests {
    /// Turning TwinKeys Remote on or off sets the same pairing code again.
    func testSettingTheSamePairingCodeKeepsTheLink() {
        connect(); tick(1.1)
        main.setPairing(secret); pump(); tick(1.1)
        XCTAssertEqual(main.snapshot().link, .connected(peer: backupID.uuidString))
        XCTAssertEqual(backup.snapshot().link, .connected(peer: mainID.uuidString))
        press()
        XCTAssertEqual(cueOnsAtBackup(37), 1)
        // Another code still ends it.
        main.setPairing(PairingSecret(keyBytes: Array(repeating: 8, count: 32))); pump()
        XCTAssertEqual(main.snapshot().link, .idle)
    }

    func relink() {
        mainToBackupUp = true; backupToMainUp = true
        tick(12)
        XCTAssertEqual(main.snapshot().link, .connected(peer: backupID.uuidString))
    }

    /// The backup became the main while the link was down: the old main's values are out of date.
    func testOldMainDoesNotOverwriteTheNewMainsMixerWhenItComesBack() {
        var onMain: [LiveCommand] = [], onBackup: [LiveCommand] = []
        main.onLiveCommand = { onMain.append($0) }
        backup.onLiveCommand = { onBackup.append($0) }
        connect(); tick(1.1)
        mainToBackupUp = false; backupToMainUp = false
        tick(4)
        main.forwardLive(.setVolume(track: 1, value: 0.3))
        backup.claimMain()
        backup.forwardLive(.setVolume(track: 1, value: 0.8))
        // The first claim sent when the link is back gets lost too.
        var lost = 0
        dropFromBackupFn = { x in if x[3] == 0x1E, lost < 2 { lost += 1; return true }; return false }
        relink()
        XCTAssertEqual(onBackup, [])
        XCTAssertEqual(onMain, [.setVolume(track: 1, value: 0.8)])
    }

    /// The handover (or the answer to it) is lost: never two Macs that only receive.
    func testReturnToMainIsRepeatedUntilTheOtherMacHasTheRole() {
        connect(); tick(1.1)
        backup.claimMain(); tick(1.1)
        XCTAssertFalse(main.snapshot().sendKeys)
        var lost = 0
        dropFromBackupFn = { x in if x[3] == 0x1F, lost < 3 { lost += 1; return true }; return false }
        XCTAssertTrue(backup.handOverMain()); pump()
        XCTAssertTrue(backup.snapshot().sendKeys, "still the main until the other Mac has it")
        tick(0.5)
        XCTAssertEqual(lost, 3)
        XCTAssertTrue(main.snapshot().sendKeys)
        XCTAssertTrue(main.claimsMain)
        XCTAssertFalse(backup.snapshot().sendKeys)
        tick(3)
        XCTAssertTrue(main.snapshot().sendKeys)
        XCTAssertFalse(backup.snapshot().sendKeys)
    }

    func testReturnToMainWithoutAnAnswerChangesNothing() {
        connect(); tick(1.1)
        backup.claimMain(); tick(1.1)
        backupToMainUp = false                       // the link still looks up for 3 s
        XCTAssertTrue(backup.handOverMain())
        tick(1.5)
        XCTAssertTrue(backup.snapshot().sendKeys)
        XCTAssertTrue(backup.claimsMain)
        backupToMainUp = true
        tick(3)
        XCTAssertTrue(backup.snapshot().sendKeys, "given up: not handed over later by surprise")
        XCTAssertFalse(main.snapshot().sendKeys)
    }

    /// The other Mac's clock is behind and it never heard our claim: its answer still counts.
    func testReturnToMainAcceptsAnAnswerFromASlowClock() {
        backup.wallClock = { 2_000_000_000 }; main.wallClock = { 1_000_000 }
        connect(); tick(1.1)
        dropFromBackupFn = { x in x[3] == 0x1E }
        backup.claimMain(); pump()
        XCTAssertTrue(backup.handOverMain()); pump(); tick(0.2)
        XCTAssertFalse(backup.snapshot().sendKeys)
        XCTAssertTrue(main.snapshot().sendKeys)
    }

    /// Versions before roles never answer: the Mac hands over at once, as it always did.
    func testReturnToMainWithAnOlderVersionIsImmediate() {
        dropFromBackup = [0x1E, 0x1F, 0x21, 0x22]    // here the "backup" plays the older version
        connect(); tick(1.1)
        main.claimMain()
        XCTAssertTrue(main.handOverMain())
        XCTAssertFalse(main.snapshot().sendKeys)
    }

    /// A lost command must not be sent again after a newer one for the same thing.
    func testAResendDoesNotOvertakeANewerCommand() throws {
        var ran: [LiveCommand] = []
        backup.onLiveCommand = { ran.append($0) }
        connect(); tick(1.1)
        let pairs: [(LiveCommand, LiveCommand)] = [
            (.setMute(track: 1, on: true), .setMute(track: 1, on: false)),
            (.fireScene(3), .fireScene(4)), (.fireScene(3), .stopAll), (.stop, .play),
            (.fireClip(track: 2, scene: 1), .fireClip(track: 2, scene: 5)),
        ]
        for (old, new) in pairs {
            ran.removeAll()
            dropMain = { $0[3] == 0x18 }
            let id = try XCTUnwrap(main.forwardLive(old)); pump()
            dropMain = { _ in false }
            now += 0.05
            _ = try XCTUnwrap(main.forwardLive(new)); pump()
            tick(3)
            XCTAssertEqual(ran, [new], "\(old) then \(new)")
            XCTAssertEqual(main.liveDelivery(id), "missing")
        }
        // Not about the same thing: both arrive.
        ran.removeAll()
        dropMain = { $0[3] == 0x18 }
        main.forwardLive(.fireClip(track: 1, scene: 1)); pump()
        dropMain = { _ in false }
        main.forwardLive(.fireClip(track: 2, scene: 1)); pump()
        tick(0.4)
        XCTAssertEqual(Set(ran.map { "\($0)" }).count, 2)
    }

    /// The last position of a fader reaches the backup even when its packets were lost.
    func testTheLastFaderValueIsSentAgain() {
        var ran: [LiveCommand] = []
        backup.onLiveCommand = { ran.append($0) }
        connect(); tick(1.1)
        dropMain = { $0[3] == 0x18 }
        main.forwardLive(.setVolume(track: 1, value: 0.4)); pump()
        dropMain = { _ in false }
        tick(0.2)
        XCTAssertEqual(ran, [.setVolume(track: 1, value: 0.4)])
        // Lost for longer than the resends last, on a link that stays up.
        ran.removeAll()
        dropMain = { $0[3] == 0x18 }
        main.forwardLive(.setVolume(track: 1, value: 0.7)); main.forwardLive(.fireScene(2)); pump()
        tick(0.5)
        dropMain = { _ in false }
        tick(2)
        XCTAssertEqual(ran, [.setVolume(track: 1, value: 0.7)], "a scene is never launched late")
    }

    /// A hello captured from an earlier launch, replayed while the link is down, must not lock the
    /// real Mac out.
    func testReplayedOldHelloWhileDownDoesNotLockOutTheRealMac() {
        let oldNet = FakeNet()
        let old = Conductor(instanceID: mainID, displayName: "Main", settings: AppSettings(), midi: nil, net: oldNet,
                            session: 77, clock: { [unowned self] in now }, nanos: { 0 })
        old.setPairing(secret)
        old.connect(to: backupID.uuidString)
        let captured = oldNet.outbox.map(\.bytes)
        connect(); tick(1.1)
        mainToBackupUp = false; backupToMainUp = false
        tick(4)
        for b in captured { backup.receive(b, knownPeer: nil) }
        XCTAssertNotEqual(backup.snapshot().link, .connected(peer: mainID.uuidString))
        relink()
        XCTAssertEqual(backup.snapshot().link, .connected(peer: mainID.uuidString))
        press()
        XCTAssertEqual(cueOnsAtBackup(37), 1)
        // After a manual disconnect too.
        main.disconnect(); pump()
        for b in captured { backup.receive(b, knownPeer: nil) }
        pump(); connect(); tick(1.1); press()
        XCTAssertEqual(cueOnsAtBackup(37), 2)
    }

    /// A Mac that restarted (new session) links again while the other one is idle or retrying,
    /// whichever side says hello. After a disconnect by hand it stays refused.
    func testARestartedMacLinksAgainFromIdle() {
        connect(); tick(1.1)
        func restartMain(_ session: UInt32) {
            mainNet = FakeNet()
            main = make(mainID, "Main", { var s = AppSettings(); s.receiveNotes = false; return s }(), mainMIDI, mainNet, session: session)
        }
        main.prepareForQuit(); pump()
        XCTAssertEqual(backup.snapshot().link, .idle)
        restartMain(5)
        connect(); tick(1.1); press()
        XCTAssertEqual(cueOnsAtBackup(37), 1)
        // A crash; the backup keeps retrying and says hello first.
        restartMain(6)
        tick(12)
        XCTAssertEqual(main.snapshot().link, .connected(peer: backupID.uuidString))
        press()
        XCTAssertEqual(cueOnsAtBackup(37), 2)
        // Disconnected by hand on the backup, then the main restarts and connects.
        backup.disconnect(); pump()
        restartMain(7)
        main.connect(to: backupID.uuidString); tick(5)
        XCTAssertNotEqual(main.snapshot().link, .connected(peer: backupID.uuidString))
        XCTAssertEqual(backup.snapshot().link, .idle)
    }

    /// The main Mac dies: the backup knows after 3 s, not 6.
    func testTheMainCountsAsLostAfterThreeSecondsOfSilence() {
        connect(); tick(1.1)
        var w = MainLossWatch()
        w.update(backup.snapshot().link, now: now)
        mainToBackupUp = false
        let dead = now
        var lostAt: Double?
        while lostAt == nil, now < dead + 8 {
            tick(0.05)
            w.update(backup.snapshot().link, now: now)
            if w.isLost(now: now) { lostAt = now }
        }
        XCTAssertEqual(try XCTUnwrap(lostAt) - dead, 3, accuracy: 0.3)
    }
}

extension DeskPlannerTests {
    /// Someone already swapped the faders by hand: the takeover must not pull down the only channel
    /// that still sounds.
    func testTakeoverNeverLowersThisMacsChannel() throws {
        let a = DeskChannel(.input, 1), b = DeskChannel(.input, 2), own9 = DeskChannel(.input, 9), own10 = DeskChannel(.input, 10)
        let two = Array(rows.prefix(2))
        let r = try DeskPlanner.takeover(rows: two, model: .ql5, otherLevels: [a: -32768, b: -2000], ownLevels: [own9: 0, own10: -500],
                                         fade: 0.5, pullOtherToMinusInfinity: true)
        XCTAssertNil(r.plan.targets[own9])
        XCTAssertNil(r.plan.targets[own10])
        XCTAssertEqual(r.plan.targets[b], -32768)
        // Undone: the other Mac's channels come back, this Mac's stay where they are.
        let undo = DeskPlanner.restore(r, current: nil).targets
        XCTAssertEqual(undo[b], -2000)
        XCTAssertNil(undo[own9])
        XCTAssertNil(undo[own10])
        // A lower one still rises.
        let up = try DeskPlanner.takeover(rows: two, model: .ql5, otherLevels: [a: -600, b: -600], ownLevels: [own9: -2000, own10: -600],
                                          fade: 0, pullOtherToMinusInfinity: false)
        XCTAssertEqual(up.plan.targets, [own9: -600])
    }
}

extension DeskLinkTests {
    func testTakeoverAfterASwapByHandKeepsTheSound() {
        console.levels = [FaderAddress(.input, x: 0): -32768, FaderAddress(.input, x: 8): 0]
        start(settings(rows: [deskRow(mainChannel: 1, backupChannel: 9)]))
        let (r, actions) = link.startTakeover(now: now, automatic: true)
        XCTAssertTrue(r.isReady, "\(r)")
        run(actions)
        advance(2)
        XCTAssertEqual(console.levels[FaderAddress(.input, x: 8)], 0)
        XCTAssertEqual(link.snapshot(now: now).move?.check, .ok)
    }
}

extension QLabDriverTests {
    /// ↓ and Space right after it: QLab moved to the next cue, its update has not arrived yet.
    func testGoRightAfterNextStartsTheSameCueOnBothMacs() {
        let stale = mainQ.snapshot                              // 13 standing by
        var asked: ((String?) -> Void)?
        mainD = QLabDriver(conductor: link.main, settings: QLabSettings(), target: .qlab, clock: { [unowned self] in self.link.now },
                           snapshot: { stale }, runLocal: { [unowned self] c, b, done in self.mainQ.run(c, asBackup: b, done: done) },
                           followLocal: { _ in }, askNext: { asked = $0 })
        mainD.command(QLabCommand(action: .playheadNext)) { _ in }
        link.now += 0.03
        var out: QLabDriver.Outcome?
        mainD.command(QLabCommand(action: .go)) { out = $0 }
        link.pump()
        XCTAssertEqual(mainQ.started, ["14"])
        XCTAssertEqual(backupQ.started, [], "waits for the number")
        asked?("14")
        finish { out != nil }
        XCTAssertEqual(backupQ.started, ["14"])
        XCTAssertEqual(out?.backup, "delivered")
        XCTAssertEqual(mainD.lastCommand?.number, "14")
    }

    /// QLab does not say in time, or another command comes first: the GO still goes, and in order.
    func testAGoWaitingForItsNumberIsNeverOvertakenOrForgotten() {
        let stale = mainQ.snapshot
        mainD = QLabDriver(conductor: link.main, settings: QLabSettings(), target: .qlab, clock: { [unowned self] in self.link.now },
                           snapshot: { stale }, runLocal: { [unowned self] c, b, done in self.mainQ.run(c, asBackup: b, done: done) },
                           followLocal: { _ in }, askNext: { _ in })
        mainQ.playhead = 3; backupQ.playhead = 3                // 11
        mainD.command(QLabCommand(action: .playheadNext)) { _ in }
        mainD.command(QLabCommand(action: .go)) { _ in }
        mainD.command(QLabCommand(action: .panic)) { _ in }
        finish { self.backupQ.events.contains("panic") }
        XCTAssertEqual(backupQ.started, ["12"], "started before the panic, not after it")
        link.now += 1
        mainD.command(QLabCommand(action: .go)) { _ in }
        link.now += 0.3
        finish { self.backupQ.started.count == 2 }
        XCTAssertEqual(backupQ.started, ["12", "13"])
    }

    /// The backup's QLab was just told to move (a follow) and the GO arrives before its update.
    func testBackupGoesTheMainsCueWhileItsOwnPlayheadIsMoving() {
        let stale = backupQ.snapshot                            // shows 13
        backupQ.playhead = 4                                    // but QLab stands by on 12
        var ran: [OSCMessage] = []
        link.backup.onQLabCommandRun = { cmd, answer in
            if case let .send(m, code) = QLabPlanner.plan(cmd, workspace: "W", cues: stale.allCues, playhead: stale.playhead, asBackup: true) {
                ran += m; m.forEach { self.backupQ.apply($0) }; answer(code)
            }
        }
        _ = send(QLabCommand(action: .go, expect: "13"))
        XCTAssertEqual(backupQ.started, ["13"])
        XCTAssertEqual(ran, [OSCMessage("/workspace/W/cue_id/u13/go")])
    }

    /// The Conductor's hooks use the driver while they hold the Conductor's lock; the driver must not
    /// ask the Conductor while it holds its own (both would wait forever).
    func testDriverAndConductorDoNotDeadlock() {
        let driver = mainD!, conductor = link.main!
        driver.command(QLabCommand(action: .go, expect: "13")) { _ in }       // waits for the backup
        let inHook = DispatchSemaphore(value: 0), hookDone = expectation(description: "hook"), tickDone = expectation(description: "tick")
        conductor.log = { _ in                                 // called with the Conductor's lock held
            inHook.signal()
            Thread.sleep(forTimeInterval: 0.3)
            _ = driver.currentTarget
        }
        DispatchQueue.global().async { conductor.panic(); hookDone.fulfill() }
        inHook.wait()
        DispatchQueue.global().async { driver.tick(); tickDone.fulfill() }
        wait(for: [hookDone, tickDone], timeout: 5)
    }

    private func finish(_ cond: () -> Bool) {
        let deadline = Date().addingTimeInterval(3)
        while !cond(), Date() < deadline {
            link.pump(); mainD.tick()
            Thread.sleep(forTimeInterval: 0.005)
            link.now += 0.002
        }
        link.pump()
    }
}

/// `/connect` answered late, or not at all, over a hand-driven connection.
final class QLabConnectTests: XCTestCase {
    var now = 0.0
    var sent: [OSCMessage] = []
    var engine: QLabEngine!

    override func setUp() {
        engine = QLabEngine(config: .init(passcode: "1234"), clock: { [unowned self] in self.now })
        engine.send = { [unowned self] bytes in
            var d = SLIPDecoder()
            self.sent += d.feed(bytes).compactMap(OSCMessage.decode)
        }
    }

    func reply(_ address: String, _ data: String) {
        engine.received(SLIP.encode(OSCMessage("/reply" + address, [.string("{\"address\":\"\(address)\",\"status\":\"ok\",\"data\":\(data)}")]).encoded()))
    }
    func wait(_ s: Double) { let end = now + s; while now < end - 1e-9 { now += 0.1; engine.tick() } }
    func count(_ address: String) -> Int { sent.filter { $0.address == address }.count }

    func testASlowConnectAnswerStillConnects() {
        engine.transportConnected()
        reply("/workspaces", #"[{"uniqueID":"W","displayName":"sample-show"}]"#)
        XCTAssertEqual(engine.snapshot.state, .authorizing)
        wait(3)
        reply("/workspace/W/connect", #""ok:view|control""#)
        XCTAssertEqual(engine.snapshot.state, .ready)
        XCTAssertEqual(count("/workspace/W/connect"), 1)
    }

    func testNoConnectAnswerStartsAgain() {
        engine.transportConnected()
        reply("/workspaces", #"[{"uniqueID":"W","displayName":"sample-show"}]"#)
        wait(8)
        XCTAssertEqual(engine.snapshot.state, .connecting)
        reply("/workspaces", #"[{"uniqueID":"W","displayName":"sample-show"}]"#)
        XCTAssertEqual(count("/workspace/W/connect"), 2)
        reply("/workspace/W/connect", #""ok:view|control""#)
        XCTAssertEqual(engine.snapshot.state, .ready)
    }

    func testAskNextTellsTheCueStandingBy() {
        engine.transportConnected()
        reply("/workspaces", #"[{"uniqueID":"W","displayName":"sample-show"}]"#)
        reply("/workspace/W/connect", #""ok:view|control""#)
        reply("/workspace/W/cueLists", #"[{"uniqueID":"L","listName":"Main","cues":[{"uniqueID":"u5","number":"5"},{"uniqueID":"u6","number":"6"}]}]"#)
        reply("/workspace/W/cue/playhead/uniqueID", #""u5""#)
        var n: String? = "?"
        engine.askNext { n = $0 }
        reply("/workspace/W/cue/playhead/uniqueID", #""u6""#)
        XCTAssertEqual(n, "6")
        engine.askNext { n = $0 }
        wait(1.1)
        XCTAssertNil(n)
    }
}

final class RemoteSlotsTests: XCTestCase {
    /// Connections that say nothing never keep a real iPhone out.
    func testSilentConnectionsDoNotTakeADevicesPlace() {
        XCTAssertEqual(RemoteSlots.admit(devices: 0, handshakes: Array(repeating: 1, count: 8)), .accept)
        var full = (0..<RemoteSlots.maxHandshakes).map { Double($0) + 10 }
        full[5] = 1
        XCTAssertEqual(RemoteSlots.admit(devices: 7, handshakes: full), .replace(5))
        XCTAssertEqual(RemoteSlots.admit(devices: RemoteSlots.maxDevices, handshakes: []), .refuse)
    }
}
