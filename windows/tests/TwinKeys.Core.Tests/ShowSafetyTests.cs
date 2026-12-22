using System.Net;
using System.Net.Sockets;

namespace TwinKeys.Core.Tests;

using Press = KeyDownTracker.Press;

/// <summary>A cue is confirmed only when it really went out of the backup's MIDI port.</summary>
public class MidiConfirmationTests
{
    readonly TwoComputers t = new();
    CueStatus Cue => t.Main.Snapshot().LastCue!;

    [Fact]
    public void ACueTheMidiPortRefusesIsNotConfirmed()
    {
        t.Connect(); t.Tick(1.1);
        t.BackupMidi.Works = false;
        t.Press(KeyIds.Down); t.Tick(0.5);
        Assert.Equal(CueStatus.DeliveryKind.Missing, Cue.Delivery);
        Assert.Equal(0, t.CueOnsAtBackup(37));
        Assert.Equal(3, t.BackupMidi.Refused);   // the first try and the main's two resends
        Assert.Equal(1, t.Backup.Snapshot().LastCue!.Count);   // still one cue, not three
    }

    [Fact]
    public void WithoutAnyMidiOutputNothingIsConfirmed()
    {
        t.Backup = new Conductor(t.BackupId, "Backup", new AppSettings { SendKeys = false }, null, t.BackupNet, () => t.Now, () => (ulong)(t.Now * 1e9), session: 2);
        t.Backup.SetPairing(t.Secret);
        t.Connect(); t.Tick(1.1);
        t.Press(KeyIds.Down); t.Tick(0.5);
        Assert.Equal(CueStatus.DeliveryKind.Missing, Cue.Delivery);
    }

    [Fact]
    public void AResendPlaysTheCueOnceWhenThePortIsBack()
    {
        t.Connect(); t.Tick(1.1);
        t.BackupMidi.Works = false;
        t.Press(KeyIds.Down);
        t.BackupMidi.Works = true;
        t.Tick(0.5);
        Assert.Equal(CueStatus.DeliveryKind.Delivered, Cue.Delivery);
        Assert.Equal(1, t.CueOnsAtBackup(37));
        Assert.Equal(new byte[] { 0x80, 37, 0 }, t.BackupMidi.Notes[^1]);   // the key is up already: the note ends
        Assert.Equal(1, t.Backup.Snapshot().LastCue!.Count);
    }

    [Fact]
    public void WhileThePortWorksOnACueAResendNeitherConfirmsNorRepeatsIt()
    {
        t.Backup.Defer = a => a();
        t.Connect(); t.Tick(1.1);
        t.BackupMidi.Later = [];
        t.Press(KeyIds.Down); t.Tick(0.15);   // one resend has arrived
        Assert.Equal(CueStatus.DeliveryKind.Waiting, Cue.Delivery);
        Assert.Equal(1, t.CueOnsAtBackup(37));
        Assert.Single(t.BackupMidi.Later)();
        t.Pump();
        Assert.Equal(CueStatus.DeliveryKind.Delivered, Cue.Delivery);
        t.BackupMidi.Later = null;
    }
}

public class MidiDeliveryTests
{
    static readonly byte[] On = [0x90, 36, 127], Off = [0x80, 36, 0];

    /// <summary>A port that refuses the first <c>Bad</c> messages and takes <c>OpenTime</c> seconds to open.</summary>
    sealed class Port
    {
        public bool Open, Exists = true;
        public int Bad, Tries;
        public double Age, OpenTime;
        public readonly List<bool> Looks = [];
        public readonly List<byte[]> Out = [];
        public bool Send(byte[] m) => MidiDelivery.Send(m, Open, now =>
        {
            Looks.Add(now);
            Age += OpenTime;
            return Open = Exists;
        }, x =>
        {
            Tries++;
            if (Bad-- > 0) return Open = false;
            Out.Add(x);
            return true;
        }, () => Age);
    }

    [Fact]
    public void ARefusedNoteIsSentOnceMoreOnAFreshPort()
    {
        var p = new Port { Open = true, Bad = 1 };
        Assert.True(p.Send(On));
        Assert.Equal([On], p.Out);
        Assert.Equal([true], p.Looks);   // looked for the port at once
        p = new Port { Open = true, Bad = 9 };
        Assert.False(p.Send(On));
        Assert.Equal(2, p.Tries);   // once more, not forever
    }

    [Fact]
    public void ALateNoteOnIsDroppedButANoteOffStillGoesOut()
    {
        var p = new Port { Open = true, Bad = 1, OpenTime = 1 };
        Assert.False(p.Send(On));
        Assert.Empty(p.Out);
        p = new Port { Open = true, Bad = 1, OpenTime = 1 };
        Assert.True(p.Send(Off));
        p = new Port { OpenTime = 1 };   // the port was away and took long to open
        Assert.False(p.Send(On));
        Assert.Empty(p.Out);
    }

