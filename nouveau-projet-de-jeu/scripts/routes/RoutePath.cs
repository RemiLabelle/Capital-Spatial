using System;
using System.Collections.Generic;
using Godot;

/// <summary>
/// The smooth line a follower travels: checkpoints joined by straights, with corners rounded by a
/// quadratic Bezier fillet. Pure math, no node. Distances are metres along the line from its start;
/// a closed (Loop) path starts and ends on checkpoint 0.
/// </summary>
public sealed class RoutePath
{
    // Sampling: straights in steps of at most 0.5 m, fillets finer, so the speed profile sees every corner.
    const float StraightStep = 0.5f;
    const float FilletStep = 0.2f;
    const int MinFilletSegments = 8;
    const float SamePoint = 1e-4f;
    const float PieceTolerance = 0.05f; // metres a piece may stray from the path it stands for

    readonly Vector3[] _points;
    readonly int[] _pieceEnds; // the points that join the pieces (see PieceEnds), both ends included, ascending
    readonly Aabb[] _pieceBounds; // the box around the points of each piece
    readonly float[] _distances;
    readonly float[] _bends;   // curvature at each point (1/m); +inf on a sharp corner
    readonly float[] _turns;   // signed curvature in the ground plane (1/m), > 0 turning left; 0 on sharp corners
    readonly float[] _checkpointDistances; // in route order, never decreasing
    readonly float[] _progress; // checkpoint terms of each point (see Progress), never decreasing

    public bool Loop { get; }
    public float Length { get; }
    /// <summary>The box around every point of the path.</summary>
    public Aabb Bounds { get; }
    public int CheckpointCount => _checkpointDistances.Length;
    public int PointCount => _points.Length;

    /// <param name="checkpoints">Positions in route order.</param>
    /// <param name="loop">Join the last checkpoint back to the first.</param>
    /// <param name="cornerRadius">How far before and after a corner the fillet starts (capped at half of each side).</param>
    /// <param name="sharpCheckpoints">Checkpoints whose corner stays sharp, so a follower stops exactly on them.</param>
    // Made by Claude.
    public RoutePath(IReadOnlyList<Vector3> checkpoints, bool loop, float cornerRadius, ICollection<int> sharpCheckpoints = null)
    {
        var line = new PathBuilder(checkpoints, loop, cornerRadius, sharpCheckpoints ?? Array.Empty<int>()).Build();
        _points = line.Points.ToArray();
        _pieceEnds = PieceEnds(_points);
        _pieceBounds = PieceBounds(_points, _pieceEnds);
        Bounds = _points.Length > 0 ? PieceBounds(_points, [0, _points.Length - 1])[0] : new Aabb();
        Loop = loop && _points.Length > 1; // a single point has nothing to join
        _bends = line.Bends.ToArray();
        _turns = line.Turns.ToArray();
        _distances = CumulativeLengths(_points);
        Length = _distances.Length > 0 ? _distances[^1] : 0f;
        int[] checkpointPoints = InRouteOrder(line.CheckpointPoints, _points.Length - 1);
        _checkpointDistances = Array.ConvertAll(checkpointPoints, point => _distances[point]);
        _progress = ProgressTable(checkpoints, checkpointPoints);
    }

    // Made by Claude.
    public Vector3 PointAt(int index) => _points[index];
    // Made by Claude.
    public float PointDistance(int index) => _distances[index];

    /// <summary>Radius of curvature at a sampled point: +inf on a straight, 0 on a sharp corner.</summary>
    // Made by Claude.
    public float PointRadius(int index) => 1f / _bends[index];

    /// <summary>
    /// Distance along the path of checkpoint <paramref name="checkpoint"/>: the middle of its fillet when rounded.
    /// Never decreasing in route order: a loop's last checkpoints on top of checkpoint 0 are at <see cref="Length"/>.
    /// </summary>
    // Made by Claude.
    public float CheckpointDistance(int checkpoint) =>
        _checkpointDistances.Length == 0 ? 0f : _checkpointDistances[Math.Clamp(checkpoint, 0, _checkpointDistances.Length - 1)];

    /// <summary>A distance brought onto the path: wrapped around a loop, clamped to the ends otherwise.</summary>
    // Made by Claude.
    public float Wrap(float distance)
    {
        if (Length <= 0f) return 0f;
        return Loop ? Mathf.PosMod(distance, Length) : Mathf.Clamp(distance, 0f, Length);
    }

