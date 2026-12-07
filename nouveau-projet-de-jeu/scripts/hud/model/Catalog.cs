#nullable enable
using System.Collections.Generic;

namespace CapitalSpatial.Hud.Model;

// The fixed facts of the game the HUD names: planets, resources, buildings (GDD tables 8 and 9). One place for each:
// every tile, line and panel reads its code, name and colour from here.

public enum Planet { Eve, Adam }

/// <summary>The ten resources, in GDD table 8 order. Codes are the two letters on their tiles.</summary>
public enum ResourceKind { Fe, Pe, Pl, Gr, Co, Ph, Li, An, Ct, Bn }

public enum BuildingKind { House, Storage, Extractor, Refinery, DeliveryDock, ReceivingDock, Port, Hangar, ResearchCentre }

/// <param name="Code">The two letters on the tile.</param>
/// <param name="Name">The name on its own: « Fer », « Batterie Neon ».</param>
/// <param name="Word">The name inside a sentence: « 2 pétrole → 1 plastique », « 1 batterie ».</param>
/// <param name="Colour">The tile's fill, #RRGGBB: the Blender palette's colour for the resource (GDD 7.1: one colour,
/// reused in the HUD), from nouveau-projet-de-jeu/blender/scripts/settlement_kit/palette.py.</param>
/// <param name="WhiteText">The code is white on this tile; on the others it is ink: whichever reads better.</param>
/// <param name="Edged">So dark it would vanish on the HUD's glass (under 3:1): the tile gets a light edge.</param>
public sealed record ResourceInfo(string Code, string Name, string Word, string Colour, bool WhiteText, bool Edged = false);

public static class Resources
{
    static readonly Dictionary<ResourceKind, ResourceInfo> All = new()
    {
        [ResourceKind.Fe] = new("Fe", "Fer", "fer", "#8C807A", false),
        [ResourceKind.Pe] = new("Pé", "Pétrole", "pétrole", "#0F0F12", true, Edged: true),
        [ResourceKind.Pl] = new("Pl", "Plastique", "plastique", "#FAC72E", false),
        [ResourceKind.Gr] = new("Gr", "Graphite", "graphite", "#33363B", true, Edged: true),
        [ResourceKind.Co] = new("Co", "Cobalt", "cobalt", "#295CDB", true),
        [ResourceKind.Ph] = new("Ph", "Phosphate", "phosphate", "#85C76B", false),
        [ResourceKind.Li] = new("Li", "Lithium", "lithium", "#DB85BD", false),
        [ResourceKind.An] = new("An", "Anode", "anode", "#D17A47", false),
        [ResourceKind.Ct] = new("Ct", "Cathode", "cathode", "#8561D9", true),
        [ResourceKind.Bn] = new("Bn", "Batterie Neon", "batterie", "#2EDBFF", false), // the glow of Neon's cyan
    };

    // Made by Claude.
    public static ResourceInfo Of(ResourceKind kind) => All[kind];
}

/// <summary>Iron and plastic: the only two materials any building costs (GDD table 9).</summary>
public readonly record struct Cost(int Iron, int Plastic)
{
    /// <summary>What destroying the building leaves on the ground: half its cost, rounded down (GDD 3).</summary>
    public Cost Half => new(Iron / 2, Plastic / 2);
}

public sealed record BuildingInfo(string Name, Cost Cost, int MaxHp);

public static class Buildings
{
    static readonly Dictionary<BuildingKind, BuildingInfo> All = new()
    {
        [BuildingKind.House] = new("Maison", new(20, 10), 150),
        [BuildingKind.Storage] = new("Réserve", new(30, 0), 200),
        [BuildingKind.Extractor] = new("Extracteur", new(25, 5), 120),
        [BuildingKind.Refinery] = new("Raffinerie", new(40, 15), 200),
        [BuildingKind.DeliveryDock] = new("Quai de livraison", new(60, 30), 250),
        [BuildingKind.ReceivingDock] = new("Quai de réception", new(60, 30), 250),
        [BuildingKind.Port] = new("Port", new(40, 20), 200),
        [BuildingKind.Hangar] = new("Hangar", new(50, 25), 200),
        [BuildingKind.ResearchCentre] = new("Centre de recherche", new(80, 40), 250),
    };

    // Made by Claude.
    public static BuildingInfo Of(BuildingKind kind) => All[kind];
}

/// <param name="Caps">The name as the TopBar and the space tags write it.</param>
/// <param name="OfName">« d'Ève »: the name after « de », elided.</param>
/// <param name="TopBar">Fe, Pé, Pl, then the planet's own, in the order the TopBar shows them.</param>
/// <param name="Sendable">What a delivery dock there can send: what the planet produces, the battery aside.</param>
/// <param name="Slots">The building behind each hotbar key, 1 to 8.</param>
public sealed record PlanetInfo(string Name, string Caps, string OfName, IReadOnlyList<ResourceKind> TopBar,
    IReadOnlyList<ResourceKind> Sendable, IReadOnlyList<BuildingKind> Slots);

public static class Planets
{
    /// <summary>How many resources every planet shows before its own: Fe, Pé, Pl.</summary>
    public const int CommonCount = 3;

    static readonly ResourceKind[] Common = { ResourceKind.Fe, ResourceKind.Pe, ResourceKind.Pl };

    // Made by Claude.
    static BuildingKind[] Slots(BuildingKind seventh) => new[]
    {
        BuildingKind.House, BuildingKind.Storage, BuildingKind.Extractor, BuildingKind.Refinery,
        BuildingKind.DeliveryDock, BuildingKind.ReceivingDock, seventh, BuildingKind.ResearchCentre,
    };

    // Made by Claude.
    static ResourceKind[] With(params ResourceKind[] own) => [.. Common, .. own];

    static readonly PlanetInfo EveInfo = new("Ève", "ÈVE", "d'Ève",
        With(ResourceKind.Gr, ResourceKind.Co, ResourceKind.An, ResourceKind.Ct, ResourceKind.Bn),
        With(ResourceKind.Gr, ResourceKind.Co, ResourceKind.An),
        Slots(BuildingKind.Port));

    static readonly PlanetInfo AdamInfo = new("Adam", "ADAM", "d'Adam",
        With(ResourceKind.Li, ResourceKind.Ph, ResourceKind.Co, ResourceKind.Ct),
        With(ResourceKind.Ph, ResourceKind.Li, ResourceKind.Ct),
        Slots(BuildingKind.Hangar));

    // Made by Claude.
    public static PlanetInfo Of(Planet planet) => planet == Planet.Eve ? EveInfo : AdamInfo;

    // Made by Claude.
    public static Planet Other(Planet planet) => planet == Planet.Eve ? Planet.Adam : Planet.Eve;
}