    [Fact]
    public void AMissingPortIsReported()
    {
        var p = new Port { Exists = false };
        Assert.False(p.Send(On));
        Assert.Equal(0, p.Tries);
        Assert.True(MidiDelivery.RetryDeadline < Conductor.CueAnswerTimeout);
    }
}

public class MissedKeyUpTests
{
    const uint VkDown = 0x28;

    [Fact]
    public void AHeldKeyRepeatsAndAPressAfterAMissedKeyUpIsNew()
    {
        var d = new KeyDownTracker();
        Assert.Equal(Press.New, d.Down(KeyIds.Down, VkDown, 1000));
        Assert.Equal(Press.Repeat, d.Down(KeyIds.Down, VkDown, 2000));   // the longest delay before repeating
        Assert.Equal(Press.Repeat, d.Down(KeyIds.Down, VkDown, 4000));   // Filter Keys: 2 s
        Assert.Equal(Press.NewAfterMissedUp, d.Down(KeyIds.Down, VkDown, 9000));
        d.Up(KeyIds.Down);
        Assert.Equal(Press.New, d.Down(KeyIds.Down, VkDown, 9100));
        d.Clear();
        Assert.Equal(Press.New, d.Down(KeyIds.Down, VkDown, 9200));
    }

    [Fact]
    public void TheClockOfTheEventsMayWrapAround()
    {
        var d = new KeyDownTracker();
        d.Down(KeyIds.Down, VkDown, uint.MaxValue - 10);
        Assert.Equal(Press.Repeat, d.Down(KeyIds.Down, VkDown, 20));
        Assert.Equal(Press.NewAfterMissedUp, d.Down(KeyIds.Down, VkDown, 5000));
    }

    [Fact]
    public void OnlyReleasedKeysAreForgotten()
    {
        var d = new KeyDownTracker();
        d.Down(KeyIds.Down, VkDown, 0); d.Down(KeyIds.Space, 0x20, 0);
        Assert.Equal([KeyIds.Down], d.RemoveReleased(vk => vk == 0x20));
        Assert.Equal(Press.Repeat, d.Down(KeyIds.Space, 0x20, 100));
        Assert.Equal(Press.New, d.Down(KeyIds.Down, VkDown, 100));
    }

    [Fact]
    public void ThePressAfterAMissedKeyUpFiresItsCue()
    {
        var t = new TwoComputers();
        t.Connect(); t.Tick(1.1);
        var d = new KeyDownTracker();
        // As the keyboard hook does it.
        void KeyDown(uint time)
        {
            var p = d.Down(KeyIds.Down, VkDown, time);
            if (p == Press.NewAfterMissedUp) t.Main.HandleKey(new(KeyIds.Down, false));
            t.Main.HandleKey(new(KeyIds.Down, true, p == Press.Repeat));
            t.Pump();
        }
        KeyDown(1000); KeyDown(1500);
        Assert.Equal(1, t.CueOnsAtBackup(37));
        KeyDown(20_000);   // the key-up went to the lock screen
        Assert.Equal(2, t.CueOnsAtBackup(37));
        Assert.Equal(1, t.BackupMidi.Count(0x80, 37, 0));
    }
}

public class KeyLearnerTests
{
    [Fact]
    public void EndsByItselfAfterTwoMinutes()
    {
        double now = 0;
        var l = new KeyLearner(() => now);
        Assert.Null(l.Current);
        Action<KeyInput> a = _ => { };
        l.Start(a);
        now = 119;
        Assert.Same(a, l.Current);
        now = 120;
        Assert.Null(l.Current);
        l.Start(a); l.Stop();
        Assert.Null(l.Current);
    }
}

public class MainLostTests
{
    [Fact]
    public void ALostMainIsNoticedWithNoWindowOpen()
    {
        var t = new TwoComputers();
        t.Connect(); t.Tick(1.1);
        Assert.False(t.Backup.MainLost);
        t.MainToBackupUp = t.BackupToMainUp = false;
        t.Tick(20);   // nobody asked meanwhile: TwinKeys only sat in the notification area
        Assert.True(t.Backup.MainLost);
        Assert.False(t.Main.MainLost);   // the main sends keys: losing the backup is another matter
        t.Backup.ClaimMain();
        Assert.False(t.Backup.MainLost);
    }

    [Fact]
    public void AGoodbyeIsNoLossAndIsTold()
    {
        var t = new TwoComputers();
        string? left = null;
        t.Backup.OnPeerGoodbye = p => left = p;
        t.Connect(); t.Tick(1.1);
        t.Main.Disconnect(); t.Pump(); t.Tick(10);
        Assert.False(t.Backup.MainLost);
        Assert.Equal(t.MainKey, left);
    }

