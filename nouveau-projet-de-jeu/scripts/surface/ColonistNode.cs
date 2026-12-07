#nullable enable
using CapitalSpatial.Colony.Model;
using CapitalSpatial.Components;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// The body of one colonist: the miner model walking where the simulation says its record is, on the ground, and a
/// HealthComponent mirroring its points. The simulation decides (states of GDD table 7); this only shows.
/// </summary>
public partial class ColonistNode : Node3D
{
    public ColonistRecord Record { get; private set; } = null!;
    public HealthComponent Health { get; } = new() { Name = "HealthComponent", MaxHealth = ColonyRules.ColonistMaxHp };
    PlanetSession _session = null!;
    float _y;

    public void Setup(ColonistRecord record, PlanetSession session, Node3D model)
    {
        Record = record;
        _session = session;
        Name = $"Colonist{record.Id}";
        AddChild(model);
        AddChild(Health);
        _y = session.GroundY(record.X, record.Z);
        Position = new Vector3(record.X, _y, record.Z);
    }

    // Made by Claude.
    public override void _Process(double delta)
    {
        Health.Mirror(Record.Hp, Health.MaxHealth);
        var from = Position;
        _y = Mathf.Lerp(_y, _session.GroundY(Record.X, Record.Z), 0.25f);
        Visible = !Record.Inside;
        var to = new Vector3(Record.X, _y, Record.Z);
        Position = to;
        var flat = new Vector3(to.X - from.X, 0, to.Z - from.Z);
        if (flat.LengthSquared() > 0.0001f) LookAt(to + flat, Vector3.Up);
    }
}