    /// <summary>How far ahead <paramref name="to"/> is from <paramref name="from"/> going forward; +inf when behind on an open path.</summary>
    // Made by Claude.
    public float DistanceAhead(float from, float to)
    {
        if (!Loop) return to > from ? to - from : float.PositiveInfinity;
        float ahead = Wrap(to - from);
        return ahead > 0f ? ahead : Length; // same spot on a loop: one lap ahead, so neither blocks the other
    }

    /// <summary>Position and unit tangent (direction of travel) at a distance along the path. A path of one point has no direction (zero).</summary>
    // Made by Claude.
    public (Vector3 Position, Vector3 Tangent) Sample(float distance)
    {
        if (_points.Length < 2) return (_points.Length == 1 ? _points[0] : Vector3.Zero, Vector3.Zero);
        var (index, fraction) = Locate(distance);
        Vector3 from = _points[index], to = _points[index + 1];
        return (from.Lerp(to, fraction), (to - from).Normalized());
    }

    /// <summary>
    /// Where the points of <paramref name="other"/>, raised by <paramref name="lift"/>, pass within
    /// <paramref name="halfWidth"/> of this path: for each of its points, the distance along this path of the nearest
    /// place and the way this path goes there; NaN (and no way) where no place is that near.
    /// </summary>
    // Made by Claude.
    public (float At, Vector3 Way)[] Beside(RoutePath other, Vector3 lift, float halfWidth)
    {
        var search = new BesideSearch(this, other, lift, halfWidth);
        for (int i = 0; i + 1 < _pieceEnds.Length; i++)
        {
            var near = _pieceBounds[i].Grow(halfWidth);
            for (int j = 0; j + 1 < other._pieceEnds.Length; j++)
                if (near.Intersects(new Aabb(other._pieceBounds[j].Position + lift, other._pieceBounds[j].Size))) search.Project(i, j);
        }
        return search.Found;
    }

    // Where a point falls on the segment a-b: the fraction of the way (0..1) and how far off the segment the point is.
    // Made by Claude.
    static (float Fraction, float Distance) OnSegment(Vector3 point, Vector3 a, Vector3 b)
    {
        Vector3 segment = b - a;
        float lengthSquared = segment.LengthSquared();
        float t = lengthSquared > 0f ? Mathf.Clamp((point - a).Dot(segment) / lengthSquared, 0f, 1f) : 0f;
        return (t, point.DistanceTo(a + t * segment));
    }

    /// <summary>The nearest places found so far on one path for the points of another.</summary>
    sealed class BesideSearch
    {
        readonly RoutePath _path, _other;
        readonly Vector3 _lift;
        readonly float _halfWidth;
        readonly float[] _off; // how far each point of the other path is from the place found

        // Made by Claude.
        public (float At, Vector3 Way)[] Found { get; }

        // Made by Claude.
        public BesideSearch(RoutePath path, RoutePath other, Vector3 lift, float halfWidth)
        {
            (_path, _other, _lift, _halfWidth) = (path, other, lift, halfWidth);
            Found = new (float, Vector3)[other.PointCount];
            Array.Fill(Found, (float.NaN, Vector3.Zero));
            _off = new float[other.PointCount];
            Array.Fill(_off, float.PositiveInfinity);
        }

        // The points of piece j of the other path onto piece i of this one. A piece stands for the path within
        // PieceTolerance: distances along it are taken in proportion.
        // Made by Claude.
        public void Project(int i, int j)
        {
            int start = _path._pieceEnds[i], end = _path._pieceEnds[i + 1];
            Vector3 a = _path._points[start], b = _path._points[end];
            for (int k = _other._pieceEnds[j]; k <= _other._pieceEnds[j + 1]; k++)
            {
                var (t, off) = OnSegment(_other._points[k] + _lift, a, b);
                if (off > _halfWidth || off >= _off[k]) continue;
                _off[k] = off;
                Found[k] = (Mathf.Lerp(_path._distances[start], _path._distances[end], t), (b - a).Normalized());
            }
        }
    }

    /// <summary>Radius of curvature at a distance (nearest sample): +inf on straights, 0 on a sharp corner.</summary>
    // Made by Claude.
    public float RadiusAt(float distance)
    {
        if (_points.Length < 2) return float.PositiveInfinity;
        var (index, fraction) = Locate(distance);
        return PointRadius(fraction < 0.5f ? index : index + 1);
    }

