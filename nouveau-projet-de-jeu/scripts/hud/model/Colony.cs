#nullable enable
using System;
using System.Collections.Generic;
using System.Collections.Immutable;
using System.Linq;

namespace CapitalSpatial.Hud.Model;

/// <summary>Each planet's inventory as the HUD last heard it (ResourceChanged), and its capacity per resource.</summary>
public sealed class Stocks
{
    /// <summary>A planet's capacity before any Réserve (GDD table 9).</summary>
    public const int BaseCapacity = 100;

    public static readonly Stocks Empty = new(ImmutableDictionary<(Planet, ResourceKind), int>.Empty,
        ImmutableDictionary<Planet, int>.Empty);

    readonly ImmutableDictionary<(Planet, ResourceKind), int> _amounts;
    readonly ImmutableDictionary<Planet, int> _capacities;

    // Made by Claude.
    Stocks(ImmutableDictionary<(Planet, ResourceKind), int> amounts, ImmutableDictionary<Planet, int> capacities)
    {
        _amounts = amounts;
        _capacities = capacities;
    }

    // Made by Claude.
    public int Amount(Planet planet, ResourceKind kind) => _amounts.GetValueOrDefault((planet, kind));

    // Made by Claude.
    public int Capacity(Planet planet) => _capacities.GetValueOrDefault(planet, BaseCapacity);

    // Made by Claude.
    public Stocks With(Planet planet, ResourceKind kind, int amount) => new(_amounts.SetItem((planet, kind), amount), _capacities);

    // Made by Claude.
    public Stocks WithCapacity(Planet planet, int capacity) => new(_amounts, _capacities.SetItem(planet, capacity));

    // Made by Claude.
    public bool CanPay(Planet planet, Cost cost) =>
        Amount(planet, ResourceKind.Fe) >= cost.Iron && Amount(planet, ResourceKind.Pl) >= cost.Plastic;
}

/// <summary>Colonists present, and places in the planet's houses (PopulationChanged).</summary>
public readonly record struct Population(int Present, int Places);

/// <param name="Full">The stock has reached capacity: its number turns caution.</param>
public sealed record StockItem(ResourceKind Kind, int Amount, bool Full);

/// <param name="Items">In TopBar order; a separator follows the first <see cref="Planets.CommonCount"/>.</param>
public sealed record TopBarView(string Planet, IReadOnlyList<StockItem> Items, int Capacity, int Present, int Places);

public static class TopBar
{
    // Made by Claude.
    public static TopBarView For(Planet planet, Stocks stocks, Population population)
    {
        int capacity = stocks.Capacity(planet);
        var items = Planets.Of(planet).TopBar
            .Select(kind => new StockItem(kind, stocks.Amount(planet, kind), stocks.Amount(planet, kind) >= capacity))
            .ToList();
        return new(Planets.Of(planet).Caps, items, capacity, population.Present, population.Places);
    }
}

/// <summary>An amount of one resource: a line of a cost, a recovery or a recipe; a small tile and its number.</summary>
public sealed record Quantity(ResourceKind Kind, int Amount);

public static class Costs
{
    /// <summary>Iron then plastic, leaving out what is zero.</summary>
    // Made by Claude.
    public static IReadOnlyList<Quantity> Parts(Cost cost) =>
        new[] { new Quantity(ResourceKind.Fe, cost.Iron), new Quantity(ResourceKind.Pl, cost.Plastic) }
            // Made by Claude.
            .Where(p => p.Amount > 0).ToList();
}

/// <param name="Number">1 to 8: the slot's position, and the N of its build_slot_N action.</param>
/// <param name="Affordable">The planet can pay; if not, the slot shows at 62 % with its cost in alert red.</param>
public sealed record Slot(int Number, BuildingKind Kind, string Name, IReadOnlyList<Quantity> Cost, bool Affordable,
    bool Selected)
{
    /// <summary>The cost written out, as an unaffordable slot shows it: « Fe 60 · Pl 30 ».</summary>
    public string CostText => string.Join(" · ", Cost.Select(p => $"{Resources.Of(p.Kind).Code} {p.Amount}"));
}

public static class Hotbar
{
    // Made by Claude.
    public static IReadOnlyList<Slot> For(Planet planet, Stocks stocks, int selected) =>
        Planets.Of(planet).Slots.Select((kind, i) =>
        {
            var info = Buildings.Of(kind);
            return new Slot(i + 1, kind, info.Name, Costs.Parts(info.Cost), stocks.CanPay(planet, info.Cost), i + 1 == selected);
        }).ToList();
}

/// <param name="Fraction">PV ÷ maximum: how much of the ring is drawn.</param>
/// <param name="Recovery">Half the building's cost: what it leaves on the ground when destroyed.</param>
/// <param name="Destroyed">At 0 PV: the recovery line adds « au sol ».</param>
public sealed record RingView(string Name, string Health, double Fraction, IReadOnlyList<Quantity> Recovery, bool Destroyed);

public static class Rings
{
    // Made by Claude.
    public static RingView For(BuildingAimed target)
    {
        var info = Buildings.Of(target.Kind);
        bool destroyed = target.Hp <= 0;
        double fraction = Math.Clamp((double)target.Hp / target.MaxHp, 0.0, 1.0);
        return new(info.Name.ToUpperInvariant(), destroyed ? "DÉTRUIT" : $"{target.Hp} / {target.MaxHp} PV", fraction,
            Costs.Parts(info.Cost.Half), destroyed);
    }
}

/// <param name="Kind">The small tile before the text; null for none.</param>
public sealed record ToastPart(ResourceKind? Kind, string Text);

/// <param name="Failure">A red square stands in for the tile.</param>
public sealed record Toast(IReadOnlyList<ToastPart> Parts, bool Failure);

public static class Toasts
{
    /// <summary>« +12 Fer · +2 Plastique » for collected materials; null when nothing was gained.</summary>
    // Made by Claude.
    public static Toast? Materials(int iron, int plastic)
    {
        var parts = Costs.Parts(new Cost(iron, plastic))
            .Select(p => new ToastPart(p.Kind, $"+{p.Amount} {Resources.Of(p.Kind).Name}")).ToList();
        return parts.Count == 0 ? null : new Toast(parts, false);
    }

    public static readonly Toast RepairKit = new(new[] { new ToastPart(null, "Bâtiments réparés") }, false);

    public static readonly Toast SaveFailed = new(new[] { new ToastPart(null, "Progression non enregistrée") }, true);
}
