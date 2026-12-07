#nullable enable
using Godot;

namespace CapitalSpatial.Ship;

/// <summary>
/// The exhaust flame of one of the Titan's engines: a bright core inside a softer cone, in the blue of the flying cars'
/// jets, going out of the engine along +Z (the Titan's tail). Put it where the nozzle is, under the engine so it follows
/// the engine's turn. The one thing that drives it is Length, 0 (out) to 1 (full thrust): TitanFlight sets it from the
/// ship's speed while the player flies, and an AnimationPlayer can key it directly (the opening's take-off). Nothing
/// here writes Length by itself, so a keyed value stays as it is. It costs nothing between two changes of Length: the
/// flicker runs in the shader.
/// </summary>
public partial class TitanThrust : Node3D
{
    /// <summary>The instance shader parameter of both cones that holds the brightness (see titan_thrust.gdshader).</summary>
    private const string PowerParameter = "power";

    /// <summary>Under this Length the flame is out and hidden.</summary>
    private const float OutBelow = 0.002f;

    private float _length;
    private Node3D? _flame;
    private GeometryInstance3D? _core;
    private GeometryInstance3D? _outer;

    /// <summary>How long the flame is at Length 0 (a short glow at the nozzle), in metres.</summary>
    [Export] public float ShortestFlame { get; set; } = 0.6f;

    /// <summary>How long the flame is at Length 1, in metres.</summary>
    [Export] public float LongestFlame { get; set; } = 9f;

    /// <summary>The half-width of the flame at the nozzle, in metres, at Length 1 (it is thinner at lower Length).</summary>
    [Export] public float NozzleRadius { get; set; } = 0.5f;

    /// <summary>The flame, 0 (out) to 1 (full thrust). Key it from an AnimationPlayer to drive the flame from a cutscene.</summary>
    [Export(PropertyHint.Range, "0,1,0.001")]
    public float Length
    {
        get => _length;
        set
        {
            float clamped = Mathf.Clamp(value, 0f, 1f);
            if (Mathf.IsEqualApprox(clamped, _length)) return;
            _length = clamped;
            Apply();
        }
    }

    // Made by Claude.
    public override void _Ready()
    {
        _flame = GetNode<Node3D>("Flame");
        _core = GetNode<GeometryInstance3D>("Flame/Core");
        _outer = GetNode<GeometryInstance3D>("Flame/Outer");
        Apply();
    }

    // Made by Claude.
    private void Apply()
    {
        if (_flame == null || _core == null || _outer == null) return;

        _flame.Visible = _length > OutBelow;
        float metres = Mathf.Lerp(ShortestFlame, LongestFlame, _length);
        float radius = NozzleRadius * Mathf.Lerp(0.55f, 1f, _length);
        _flame.Scale = new Vector3(radius, radius, metres);
        _core.SetInstanceShaderParameter(PowerParameter, _length);
        _outer.SetInstanceShaderParameter(PowerParameter, _length);
    }
}
