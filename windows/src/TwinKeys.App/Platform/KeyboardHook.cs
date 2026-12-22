using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using TwinKeys.Core;
using static TwinKeys.App.Platform.NativeMethods;

namespace TwinKeys.App.Platform;

/// <summary>
/// Reads every key press with a low-level keyboard hook (WH_KEYBOARD_LL) on its own thread with its
/// own message loop (docs/design-windows.md 5.2), and registers the system-wide shortcuts
/// (RegisterHotKey) on the same thread.
///
/// Keys are identified by scan code + extended flag (<see cref="KeyIds"/>), i.e. by position, so a
/// JIS and a US keyboard give the same cue for the same key. The callback must answer quickly
/// (Windows silently removes a hook that takes longer than LowLevelHooksTimeout): it only asks the
/// Conductor, which decides and queues the MIDI and UDP output for other threads.
/// The hook is installed again every 15 s (new one first, then the old one removed), so a hook that
/// Windows removed silently comes back by itself.
/// Key-ups can be missed (the lock screen, a UAC prompt, sleep, a removed hook): the keys are then
/// released (<see cref="OnEventsMissed"/>), and <see cref="KeyDownTracker"/> never takes the next
/// real press for a repeat.
/// </summary>
internal sealed unsafe class KeyboardHook : IDisposable
{
    /// <summary>Return true to keep the key from other apps.</summary>
    public Func<KeyInput, bool>? OnKey { get; set; }
    /// <summary>A registered hot key fired (its id).</summary>
    public Action<int>? OnHotKey { get; set; }
    /// <summary>Key-ups may have been missed: end the notes of keys that seem to be down (called on the hook thread).</summary>
    public Action? OnEventsMissed { get; set; }
    public Action<string>? Log { get; set; }
    /// <summary>False when the hook could not be installed.</summary>
    public bool IsInstalled { get; private set; }
    /// <summary>When the hook last saw a key (Environment.TickCount64).</summary>
    public long LastKeyAt { get; private set; }

    private static KeyboardHook? current;
    private Thread? thread;
    private uint threadId;
    private nint hook;
    private nint desktopSwitchHook;
    private nuint reinstallTimer;
    private int lostHooks;
    private readonly KeyDownTracker down = new();
    private readonly List<(int Id, uint Modifiers, uint Vk)> hotKeys = [];
    private readonly ManualResetEventSlim started = new();
    private const uint WM_REGISTER_HOTKEYS = WM_APP + 1;
    private const uint WM_FORGET_DOWN = WM_APP + 2;
    private const uint WM_EVENTS_MISSED = WM_APP + 3;

    public void Start()
    {
        current = this;
        thread = new Thread(Run) { IsBackground = true, Name = "TwinKeys keyboard hook", Priority = ThreadPriority.Highest };
        thread.Start();
        started.Wait(TimeSpan.FromSeconds(5));
    }

    /// <summary>Sets the system-wide shortcuts (id, MOD_* flags, virtual key). Replaces the earlier ones.</summary>
    public void SetHotKeys(IEnumerable<(int Id, uint Modifiers, uint Vk)> keys)
    {
        lock (hotKeys) { hotKeys.Clear(); hotKeys.AddRange(keys); }
        if (threadId != 0) PostThreadMessageW(threadId, WM_REGISTER_HOTKEYS, 0, 0);
    }

    private void Run()
    {
        threadId = GetCurrentThreadId();
        Install();
        RegisterHotKeys();
        // Without a window Windows ignores the id asked for and makes its own: the answer is what WM_TIMER carries.
        reinstallTimer = SetTimer(0, 0, 15_000, 0);
        if (reinstallTimer == 0) Log?.Invoke("The timer that puts the keyboard hook back could not be started");
        // The lock screen, UAC prompts and Ctrl+Alt+Del are on a desktop of their own, where the hook sees nothing.
        desktopSwitchHook = SetWinEventHook(EVENT_SYSTEM_DESKTOPSWITCH, EVENT_SYSTEM_DESKTOPSWITCH, 0, &DesktopSwitched, 0, 0, WINEVENT_OUTOFCONTEXT);
        if (desktopSwitchHook == 0) Log?.Invoke("Switches to the lock screen cannot be noticed");
        started.Set();
        while (GetMessageW(out var msg, 0, 0, 0) > 0)
        {
            switch (msg.message)
            {
                case WM_HOTKEY:
                    try { OnHotKey?.Invoke((int)msg.wParam); } catch (Exception e) { Log?.Invoke("Hot key handler failed: " + e.Message); }
                    break;
                case WM_REGISTER_HOTKEYS:
                    RegisterHotKeys();
                    break;
                case WM_FORGET_DOWN:
                    down.Clear();
                    break;
                case WM_EVENTS_MISSED:
                    EventsMissed();
                    Install();
                    break;
                case WM_TIMER when msg.hwnd == 0 && msg.wParam == reinstallTimer:
                    Install();
                    break;
                default:
                    TranslateMessage(in msg);
                    DispatchMessageW(in msg);
                    break;
            }
        }
        if (hook != 0) UnhookWindowsHookEx(hook);
        if (desktopSwitchHook != 0) UnhookWinEvent(desktopSwitchHook);
        lock (hotKeys) foreach (var h in hotKeys) UnregisterHotKey(0, h.Id);
    }