    /// <summary>Signed curvature in the ground plane (1/m), positive when the path turns left. Used to bank into turns.</summary>
    // Made by Claude.
    public float TurnCurvatureAt(float distance)
    {
        if (_points.Length < 2) return 0f;
        var (index, fraction) = Locate(distance);
        return Mathf.Lerp(_turns[index], _turns[index + 1], fraction);
    }

    /// <summary>The segment holding a distance, and how far along it (0..1). A path of one point is all segment 0.</summary>
    // Made by Claude.
    public (int Index, float Fraction) Locate(float distance) => Bracket(_distances, Wrap(distance));

    /// <summary>
    /// A distance in checkpoint terms: k + f, between checkpoint k and the next one, f of the way along the straight
    /// line that joins them. The straights of a path lie on those lines, so every path over the same checkpoints
    /// agrees on it whatever its corner radius or sharp stops: followers compare places with it.
    /// </summary>
    // Made by Claude.
    public float Progress(float distance)
    {
        if (_points.Length < 2) return 0f;
        var (index, fraction) = Locate(distance);
        return Mathf.Lerp(_progress[index], _progress[index + 1], fraction);
    }

    /// <summary>The distance along this path of a <see cref="Progress"/> value.</summary>
    // Made by Claude.
    public float DistanceAtProgress(float progress)
    {
        if (_points.Length < 2) return 0f;
        var (index, fraction) = Bracket(_progress, progress);
        return Mathf.Lerp(_distances[index], _distances[index + 1], fraction);
    }

    /// <summary>The span of an ascending table that holds a value, and how far along that span it is (0..1).</summary>
    // Made by Claude.
    static (int Index, float Fraction) Bracket(float[] table, float value)
    {
        if (table.Length < 2) return (0, 0f);
        int index = Array.BinarySearch(table, value);
        if (index < 0) index = ~index - 1;
        index = Math.Clamp(index, 0, table.Length - 2);
        float span = table[index + 1] - table[index];
        return (index, span > 0f ? Mathf.Clamp((value - table[index]) / span, 0f, 1f) : 0f);
    }

    // The path is sampled finely for the speed profile, but seen as lines a few long pieces are enough: a straight
    // is one piece, a curve a few. A piece goes on through a point while it stays within PieceTolerance of the path:
    // a line cutting a stretch of path that turns by some angle strays from it by at most about the stretch's
    // length × that angle / 4. A path of one point is one piece from that point to itself.
    // Made by Claude.
    static int[] PieceEnds(Vector3[] points)
    {
        var ends = new List<int> { 0 };
        float length = 0f, turn = 0f; // of the path from the last end to point k
        for (int k = 1; k < points.Length - 1; k++)
        {
            length += points[k - 1].DistanceTo(points[k]);
            turn += Direction(points, k - 1).AngleTo(Direction(points, k));
            if ((length + points[k].DistanceTo(points[k + 1])) * turn / 4f <= PieceTolerance) continue;
            ends.Add(k);
            (length, turn) = (0f, 0f);
        }
        if (points.Length > 0) ends.Add(points.Length - 1);
        return ends.ToArray();
    }

    // Made by Claude.
    static Aabb[] PieceBounds(Vector3[] points, int[] ends)
    {
        var bounds = new Aabb[Math.Max(0, ends.Length - 1)];
        for (int i = 0; i < bounds.Length; i++)
        {
            bounds[i] = new Aabb(points[ends[i]], Vector3.Zero);
            for (int k = ends[i] + 1; k <= ends[i + 1]; k++)
                bounds[i] = bounds[i].Expand(points[k]);
        }
        return bounds;
    }

    // Direction of the segment from point k to k + 1.
    // Made by Claude.
    static Vector3 Direction(Vector3[] points, int k) => (points[k + 1] - points[k]).Normalized();

    // Made by Claude.
    static float[] CumulativeLengths(Vector3[] points)
    {
        var lengths = new float[points.Length];
        for (int i = 1; i < points.Length; i++)
            lengths[i] = lengths[i - 1] + points[i - 1].DistanceTo(points[i]);
        return lengths;
    }

    // A loop's last checkpoints on top of checkpoint 0 are reached at the end of the lap (its last point), not its start.
    // Made by Claude.
    static int[] InRouteOrder(int[] checkpointPoints, int lastPoint)
    {
        for (int k = 1; k < checkpointPoints.Length; k++)
            if (checkpointPoints[k] < checkpointPoints[k - 1]) checkpointPoints[k] = lastPoint;
        return checkpointPoints;
    }

