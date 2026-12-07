#nullable enable
using System;
using System.Collections.Generic;
using System.Linq;

namespace CapitalSpatial.Hud.Model;

/// <summary>The InputMap actions the HUD names (GDD table 4). No key is written anywhere else: labels come from these.</summary>
public static class Actions
{
    public const string Interact = "interact";
    public const string ToggleBuildMode = "toggle_build_mode";
    public const string ToggleDestructionRay = "toggle_destruction_ray";
    public const string RotateBuilding = "rotate_building";
    public const string UseTool = "use_tool";
    public const string CancelAction = "cancel_action";
    public const string PauseGame = "pause_game";
    public const string SkipCinematic = "skip_cinematic";

    /// <summary>build_slot_1 to build_slot_8.</summary>
    // Made by Claude.
    public static string BuildSlot(int number) => $"build_slot_{number}";
}

public enum MouseButton { Left, Right, Middle, WheelUp, WheelDown }

/// <summary>The first input event of an action, as the player reads it: « Tab », « Entrée », « Clic droit ».</summary>
public sealed record Binding(string Label, bool IsMouse)
{
    static readonly Dictionary<string, string> French = new()
    {
        ["Enter"] = "Entrée",
        ["Escape"] = "Échap",
        ["Space"] = "Espace",
    };

    /// <param name="godotName">The key's name as Godot writes it (OS.GetKeycodeString).</param>
    // Made by Claude.
    public static Binding Key(string godotName) => new(French.GetValueOrDefault(godotName, godotName), false);

    // Made by Claude.
    public static Binding Mouse(MouseButton button) => new(button switch
    {
        MouseButton.Left => "Clic gauche",
        MouseButton.Right => "Clic droit",
        MouseButton.Middle => "Clic milieu",
        _ => "Molette",
    }, true);
}

/// <summary>One control taught on screen: the action and what it does. Held: « Clic gauche maintenu : … ».</summary>
public sealed record Hint(string Action, string Words, bool Held = false);

/// <summary>A piece of a hint line: a key cap, or plain text.</summary>
public sealed record HintPart(string Text, bool IsCap);

public static class Hints
{
    const string Separator = " · ";

    /// <summary>
    /// The parts of a hint line. A key shows as a cap followed by the words; a mouse button is written out,
    /// « Clic droit : annuler ». Hints are joined by « · » and neighbouring texts merged into one.
    /// </summary>
    // Made by Claude.
    public static IReadOnlyList<HintPart> Line(IEnumerable<Hint> hints, Func<string, Binding?> bindingOf)
    {
        var parts = new List<HintPart>();
        foreach (var hint in hints)
        {
            if (parts.Count > 0) Add(parts, new HintPart(Separator, false));
            foreach (var part in PartsOf(hint, bindingOf(hint.Action))) Add(parts, part);
        }
        return parts;
    }

    // Made by Claude.
    static IEnumerable<HintPart> PartsOf(Hint hint, Binding? binding)
    {
        if (binding is null) return new[] { new HintPart(hint.Words, false) };
        if (binding.IsMouse)
            return new[] { new HintPart($"{binding.Label}{(hint.Held ? " maintenu" : "")} : {hint.Words}", false) };
        return new[] { new HintPart(binding.Label, true), new HintPart(hint.Words, false) };
    }

    // Made by Claude.
    static void Add(List<HintPart> parts, HintPart part)
    {
        if (!part.IsCap && parts.Count > 0 && !parts[^1].IsCap)
            parts[^1] = new HintPart(parts[^1].Text + part.Text, false);
        else
            parts.Add(part);
    }

    /// <summary>The strip above the hotbar, after « MODE CONSTRUCTION · ».</summary>
    // Made by Claude.
    public static IReadOnlyList<Hint> BuildStrip(int rotationDegrees) => new[]
    {
        new Hint(Actions.RotateBuilding, $"tourner ({rotationDegrees}°)"),
        new Hint(Actions.UseTool, "placer"),
        new Hint(Actions.CancelAction, "annuler"),
    };
}

/// <summary>The tool the player holds (GDD 5.1): one at a time.</summary>
public enum Tool { None, Build, Ray }

/// <param name="Caution">The tool's name in amber: the destruction ray.</param>
public sealed record ToolTag(string Name, bool Caution, IReadOnlyList<Hint> Hints);

public static class ToolTags
{
    /// <summary>The ToolTag's content; null for the build tool, whose hotbar takes the tag's place.</summary>
    // Made by Claude.
    public static ToolTag? For(Tool tool) => tool switch
    {
        Tool.None => new("Aucun", false, new[]
        {
            new Hint(Actions.ToggleBuildMode, "construire"),
            new Hint(Actions.ToggleDestructionRay, "rayon de destruction"),
        }),
        Tool.Ray => new("Rayon de destruction", true, new[]
        {
            new Hint(Actions.UseTool, "10 impulsions/s", Held: true),
            new Hint(Actions.ToggleDestructionRay, "ranger"),
        }),
        _ => null,
    };
}

/// <summary>What the build ghost says about where it stands. Hidden: no ghost (nothing aimed at).</summary>
public enum Placement { Hidden, Valid, OffDeposit, Slope, Overlap, NotEnoughMaterials, PortRequired, IslandPortRequired }

public static class Placements
{
    // Made by Claude.
    public static string? Reason(Placement placement) => placement switch
    {
        Placement.OffDeposit => Refused("hors gisement"),
        Placement.Slope => Refused("terrain en pente"),
        Placement.Overlap => Refused("chevauchement"),
        Placement.NotEnoughMaterials => Refused("matériaux insuffisants"),
        Placement.PortRequired => Refused("zone hors limites — port requis sur l'île principale"),
        Placement.IslandPortRequired => Refused("zone hors limites — construisez un port sur cette île"),
        _ => null,
    };

    // Made by Claude.
    static string Refused(string why) => $"Placement impossible : {why}";
}

/// <summary>What the RayCast3D from the camera hits within 12 m (GDD 5.2).</summary>
public abstract record Aim;

public sealed record NothingAimed : Aim;

public sealed record ShipAimed : Aim;

/// <param name="MaxHp">Above 0: checked where the aim enters the HUD.</param>
public sealed record BuildingAimed(BuildingKind Kind, int Hp, int MaxHp) : Aim;

public static class Prompts
{
    static readonly Dictionary<BuildingKind, string> Configure = new()
    {
        [BuildingKind.DeliveryDock] = "Configurer le quai de livraison",
        [BuildingKind.Refinery] = "Configurer la raffinerie",
        [BuildingKind.ResearchCentre] = "Configurer le centre de recherche",
    };

    /// <summary>The prompt for what is aimed at: one at a time, none while the ray is out (its ring shows instead).</summary>
    // Made by Claude.
    public static Hint? For(Aim aim, Tool tool)
    {
        string? words = tool == Tool.Ray ? null : aim switch
        {
            ShipAimed => "Décoller",
            BuildingAimed building => Configure.GetValueOrDefault(building.Kind),
            _ => null,
        };
        return words is null ? null : new Hint(Actions.Interact, words);
    }

    /// <summary>The middle line of a planet's tag while the ship is inside its area.</summary>
    public static readonly Hint EnterAtmosphere = new(Actions.Interact, "Entrer dans l'atmosphère");
}
