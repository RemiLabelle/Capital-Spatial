#nullable enable
using System.Collections.Generic;
using CapitalSpatial.Hud.Model;

namespace CapitalSpatial.Colony.Model;

/// <summary>The states of a colonist, GDD table 7. Death is not a state: the record leaves the colony.</summary>
public enum ColonistState { Idle, Moving, Working, Resting, Sheltering }

/// <summary>A spot where a deposit lies on a planet: an extractor placed within reach of it extracts its resource.</summary>
public sealed record DepositSpot(float X, float Z, ResourceKind Kind);

/// <summary>What a placement can say, in the HUD's words.</summary>
public readonly record struct PlacementCheck(Placement Result, ResourceKind? Deposit);

/// <summary>One building as the simulation knows it: data only, no node.</summary>
public sealed class BuildingRecord
{
    // Made by Claude.
    public int Id { get; init; }
    public BuildingKind Kind { get; init; }
    public float X { get; init; }
    public float Z { get; init; }
    public float Rotation { get; init; }
    public int Hp { get; set; }
    public int MaxHp { get; set; }
    public ResourceKind? Deposit { get; init; }

    /// <summary>A delivery dock's resource, or a refinery's recipe (an int of the HUD's enums); -1 until chosen.</summary>
    public int Setting { get; set; } = -1;

    public float Progress { get; set; }
    public float Wear { get; set; }
    public bool Cooking { get; set; }
    public List<int> Workers { get; } = new();

    public bool Destroyed => Hp <= 0;

    public int Posts => Kind switch { BuildingKind.Extractor => 2, BuildingKind.Refinery => 1, _ => 0 };
}

/// <summary>One colonist as the simulation knows it.</summary>
public sealed class ColonistRecord
{
    // Made by Claude.
    public int Id { get; init; }
    public float X { get; set; }
    public float Z { get; set; }
    public float Hp { get; set; }
    public int HouseId { get; set; } = -1;
    public int PostId { get; set; } = -1;
    public ColonistState State { get; set; } = ColonistState.Idle;
    public float Heat { get; set; }
    public bool Inside { get; set; }
}

/// <summary>A climate event as the simulation knows it, GDD table 6.</summary>
public sealed class ClimateEventRecord
{
    // Made by Claude.
    public EventKind Kind { get; init; }
    public float X { get; init; }
    public float Z { get; init; }
    public EventPhase Phase { get; set; } = EventPhase.Warning;
    public float Clock { get; set; }
}

/// <summary>A load travelling to the other planet.</summary>
public sealed class Shipment
{
    // Made by Claude.
    public Planet To { get; init; }
    public ResourceKind Kind { get; init; }
    public int Amount { get; set; }
    public float Remaining { get; set; }
}
