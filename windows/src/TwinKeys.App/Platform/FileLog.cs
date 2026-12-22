using System.Collections.Concurrent;
using System.Text;

namespace TwinKeys.App.Platform;

/// <summary>
/// A daily log file in %LOCALAPPDATA%\TwinKeys\Logs (key names only, never what is typed). Lines are
/// queued and written by one background thread: whoever logs may hold the Conductor's lock, which the
/// keyboard hook waits for, and Windows removes a hook that has to wait for a slow disk.
/// </summary>
internal sealed class FileLog(string directory)
{
    private readonly record struct Entry(string? File, string Text, ManualResetEventSlim? Written);

    /// <summary>Shared by every FileLog, so two of them never open the same file at the same time.</summary>
    private static readonly BlockingCollection<Entry> Queue = new(boundedCapacity: 20_000);

    static FileLog() => new Thread(Run) { IsBackground = true, Name = "TwinKeys log" }.Start();

    public string Directory => directory;

    public void Write(string line)
    {
        var now = DateTime.Now;
        var text = $"{now:yyyy-MM-dd HH:mm:ss.fff} {line}{Environment.NewLine}";
        Queue.TryAdd(new Entry(Path.Combine(directory, $"TwinKeys-{now:yyyyMMdd}.log"), text, null));   // full: this line is lost, nobody waits
        System.Diagnostics.Debug.WriteLine(text);
    }

    /// <summary>Waits until everything logged so far is in the file (before the app ends).</summary>
    public static void Flush(TimeSpan timeout)
    {
        var written = new ManualResetEventSlim();
        if (Queue.TryAdd(new Entry(null, "", written))) written.Wait(timeout);
    }

    private static void Run()
    {
        foreach (var first in Queue.GetConsumingEnumerable())
        {
            // Everything waiting for the same file goes out in one write.
            Entry? next = first;
            while (next is Entry e)
            {
                next = null;
                if (e.File is null) { e.Written?.Set(); continue; }
                var text = new StringBuilder(e.Text);
                while (Queue.TryTake(out var more))
                {
                    if (more.File != e.File) { next = more; break; }
                    text.Append(more.Text);
                }
                Append(e.File, text.ToString());
            }
        }
    }

    private static void Append(string file, string text)
    {
        try
        {
            System.IO.Directory.CreateDirectory(Path.GetDirectoryName(file)!);
            File.AppendAllText(file, text);
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }
}
