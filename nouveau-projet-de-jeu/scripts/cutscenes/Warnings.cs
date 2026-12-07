using System.Collections.Generic;

namespace CapitalSpatial.Cutscenes;

/// <summary>Builds the setting mistakes a node shows in the editor.</summary>
public static class Warnings
{
    /// <summary>The messages of the checks that found a mistake, in order.</summary>
    // Made by Claude.
    public static string[] Of(params (bool Wrong, string Message)[] checks) => Of([], checks);

    /// <summary>The warnings already found (a base class's), then the messages of the checks that found a mistake.</summary>
    // Made by Claude.
    public static string[] Of(string[] found, params (bool Wrong, string Message)[] checks)
    {
        var warnings = new List<string>(found);
        foreach ((bool wrong, string message) in checks)
            if (wrong) warnings.Add(message);
        return warnings.ToArray();
    }
}
