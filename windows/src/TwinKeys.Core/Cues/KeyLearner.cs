namespace TwinKeys.Core;

/// <summary>
/// "Add Key…": while it runs, key presses go to the settings page instead of the cues. It ends by
/// itself after two minutes (as on the Mac), so cue keys can never stay switched off because a
/// window went away unnoticed. Started and stopped on the UI thread, read on the hook thread.
/// </summary>
public sealed class KeyLearner(Func<double> clock)
{
    public const double Limit = 120;

    private sealed record Session(Action<KeyInput> OnKey, double Until);
    private volatile Session? session;

    public void Start(Action<KeyInput> onKey) => session = new Session(onKey, clock() + Limit);
    public void Stop() => session = null;

    /// <summary>Where key presses go now; null: to the cues.</summary>
    public Action<KeyInput>? Current => session is { } s && clock() < s.Until ? s.OnKey : null;
}
