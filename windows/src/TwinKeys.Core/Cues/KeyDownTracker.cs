namespace TwinKeys.Core;

/// <summary>
/// Which keys the keyboard hook thinks are down. Windows' low-level hook does not say whether a
/// key-down is a repeat, so it is one when the key is already down. A key-up can be missed (the lock
/// screen, a UAC prompt, a removed hook); the next real press must then not be taken for a repeat, or
/// that cue would be lost. A held key repeats all the time, so a key-down that comes long after the
/// key's last one is a new press. Not thread-safe (the hook thread owns it).
/// </summary>
public sealed class KeyDownTracker
{
    /// <summary>
    /// Longest pause between two key-downs of a held key, in ms. Windows waits at most 1 s before it
    /// repeats a key, and at most 2 s with Filter Keys.
    /// </summary>
    public const uint MaxRepeatGapMs = 2500;

    public enum Press
    {
        /// <summary>The key was up.</summary>
        New,
        /// <summary>The key is held.</summary>
        Repeat,
        /// <summary>A new press; the key-up of the earlier one never came.</summary>
        NewAfterMissedUp,
    }

    private readonly Dictionary<ushort, (uint VirtualKey, uint Time)> down = [];

    /// <summary>A key-down with the time Windows gave the event (ms, wraps around).</summary>
    public Press Down(ushort key, uint virtualKey, uint time)
    {
        var press = !down.TryGetValue(key, out var last) ? Press.New
            : unchecked(time - last.Time) <= MaxRepeatGapMs ? Press.Repeat
            : Press.NewAfterMissedUp;
        down[key] = (virtualKey, time);
        return press;
    }

    public void Up(ushort key) => down.Remove(key);

    public void Clear() => down.Clear();

    /// <summary>Forgets the keys that are not down any more (asked by virtual-key code) and returns them.</summary>
    public List<ushort> RemoveReleased(Func<uint, bool> isDown)
    {
        var gone = down.Where(kv => !isDown(kv.Value.VirtualKey)).Select(kv => kv.Key).ToList();
        foreach (var k in gone) down.Remove(k);
        return gone;
    }
}
