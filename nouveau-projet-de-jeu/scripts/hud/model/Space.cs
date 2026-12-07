#nullable enable
using System;
using System.Collections.Generic;
using System.Linq;
using System.Numerics;

namespace CapitalSpatial.Hud.Model;

/// <summary>A screen rectangle in the HUD's reference frame (pixels, y down).</summary>
public readonly record struct Box(float X, float Y, float Width, float Height)
{
    public float Right => X + Width;
    public float Bottom => Y + Height;
}

/// <summary>The ring around the ship: drawn clockwise from 158° (0° points right) for 223° at top speed.</summary>
public static class SpeedArc
{
    public const float StartDegrees = 158f;
    public const float SweepDegrees = 223f;
    public const float TopSpeed = 40f; // m/s, GDD 5.1

    // Made by Claude.
    public static float Sweep(float speed) => SweepDegrees * Math.Clamp(speed / TopSpeed, 0f, 1f);

    // Made by Claude.
    public static string Label(float speed) => Round(speed).ToString();

    // Made by Claude.
    internal static int Round(float value) => (int)MathF.Round(value, MidpointRounding.AwayFromZero);
}

public static class Arrival
{
    /// <summary>« 212 m · 8 s »; « 212 m · à l'arrêt » when the ship is (as good as) stopped.</summary>
    // Made by Claude.
    public static string Line(float distance, float speed)
    {
        int metres = SpeedArc.Round(distance);
        return SpeedArc.Round(speed) == 0 ? $"{metres} m · à l'arrêt" : $"{metres} m · {SpeedArc.Round(distance / speed)} s";
    }
}

public enum BracketLook { Idle, Selected, Alert, Locked }

public static class Brackets
{
    public const float Margin = 28f; // from the screen edge, for every Visière mark
    public const float Padding = 14f; // around the planet's on-screen bounds
    public const float ArmLength = 22f;
    public const float TagGap = 12f; // between the bracket's top-right corner and the tag
    public const float TagDrop = 10f; // between the bracket's bottom and a tag placed below it

    /// <summary>Locked shows a red bracket; alert blinks red during an event; else selected while inside its area.</summary>
    // Made by Claude.
    public static BracketLook Look(bool shipInside, ClimateAlert? alert, bool locked = false) =>
        locked ? BracketLook.Locked
            : alert is { Threatens: true } ? BracketLook.Alert
            : shipInside ? BracketLook.Selected
            : BracketLook.Idle;

    /// <summary>The planet's bounds plus the padding, kept whole inside the screen's margins.</summary>
    // Made by Claude.
    public static Box Around(Box planet, float screenWidth, float screenHeight)
    {
        float width = Math.Min(planet.Width + 2 * Padding, screenWidth - 2 * Margin);
        float height = Math.Min(planet.Height + 2 * Padding, screenHeight - 2 * Margin);
        return new Box(Clamp(planet.X - Padding, width, screenWidth), Clamp(planet.Y - Padding, height, screenHeight),
            width, height);
    }

    /// <summary>22, or 40 % of the bracket's half-size when that is smaller.</summary>
    // Made by Claude.
    public static float Arm(Box bracket) => Math.Min(ArmLength, 0.4f * Math.Min(bracket.Width, bracket.Height) / 2f);

    /// <summary>Right of the bracket's top-right corner, or below the bracket when that would leave the screen.</summary>
    // Made by Claude.
    public static (float X, float Y) TagAt(Box bracket, float tagWidth, float tagHeight, float screenWidth, float screenHeight)
    {
        float x = bracket.Right + TagGap, y = bracket.Y;
        if (x + tagWidth > screenWidth - Margin) (x, y) = (bracket.X, bracket.Bottom + TagDrop);
        return (Clamp(x, tagWidth, screenWidth), Clamp(y, tagHeight, screenHeight));
    }

    // Made by Claude.
    static float Clamp(float start, float size, float screen) => Math.Clamp(start, Margin, Math.Max(Margin, screen - Margin - size));
}

/// <summary>A sphere's outline as an eye sees it, in 3D: where the lines of sight just touch the sphere.</summary>
public static class Silhouette
{
    /// <summary><paramref name="count"/> points round the circle of contact; none from inside the sphere.</summary>
    // Made by Claude.
    public static IReadOnlyList<Vector3> Of(Vector3 eye, Vector3 centre, float radius, int count)
    {
        var toCentre = centre - eye;
        float distance = toCentre.Length();
        if (distance <= radius) return Array.Empty<Vector3>();
        var axis = toCentre / distance;
        var ring = eye + axis * (distance - radius * radius / distance);
        float ringRadius = radius * MathF.Sqrt(distance * distance - radius * radius) / distance;
        var (side, up) = Perpendiculars(axis);
        return Enumerable.Range(0, count).Select(i =>
        {
            float angle = 2 * MathF.PI * i / count;
            return ring + ringRadius * (MathF.Cos(angle) * side + MathF.Sin(angle) * up);
        }).ToList();
    }

    /// <summary>Two unit vectors at right angles to each other and to <paramref name="axis"/> (a unit vector), with no
    /// branch on its direction (Duff et al., « Building an Orthonormal Basis, Revisited », 2017).</summary>
    // Made by Claude.
    static (Vector3, Vector3) Perpendiculars(Vector3 axis)
    {
        float sign = MathF.CopySign(1f, axis.Z);
        float a = -1f / (sign + axis.Z);
        float b = axis.X * axis.Y * a;
        return (new Vector3(1f + sign * axis.X * axis.X * a, sign * b, -sign * axis.X),
            new Vector3(b, sign + axis.Y * axis.Y * a, -axis.Y));
    }
}

/// <summary>What a planet tag's middle line holds.</summary>
public enum TagLine { Arrival, Prompt, Alert }

/// <param name="Line">Distance and arrival, the « Entrer dans l'atmosphère » prompt, or the alert.</param>
/// <param name="Colonists">« 12/16 colons »; null on a planet with no house yet.</param>
public sealed record PlanetTagView(string Name, string Line, TagLine Kind, string? Colonists);

public static class PlanetTags
{
    // Made by Claude.
    public static PlanetTagView For(Planet planet, float distance, float speed, bool shipInside, ClimateAlert? alert,
        Population population, bool locked = false)
    {
        if (locked)
            return new(Planets.Of(planet).Caps, "VERROUILLÉ · quai de livraison requis sur Ève", TagLine.Alert, null);
        // Inside the area the prompt stays even through an alert (GDD 5.1); the bracket still turns red.
        var (line, kind) = shipInside ? (Prompts.EnterAtmosphere.Words, TagLine.Prompt)
            : alert is { Threatens: true } ? (alert.SpaceLine, TagLine.Alert)
            : (Arrival.Line(distance, speed), TagLine.Arrival);
        string? colonists = population.Places > 0 ? $"{population.Present}/{population.Places} colons" : null;
        return new(Planets.Of(planet).Caps, line, kind, colonists);
    }
}
