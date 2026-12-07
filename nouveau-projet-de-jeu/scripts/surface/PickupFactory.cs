#nullable enable
using CapitalSpatial.Hud;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>Factory pattern (GDD 5.7): salvage and repair kits (both pooled and standalone) are created here.</summary>
public static class PickupFactory
{
    static Node3D Model(string name) =>
        ResourceLoader.Load<PackedScene>($"res://assets/pickups/{name}/{name}.tscn").Instantiate<Node3D>();

    public static MaterialPickup CreatePooledMaterials(int index)
    {
        var pickup = new MaterialPickup { Name = $"MaterialPickup{index}" };
        pickup.AttachVisuals(Model("iron_drop"), Model("plastic_drop"));
        pickup.Deactivate();
        return pickup;
    }

    public static RepairKitPickup CreatePooledRepairKit(int index)
    {
        var kit = new RepairKitPickup { Name = $"RepairKit{index}" };
        kit.AddChild(Model("repair_kit"));
        kit.Deactivate();
        return kit;
    }

    public static Node3D Materials(Hud.Model.Planet planet, int iron, int plastic, Vector3 at, GameHudFeed feed)
    {
        var pickup = new MaterialPickup { Iron = iron, Plastic = plastic, OnPlanet = planet, Feed = feed, Position = at, Name = "MaterialPickup" };
        if (iron > 0) pickup.AddChild(Model("iron_drop"));
        if (plastic > 0) { var p = Model("plastic_drop"); p.Position = Vector3.Right * 1.2f; pickup.AddChild(p); }
        return pickup;
    }

    public static Node3D RepairKit(Hud.Model.Planet planet, Vector3 at, GameHudFeed feed)
    {
        var kit = new RepairKitPickup { OnPlanet = planet, Feed = feed, Position = at, Name = "RepairKit" };
        kit.AddChild(Model("repair_kit"));
        return kit;
    }
}
