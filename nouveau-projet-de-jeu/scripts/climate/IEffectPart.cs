#nullable enable
namespace CapitalSpatial.Climate;

/// <summary>
/// Something of the world that an effect changes during its run, such as the sea or the palms: updated each frame
/// of the run, then put back as it was.
/// </summary>
public interface IEffectPart
{
    /// <summary>Shows the part at run time <paramref name="t"/>.</summary>
    // Made by Claude.
    void Update(EffectRun run, double t);

    /// <summary>Puts back what the part changed.</summary>
    // Made by Claude.
    void Restore();
}
