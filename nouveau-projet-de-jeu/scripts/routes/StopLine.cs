using Godot;

/// <summary>
/// A checkpoint where followers wait for their light: put it in a follower's Checkpoints like any marker. While its
/// group may not go, a follower stops exactly on it, unless the light turned yellow too late for it to stop (then it
/// goes on through). Without a signal it is a plain checkpoint.
/// </summary>
[Tool]
[GlobalClass]
public partial class StopLine : Marker3D
{
    /// <summary>The crossing whose lights this line obeys. Empty: followers never stop for it.</summary>
    [Export] public TrafficSignal Signal { get; set; }
    /// <summary>Which of the crossing's groups the traffic over this line belongs to.</summary>
    [Export] public TrafficGroup Group { get; set; }
    /// <summary>
    /// How far the crossing goes on past the line (m). A follower starts across only if, at its Speed, it is over
    /// before the crossing traffic gets green. Set it for slow followers such as people on foot; 0 leaves it to the
    /// yellow and the all red, which cover cars.
    /// </summary>
    [Export(PropertyHint.Range, "0,100,0.1,or_greater,suffix:m")] public float CrossingLength { get; set; }

    /// <summary>Whether followers may cross it now: on green, or always without a signal.</summary>
    public bool MayGo => !IsInstanceValid(Signal) || Signal.MayGo(Group);

    /// <summary>
    /// Whether a follower going at <paramref name="speed"/> (m/s) may start across now: on green, over the crossing
    /// before the crossing traffic gets green; always without a signal.
    /// </summary>
    // Made by Claude.
    public bool LetsCross(float speed) => !IsInstanceValid(Signal)
        || (Signal.MayGo(Group) && (CrossingLength <= 0f || Signal.TimeBeforeCrossTraffic(Group) * speed >= CrossingLength));
}
