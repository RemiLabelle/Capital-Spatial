using System.Collections.Generic;

namespace CapitalSpatial.Cutscenes;

/// <summary>What every keyed setter of the cutscene's components does first: store a value only when it is new.</summary>
public static class Keyed
{
    /// <summary>Stores the value in the field and returns true when it differs from what the field holds.</summary>
    // Made by Claude.
    public static bool Store<T>(ref T field, T value)
    {
        if (EqualityComparer<T>.Default.Equals(field, value)) return false;
        field = value;
        return true;
    }
}
