#nullable enable
using System;
using CapitalSpatial.Climate.Model;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// Ève's cyclone: a deck of dark clouds gathers in three spiral arms over the zone, turns round a bright eye with a shaft
/// of light, and rain, splashes, torn leaves and whitecaps fly round while the palms thrash along the turn. Its scene
/// holds the warning disc, a <see cref="BillowField"/> "Deck" drawn by cyclone_deck.gdshader, a "Shaft" mesh, and the
/// <see cref="SpriteField"/>s "FirstRain", "Rain", "Splashes", "Leaves" and "Whitecaps"; the base tints the sky.
/// </summary>
[Tool]
public partial class Cyclone : ClimateEffect
{
    static readonly NodePath DeckPath = "Deck";
    static readonly StringName DeckA = "deck_a";
    static readonly StringName DeckB = "deck_b";

    // The deck: up to 1.7 x its 32.5 m outer ring plus jitter, then 1.6 x when it spreads; 34 m up then 8 m more.
    static readonly Aabb DeckBox = new(new Vector3(-62, 8, -62), new Vector3(124, 44, 124));

    // Where the sprites draw: up to 17 m round the root, falling from 23 m, as high as the leaves fly.
    static readonly Aabb StormBox = new(new Vector3(-24, -12, -24), new Vector3(48, 40, 48));

    // Made by Claude.
    static readonly (Vector4[] A, Vector4[] B) DeckTable = Table(CycloneLook.Deck());

    /// <summary>A cyclone of its own durations: 10 s of warning, 15 active, 3 dissipating.</summary>
    // Made by Claude.
    public Cyclone() => UseDefaults();

    protected override EventTimeline Defaults => CycloneLook.Durations;

    protected override MoodLook? Mood => CycloneLook.Mood;

    protected override double Ambient => CycloneLook.Ambient;

    // Made by Claude.
    protected override (double, double, double, double) ExtraCurves(EventTimeline timeline, double t) =>
        CycloneLook.Extra(timeline, t);

    /// <summary>Lays the deck and its table and configures the sprites; the palms in reach thrash along the turn.</summary>
    // Made by Claude.
    protected override IEffectPart[] Begin(EffectRun run)
    {
        if (GetNodeOrNull<BillowField>(DeckPath) is { MaterialOverride: ShaderMaterial material } deck)
        {
            deck.Configure(DeckTable.A.Length, DeckBox);
            material.SetShaderParameter(DeckA, DeckTable.A);
            material.SetShaderParameter(DeckB, DeckTable.B);
            run.RecordConfigured(deck, DeckA);
            run.RecordConfigured(deck, DeckB);
        }
        GetNodeOrNull<SpriteField>("FirstRain")?.Configure(CycloneLook.FirstRain, StormBox);
        GetNodeOrNull<SpriteField>("Rain")?.Configure(CycloneLook.Rain, StormBox);
        GetNodeOrNull<SpriteField>("Splashes")?.Configure(CycloneLook.Splashes, StormBox);
        GetNodeOrNull<SpriteField>("Leaves")?.Configure(CycloneLook.Leaves, StormBox);
        GetNodeOrNull<SpriteField>("Whitecaps")?.Configure(CycloneLook.Whitecaps, StormBox);
        return run.Place.Palms.Length > 0 ? [Thrashing(run)] : [];
    }

    // The palms in reach, sheared along the turn round the root, each with its own phase from where it stands.
    // Made by Claude.
    PalmBend Thrashing(EffectRun run)
    {
        var centre = GlobalPosition;
        return new PalmBend(run.Place.Palms, (at, t) =>
        {
            var phase = (at.X * 12.9898 + at.Z * 78.233) % (2 * Math.PI);
            var (x, z) = CycloneLook.PalmThrash(run.Timeline, t, at.X - centre.X, at.Z - centre.Z, phase);
            return new Vector2((float)x, (float)z);
        });
    }

    // Each cloud as (angle, radius, height offset, size) and (s, flattening, shade, phase).
    // Made by Claude.
    static (Vector4[] A, Vector4[] B) Table(CycloneLook.Cloud[] deck)
    {
        const double tau = Math.PI * 2.0;
        var a = new Vector4[deck.Length];
        var b = new Vector4[deck.Length];
        for (int i = 0; i < deck.Length; i++)
        {
            var c = deck[i];
            a[i] = new Vector4((float)(c.Arm * tau / 3.0 + c.S * 5.0 + c.Da),
                (float)Math.Max(5.0, 5.5 + c.S * 27.0 + c.Dr), (float)c.Dy, (float)c.Size);
            b[i] = new Vector4((float)c.S, (float)c.Flat, (float)c.Shade, i);
        }
        return (a, b);
    }
}