    /// <summary>Installs a new hook, then removes the old one (no gap: both calls run on this thread between messages).</summary>
    private void Install()
    {
        var fresh = SetWindowsHookExW(WH_KEYBOARD_LL, &HookProc, GetModuleHandleW(null), 0);
        if (fresh == 0)
        {
            int err = Marshal.GetLastPInvokeError();
            if (IsInstalled || hook == 0) Log?.Invoke($"Keyboard hook could not be installed (error {err})");
            IsInstalled = hook != 0;
            return;
        }
        // Removing the old one fails when Windows had already taken it away.
        bool lost = hook != 0 && !UnhookWindowsHookEx(hook);
        int error = lost ? Marshal.GetLastPInvokeError() : 0;
        hook = fresh;
        IsInstalled = true;
        if (!lost) return;
        lostHooks++;
        Log?.Invoke($"Windows had removed the keyboard hook; it is back (time {lostHooks} since the start, error {error})");
        // Without the hook no key was kept from Windows, so Windows knows which keys are still down.
        try
        {
            foreach (var key in down.RemoveReleased(vk => GetAsyncKeyState((int)vk) < 0)) OnKey?.Invoke(new KeyInput(key, false));
        }
        catch (Exception e) { Log?.Invoke("Releasing the keys failed: " + e.Message); }
    }

    private void EventsMissed()
    {
        down.Clear();
        try { OnEventsMissed?.Invoke(); } catch (Exception e) { Log?.Invoke("Releasing the keys failed: " + e.Message); }
    }

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvStdcall)])]
    private static void DesktopSwitched(nint hWinEventHook, uint ev, nint hwnd, int idObject, int idChild, uint idEventThread, uint time) =>
        current?.EventsMissed();

    private void RegisterHotKeys()
    {
        lock (hotKeys)
        {
            for (int id = 1; id <= 16; id++) UnregisterHotKey(0, id);
            foreach (var h in hotKeys)
                if (!RegisterHotKey(0, h.Id, h.Modifiers | MOD_NOREPEAT, h.Vk))
                    Log?.Invoke($"Shortcut {h.Id} could not be registered (another app uses it?), error {Marshal.GetLastPInvokeError()}");
        }
    }

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvStdcall)])]
    private static nint HookProc(int nCode, nuint wParam, nint lParam)
    {
        var self = current;
        if (nCode >= 0 && self is not null)
        {
            try
            {
                if (self.Handle((int)wParam, (KBDLLHOOKSTRUCT*)lParam)) return 1;
            }
            catch
            {
                // Never let an exception cross into Windows; the key goes on as usual.
            }
        }
        return CallNextHookEx(0, nCode, wParam, lParam);
    }

    private bool Handle(int message, KBDLLHOOKSTRUCT* k)
    {
        if ((k->flags & LLKHF_INJECTED) != 0) return false;   // typed by software, not by a person
        if (k->scanCode == 0 || k->scanCode > 0xFF) return false;
        LastKeyAt = Environment.TickCount64;
        bool isDown = message is WM_KEYDOWN or WM_SYSKEYDOWN;
        var id = KeyIds.Make(k->scanCode, (k->flags & LLKHF_EXTENDED) != 0);
        bool repeat = false;
        if (isDown)
        {
            var press = down.Down(id, k->vkCode, k->time);
            repeat = press == KeyDownTracker.Press.Repeat;
            // The earlier press never ended: end it first, so this one counts as a press of its own.
            if (press == KeyDownTracker.Press.NewAfterMissedUp) OnKey?.Invoke(new KeyInput(id, false));
        }
        else down.Up(id);
        var mods = Modifiers.None;
        if (isDown)
        {
            if (GetAsyncKeyState(VK_SHIFT) < 0) mods |= Modifiers.Shift;
            if (GetAsyncKeyState(VK_CONTROL) < 0) mods |= Modifiers.Control;
            if (GetAsyncKeyState(VK_MENU) < 0) mods |= Modifiers.Alt;
            if (GetAsyncKeyState(VK_LWIN) < 0 || GetAsyncKeyState(VK_RWIN) < 0) mods |= Modifiers.Command;
        }
        return OnKey?.Invoke(new KeyInput(id, isDown, repeat, mods)) ?? false;
    }

    /// <summary>Keys this hook thinks are down (cleared when key-ups may have been missed).</summary>
    public void ForgetDownKeys() => PostThreadMessageW(threadId, WM_FORGET_DOWN, 0, 0);

    /// <summary>The computer slept (or is about to): release the keys and put the hook back.</summary>
    public void KeyEventsMissed() => PostThreadMessageW(threadId, WM_EVENTS_MISSED, 0, 0);

    public void Dispose()
    {
        if (threadId != 0) PostThreadMessageW(threadId, WM_QUIT, 0, 0);
        thread?.Join(TimeSpan.FromSeconds(2));
        if (current == this) current = null;
    }
}
