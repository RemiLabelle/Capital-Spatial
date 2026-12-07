#nullable enable
using CapitalSpatial.Climate;
using CapitalSpatial.Colony.Model;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// Factory pattern (GDD 5.3): creates the climate event each planet has, the sandstorm on Adam and the tidal wave on Ève,
/// from the event scenes of the climate effects, with the durations the simulation uses. The effect only draws; the
/// simulation does the damage.
/// </summary>
public static class ClimateEventFactory
{
    public static ClimateEffect? Create(ClimateEventRecord record, Node3D surface)
    {
        string path = record.Kind == EventKind.Sandstorm
            ? "res://assets/climate/sandstorm/sandstorm.tscn"
            : "res://assets/climate/tidal_wave/tidal_wave.tscn";
        if (ResourceLoader.Load<PackedScene>(path)?.Instantiate() is not ClimateEffect effect)
        {
            GD.PushError($"ClimateEventFactory: {path} is not a climate effect; the event runs without its picture.");
            return null;
        }
        effect.WarningSeconds = ColonyRules.WarningSeconds;
        effect.ActiveSeconds = record.Kind == EventKind.Sandstorm ? 20.0 : 15.0;
        effect.DissipationSeconds = ColonyRules.DissipationSeconds;
        effect.Surface = surface;
        return effect;
    }
}
