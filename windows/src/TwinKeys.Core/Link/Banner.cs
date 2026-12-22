namespace TwinKeys.Core;

/// <summary>What the bar at the top of the main window is about (one thing at a time).</summary>
public enum BannerKind { None, MainLost, Approval, Problem, Pairing, MidiMissing, CodeMismatch, ClaimsMain, SetDifference }

public static class Banners
{
    /// <summary>
    /// The most urgent one first. "The main computer has stopped" comes before everything: taking over
    /// must not wait for an iPhone's request or an old problem.
    /// </summary>
    public static BannerKind Choose(bool mainLost, bool approval, bool problem, bool needsPairing, bool midiMissing, bool codeMismatch, bool claimsMain, bool setDiffers) =>
        mainLost ? BannerKind.MainLost
        : approval ? BannerKind.Approval
        : problem ? BannerKind.Problem
        : needsPairing ? BannerKind.Pairing
        : midiMissing ? BannerKind.MidiMissing
        : codeMismatch ? BannerKind.CodeMismatch
        : claimsMain ? BannerKind.ClaimsMain
        : setDiffers ? BannerKind.SetDifference
        : BannerKind.None;
}