    /// <summary>The <see cref="Progress"/> of each point: k + how far along the line from checkpoint k to the next it is.</summary>
    // Made by Claude.
    float[] ProgressTable(IReadOnlyList<Vector3> checkpoints, int[] checkpointPoints)
    {
        var progress = new float[_points.Length];
        int k = 0;
        for (int i = 0; i < _points.Length; i++)
        {
            while (k + 1 < checkpointPoints.Length && checkpointPoints[k + 1] <= i) k++;
            progress[i] = k + AlongLine(_points[i], checkpoints[k], checkpoints[(k + 1) % checkpoints.Count]);
        }
        return progress;
    }

    // How far a point is along the line from a to b, measured on that line: 0 at a, 1 at b.
    // Made by Claude.
    static float AlongLine(Vector3 point, Vector3 a, Vector3 b)
    {
        Vector3 line = b - a;
        float lengthSquared = line.LengthSquared();
        return lengthSquared > 0f ? Mathf.Clamp((point - a).Dot(line) / lengthSquared, 0f, 1f) : 0f;
    }

    /// <summary>The sampled line before arc lengths: points, their curvature, and which point each checkpoint is.</summary>
    sealed class Polyline
    {
        public List<Vector3> Points { get; } = new();
        public List<float> Bends { get; } = new();
        public List<float> Turns { get; } = new();
        public int[] CheckpointPoints { get; set; } = Array.Empty<int>();
    }

    /// <summary>Turns checkpoints into the sampled polyline.</summary>
    sealed class PathBuilder
    {
        readonly List<Vector3> _corners = new();   // checkpoints without consecutive duplicates
        readonly List<bool> _sharp = new();
        readonly int[] _cornerOfCheckpoint;
        readonly bool _loop;
        readonly float _radius;
        readonly Polyline _line = new();
        int[] _cornerPoint = Array.Empty<int>();

        // Made by Claude.
        public PathBuilder(IReadOnlyList<Vector3> checkpoints, bool loop, float radius, ICollection<int> sharp)
        {
            _radius = Mathf.Max(0f, radius);
            _cornerOfCheckpoint = new int[checkpoints.Count];
            for (int i = 0; i < checkpoints.Count; i++)
                _cornerOfCheckpoint[i] = AddCorner(checkpoints[i], sharp.Contains(i));
            if (loop) MergeLoopEnds(checkpoints.Count);
            _loop = loop && _corners.Count > 1;
        }

        // Made by Claude.
        public Polyline Build()
        {
            _cornerPoint = new int[_corners.Count];
            for (int c = 0; c < _corners.Count; c++)
                _cornerPoint[c] = AddCornerPoints(c);
            if (_loop) CloseLoop();
            _line.CheckpointPoints = Array.ConvertAll(_cornerOfCheckpoint, corner => _cornerPoint[corner]);
            return _line;
        }

        // A checkpoint on the same spot as the one before it adds no corner; it shares that corner.
        // Made by Claude.
        int AddCorner(Vector3 position, bool sharp)
        {
            if (_corners.Count > 0 && _corners[^1].DistanceTo(position) < SamePoint)
            {
                _sharp[^1] |= sharp;
                return _corners.Count - 1;
            }
            _corners.Add(position);
            _sharp.Add(sharp);
            return _corners.Count - 1;
        }

        // A loop whose last checkpoint repeats the first one closes on the first corner.
        // Made by Claude.
        void MergeLoopEnds(int checkpointCount)
        {
            if (_corners.Count < 2 || _corners[^1].DistanceTo(_corners[0]) >= SamePoint) return;
            _sharp[0] |= _sharp[^1];
            _corners.RemoveAt(_corners.Count - 1);
            for (int i = 0; i < checkpointCount; i++)
                if (_cornerOfCheckpoint[i] == _corners.Count) _cornerOfCheckpoint[i] = 0;
        }

        /// <summary>Adds the points of corner c and returns the index of the point that stands for its checkpoint.</summary>
        // Made by Claude.
        int AddCornerPoints(int c)
        {
            Vector3 corner = _corners[c];
            if (IsEnd(c)) return AddStraightTo(corner, 0f, 0f);
            Vector3 before = _corners[(c - 1 + _corners.Count) % _corners.Count];
            Vector3 after = _corners[(c + 1) % _corners.Count];
            float straightness = (corner - before).Normalized().Dot((after - corner).Normalized());
            if (straightness > 0.9999f) return AddStraightTo(corner, 0f, 0f); // no turn there
            float cut = Mathf.Min(_radius, 0.5f * Mathf.Min(before.DistanceTo(corner), corner.DistanceTo(after)));
            if (KeepsSharp(c, cut, straightness)) return AddStraightTo(corner, float.PositiveInfinity, 0f);
            return AddFillet(corner + (before - corner).Normalized() * cut, corner, corner + (after - corner).Normalized() * cut);
        }

