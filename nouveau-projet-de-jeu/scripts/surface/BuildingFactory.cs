#nullable enable
using System.Linq;
using CapitalSpatial.Colony.Model;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>Factory pattern: the one place a building's scene is chosen and a PlacedBuilding made (GDD 5.7).</summary>
public static class BuildingFactory
{
    // Made by Claude.
    static string Folder(BuildingKind kind) => kind switch
    {
        BuildingKind.House => "house",
        BuildingKind.Storage => "storage",
        BuildingKind.Extractor => "extractor",
        BuildingKind.Refinery => "refinery",
        BuildingKind.DeliveryDock => "delivery_dock",
        BuildingKind.ReceivingDock => "receiving_dock",
        BuildingKind.Port => "port",
        BuildingKind.Hangar => "hangar",
        _ => "research_center",
    };

    // Made by Claude.
    public static string ScenePath(BuildingKind kind, Hud.Model.Planet planet) =>
        $"res://assets/buildings/{Folder(kind)}/{Folder(kind)}_{(planet == Hud.Model.Planet.Eve ? "eve" : "adam")}.tscn";

    /// <summary>The model alone. The scene carries its collision bodies (the -colonly mesh); a ghost is made with <paramref name="solid"/> false and keeps none.</summary>
    // Made by Claude.
    public static Node3D CreateModel(BuildingKind kind, Hud.Model.Planet planet, bool solid = true)
    {
        var model = ResourceLoader.Load<PackedScene>(ScenePath(kind, planet)).Instantiate<Node3D>();
        if (solid) return model;
        foreach (var body in model.FindChildren("*", "CollisionObject3D", true, false).OfType<CollisionObject3D>())
        {
            body.GetParent().RemoveChild(body);
            body.Free();
        }
        return model;
    }

    public static PlacedBuilding Create(BuildingRecord record, Hud.Model.Planet planet, float groundY)
    {
        var building = new PlacedBuilding { Position = new Vector3(record.X, groundY, record.Z), RotationDegrees = new Vector3(0, record.Rotation, 0) };
        building.Setup(record, planet, CreateModel(record.Kind, planet));
        return building;
    }
}
