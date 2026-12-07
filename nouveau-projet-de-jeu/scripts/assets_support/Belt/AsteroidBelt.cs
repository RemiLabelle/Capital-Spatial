using Godot;

namespace CapitalSpatial.Belt;

/// <summary>
/// The asteroid belt travels slowly around the centre of the map, like a big wheel.
/// The drawn rocks (Rocks) and their colliders (SolidRocks) turn together, so every collider stays on its rock.
/// BoundaryWall stays still: it is a full ring, the rocks slide along it.
/// </summary>
[GlobalClass]
public partial class AsteroidBelt : Node3D
{
    /// <summary>Laps around the map per hour of play. 2.2 = one lap in about 27 minutes.</summary>
    [Export]
    public double LapsPerHour { get; set; } = 2.2;

    double _seconds;
    Node3D _rocks;
    AnimatableBody3D _solidRocks;

    // Made by Claude.
    public override void _Ready()
    {
        _rocks = GetNode<Node3D>("Rocks");
        _solidRocks = GetNode<AnimatableBody3D>("SolidRocks");
        // A bobbing rock leaves the culling box of its MultiMesh by up to bob_metres. Widen the box by as
        // much, or the rock vanishes before it has left the screen.
        foreach (var node in _rocks.FindChildren("*", "MultiMeshInstance3D"))
        {
            var drawn = (MultiMeshInstance3D)node;
            drawn.ExtraCullMargin = ((ShaderMaterial)drawn.MaterialOverride).GetShaderParameter("bob_metres").AsSingle();
        }
    }

    // Made by Claude.
    public override void _PhysicsProcess(double delta)
    {
        _seconds += delta;
        var angle = (float)(_seconds / 3600.0 * LapsPerHour % 1.0 * Mathf.Tau);
        var rocks = _rocks.Rotation;
        rocks.Y = angle;
        _rocks.Rotation = rocks;
        // An AnimatableBody3D turned here, in the physics step, pushes what it touches instead of passing through it.
        var solid = _solidRocks.Rotation;
        solid.Y = angle;
        _solidRocks.Rotation = solid;
    }
}
