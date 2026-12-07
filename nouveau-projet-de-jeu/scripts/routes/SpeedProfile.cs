using System;
using System.Collections.Generic;
using Godot;

/// <summary>
/// The highest speed allowed at each distance along a <see cref="RoutePath"/>: the cruise speed, lowered in
/// corners to √(grip × radius) and to 0 at stops, then smoothed so that reaching it never needs more than
/// <c>Braking</c> (backward pass) or <c>Acceleration</c> (forward pass). Pure math, no node.
/// </summary>
public sealed class SpeedProfile
{
    readonly RoutePath _path;
    readonly float[] _speeds; // one per sampled point of the path

    /// <param name="stopDistances">Distances where the speed must be 0. The ends of an open path always are.</param>
    /// <param name="cornerGrip">Sideways acceleration allowed in corners (m/s²); 0 ignores corners.</param>
    /// <param name="acceleration">m/s²; 0 or less means no limit.</param>
    /// <param name="braking">m/s²; 0 or less means no limit.</param>
    // Made by Claude.
    public SpeedProfile(RoutePath path, float speed, float cornerGrip, float acceleration, float braking,
        IEnumerable<float> stopDistances = null)
    {
        _path = path;
        _speeds = new float[path.PointCount];
        for (int k = 0; k < _speeds.Length; k++)
            _speeds[k] = CornerLimit(Mathf.Max(0f, speed), cornerGrip, path.PointRadius(k));
        AddStops(stopDistances ?? Array.Empty<float>());
        Pass(backward: true, braking);
        Pass(backward: false, acceleration);
    }

    /// <summary>Highest speed allowed at a distance (m/s); v² is linear between sampled points, as under constant acceleration.</summary>
    // Made by Claude.
    public float MaxSpeedAt(float distance)
    {
        if (_speeds.Length < 2) return 0f;
        var (index, fraction) = _path.Locate(distance);
        float from = _speeds[index], to = _speeds[index + 1];
        return Mathf.Sqrt(Mathf.Lerp(from * from, to * to, fraction));
    }

    // Made by Claude.
    static float CornerLimit(float speed, float grip, float radius) =>
        grip > 0f ? Mathf.Min(speed, Mathf.Sqrt(grip * radius)) : speed;

    // Made by Claude.
    void AddStops(IEnumerable<float> stopDistances)
    {
        if (_speeds.Length == 0) return;
        foreach (float distance in stopDistances)
            _speeds[NearestPoint(distance)] = 0f;
        if (_path.Loop) return;
        _speeds[0] = 0f;
        _speeds[^1] = 0f;
    }

    // Made by Claude.
    int NearestPoint(float distance)
    {
        var (index, fraction) = _path.Locate(distance);
        return fraction < 0.5f ? index : index + 1;
    }

    /// <summary>
    /// Lowers each speed so the one after it (backward pass) or before it (forward pass) is reachable at
    /// <paramref name="rate"/>. A loop goes round twice, so limits carry across its start.
    /// </summary>
    // Made by Claude.
    void Pass(bool backward, float rate)
    {
        if (rate <= 0f || _speeds.Length < 2) return;
        for (int lap = 0; lap < (_path.Loop ? 2 : 1); lap++)
        {
            for (int step = 1; step < _speeds.Length; step++)
            {
                int k = backward ? _speeds.Length - 1 - step : step;
                Reach(k, backward ? k + 1 : k - 1, rate);
            }
            JoinLoopEnds();
        }
    }

    // v_k² <= v_from² + 2·rate·gap: the speed at k can turn into the speed at `from` over the gap between them.
    // Made by Claude.
    void Reach(int k, int from, float rate)
    {
        float gap = Mathf.Abs(_path.PointDistance(from) - _path.PointDistance(k));
        _speeds[k] = Mathf.Min(_speeds[k], Mathf.Sqrt(_speeds[from] * _speeds[from] + 2f * rate * gap));
    }

    // On a loop the last point is the first one again.
    // Made by Claude.
    void JoinLoopEnds()
    {
        if (!_path.Loop) return;
        float speed = Mathf.Min(_speeds[0], _speeds[^1]);
        _speeds[0] = speed;
        _speeds[^1] = speed;
    }
}
