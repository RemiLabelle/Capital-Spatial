#nullable enable
using CapitalSpatial.Hud;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>Factory pattern (GDD 5.7): salvage and repair kits are made here, with their model.</summary>
public static class PickupFactory
{
    // Made by Claude.
    static Node3D Model(string name) =>
        ResourceLoader.Load<PackedScene>($"res://assets/pickups/{name}/{name}.tscn").Instantiate<Node3D>();

    // Made by Claude.
    public static Node3D Materials(Hud.Model.Planet planet, int iron, int plastic, Vector3 at, GameHudFeed feed)
    {
        var pickup = new MaterialPickup { Iron = iron, Plastic = plastic, OnPlanet = planet, Feed = feed, Position = at, Name = "MaterialPickup" };
        if (iron > 0) pickup.AddChild(Model("iron_drop"));
        if (plastic > 0) { var p = Model("plastic_drop"); p.Position = Vector3.Right * 1.2f; pickup.AddChild(p); }
        return pickup;
    }

    // Made by Claude.
    public static Node3D RepairKit(Hud.Model.Planet planet, Vector3 at, GameHudFeed feed)
    {
        var kit = new RepairKitPickup { OnPlanet = planet, Feed = feed, Position = at, Name = "RepairKit" };
        kit.AddChild(Model("repair_kit"));
        return kit;
    }
}
