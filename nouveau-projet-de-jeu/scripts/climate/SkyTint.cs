#nullable enable
using CapitalSpatial.Climate.Model;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// An event's mood over its planet: for one run the planet's WorldEnvironment draws a deep copy of its Environment,
/// whose sky, haze and fog follow <see cref="Moods.Frame"/>, and the ambient and the Sun dim by its light. The shared
/// sky resource is never written. <see cref="Restore"/> puts back the planet's own Environment and the Sun's energy.
/// </summary>
public sealed class SkyTint : IEffectPart
{
    readonly WorldEnvironment _environment;
    readonly DirectionalLight3D? _sun;
    readonly MoodLook _look;
    readonly Godot.Environment _original;
    readonly Godot.Environment _copy;
    readonly ProceduralSkyMaterial _sky; // the copy's
    readonly SkyBase _base;
    readonly float _fogBegin;
    readonly float _fogEnd;
    readonly float _ambientEnergy;
    readonly float _sunEnergy;
    // The mood the copy shows now: the planet's own sky until an Update changes it.
    MoodFrame _shown;

    /// <summary>
    /// Reads the planet's sky, fog, ambient and Sun as they are, then makes <paramref name="environment"/> draw a copy
    /// of its Environment, which <paramref name="look"/> tints from the next <see cref="Update"/> on.
    /// </summary>
    // Made by Claude.
    public SkyTint(WorldEnvironment environment, DirectionalLight3D? sun, MoodLook look)
    {
        _environment = environment;
        _sun = sun;
        _look = look;
        _original = environment.Environment;
        var own = (ProceduralSkyMaterial)_original.Sky.SkyMaterial;
        _base = new SkyBase(ToRgb(own.SkyTopColor), ToRgb(_original.FogLightColor), ToRgb(own.GroundBottomColor));
        _fogBegin = _original.FogDepthBegin;
        _fogEnd = _original.FogDepthEnd;
        _ambientEnergy = _original.AmbientLightEnergy;
        _sunEnergy = sun?.LightEnergy ?? 0f;
        _shown = new MoodFrame(_base.Top, _base.Haze, _base.GroundBottom, 1.0, 1.0);
        // All, not Internal: Internal copies only what is local to the .tres, so a sky material moved to a file of its
        // own would stay shared, and the tint would write it.
        _copy = (Godot.Environment)_original.DuplicateDeep(Resource.DeepDuplicateMode.All);
        _sky = (ProceduralSkyMaterial)_copy.Sky.SkyMaterial;
        environment.Environment = _copy;
    }

    /// <summary>
    /// The light factor of the mood shown now, which dims the ambient and the Sun: 1 before the first
    /// <see cref="Update"/>.
    /// </summary>
    public double Light => _shown.Light;

    /// <summary>
    /// Shows the mood at run time <paramref name="t"/>, writing each value only when it changed: any change of the sky
    /// or the Sun makes Godot bake the sky's radiance again.
    /// </summary>
    // Made by Claude.
    public void Update(EffectRun run, double t)
    {
        var frame = Moods.Frame(_look, _base, run.Timeline.Build(t), run.Timeline.Strength(t));
        if (frame.SkyTop != _shown.SkyTop) _sky.SkyTopColor = ToColor(frame.SkyTop);
        if (frame.Haze != _shown.Haze) ShowHaze(ToColor(frame.Haze));
        if (frame.GroundBottom != _shown.GroundBottom) _sky.GroundBottomColor = ToColor(frame.GroundBottom);
        if (frame.FogScale != _shown.FogScale) ShowFog(frame.FogScale);
        if (frame.Light != _shown.Light) ShowLight(frame.Light);
        _shown = frame;
    }

    /// <summary>
    /// Puts back the planet's own Environment and the Sun's energy, on the nodes that are still there.
    /// </summary>
    // Made by Claude.
    public void Restore()
    {
        if (GodotObject.IsInstanceValid(_environment)) _environment.Environment = _original;
        if (GodotObject.IsInstanceValid(_sun)) _sun.LightEnergy = _sunEnergy;
    }

    // The haze is one colour in three places, so that the far ground melts into the sky with no seam.
    // Made by Claude.
    void ShowHaze(Color haze)
    {
        _sky.SkyHorizonColor = haze;
        _sky.GroundHorizonColor = haze;
        _copy.FogLightColor = haze;
    }

    // Made by Claude.
    void ShowFog(double scale)
    {
        _copy.FogDepthBegin = (float)(_fogBegin * scale);
        _copy.FogDepthEnd = (float)(_fogEnd * scale);
    }

    // The Sun may be freed with its surface while a storm held apart from it runs on.
    // Made by Claude.
    void ShowLight(double light)
    {
        _copy.AmbientLightEnergy = (float)(_ambientEnergy * light);
        if (GodotObject.IsInstanceValid(_sun)) _sun.LightEnergy = (float)(_sunEnergy * light);
    }

    // Made by Claude.
    static Rgb ToRgb(Color colour) => new(colour.R, colour.G, colour.B);

    // Made by Claude.
    static Color ToColor(Rgb colour) => new((float)colour.R, (float)colour.G, (float)colour.B);
}