    [Fact]
    public void NothingHidesTheTakeover()
    {
        Assert.Equal(BannerKind.MainLost, Banners.Choose(true, true, true, true, true, true, true, true));
        Assert.Equal(BannerKind.Approval, Banners.Choose(false, true, true, true, true, true, true, true));
        Assert.Equal(BannerKind.SetDifference, Banners.Choose(false, false, false, false, false, false, false, true));
        Assert.Equal(BannerKind.None, Banners.Choose(false, false, false, false, false, false, false, false));
    }
}

public class AutoReconnectTests
{
    static PeerInfo Mac(string? boot, string v = "2") => new("MAC", "Main", true, false, v, "mac", boot);

    [Fact]
    public void ConnectsToTheLastComputerButNotAfterDisconnect()
    {
        var a = new AutoReconnect();
        Assert.Equal("MAC", a.Target("MAC", [Mac("1")]));
        Assert.Null(a.Target("OTHER", [Mac("1")]));
        Assert.Null(a.Target(null, [Mac("1")]));
        Assert.Null(a.Target("MAC", [Mac("1", "1")]));
        a.Disconnected();
        Assert.Null(a.Target("MAC", [Mac("2")]));
        a.Connected();
        Assert.Equal("MAC", a.Target("MAC", [Mac("2")]));
    }

    [Fact]
    public void AfterAGoodbyeOnlyANewStartOfThatTwinKeysConnects()
    {
        var a = new AutoReconnect();
        a.SaidGoodbye("MAC", [Mac("1")]);
        Assert.Null(a.Target("MAC", [Mac("1")]));
        Assert.Null(a.Target("MAC", []));
        Assert.Null(a.Target("MAC", [Mac("1")]));   // gone from the list for a while, but still the same run
        Assert.Equal("MAC", a.Target("MAC", [Mac("2")]));
        // It was not on the list when it said goodbye: the first run seen is the one that did.
        a.SaidGoodbye("MAC", []);
        Assert.Null(a.Target("MAC", [Mac("2")]));
        Assert.Null(a.Target("MAC", [Mac("2")]));
        Assert.Equal("MAC", a.Target("MAC", [Mac("3")]));
    }

    [Fact]
    public void ADisconnectAtTheMainIsNotUndone()
    {
        // What the app does at each look on the network, every 35 s (the main forgets its "declined" after 30 s).
        var t = new TwoComputers();
        var a = new AutoReconnect();
        PeerInfo[] seen = [new(t.MainKey, "Main", true, false, "2", "mac", "1")];
        t.Backup.OnPeerGoodbye = p => a.SaidGoodbye(p, seen);
        void Look() { if (t.Backup.Snapshot().Link is LinkStateMachine.State.Idle && a.Target(t.MainKey, seen) is string p) t.Backup.Connect(p); t.Pump(); }
        Look();
        Assert.NotNull(t.Main.Snapshot().LinkedPeer);
        t.Tick(2);
        t.Main.Disconnect(); t.Pump();
        for (int i = 0; i < 4; i++) { t.Tick(35); Look(); Assert.Null(t.Main.Snapshot().LinkedPeer); }
    }
}

public class HostNameTests
{
    [Fact]
    public async Task ATextThatIsTooLongIsJustNotAnAddress()
    {
        var long1 = new string('a', 256);
        Assert.NotNull(ManualAddress.Parse(long1));
        Assert.Null(await ManualAddress.ResolveAsync(long1));
        Assert.Equal(IPAddress.Parse("192.168.1.20"), await ManualAddress.ResolveAsync("192.168.1.20"));
    }

    [Fact]
    public async Task KeepsLookingUntilTheNetworkIsUp()
    {
        int lookups = 0;
        var waits = new List<double>();
        var a = await ManualAddress.ResolveWithRetryAsync("stage-mac.local", CancellationToken.None,
            _ => ++lookups < 4 ? throw new SocketException((int)SocketError.HostNotFound) : Task.FromResult<IPAddress[]>([IPAddress.IPv6Loopback, IPAddress.Loopback]),
            (d, _) => { waits.Add(d.TotalSeconds); return Task.CompletedTask; });
        Assert.Equal(IPAddress.Loopback, a);
        Assert.Equal([1, 2, 4], waits);
    }

    [Fact]
    public async Task StopsWhenThePersonDoesSomethingElse()
    {
        using var stop = new CancellationTokenSource();
        var a = await ManualAddress.ResolveWithRetryAsync("stage-mac.local", stop.Token,
            _ => throw new SocketException((int)SocketError.HostNotFound), (_, c) => { stop.Cancel(); return Task.FromCanceled(c); });
        Assert.Null(a);
    }
}
