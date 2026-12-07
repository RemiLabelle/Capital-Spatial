using System.Collections.Generic;
using Godot;

/// <summary>
/// Things placed on the ground in square cells, so those near a place are found without looking at all of them.
/// Heights are ignored. Pure data, no node.
/// </summary>
public sealed class GroundGrid<T>
{
    readonly float _cell;
    readonly Dictionary<(int X, int Z), List<T>> _cells = new();

    /// <param name="cell">Side of a cell (m).</param>
    // Made by Claude.
    public GroundGrid(float cell) => _cell = cell;

    /// <summary>Takes every thing out. The cells stay, so filling the grid again each frame makes no garbage.</summary>
    // Made by Claude.
    public void Clear()
    {
        foreach (var things in _cells.Values)
            things.Clear();
    }

    // Made by Claude.
    public void Add(Vector3 place, T thing)
    {
        var key = CellOf(place.X, place.Z);
        if (!_cells.TryGetValue(key, out var things)) _cells[key] = things = new List<T>();
        things.Add(thing);
    }

    /// <summary>
    /// Fills <paramref name="found"/> with the things in the cells the square around <paramref name="place"/> with
    /// sides 2 × <paramref name="radius"/> touches: every thing within that radius, and some a little farther.
    /// </summary>
    // Made by Claude.
    public void Near(Vector3 place, float radius, List<T> found)
    {
        found.Clear();
        var (low, high) = (CellOf(place.X - radius, place.Z - radius), CellOf(place.X + radius, place.Z + radius));
        // A square wider than the grid has cells: going through the cells in use is quicker.
        if ((long)(high.X - low.X + 1) * (high.Z - low.Z + 1) > _cells.Count)
        {
            foreach (var (cell, things) in _cells)
                if (cell.X >= low.X && cell.X <= high.X && cell.Z >= low.Z && cell.Z <= high.Z) found.AddRange(things);
            return;
        }
        for (int x = low.X; x <= high.X; x++)
            for (int z = low.Z; z <= high.Z; z++)
                if (_cells.TryGetValue((x, z), out var things)) found.AddRange(things);
    }

    (int X, int Z) CellOf(float x, float z) => (Mathf.FloorToInt(x / _cell), Mathf.FloorToInt(z / _cell));
}
