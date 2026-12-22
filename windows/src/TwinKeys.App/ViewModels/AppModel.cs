using System.Diagnostics;
using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using CommunityToolkit.Mvvm.ComponentModel;
using Microsoft.UI.Dispatching;
using TwinKeys.App.Platform;
using TwinKeys.Core;

namespace TwinKeys.App.ViewModels;

/// <summary>
/// Everything the windows and the tray menu show and do, around one Conductor (the Windows
/// counterpart of the Mac's AppModel). Platform parts: the keyboard hook, WinMM MIDI out, UDP,
/// mDNS, DPAPI; Live through TwinKeysBridge (phase 2). The windows read <see cref="Snapshot"/> a few
/// times a second.
/// </summary>
internal sealed class AppModel : ObservableObject, IDisposable
{
    public const int HotKeyCapture = 1, HotKeyAllNotesOff = 2;
    public static string Version => typeof(AppModel).Assembly.GetName().Version is { } v ? $"{v.Major}.{v.Minor}.{v.Build}" : "0.1.0";
    public const string ReleasesPage = "https://github.com/kajisho5/ableton-twinkeys/releases";
    public const string HelpPageJa = "https://github.com/kajisho5/ableton-twinkeys/blob/main/docs/help/ja.md#windows-版試験版";
    public const string HelpPageEn = "https://github.com/kajisho5/ableton-twinkeys/blob/main/docs/help/en.md#windows-test-version";

    private readonly DispatcherQueue ui;
    private readonly SettingsStore store;
    private readonly FileLog log;
    private readonly PairingStore pairing;
    private readonly Stopwatch clock = Stopwatch.StartNew();
    private readonly KeyboardHook hook = new();
    private readonly DnsSdDiscovery discovery;
    private readonly Timer ticker;
    private readonly Timer liveTicker;
    private readonly AutoReconnect reconnect = new();
    private readonly KeyLearner learner;
    /// <summary>Ends the search for a host name of the last session (the person did something else).</summary>
    private CancellationTokenSource? hostSearch;
    private bool keepsAwake;
    private readonly RemoteAdvertiser remoteAdvertiser = new();
    private readonly object remoteLock = new();
    private RemoteStatus? statusSnapshot;
    private double lastStatusBroadcast;
    private PairingSecret? secret;
    private bool disposed;

    public AppSettings Settings { get; }
    public Conductor Conductor { get; }
    public UdpTransport Net { get; } = new();
    public WinMmMidiOut Midi { get; }
    /// <summary>This PC's Live (TwinKeysBridge on 127.0.0.1).</summary>
    public BridgeClient Bridge { get; } = new();
    /// <summary>Live answered within the last 6 s (refreshed twice a second).</summary>
    public bool LiveConnected { get; private set; }
    /// <summary>Live still runs an older TwinKeysBridge than the one in this app.</summary>
    public bool BridgeNeedsRestart { get; private set; }
    /// <summary>The iPhone remote server (phase 3).</summary>
    public RemoteServer Remote { get; }
    /// <summary>Approved iPhones connected now.</summary>
    public int RemoteClients { get; private set; }
    public WatchLevel RemoteWatch { get; private set; }
    /// <summary>An iPhone is asking to connect: (token, name, 4-digit code). Answer with <see cref="AnswerApproval"/>.</summary>
    public (int Token, string Name, string Code)? PendingApproval { get; private set; }
    private Action<bool>? pendingAnswer;
    public string DisplayName { get; } = Environment.MachineName;
    public string? PairingCode { get; private set; }
    /// <summary>A problem to show at the top of the window (null: none).</summary>
    public string? Problem { get; private set; }
    /// <summary>True while a text box or a dialog of TwinKeys has the keyboard (keys then go there, not to cues; as on the Mac).</summary>
    public bool OwnInputHasFocus => ownInput;
    private volatile bool ownInput;
    private readonly HashSet<(object Window, object Part)> ownInputs = [];
    /// <summary>The last test note reached the port without an error.</summary>
    public bool TestSendWorked { get; private set; }

    /// <summary>Peers, settings or the language changed (on the UI thread).</summary>
    public event Action? Changed;
    public event Action? LanguageChanged;
    public event Action? ShowMainRequested;
    public event Action? ShowSettingsRequested;

