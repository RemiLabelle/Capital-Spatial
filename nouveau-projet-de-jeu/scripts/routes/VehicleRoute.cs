using System.Collections.Generic;
using Godot;

/// <summary>
/// A vehicle on a checkpoint route: it leans into turns, bobs as it hovers, and sets the engine glow of a
/// model that has one. Put it on the car itself (a model whose root is the mesh) or on a parent of the model.
/// </summary>
[Tool]
[GlobalClass]
public partial class VehicleRoute : CheckpointFollower
{
    const float Gravity = 9.81f;

    [ExportGroup("Vehicle")]
    [Export(PropertyHint.Range, "0,60,0.5,suffix:°")] public float BankAngle { get; set; } = 15f;
    /// <summary>Seconds the lean takes to follow a change of turn (to about two thirds of it). 0: at once.</summary>
    [Export(PropertyHint.Range, "0,2,0.05,or_greater,suffix:s")] public float BankSmoothing { get; set; } = 0.3f;
    [Export(PropertyHint.Range, "0,2,0.01,or_greater,suffix:m")] public float HoverAmplitude { get; set; } = 0.05f;
    [Export(PropertyHint.Range, "0,5,0.01,or_greater,suffix:Hz")] public float HoverFrequency { get; set; } = 0.5f;
    /// <summary>
    /// Where in its bob the vehicle starts, as a share of one bob: 0 rising through the middle, 0.25 at the top.
    /// -1 takes it from where the vehicle is placed, so cars do not bob in step.
    /// </summary>
    [Export(PropertyHint.Range, "-1,1,0.01")] public float HoverPhase { get; set; } = -1f;
    [Export] public StringName EngineParameter { get; set; } = "engine_power";
    [Export(PropertyHint.Range, "0,1,0.01")] public float EnginePowerMoving { get; set; } = 1f;
    [Export(PropertyHint.Range, "0,1,0.01")] public float EnginePowerStopped { get; set; } = 1f;

    float _roll;
    float _hoverTime;
    float _hoverPhase;
    float _appliedPower = float.NaN;
    readonly List<GodotObject> _engines = new();

    // Made by Claude.
    protected override void OnReady()
    {
        // Unless set, from where it was placed, so cars do not bob in step, and a filmed shot looks the same every take.
        float share = HoverPhase >= 0f ? HoverPhase : Mathf.PosMod(GlobalPosition.X * 0.37f + GlobalPosition.Z * 0.61f, 1f);
        _hoverPhase = Mathf.Tau * share;
        if (IsClass(nameof(GeometryInstance3D))) _engines.Add(this);
        _engines.AddRange(FindChildren("*", nameof(GeometryInstance3D), true, false));
    }

    // Lean of a banked turn, atan(v²·curvature / g), up to BankAngle.
    // Made by Claude.
    protected override float RollAngle(double delta)
    {
        float most = Mathf.DegToRad(BankAngle);
        float target = Mathf.Clamp(Mathf.Atan(LateralAcceleration / Gravity), -most, most);
        _roll = BankSmoothing > 0f ? Mathf.Lerp(_roll, target, 1f - Mathf.Exp(-(float)delta / BankSmoothing)) : target;
        return Mathf.Clamp(_roll, -most, most);
    }

    // Made by Claude.
    protected override Vector3 PoseOffset(double delta)
    {
        _hoverTime += (float)delta;
        return Vector3.Up * HoverAmplitude * Mathf.Sin(Mathf.Tau * HoverFrequency * _hoverTime + _hoverPhase);
    }

    // Made by Claude.
    protected override void AfterPose(double delta)
    {
        float power = IsMoving ? EnginePowerMoving : EnginePowerStopped;
        if (power == _appliedPower) return;
        _appliedPower = power;
        foreach (var engine in _engines)
            SetEnginePower(engine, power);
    }

    // Only on a model that already uses the parameter: setting it elsewhere would take one of the
    // renderer's 256 instance-parameter slots for nothing.
    // Made by Claude.
    void SetEnginePower(GodotObject engine, float power)
    {
        if (!IsInstanceValid(engine)) return;
        var current = engine.Call(GeometryInstance3D.MethodName.GetInstanceShaderParameter, EngineParameter);
        if (current.VariantType == Variant.Type.Nil) return;
        engine.Call(GeometryInstance3D.MethodName.SetInstanceShaderParameter, EngineParameter, power);
    }
}
