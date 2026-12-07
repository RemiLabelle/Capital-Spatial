#nullable enable
using System;

namespace CapitalSpatial.Hud.Model;

// Signal arguments are plain values. They are parsed here, once, where they enter the HUD; inside, the model trusts them.

/// <summary>What the aim signal says was hit.</summary>
public enum AimKind { Nothing, Building, Ship }

public static class Aims
{
    // Made by Claude.
    public static Aim Parse(AimKind kind, BuildingKind building, int hp, int maxHp) => kind switch
    {
        AimKind.Building => new BuildingAimed(building, hp, Math.Max(1, maxHp)),
        AimKind.Ship => new ShipAimed(),
        _ => new NothingAimed(),
    };
}

public static class Choices
{
    /// <summary>A panel's stored choice: -1 when nothing is chosen yet.</summary>
    public static T? Optional<T>(int raw) where T : struct, Enum => raw < 0 ? null : (T)(object)raw;
}
