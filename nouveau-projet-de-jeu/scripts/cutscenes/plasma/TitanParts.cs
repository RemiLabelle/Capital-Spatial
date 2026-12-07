using System.Collections.Generic;
using Godot;

namespace CapitalSpatial.Cutscenes.Plasma;

/// <summary>
/// Checks the nodes of a Titan (the titan.glb instance) that the hull and canopy glows read, which are its direct
/// children, by the glb's own names.
/// </summary>
static class TitanParts
{
    /// <summary>The names, of those asked for, that the Titan has no node by; none when the Titan is not set.</summary>
    // Made by Claude.
    public static string[] Missing(Node titan, string[] names)
    {
        var missing = new List<string>();
        if (titan == null) return missing.ToArray();
        foreach (string name in names)
        {
            if (!titan.HasNode(name)) missing.Add(name);
        }
        return missing.ToArray();
    }

    /// <summary>The run-time error for the nodes asked for that the Titan lacks: one, naming them and the owner.</summary>
    // Made by Claude.
    public static void Report(Node owner, Node titan, string[] names)
    {
        string[] missing = Missing(titan, names);
        if (missing.Length > 0) GD.PushError($"{owner.GetPath()}: {Message(missing)}");
    }

    /// <summary>The editor's check of the nodes asked for, for Warnings.Of: wrong when the Titan lacks some.</summary>
    // Made by Claude.
    public static (bool Wrong, string Message) Check(Node titan, string[] names)
    {
        string[] missing = Missing(titan, names);
        return (missing.Length > 0, Message(missing));
    }

    /// <summary>The message naming the missing nodes: the editor's warning and the one error at run time.</summary>
    // Made by Claude.
    public static string Message(string[] missing) => $"The Titan has no node named {string.Join(", ", missing)}.";
}