        // Made by Claude.
        bool IsEnd(int c) => _corners.Count < 2 || (!_loop && (c == 0 || c == _corners.Count - 1));

        // A stop, no room for a fillet, or a U-turn, whose fillet would fold back on itself.
        // Made by Claude.
        bool KeepsSharp(int c, float cut, float straightness) => _sharp[c] || cut < SamePoint || straightness < -0.999f;

        /// <summary>Adds the quadratic Bezier p0-p1-p2 and returns the index of its middle point.</summary>
        // Made by Claude.
        int AddFillet(Vector3 p0, Vector3 p1, Vector3 p2)
        {
            AddStraightTo(p0, 0f, 0f);
            int segments = Math.Max(MinFilletSegments, Mathf.CeilToInt((p0.DistanceTo(p1) + p1.DistanceTo(p2)) / FilletStep));
            segments += segments % 2; // even, so the middle of the fillet is a point
            int middle = 0;
            for (int k = 0; k <= segments; k++)
            {
                float t = (float)k / segments;
                var (bend, turn) = BezierCurvature(p0, p1, p2, t);
                int point = AddPoint(Bezier(p0, p1, p2, t), bend, turn);
                if (k == segments / 2) middle = point;
            }
            return middle;
        }

        /// <summary>Adds evenly spaced points up to <paramref name="target"/>, then the target itself; returns its index.</summary>
        // Made by Claude.
        int AddStraightTo(Vector3 target, float bend, float turn)
        {
            if (_line.Points.Count > 0)
            {
                Vector3 from = _line.Points[^1];
                int steps = Mathf.CeilToInt(from.DistanceTo(target) / StraightStep);
                for (int k = 1; k < steps; k++)
                    AddPoint(from.Lerp(target, (float)k / steps), 0f, 0f);
            }
            return AddPoint(target, bend, turn);
        }

        // A point on top of the previous one would make a zero-length segment with no direction: merge them.
        // Made by Claude.
        int AddPoint(Vector3 position, float bend, float turn)
        {
            int last = _line.Points.Count - 1;
            if (last >= 0 && _line.Points[last].DistanceTo(position) < SamePoint)
            {
                _line.Bends[last] = Mathf.Max(_line.Bends[last], bend);
                return last;
            }
            _line.Points.Add(position);
            _line.Bends.Add(bend);
            _line.Turns.Add(turn);
            return last + 1;
        }

        /// <summary>Joins the last corner back to the first, then turns the list so it starts on checkpoint 0.</summary>
        // Made by Claude.
        void CloseLoop()
        {
            AddStraightTo(_line.Points[0], 0f, 0f);
            int count = _line.Points.Count - 1; // the last point repeats the first
            int shift = _cornerPoint[0];
            Rotate(_line.Points, shift, count);
            Rotate(_line.Bends, shift, count);
            Rotate(_line.Turns, shift, count);
            for (int c = 0; c < _cornerPoint.Length; c++)
                _cornerPoint[c] = (_cornerPoint[c] - shift + count) % count;
        }

        // Made by Claude.
        static void Rotate<T>(List<T> values, int shift, int count)
        {
            var turned = new List<T>(count + 1);
            for (int k = 0; k <= count; k++)
                turned.Add(values[(k + shift) % count]);
            values.Clear();
            values.AddRange(turned);
        }

        // Made by Claude.
        static Vector3 Bezier(Vector3 p0, Vector3 p1, Vector3 p2, float t) => p0.Lerp(p1, t).Lerp(p1.Lerp(p2, t), t);

        /// <summary>Curvature |B' x B''| / |B'|^3, and its signed part around the up axis (turning left is positive).</summary>
        // Made by Claude.
        static (float Bend, float Turn) BezierCurvature(Vector3 p0, Vector3 p1, Vector3 p2, float t)
        {
            Vector3 velocity = 2f * (1f - t) * (p1 - p0) + 2f * t * (p2 - p1);
            Vector3 cross = velocity.Cross(2f * (p2 - 2f * p1 + p0));
            float cube = Mathf.Pow(velocity.Length(), 3f);
            return cube > 0f ? (cross.Length() / cube, cross.Y / cube) : (0f, 0f);
        }
    }
}
