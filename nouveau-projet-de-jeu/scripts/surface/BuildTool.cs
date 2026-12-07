#nullable enable
using System.Linq;
using CapitalSpatial.Colony;
using CapitalSpatial.Colony.Model;
using CapitalSpatial.Hud;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// The construction tool (IPlayerTool strategy): a green or red ghost where the ray hits flat ground, the slot 1 to 8 and the
/// rotation by 90°. A click places through the simulation, which checks deposit, overlap and materials and spends nothing
/// on a refusal (GDD 5.1, 5.2).
/// </summary>
public sealed class BuildTool : IPlayerTool
{
    const float MaxSlopeDegrees = 15f;
    readonly PlanetSession _session;
    readonly GameHudFeed _feed;
    Node3D? _ghost;
    int _slot = 1;
    int _rotation;
    Placement _last = Placement.Hidden;

    // Made by Claude.
    public BuildTool(PlanetSession session, GameHudFeed feed)
    {
        _session = session;
        _feed = feed;
    }

    public BuildingKind Kind => Planets.Of(_session.Planet).Slots[_slot - 1];

    // Made by Claude.
    public void Equip() => Announce();

    // Made by Claude.
    public void Unequip()
    {
        _ghost?.QueueFree();
        _ghost = null;
        Show(Placement.Hidden);
    }

    // Made by Claude.
    public bool HandleAction(string action, PlayerAim aim)
    {
        if (action.StartsWith("build_slot_") && int.TryParse(action["build_slot_".Length..], out int slot))
        {
            _slot = slot;
            _ghost?.QueueFree();
            _ghost = null;
            Announce();
            return true;
        }
        if (action == "rotate_building") { _rotation = (_rotation + 90) % 360; Announce(); return true; }
        if (action == "use_tool") { Place(aim); return true; }
        return false;
    }

    // Made by Claude.
    public void Update(double delta, PlayerAim aim)
    {
        if (!aim.Hit) { _ghost?.Hide(); Show(Placement.Hidden); return; }
        var check = Evaluate(aim);
        _ghost ??= MakeGhost();
        _ghost.Visible = true;
        _ghost.GlobalPosition = aim.Point;
        _ghost.RotationDegrees = new Vector3(0, _rotation, 0);
        Tint(_ghost, check == Placement.Valid ? new Color(0.2f, 1f, 0.3f, 0.45f) : new Color(1f, 0.2f, 0.2f, 0.45f));
        Show(check);
    }

    // The ground must be flat and dry, then the simulation judges the rest.
    // Made by Claude.
    Placement Evaluate(PlayerAim aim)
    {
        if (Mathf.RadToDeg(aim.Normal.AngleTo(Vector3.Up)) > MaxSlopeDegrees || _session.IsUnderWater(aim.Point)) return Placement.Slope;
        return ColonyManager.Instance.Sim.Of(_session.Planet).Check(Kind, aim.Point.X, aim.Point.Z).Result;
    }

    // Made by Claude.
    void Place(PlayerAim aim)
    {
        if (!aim.Hit) return;
        var result = Evaluate(aim);
        if (result == Placement.Valid) _session.TryPlace(Kind, aim.Point, _rotation);
        else Show(result);
    }

    // Made by Claude.
    Node3D MakeGhost()
    {
        var ghost = BuildingFactory.CreateModel(Kind, _session.Planet, solid: false);
        _session.Level.AddChild(ghost);
        return ghost;
    }

    // Made by Claude.
    static void Tint(Node root, Color color)
    {
        foreach (var mesh in root.FindChildren("*", "MeshInstance3D", true, false).OfType<MeshInstance3D>())
            mesh.MaterialOverride = new StandardMaterial3D { AlbedoColor = color, Transparency = BaseMaterial3D.TransparencyEnum.Alpha, ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded };
    }

    // Made by Claude.
    void Announce()
    {
        _feed.Send(HudFeed.SignalName.BuildSlotChanged, _slot, _rotation);
    }

    // Made by Claude.
    void Show(Placement placement)
    {
        if (placement == _last) return;
        _last = placement;
        _feed.Send(HudFeed.SignalName.PlacementChanged, (int)placement);
    }
}
