namespace TwinKeys.Core;

/// <summary>
/// How one MIDI message gets out of the port on Windows, where the port belongs to another program
/// and can fail or be away. A message the port refused is sent once more on a freshly opened port. A
/// note-on that would come late is dropped instead: a cue that starts late does more harm than good.
/// </summary>
public static class MidiDelivery
{
    /// <summary>A note-on older than this (seconds) is not sent any more after the port had to be opened. Shorter than <see cref="Conductor.CueAnswerTimeout"/>.</summary>
    public const double RetryDeadline = 0.25;

    /// <param name="message">One channel message.</param>
    /// <param name="isOpen">The port is open.</param>
    /// <param name="open">Opens the port if it is not open; true: look for it now, even if the last look was a moment ago. False when it is not there.</param>
    /// <param name="send">Sends the message; false when the port refused it (the port is closed then).</param>
    /// <param name="age">Seconds since the message was made.</param>
    /// <returns>True when the port took the message.</returns>
    public static bool Send(byte[] message, bool isOpen, Func<bool, bool> open, Func<byte[], bool> send, Func<double> age)
    {
        bool TooLate() => (message[0] & 0xF0) == 0x90 && message[2] > 0 && age() > RetryDeadline;
        if (!isOpen && (!open(false) || TooLate())) return false;
        if (send(message)) return true;
        return open(true) && !TooLate() && send(message);
    }
}
