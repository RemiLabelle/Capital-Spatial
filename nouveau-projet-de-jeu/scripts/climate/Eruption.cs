#nullable enable
using System;
using System.Collections.Generic;
using System.Linq;
using CapitalSpatial.Climate.Model;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// Adam's eruption, "ash and fire": the volcano's ash column climbs out of its crater and spreads into a cloud over the zone,
/// ash flakes sift down and a thin blanket builds on the ground, while a lava river runs down the cone to the zone, where five
/// fissures open, spit sparks and embers, then cool to crust. Its scene holds two <see cref="BillowField"/>s (the column and the
/// cloud, drawn by ash_billows.gdshader), the <see cref="SpriteField"/>s of the flakes, the fountain, the smoke, the glows, the
/// sparks, the embers and the cooling smoke, the <see cref="AshBlanket"/> and four <see cref="LavaRibbon"/>s; the base tints
/// the sky. The crater stands <see cref="CraterOffset"/> from the root, which is the zone's centre (the scene's EruptionSpawn).
/// </summary>
[Tool]
public partial class Eruption : ClimateEffect
{
    const float ZoneRadius = 15f;
    const float RiverLift = 0.3f; // m above the ground
    const float FissureLift = 0.16f;
    const float GlowLower = 0.04f; // the glow lies this much under the core
    const float SpurtLift = 0.2f;
    const float PreviewDistance = 52.6f; // the preview's crater-to-zone distance, which its bend and cloud offset are shares of
    const float ZoneReach = 17f; // m: within it the zone's own grid gives the ground

    static readonly StringName Kind = "kind";
    static readonly StringName Crater = "crater";
    static readonly StringName Bend = "bend";
    static readonly StringName CloudCentre = "cloud_centre";
    static readonly StringName CloudA = "cloud_a";
    static readonly StringName CloudB = "cloud_b";

    /// <summary>
    /// Where the crater's lava lake is, in metres from the root: the volcano's (10, 16.1, -45) from the scene's EruptionSpawn
    /// (10, -0.7536, -9).
    /// </summary>
    [Export] public Vector3 CraterOffset { get; set; } = new(0, 16.8536f, -36);

    /// <summary>An eruption of its own durations: 10 s of warning, 20 active, 3 dissipating.</summary>
    // Made by Claude.
    public Eruption() => UseDefaults();

    protected override EventTimeline Defaults => EruptionLook.Durations;

    protected override MoodLook? Mood => EruptionLook.Mood;

    protected override double Ambient => EruptionLook.Ambient;

    // Made by Claude.
    protected override (double, double, double, double) ExtraCurves(EventTimeline timeline, double t) =>
        EruptionLook.Extra(timeline, t);

    /// <summary>
    /// Lays the lava on the real ground, sends the column and the cloud their tables and configures the sprite fields. A
    /// field missing from the scene is left out. It changes nothing of the world but the sky, which the base tints.
    /// </summary>
    // Made by Claude.
    protected override IEffectPart[] Begin(EffectRun run)
    {
        var crater = CraterOffset;
        var paths = LavaPaths.Build(crater.X, crater.Z, ZoneRadius, GroundHeight(run.Place, crater));
        var scale = new Vector2(crater.X, crater.Z).Length() / PreviewDistance;

        // The ash: the column leans 0.875 of the way to the zone in x and 0.5 in z, the cloud is shifted 8/52.6 of the way back.
        var column = new Aabb(new Vector3(-40, crater.Y - 6, crater.Z - 20), new Vector3(80, 50, 70));
        var cloud = new Aabb(new Vector3(-36, 20, crater.Z * 0.15f - 34), new Vector3(72, 22, 68));
        Ash("Column", 26, column, run, 0, crater, new Vector2(-0.875f * crater.X, -0.5f * crater.Z), default, null);
        Ash("Cloud", EruptionLook.CloudBillows, cloud, run, 1, crater, default,
            new Vector2(crater.X, crater.Z) * (8f / PreviewDistance), EruptionLook.Cloud());

        // The sprites.
        var craterSpot = new[] { crater };
        var craterBox = Around(crater, 30, 8, 36);
        var spurts = paths.Spurts.Select(p => new Vector3((float)p.X, (float)p.Y + SpurtLift, (float)p.Z)).ToArray();
        var spurtBox = new Aabb(new Vector3(-24, -8, -24), new Vector3(48, 28, 48));
        var flakeBox = new Aabb(new Vector3(-24, -12, -22), new Vector3(48, 42, 48));
        Sprites("Flakes", EruptionLook.Flakes, flakeBox, null);
        Sprites("Fountain", EruptionLook.Fountain, craterBox, craterSpot);
        Sprites("SmokeBuild", EruptionLook.SmokeBuild, craterBox, craterSpot);
        Sprites("SmokeStrong", EruptionLook.SmokeStrong, craterBox, craterSpot);
        Sprites("CraterGlow", EruptionLook.CraterGlow, craterBox, craterSpot);
        Sprites("ColumnGlow", EruptionLook.ColumnGlow, craterBox, craterSpot);
        if (spurts.Length > 0)
        {
            Sprites("Sparks", EruptionLook.Sparks(spurts.Length), spurtBox, spurts);
            Sprites("Embers", EruptionLook.Embers(spurts.Length), spurtBox, spurts);
            Sprites("CoolingSmoke", EruptionLook.CoolingSmoke, spurtBox, spurts);
        }

        // The lava, from the paths above: each strip of the river and the fissures, core and glow.
        var lavaBox = new Aabb(new Vector3(-40, -30, crater.Z - 20), new Vector3(80, 60 + crater.Y, 70 + scale));
        Point3[][] river = [paths.River];
        var fissures = paths.Cracks.Select(f => f.Points).ToArray();
        Lava("RiverCore", river, RiverLift, true, lavaBox, run);
        Lava("RiverGlow", river, RiverLift - GlowLower, true, lavaBox, run);
        Lava("FissureCore", fissures, FissureLift, false, lavaBox, run);
        Lava("FissureGlow", fissures, FissureLift - GlowLower, false, lavaBox, run);
        return [];
    }

