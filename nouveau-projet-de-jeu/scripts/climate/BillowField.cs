#nullable enable
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// A field of billows: instances of the preview's icosahedron (<see cref="IcosahedronMesh"/>), which a shader that
/// includes billow.gdshaderinc, set in the field's MaterialOverride in its scene, places from the run's uniforms and the
/// tables its effect sends.
/// </summary>
public partial class BillowField : ClimateField
{
    /// <summary>Lays out <paramref name="count"/> billows, drawn while <paramref name="box"/> is in view.</summary>
    // Made by Claude.
    public void Configure(int count, Aabb box) => Lay(count, box);

    // Made by Claude.
    protected override Mesh NewMesh() => IcosahedronMesh.Build();
}
