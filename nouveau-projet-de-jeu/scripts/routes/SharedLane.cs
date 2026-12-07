using System;
using System.Collections.Generic;
using Godot;

/// <summary>
/// Where two paths run as one lane: the stretches where the points of the second path lie within half a lane width
/// of the first, going the same way. A stretch pairs places of the two paths, so a follower on one can tell where on
/// its own path a follower on the other is. A path of one point (a follower standing for good) is in the lane of
/// any path that passes near it. Pure math, no node.
/// </summary>
public sealed class SharedLane
{
    const float SameWay = 0.5f; // cos 60°: paths meeting at a wider angle cross each other, they do not share a lane

    /// <summary>
    /// One stretch: the same places as distances along the first path and along the second, both increasing.
    /// <see cref="Along"/> gives one side of it: 0 the first path, 1 the second.
    /// </summary>
    public readonly record struct Stretch(float[] First, float[] Second)
    {
        // Made by Claude.
        public float[] Along(int side) => side == 0 ? First : Second;
    }

    static readonly SharedLane None = new(new List<Stretch>());

    public IReadOnlyList<Stretch> Stretches { get; }

    // Made by Claude.
    SharedLane(List<Stretch> stretches) => Stretches = stretches;

    /// <param name="lift">Added to the second path, so both are compared at the height their followers travel at.</param>
    /// <param name="halfWidth">How far from the first path a point of the second may be and still be in its lane.</param>
    // Made by Claude.
    public static SharedLane Between(RoutePath first, RoutePath second, Vector3 lift, float halfWidth)
    {
        // Paths whose boxes do not meet share nothing: every piece of a path lies in its box, and Beside only looks at
        // pieces whose boxes meet. Most pairs of paths in a city are like that.
        var near = first.Bounds.Grow(halfWidth);
        if (!near.Intersects(new Aabb(second.Bounds.Position + lift, second.Bounds.Size))) return None;
        var beside = first.Beside(second, lift, halfWidth);
        var stretches = new StretchBuilder(halfWidth);
        for (int k = 0; k < beside.Length; k++)
        {
            float along = second.PointDistance(k);
            if (GoesAlong(beside[k].At, beside[k].Way, second.Sample(along).Tangent)) stretches.Add(beside[k].At, along);
            else stretches.Close();
        }
        stretches.Close();
        return new SharedLane(stretches.Done);
    }

    // Beside the first path and going its way. A path of one point has no way: it goes along any path near it.
    // Made by Claude.
    static bool GoesAlong(float at, Vector3 way, Vector3 secondWay) =>
        !float.IsNaN(at) && (way == Vector3.Zero || secondWay == Vector3.Zero || way.Dot(secondWay) > SameWay);

    /// <summary>The value paired with <paramref name="value"/> of <paramref name="from"/> in <paramref name="to"/>, in proportion between pairs.</summary>
    // Made by Claude.
    public static float Map(float[] from, float[] to, float value)
    {
        if (from.Length < 2) return to[0];
        int index = Array.BinarySearch(from, value);
        if (index >= 0) return to[index];
        index = Math.Clamp(~index - 1, 0, from.Length - 2);
        float t = Mathf.Clamp((value - from[index]) / (from[index + 1] - from[index]), 0f, 1f);
        return Mathf.Lerp(to[index], to[index + 1], t);
    }

    /// <summary>Gathers runs of points beside the first path into stretches.</summary>
    sealed class StretchBuilder
    {
        readonly float _halfWidth;
        readonly List<float> _first = new(), _second = new();

        public List<Stretch> Done { get; } = new();

        // Made by Claude.
        public StretchBuilder(float halfWidth) => _halfWidth = halfWidth;

        // A point that gets no farther along the first path is passed over, as both columns must increase. One that
        // goes back more than half a lane is beside another part of the first path (round a loop): a new stretch
        // starts there.
        // Made by Claude.
        public void Add(float at, float along)
        {
            if (_first.Count > 0)
            {
                float on = at - _first[^1];
                if (on <= 0f && on >= -_halfWidth) return;
                if (on < 0f) Close();
            }
            _first.Add(at);
            _second.Add(along);
        }

        // Made by Claude.
        public void Close()
        {
            if (_first.Count > 0) Done.Add(new Stretch(_first.ToArray(), _second.ToArray()));
            _first.Clear();
            _second.Clear();
        }
    }
}