    // The ground under (x, z) of the root's frame: the zone's grid near the root, else a ray down onto the ground, else a
    // slope from the crater's foot to the root.
    // Made by Claude.
    Func<double, double, double> GroundHeight(PlaceReading place, Vector3 crater)
    {
        var space = GetWorld3D()?.DirectSpaceState;
        return (x, z) =>
        {
            if (Math.Abs(x) < ZoneReach && Math.Abs(z) < ZoneReach && place.Zone.Sample(x, z) is var near and > -500)
                return near;
            if (space is not null)
            {
                var from = ToGlobal(new Vector3((float)x, 120f, (float)z));
                var to = ToGlobal(new Vector3((float)x, -120f, (float)z));
                var hit = space.IntersectRay(PhysicsRayQueryParameters3D.Create(from, to));
                if (hit.Count > 0) return ToLocal(hit["position"].AsVector3()).Y;
            }
            return crater.Y * Math.Clamp(z / crater.Z, 0.0, 1.0);
        };
    }

    // Made by Claude.
    static Aabb Around(Vector3 at, float across, float below, float above) =>
        new(at + new Vector3(-across, -below, -across), new Vector3(2 * across, below + above, 2 * across));

    // Made by Claude.
    void Ash(string name, int count, Aabb box, EffectRun run, int kind, Vector3 crater, Vector2 bend, Vector2 centre,
        EruptionLook.CloudBillow[]? table)
    {
        if (GetNodeOrNull<BillowField>(name) is not { MaterialOverride: ShaderMaterial material } field) return;
        field.Configure(count, box);
        Set(run, field, material, Kind, kind);
        Set(run, field, material, Crater, crater);
        Set(run, field, material, Bend, bend);
        Set(run, field, material, CloudCentre, centre);
        if (table is null) return;
        var a = new Vector4[EruptionLook.CloudBillows];
        var b = new Vector4[EruptionLook.CloudBillows];
        for (int i = 0; i < table.Length; i++)
        {
            a[i] = new Vector4((float)table[i].Angle, (float)table[i].Share, (float)table[i].Height, (float)table[i].Size);
            b[i] = new Vector4((float)table[i].Shade, 0, 0, 0);
        }
        Set(run, field, material, CloudA, a);
        Set(run, field, material, CloudB, b);
    }

    // Made by Claude.
    static void Set(EffectRun run, GeometryInstance3D node, ShaderMaterial material, StringName key, Variant value)
    {
        material.SetShaderParameter(key, value);
        run.RecordConfigured(node, key);
    }

    // Made by Claude.
    void Sprites(string name, Emitter emitter, Aabb box, Vector3[]? spots)
    {
        if (GetNodeOrNull<SpriteField>(name) is not { } field) return;
        field.Configure(emitter, box);
        if (spots is not null) field.SetSpots(spots);
    }

    // Made by Claude.
    void Lava(string name, IReadOnlyList<Point3[]> paths, float lift, bool river, Aabb box, EffectRun run)
    {
        if (GetNodeOrNull<LavaRibbon>(name) is not { } ribbon) return;
        ribbon.Lay(paths, lift, river, box);
        foreach (var key in ribbon.ConfiguredKeys) run.RecordConfigured(ribbon, key);
    }
}