    public AppModel(DispatcherQueue ui)
    {
        this.ui = ui;
        learner = new KeyLearner(() => clock.Elapsed.TotalSeconds);
        store = new SettingsStore(SettingsStore.DefaultDirectory);
        var (settings, broken) = store.Load();
        Settings = settings;
        log = new FileLog(store.LogsDirectory);
        log.Write($"TwinKeys for Windows {Version} starting ({System.Runtime.InteropServices.RuntimeInformation.OSDescription}, {System.Runtime.InteropServices.RuntimeInformation.ProcessArchitecture})");
        Strings.Use(Settings.Language);
        if (broken is not null) Problem = Strings.Current.F("ProblemSettingsBroken", broken);
        if (store.IsLocked) Problem = Strings.Current["ProblemSettingsLocked"];
        if (!SecureChannel.IsSupported) Problem = Strings.Current["ProblemNoChaCha"];

        Midi = new WinMmMidiOut(Settings.MidiPortName) { Log = log.Write };
        if (Settings.MidiMode != MidiOutputMode.Loopback) Midi.SetPort(Settings.MidiPortName, false);

        Conductor = new Conductor(Settings.InstanceId, DisplayName, Settings, Midi, Net,
            () => clock.Elapsed.TotalSeconds, () => (ulong)clock.Elapsed.Ticks * 100);
        Conductor.Log = log.Write;
        Conductor.OnPeerGoodbye = peer =>
        {
            reconnect.SaidGoodbye(peer, discovery?.Peers ?? []);
            ui.TryEnqueue(() => hostSearch?.Cancel());   // someone ended the link: do not look for that computer any more
        };
        Conductor.OnRoleChange = isMain => ui.TryEnqueue(() => RoleChanged(isMain));
        // Backup: Live commands forwarded by the main run on this PC's Live, and the main is told what Live did.
        Conductor.OnLiveCommandRun = (cmd, answer) =>
            Bridge.Run(cmd, done: (ok, err) => answer(ok ? Conductor.LiveRun.Ran : err == "no_answer" ? Conductor.LiveRun.NoAnswer : Conductor.LiveRun.Refused));
        Net.OnDatagram = (bytes, known) => Conductor.Receive(bytes, known);
        Net.OnNewRoute = Conductor.NewRoute;
        Net.Log = log.Write;

        pairing = new PairingStore(store.Directory);
        var code = pairing.Load();
        if (code is not null && PairingSecret.FromCode(code) is PairingSecret saved)
        {
            PairingCode = Pairing.Formatted(Pairing.Normalize(code)!);
            Conductor.SetPairing(saved);
            secret = saved;
        }
        Remote = new RemoteServer(GuidBytes.ToSwiftString(Settings.InstanceId), DisplayName, RemoteServer.DefaultPort);

        try { Net.Start(); }
        catch (SocketException e)
        {
            Problem = Strings.Current["ProblemListen"];
            log.Write("UDP listen failed: " + e.Message);
        }

        discovery = new DnsSdDiscovery(GuidBytes.ToSwiftString(Settings.InstanceId))
        {
            Log = log.Write,
            EndPointChanged = (id, ep) => Net.SetDiscovered(id, ep),
            PeersChanged = _ => ui.TryEnqueue(PeersChanged),
            DuplicateId = () => ui.TryEnqueue(ReportDuplicateId),
        };
        Conductor.IsKnownPeer = discovery.IsVisible;
        try
        {
            discovery.Start();
            Advertise();
        }
        catch (Exception e) when (e is DllNotFoundException or EntryPointNotFoundException)
        {
            log.Write("mDNS is not available: " + e.Message);
        }

        hook.OnKey = OnKey;
        hook.OnHotKey = OnHotKey;
        hook.OnEventsMissed = Conductor.ReleaseHeldKeys;
        hook.Log = log.Write;
        hook.Start();
        RegisterHotKeys();
        if (!hook.IsInstalled) Problem = Strings.Current["ProblemHook"];

        ticker = new Timer(_ => { try { Conductor.Tick(); } catch (Exception e) { log.Write("Tick failed: " + e); } }, null, 0, 50);

        // Live (phase 2): an older TwinKeysBridge from a previous TwinKeys is replaced with the one in this app.
        Bridge.Log = log.Write;
        var installer = Installer;
        if (installer.UpdateIfOutdated()) log.Write($"Live Bridge: installed copy updated to version {installer.BundledVersion}");
        Bridge.Start();
        StartRemote();
        liveTicker = new Timer(_ => { try { RefreshLive(); } catch (Exception e) { log.Write("Live refresh failed: " + e); } }, null, 500, 500);

        // Connect again to the computer used last time (by IP address now; by name when mDNS sees it).
        if (Settings.LastPeerId?.StartsWith(PeerInfo.ManualPrefix, StringComparison.Ordinal) == true && Settings.ManualAddress is string addr)
            _ = ReconnectByAddressAsync(addr);
    }

