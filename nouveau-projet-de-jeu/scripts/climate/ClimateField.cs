#nullable enable
using System.Collections.Generic;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// A field: one MultiMesh of billows or sprites, drawn by one shader, in its MaterialOverride, that places every
/// instance from INSTANCE_ID and the run's uniforms. A field stands at its effect's root, unturned, so that its model
/// frame is the root's.
/// </summary>
public abstract partial class ClimateField : MultiMeshInstance3D
{
    /// <summary>
    /// Lays out <paramref name="count"/> instances of the field's mesh, drawn while <paramref name="box"/> (in the
    /// root's frame) is in view, with no shadow. Each instance stands at the identity, where the shader takes it from (a
    /// new MultiMesh's are zero), and the box is set by hand, since the shader moves them where the mesh's own bounds
    /// cannot say. Tests also call it to draw a shader on its field's mesh.
    /// </summary>
    // Made by Claude.
    public void Lay(int count, Aabb box)
    {
        var multimesh = new MultiMesh
        {
            TransformFormat = MultiMesh.TransformFormatEnum.Transform3D,
            Mesh = NewMesh(),
            InstanceCount = count,
            CustomAabb = box,
        };
        for (int i = 0; i < count; i++) multimesh.SetInstanceTransform(i, Transform3D.Identity);
        Multimesh = multimesh;
        CastShadow = ShadowCastingSetting.Off;
    }

    /// <summary>
    /// The keys the field's Configure set on its material, which <see cref="ClimateEffect.Play"/> notes in the run
    /// (<see cref="EffectRun.RecordConfigured"/>) for it.
    /// </summary>
    internal virtual IReadOnlyCollection<StringName> ConfiguredKeys => [];

    /// <summary>A new mesh for one instance.</summary>
    // Made by Claude.
    protected abstract Mesh NewMesh();
}
