#nullable enable
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// The hole the tidal wave cuts in Ève's sea for its water: for one run the Sea draws nothing inside the water's
/// footprint, a hard edge where the water lies flat and plain, so that the two never draw over each other.
/// sea.gdshader reads the box in the world, as its cut (centre x, centre z, half sizes along and across) and cut_angle
/// (its turn about +Y). <see cref="Restore"/> zeroes both, and the whole sea draws again.
/// </summary>
public sealed class SeaCut : IEffectPart
{
    static readonly StringName Cut = "cut";
    static readonly StringName CutAngle = "cut_angle";

    readonly GeometryInstance3D _sea;

    /// <summary>
    /// Cuts <paramref name="patch"/>'s footprint out of <paramref name="sea"/>, through the run so that its test can
    /// list the keys. The footprint is read in the world from the patch as it stands, so that the root's turn and the
    /// surface's place count.
    /// </summary>
    // Made by Claude.
    public SeaCut(EffectRun run, GeometryInstance3D sea, WaterPatch patch)
    {
        _sea = sea;
        var footprint = patch.Footprint;
        var centre = patch.ToGlobal(new Vector3(footprint.GetCenter().X, 0, footprint.GetCenter().Y));
        var along = patch.GlobalBasis.X; // the shore frame's +X in the world
        run.SetInstanceUniform(sea, Cut, new Vector4(centre.X, centre.Z, footprint.Size.X / 2, footprint.Size.Y / 2));
        run.SetInstanceUniform(sea, CutAngle, Mathf.Atan2(-along.Z, along.X));
    }

    /// <summary>The cut holds for the whole run: nothing changes from frame to frame.</summary>
    // Made by Claude.
    public void Update(EffectRun run, double t) { }

    /// <summary>Zeroes the Sea's cut and its turn, while the Sea is still there.</summary>
    // Made by Claude.
    public void Restore()
    {
        if (!GodotObject.IsInstanceValid(_sea)) return;
        _sea.SetInstanceShaderParameter(Cut, Vector4.Zero);
        _sea.SetInstanceShaderParameter(CutAngle, 0f);
    }
}
