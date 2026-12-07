#nullable enable
using CapitalSpatial.Climate;
using CapitalSpatial.Climate.Model;
using Godot;

/// <summary>
/// For tests (climate_run_test.gd): an effect of 1 s phases that sets one uniform of each kind on its child "Mesh".
/// At <see cref="ClimateEffect.Play"/> it sets probe_configured on the mesh's material, as a field's Configure does,
/// and probe_instance as the mesh's instance uniform, as a palm's bend does; each frame it sends probe_sent, the run
/// time, through <see cref="ClimateEffect.SendToAll"/>.
/// </summary>
public partial class ClimateProbe : ClimateEffect
{
    static readonly StringName Sent = "probe_sent";
    static readonly StringName Configured = "probe_configured";
    static readonly StringName Instance = "probe_instance";
    static readonly NodePath MeshPath = "Mesh";

    /// <summary>A probe of 1 s phases.</summary>
    public ClimateProbe() => UseDefaults();

    protected override EventTimeline Defaults => new(1.0, 1.0, 1.0);

    protected override double Ambient => 1.0;

    protected override IEffectPart[] Begin(EffectRun run)
    {
        var mesh = GetNode<GeometryInstance3D>(MeshPath);
        ((ShaderMaterial)mesh.MaterialOverride).SetShaderParameter(Configured, 0.5);
        run.RecordConfigured(mesh, Configured);
        run.SetInstanceUniform(mesh, Instance, 0.25);
        return [];
    }

    protected override void OnFrame(EffectRun run, double t) => SendToAll(Sent, t);
}
