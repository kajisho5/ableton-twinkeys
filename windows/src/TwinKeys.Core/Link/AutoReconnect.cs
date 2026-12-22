namespace TwinKeys.Core;

/// <summary>
/// When this computer connects by itself to the computer used last time. Never after a person ended
/// the link: neither after Disconnect here, nor after the other computer said goodbye, until that
/// TwinKeys was started again (its mDNS record then carries another boot value). Thread-safe.
/// </summary>
public sealed class AutoReconnect
{
    private readonly object gate = new();
    private bool disconnectedHere;
    /// <summary>The peer that said goodbye, and the boot value it had then (null: not known yet).</summary>
    private (string Peer, string? Boot)? left;

    /// <summary>The person connected here.</summary>
    public void Connected()
    {
        lock (gate) { disconnectedHere = false; left = null; }
    }

    /// <summary>The person disconnected here.</summary>
    public void Disconnected()
    {
        lock (gate) disconnectedHere = true;
    }

    /// <summary>The other computer said goodbye (someone disconnected or quit there).</summary>
    public void SaidGoodbye(string peer, IEnumerable<PeerInfo> visible)
    {
        lock (gate) left = (peer, visible.FirstOrDefault(p => p.Id == peer)?.Boot);
    }

    /// <summary>The peer to connect to now, or null. Ask only while there is no link.</summary>
    public string? Target(string? lastPeer, IReadOnlyList<PeerInfo> visible)
    {
        lock (gate)
        {
            if (disconnectedHere || visible.FirstOrDefault(p => p.Id == lastPeer) is not { IsCompatible: true } peer) return null;
            if (left is { } l && l.Peer == peer.Id)
            {
                if (l.Boot is null) left = (l.Peer, peer.Boot);
                if (l.Boot is null || l.Boot == peer.Boot) return null;
                left = null;
            }
            return peer.Id;
        }
    }
}
