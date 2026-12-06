using Godot;

namespace CapitalSpatial.Cutscenes.Plasma;

/// <summary>
/// How the re-entry plasma looks, saved as a .tres (plasma_neon.tres is the cutscene's), so a look changes without
/// touching the effect. The plasma's parts read it from their EntryPlasma every frame: it can be swapped, or edited,
/// while the cutscene plays.
/// </summary>
[Tool]
[GlobalClass]
public partial class PlasmaLook : Resource
{
    /// <summary>White-hot, where the air hits the hull: the top tenth of the colour ramp only.</summary>
    [ExportGroup("Colours")]
    [Export] public Color CoreColor { get; set; } = new(1f, 0.97f, 0.86f);

    /// <summary>The fire's own colour, flowing back around the hull: the colour ramp tops out at it.</summary>
    [Export] public Color MidColor { get; set; } = new(1f, 0.62f, 0.16f);

    /// <summary>At the thin edges of the glow, where it is coolest.</summary>
    [Export] public Color EdgeColor { get; set; } = new(0.95f, 0.18f, 0.22f);

    /// <summary>The long wake behind the ship, away from it.</summary>
    [Export] public Color TailColor { get; set; } = new(0.62f, 0.8f, 1f);

    /// <summary>The embers streaming back (hot ones turn toward CoreColor).</summary>
    [Export] public Color SparkColor { get; set; } = new(1f, 0.55f, 0.16f);

    /// <summary>
    /// The light the plasma throws into the cockpit. Keep it pale: a saturated colour tints his yellow armour.
    /// </summary>
    [Export] public Color CockpitLightColor { get; set; } = new(1f, 0.72f, 0.42f);

    /// <summary>The size of the streaks: more is finer, busier plasma; 1 is normal.</summary>
    [ExportGroup("Pattern")]
    [Export(PropertyHint.Range, "0.3,3,0.01")] public float NoiseScale { get; set; } = 1f;

    /// <summary>How fast the plasma flows and flickers, times the timeline's seconds: 1 normal, 0 still.</summary>
    [Export(PropertyHint.Range, "0,4,0.01")] public float FlickerSpeed { get; set; } = 1f;

    /// <summary>How thin the bright rim of the bow shock is: more is a thinner, sharper rim.</summary>
    [Export(PropertyHint.Range, "0.5,6,0.01")] public float FresnelPower { get; set; } = 2.2f;

    /// <summary>The plasma's overall brightness, which feeds the glow: 1 is normal, 0 dark.</summary>
    [Export(PropertyHint.Range, "0,4,0.01")] public float Brightness { get; set; } = 1f;

    /// <summary>The energy of the light the plasma throws on the hull at Heat 1.</summary>
    [ExportGroup("Lights")]
    [Export(PropertyHint.Range, "0,16,0.1")] public float HullLightEnergy { get; set; } = 4f;

    /// <summary>The energy of the cockpit's key light at full canopy glow.</summary>
    [Export(PropertyHint.Range, "0,16,0.1")] public float CockpitLightEnergy { get; set; } = 4f;
}