    public ConductorSnapshot Snapshot() => Conductor.Snapshot();

    // MARK: Live (phase 2)

    /// <summary>The Bridge files inside this app (copied next to TwinKeys.exe by the build).</summary>
    public static string BundledBridge => Path.Combine(AppContext.BaseDirectory, BridgeInstaller.FolderName);
    public static string DefaultUserLibrary => BridgeInstaller.DefaultUserLibrary(Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments));
    public BridgeInstaller Installer => new(BundledBridge, Settings.LiveUserLibrary ?? DefaultUserLibrary);

    private void RefreshLive()
    {
        bool on = Bridge.IsConnected;
        LiveConnected = on;
        Conductor.SetLiveConnected(on);
        // One copy per refresh (it copies the whole Live state).
        var live = on ? Bridge.Snapshot() : null;
        Conductor.SetLocalSet(live is null ? null : SetSummary.Of(live));
        BridgeNeedsRestart = live is not null && (live.Song.BridgeVersion ?? 0) < Installer.BundledVersion;
        RefreshRemoteStatus();
    }

    /// <summary>Installs or updates TwinKeysBridge in Live's User Library. Returns an error, or null.</summary>
    public string? InstallBridge()
    {
        var i = Installer;
        var err = i.Install();
        log.Write(err is null ? $"Live Bridge installed into {i.Installed}" : $"Live Bridge install failed: {err}");
        Changed?.Invoke();
        return err;
    }

    /// <summary>The User Library Live uses, when it is not the default (null: back to the default).</summary>
    public void SetUserLibrary(string? folder)
    {
        Settings.LiveUserLibrary = string.IsNullOrWhiteSpace(folder) ? null : folder;
        Save();
        Changed?.Invoke();
    }

    /// <summary>"When the main computer has stopped": the other computer was linked and has stopped answering, and this PC only receives.</summary>
    public bool MainLost => Conductor.MainLost;

    private bool duplicateIdReported;

    /// <summary>Told again at each look on the network: shown once, so the person can close it.</summary>
    private void ReportDuplicateId()
    {
        if (duplicateIdReported) return;
        duplicateIdReported = true;
        Problem = Strings.Current["ProblemDuplicateId"];
        Changed?.Invoke();
    }

    /// <summary>The person read the problem and closed it.</summary>
    public void DismissProblem()
    {
        Problem = null;
        Changed?.Invoke();
    }

    /// <summary>Key-ups may have been missed (sleep): no cue key stays down.</summary>
    public void KeyEventsMissed(string why)
    {
        log.Write("Power: " + why);
        Conductor.ReleaseHeldKeys();
        hook.KeyEventsMissed();
    }

    /// <summary>While linked, this PC does not go to sleep by itself (as on the Mac): nobody touches a backup. On the UI thread, which owns the setting.</summary>
    private void KeepAwake(bool on)
    {
        if (on == keepsAwake || disposed) return;
        if (NativeMethods.SetThreadExecutionState(on ? NativeMethods.ES_CONTINUOUS | NativeMethods.ES_SYSTEM_REQUIRED : NativeMethods.ES_CONTINUOUS) == 0)
            log.Write("Sleep could not be " + (on ? "held off" : "allowed again"));
        keepsAwake = on;
    }

    // MARK: TwinKeys Remote (phase 3)

    private void StartRemote()
    {
        var r = Remote;
        r.Log = log.Write;
        r.IsApproved = h => { lock (remoteLock) return ApprovedDevice.IsApproved(h, Settings.ApprovedDevices); };
        r.OnApproved = h =>
        {
            var d = new ApprovedDevice(h.DeviceId, h.DeviceName, h.DevicePublicKey, DateTimeOffset.UtcNow);
            lock (remoteLock)
            {
                Settings.ApprovedDevices.RemoveAll(x => x.Id == d.Id);
                Settings.ApprovedDevices.Add(d);
            }
            ui.TryEnqueue(() => { Save(); Changed?.Invoke(); });
        };
        // The question waits in the main window (it never takes the screen from Live during a show).
        r.AskApproval = (token, name, code, answer) => ui.TryEnqueue(() =>
        {
            pendingAnswer?.Invoke(false);
            PendingApproval = (token, name, code);
            pendingAnswer = answer;
            ApprovalRequested?.Invoke();
            Changed?.Invoke();
        });
        r.CancelApproval = token => ui.TryEnqueue(() =>
        {
            if (PendingApproval?.Token != token) return;
            PendingApproval = null;
            pendingAnswer = null;
            ApprovalCancelled?.Invoke();
            Changed?.Invoke();
        });
        r.CurrentStructure = () => Bridge.Structure;
        r.CurrentSceneCount = () => { var s = Bridge.Snapshot(); return s.Song.SceneCount ?? s.Scenes.Count; };
        r.RunCommand = (cmd, done, late) =>
        {
            // Both computers: forward to the backup and run here at the same moment. Only this computer's
            // command carries the layout it was aimed at (the backup's layout is its own).
            uint? id = Conductor.ForwardLive(cmd);
            Bridge.Run(cmd, checkStructure: true, done: (ok, err) =>
            {
                if (id is not uint i || (!ok && err == "no_answer")) { done(ok, err, id is uint j ? Conductor.LiveDelivery(j) : "notLinked"); return; }
                // Wait for the backup's own Live too (up to 1.2 s), but only until the backup has answered.
                _ = Task.Run(async () =>
                {
                    for (double waited = 0; waited < 1.2 && !Conductor.IsSettledLiveDelivery(Conductor.LiveDelivery(i)); waited += 0.05) await Task.Delay(50);
                    done(ok, err, Conductor.LiveDelivery(i));
                });
            }, late: (ok, _) => late(ok));
        };
        r.PressCue = Conductor.PressCue;
        r.BecomeMain = () => ui.TryEnqueue(BecomeMain);
        r.AllNotesOff = Conductor.Panic;
        r.Snapshot = Bridge.Snapshot;
        r.Status = () => { lock (remoteLock) return statusSnapshot; };
        r.ClientsChanged = (n, w) => ui.TryEnqueue(() => { RemoteClients = n; RemoteWatch = w; Conductor.SetRemoteSummary(new RemoteSummary(n, w)); Changed?.Invoke(); });
        r.PortChanged = port => remoteAdvertiser.Advertise(DisplayName, port);
        remoteAdvertiser.Log = log.Write;
        Bridge.OnUpdate = r.Broadcast;
        ConfigureRemote();
    }

    private void ConfigureRemote() => Remote.Configure(Settings.RemoteEnabled ? secret : null);

    public event Action? ApprovalRequested;
    public event Action? ApprovalCancelled;

    /// <summary>The person allowed (or did not allow) the iPhone that asked.</summary>
    public void AnswerApproval(int token, bool allow)
    {
        if (PendingApproval?.Token != token) return;
        var a = pendingAnswer;
        PendingApproval = null;
        pendingAnswer = null;
        log.Write(allow ? "Remote: allowed by the person" : "Remote: not allowed by the person");
        a?.Invoke(allow);
        Changed?.Invoke();
    }

    public void SetRemoteEnabled(bool on)
    {
        Settings.RemoteEnabled = on;
        Save();
        ConfigureRemote();
        Changed?.Invoke();
    }

    public void RemoveDevice(string id)
    {
        lock (remoteLock) Settings.ApprovedDevices.RemoveAll(d => d.Id == id);
        Save();
        Remote.Revoke(id);
        Changed?.Invoke();
    }

    /// <summary>What the iPhones show about both computers (refreshed twice a second, sent when it changes or every second).</summary>
    private void RefreshRemoteStatus()
    {
        var snap = Conductor.Snapshot();
        bool linked = snap.LinkedPeer is not null;
        if (linked != keepsAwake) ui.TryEnqueue(() => KeepAwake(linked));
        string? peerName = snap.LinkedPeer is string p ? snap.PeerNames.GetValueOrDefault(p) ?? Peers.FirstOrDefault(x => x.Id == p)?.Name ?? p : null;
        var cue = snap.LastCue is CueStatus c
            ? new RemoteStatus.CueSummary(c.Label, c.Memo, c.Count, c.Delivery switch
            {
                CueStatus.DeliveryKind.Delivered => "delivered",
                CueStatus.DeliveryKind.Waiting => "waiting",
                CueStatus.DeliveryKind.Missing => "missing",
                CueStatus.DeliveryKind.Unconfirmed => "unconfirmed",
                CueStatus.DeliveryKind.NotConnected => "notConnected",
                _ => "received",
            })
            : null;
        var st = new RemoteStatus(DisplayName, LiveConnected, peerName, peerName is not null,
            peerName is not null && Conductor.PeerLiveConnected == true, peerName is not null ? snap.LatencyMs : null, cue,
            Conductor.CueKeys.Select(k => new RemoteStatus.CueKeySummary(k.KeyCode, k.Label, k.Memo)).ToList(), Conductor.SetDifference);
        bool changed;
        lock (remoteLock)
        {
            changed = !st.SameAs(statusSnapshot);
            statusSnapshot = st;
        }
        double now = clock.Elapsed.TotalSeconds;
        if (changed || now - lastStatusBroadcast > 1)
        {
            lastStatusBroadcast = now;
            Remote.BroadcastStatus();
        }
    }

    /// <summary>"Make this PC the main" (the Mac's 2.3 switch to the backup).</summary>
    public void BecomeMain() => Conductor.ClaimMain();

    /// <summary>"Return to Main": only while linked.</summary>
    public bool ReturnToMain() => Conductor.HandOverMain();
    public IReadOnlyList<PeerInfo> Peers => discovery.Peers;
    public bool HookInstalled => hook.IsInstalled;

    private void Advertise()
    {
        if (Net.ListenPort is ushort port) discovery.Advertise(DisplayName, port, Settings.SendKeys, Settings.ReceiveNotes);
    }

    private void Save()
    {
        if (!store.TrySave(Settings)) log.Write("settings.json could not be saved");
    }

    private void PeersChanged()
    {
        var peers = discovery.Peers;
        Conductor.Prune(peers.Select(p => p.Id).ToHashSet());
        ConnectToLastPeer(peers);
        Changed?.Invoke();
    }

    /// <summary>The computer used last time is on the network: connect to it again (unless someone ended the link).</summary>
    private void ConnectToLastPeer(IReadOnlyList<PeerInfo> peers)
    {
        var s = Conductor.Snapshot();
        if (s.Link is LinkStateMachine.State.Idle && s.IsPaired && reconnect.Target(Settings.LastPeerId, peers) is string last) Conductor.Connect(last);
    }

    private void RoleChanged(bool isMain)
    {
        Settings.SendKeys = isMain;
        Settings.ReceiveNotes = !isMain;
        log.Write(isMain ? "Role: this PC is the main" : "Role: the other computer is the main; this PC only receives");
        Save();
        Advertise();
        Changed?.Invoke();
    }

    // MARK: Keys

    private bool OnKey(KeyInput k)
    {
        if (learner.Current is Action<KeyInput> learn)
        {
            if (!k.IsDown || KeyIds.IsModifier(k.KeyCode)) return false;
            if (!k.IsRepeat) ui.TryEnqueue(() => learn(k));
            return true;
        }
        // TwinKeys' own text boxes and dialogs get the keys (the arrows move the cursor there).
        if (k.IsDown && OwnInputHasFocus && ForegroundIsTwinKeys()) return false;
        return Conductor.HandleKey(k);
    }

    private static bool ForegroundIsTwinKeys()
    {
        NativeMethods.GetWindowThreadProcessId(NativeMethods.GetForegroundWindow(), out var pid);
        return pid == (uint)Environment.ProcessId;
    }

    private void OnHotKey(int id)
    {
        switch (id)
        {
            case HotKeyAllNotesOff: Conductor.Panic(); break;
            case HotKeyCapture: ui.TryEnqueue(() => SetKeyCapture(!Settings.KeyCapture)); break;
        }
    }

    private void RegisterHotKeys()
    {
        var list = new List<(int, uint, uint)>();
        if (Hotkey.Parse(Settings.HotkeyKeyCapture) is (uint m1, uint k1)) list.Add((HotKeyCapture, m1, k1));
        if (Hotkey.Parse(Settings.HotkeyAllNotesOff) is (uint m2, uint k2)) list.Add((HotKeyAllNotesOff, m2, k2));
        hook.SetHotKeys(list);
    }

    /// <summary>"Add Key…": the next key presses go to <paramref name="onKey"/> instead of the cues.</summary>
    public void StartLearning(Action<KeyInput> onKey) => learner.Start(onKey);
    public void StopLearning() => learner.Stop();

    /// <summary>A text box or dialog (<paramref name="part"/>) of a TwinKeys window got or lost the keyboard. On the UI thread.</summary>
    public void SetOwnInput(object window, object part, bool on)
    {
        if (on) ownInputs.Add((window, part));
        else ownInputs.Remove((window, part));
        ownInput = ownInputs.Count > 0;
    }

    /// <summary>The window is gone, and it may not have said that its text box or dialog is.</summary>
    public void ClearOwnInput(object window)
    {
        ownInputs.RemoveWhere(x => ReferenceEquals(x.Window, window));
        ownInput = ownInputs.Count > 0;
    }

    // MARK: Connection

    public void Connect(PeerInfo p)
    {
        hostSearch?.Cancel();
        reconnect.Connected();
        Settings.LastPeerId = p.Id;
        Save();
        Conductor.Connect(p.Id);
    }

    public void Disconnect()
    {
        hostSearch?.Cancel();
        reconnect.Disconnected();
        Conductor.Disconnect();
    }

    /// <summary>Ctrl+K: disconnect, or connect to the computer used last (or the only one found).</summary>
    public void ToggleConnect()
    {
        var s = Conductor.Snapshot();
        if (s.Link is not LinkStateMachine.State.Idle) { Disconnect(); return; }
        var peers = discovery.Peers.Where(p => p.IsCompatible).ToList();
        var target = peers.FirstOrDefault(p => p.Id == Settings.LastPeerId) ?? (peers.Count == 1 ? peers[0] : null);
        if (target is not null) Connect(target);
        else if (Settings.ManualAddress is string a && Settings.LastPeerId?.StartsWith(PeerInfo.ManualPrefix, StringComparison.Ordinal) == true) _ = ConnectByAddressAsync(a);
    }

    /// <summary>Returns false when the address cannot be used.</summary>
    public async Task<bool> ConnectByAddressAsync(string text)
    {
        if (ManualAddress.Parse(text) is not (string host, ushort port)) return false;
        if (await ManualAddress.ResolveAsync(host) is not IPAddress addr) return false;
        hostSearch?.Cancel();
        ConnectTo(text.Trim(), new IPEndPoint(addr, port));
        return true;
    }

    private void ConnectTo(string address, IPEndPoint ep)
    {
        var placeholder = PeerInfo.ManualPrefix + address;
        Net.SetManual(placeholder, ep);
        reconnect.Connected();
        Settings.ManualAddress = address;
        Settings.LastPeerId = placeholder;
        Save();
        Conductor.Connect(placeholder);
    }

    /// <summary>
    /// At the start: the typed address of last time. A host name is looked up until it is found (right after
    /// sign-in the network is often not up yet), unless the person or the other computer connects meanwhile.
    /// </summary>
    private async Task ReconnectByAddressAsync(string text)
    {
        if (ManualAddress.Parse(text) is not (string host, ushort port)) return;
        var search = hostSearch = new CancellationTokenSource();
        if (await ManualAddress.ResolveWithRetryAsync(host, search.Token) is not IPAddress addr || search.IsCancellationRequested || disposed) return;
        if (Conductor.Snapshot().Link is LinkStateMachine.State.Idle) ConnectTo(text.Trim(), new IPEndPoint(addr, port));
    }

    public void Panic() => Conductor.Panic();

    // MARK: Modes

    public void SetSendKeys(bool on)
    {
        Conductor.SetSendKeys(on);
        Settings.SendKeys = on;
        Save();
        Advertise();
    }

    public void SetReceiveNotes(bool on)
    {
        Conductor.SetReceiveNotes(on);
        Settings.ReceiveNotes = on;
        Save();
        Advertise();
    }

    public void SetKeyCapture(bool on)
    {
        Conductor.SetKeyCapture(on);
        if (on) hook.ForgetDownKeys();
        Settings.KeyCapture = on;
        Save();
        Changed?.Invoke();
    }

    public void SetCueKeys(List<CueKey> keys)
    {
        var clean = CueKey.Sanitized(keys);
        Conductor.SetCueKeys(clean);
        Settings.CueKeys = clean;
        Save();
        Changed?.Invoke();
    }

    public void SetBlockCueKeys(bool on)
    {
        Conductor.SetBlockCueKeys(on);
        Settings.BlockCueKeys = on;
        Save();
    }

    public void SetAutoNoteOff(double seconds)
    {
        Conductor.SetAutoNoteOff(seconds);
        Settings.AutoNoteOffSeconds = seconds;
        Save();
    }

    // MARK: MIDI output

    public void SetMidiOutput(MidiOutputMode mode, string portName)
    {
        Settings.MidiMode = mode;
        Settings.MidiPortName = string.IsNullOrWhiteSpace(portName) ? "TwinKeys" : portName.Trim();
        Midi.SetPort(Settings.MidiPortName, mode == MidiOutputMode.Loopback);
        TestSendWorked = false;
        Save();
        Changed?.Invoke();
    }

    public void FinishFirstRun()
    {
        Settings.FirstRunDone = true;
        Save();
    }

    /// <summary>"Send a test": C1 (note 36) on/off to this PC's port only (not to the other computer).</summary>
    public async Task<bool> TestSendAsync()
    {
        Midi.Rescan();
        await Task.Delay(150);
        if (Midi.Current is not WinMmMidiOut.Status.Ready) { TestSendWorked = false; return false; }
        byte ch = (byte)(Math.Clamp(Settings.MidiChannel, 1, 16) - 1);
        Midi.Send(MidiMessage.NoteOn(ch, CueKey.FirstNote, CueKey.Velocity).Bytes);
        await Task.Delay(200);
        Midi.Send(MidiMessage.NoteOff(ch, CueKey.FirstNote).Bytes);
        await Task.Delay(100);
        TestSendWorked = Midi.Current is WinMmMidiOut.Status.Ready;
        Changed?.Invoke();
        return TestSendWorked;
    }

    // MARK: Pairing code

    public bool SetPairingCode(string? code)
    {
        if (code is null)
        {
            pairing.Save(null);
            PairingCode = null;
            Conductor.SetPairing(null);
            secret = null;
            ConfigureRemote();
            Changed?.Invoke();
            return true;
        }
        if (Pairing.Normalize(code) is not string n || PairingSecret.FromCode(n) is not PairingSecret s) return false;
        PairingCode = Pairing.Formatted(n);
        if (!pairing.Save(PairingCode)) log.Write("The pairing code could not be saved");
        Conductor.SetPairing(s);
        secret = s;
        ConfigureRemote();
        ConnectToLastPeer(discovery.Peers);
        Changed?.Invoke();
        return true;
    }

    public string MakeNewPairingCode()
    {
        var c = Pairing.Generate();
        SetPairingCode(c);
        return c;
    }

    public static List<string> LocalAddresses()
    {
        var list = new List<string>();
        try
        {
            foreach (var ni in NetworkInterface.GetAllNetworkInterfaces())
            {
                if (ni.OperationalStatus != OperationalStatus.Up || ni.NetworkInterfaceType == NetworkInterfaceType.Loopback) continue;
                foreach (var a in ni.GetIPProperties().UnicastAddresses)
                    if (a.Address.AddressFamily == AddressFamily.InterNetwork) list.Add(a.Address.ToString());
            }
        }
        catch (NetworkInformationException) { }
        return list.Distinct().ToList();
    }

    // MARK: General

    public void SetLanguage(string lang)
    {
        Settings.Language = lang;
        Strings.Use(lang);
        Save();
        LanguageChanged?.Invoke();
        Changed?.Invoke();
    }

    public void SetCloseToTray(bool on)
    {
        Settings.CloseToTray = on;
        Save();
    }

    public void RequestShowMain() => ShowMainRequested?.Invoke();
    public void RequestShowSettings() => ShowSettingsRequested?.Invoke();
    public string LogDirectory => log.Directory;
    public void Log(string s) => log.Write(s);

    public static void OpenUrl(string url)
    {
        try { Process.Start(new ProcessStartInfo(url) { UseShellExecute = true }); }
        catch (Exception) { }
    }

    /// <summary>Quit: notes off here and on the other computer, say goodbye, then stop.</summary>
    public void Dispose()
    {
        if (disposed) return;
        disposed = true;
        log.Write("Quitting");
        hostSearch?.Cancel();
        Conductor.PrepareForQuit();
        Net.Flush(TimeSpan.FromSeconds(1));
        ticker.Dispose();
        liveTicker.Dispose();
        Remote.Dispose();
        remoteAdvertiser.Dispose();
        Bridge.Dispose();
        hook.Dispose();
        discovery.Dispose();
        Midi.Dispose();
        Net.Dispose();
    }
}
