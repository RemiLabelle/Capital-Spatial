using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

/// <summary>What a follower does at the last checkpoint.</summary>
public enum RouteEndMode
{
    /// <summary>Join the last checkpoint back to the first and go round.</summary>
    Loop,
    /// <summary>Stop at each end, turn around on the spot and go back. One follower per route: two would meet head-on.</summary>
    PingPong,
    /// <summary>Stop at the last checkpoint, then jump back to the first. Only for ends no camera sees.</summary>
    Restart,
    /// <summary>Stop at the last checkpoint and stay there.</summary>
    Stop,
}

/// <summary>How a follower may move: cruise speed, acceleration and braking, and how corners are taken.</summary>
public readonly record struct RouteMotion(float Speed, float Acceleration, float Braking, float CornerRadius, float CornerGrip);

/// <summary>
/// One direction of travel over the checkpoints: its path, its speed profile, its stops, and where it passes each checkpoint.
/// Loop, Restart and Stop use one leg; PingPong uses two, the second over the checkpoints in reverse.
/// Checkpoints are counted in route order (the order of the follower's markers) whatever the direction.
/// </summary>
public sealed class RouteLeg
{
    readonly float[] _stopDistances; // ascending along the leg
    readonly int[] _stopCheckpoints;
    readonly float[] _checkpointDistances; // distance along the leg of each checkpoint, in route order

    public RoutePath Path { get; }
    public SpeedProfile Profile { get; }

    // Made by Claude.
    RouteLeg(IReadOnlyList<Vector3> positions, int[] order, bool loop, Func<int, bool> waitsAt, RouteMotion motion)
    {
        var stops = Enumerable.Range(0, order.Length).Where(i => IsStop(i, order, loop, waitsAt)).ToArray();
        Path = new RoutePath(order.Select(i => positions[i]).ToArray(), loop, motion.CornerRadius, stops);
        _stopDistances = stops.Select(Path.CheckpointDistance).ToArray();
        _stopCheckpoints = stops.Select(i => order[i]).ToArray();
        _checkpointDistances = new float[order.Length];
        for (int i = 0; i < order.Length; i++)
            _checkpointDistances[order[i]] = Path.CheckpointDistance(i);
        Profile = new SpeedProfile(Path, motion.Speed, motion.CornerGrip, motion.Acceleration, motion.Braking, _stopDistances);
    }

    /// <param name="positions">Checkpoint positions in route order.</param>
    /// <param name="waitsAt">Whether the follower waits at a checkpoint (route order).</param>
    // Made by Claude.
    public static RouteLeg[] ForEndMode(RouteEndMode mode, IReadOnlyList<Vector3> positions, Func<int, bool> waitsAt, RouteMotion motion)
    {
        int[] forward = Enumerable.Range(0, positions.Count).ToArray();
        bool loop = mode == RouteEndMode.Loop;
        var first = new RouteLeg(positions, forward, loop, waitsAt, motion);
        if (mode != RouteEndMode.PingPong) return [first];
        return [first, new RouteLeg(positions, forward.Reverse().ToArray(), false, waitsAt, motion)];
    }

    /// <summary>
    /// The next stop strictly ahead of <paramref name="distance"/>: how far it is, its distance along the leg and its
    /// checkpoint. Ahead is +inf when there is none.
    /// </summary>
    // Made by Claude.
    public (float Ahead, float At, int Checkpoint) NextStop(float distance)
    {
        for (int s = 0; s < _stopDistances.Length; s++)
            if (_stopDistances[s] > distance) return (_stopDistances[s] - distance, _stopDistances[s], _stopCheckpoints[s]);
        if (Path.Loop && _stopDistances.Length > 0)
            return (_stopDistances[0] + Path.Length - distance, _stopDistances[0], _stopCheckpoints[0]);
        return (float.PositiveInfinity, 0f, -1);
    }

    /// <summary>
    /// How far ahead of <paramref name="distance"/> the follower next comes to checkpoint <paramref name="checkpoint"/>
    /// (route order; 0 when on it), and its distance along the leg. Ahead is +inf when it is behind on an open leg.
    /// </summary>
    // Made by Claude.
    public (float Ahead, float At) NextPass(float distance, int checkpoint)
    {
        float at = _checkpointDistances[checkpoint];
        if (at >= distance) return (at - distance, at);
        return (Path.Loop ? at + Path.Length - distance : float.PositiveInfinity, at);
    }

    // A follower stops where it waits and at the end of an open leg. The start of an open leg is where it
    // leaves from, so it is not a stop of that leg (it was the end of the one before).
    // Made by Claude.
    static bool IsStop(int i, int[] order, bool loop, Func<int, bool> waitsAt)
    {
        if (!loop && i == order.Length - 1) return true;
        return (loop || i > 0) && waitsAt(order[i]);
    }
}
