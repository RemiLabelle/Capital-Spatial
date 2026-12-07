#nullable enable
using System;
using System.Collections.Generic;

namespace CapitalSpatial.Hud.Model;

public enum EventKind { Sandstorm, TidalWave, Eruption, Cyclone }

/// <summary>
/// The eruption is Adam's second picture for the event of the sandstorm, the cyclone is Ève's for the tidal wave: they hurt
/// and last the same, so the rules ask the planet's event (Dry) and never the picture.
/// </summary>
public static class EventKinds
{
    /// <summary>Adam's events: the sandstorm and the eruption (20 s active, 5 PV/s to buildings, 3 to colonists).</summary>
    // Made by Claude.
    public static bool Dry(this EventKind kind) => kind is EventKind.Sandstorm or EventKind.Eruption;

    /// <summary>The seconds the active phase lasts.</summary>
    // Made by Claude.
    public static float ActiveSeconds(this EventKind kind) => kind.Dry() ? 20f : 15f;
}

/// <summary>GDD table 6. Ended is no phase: the alert is then gone.</summary>
public enum EventPhase { Warning, Active, Dissipating }

/// <summary>
/// A climate event as the HUD follows it: the phase the simulation last announced, how long that phase lasts, and the
/// time the HUD has counted since. The countdown is the HUD's own; the phases are the simulation's.
/// </summary>
/// <param name="Place">Where it strikes, « près du salar »; may be empty.</param>
public sealed record ClimateAlert(Planet Planet, EventKind Kind, string Place, EventPhase Phase, double PhaseLength,
    double Elapsed)
{
    public int SecondsLeft => (int)Math.Ceiling(Math.Max(0.0, PhaseLength - Elapsed));

    /// <summary>The part of the phase still to come, 1 to 0: the width of the banner's white bar.</summary>
    public double Remaining => PhaseLength <= 0 ? 0.0 : Math.Clamp(1.0 - Elapsed / PhaseLength, 0.0, 1.0);

    /// <summary>Warning or active: the planet's bracket turns red in space.</summary>
    public bool Threatens => Phase != EventPhase.Dissipating;

    public string Name => Kind switch
    {
        EventKind.Sandstorm => "Tempête de sable",
        EventKind.Eruption => "Éruption",
        EventKind.Cyclone => "Cyclone",
        _ => "Raz-de-marée",
    };

    /// <summary>The planet tag's middle line in space: « Tempête de sable · 8 s ».</summary>
    public string SpaceLine => $"{Name} · {SecondsLeft} s";

    // Made by Claude.
    public ClimateAlert Tick(double seconds) => this with { Elapsed = Elapsed + seconds };

    // Made by Claude.
    public ClimateAlert Enter(EventPhase phase, double length) => this with { Phase = phase, PhaseLength = length, Elapsed = 0 };
}

/// <summary>Danger: red fill, for an event where you stand. Notice: glass with a red rule, for the rest.</summary>
public enum BannerStyle { Danger, Notice }

/// <param name="Bar">Width of the white bar, 1 to 0; null when the banner has none.</param>
public sealed record Banner(BannerStyle Style, bool Pulses, string Title, string Line, double? Bar);

public static class Banners
{
    /// <summary>
    /// The AlertBanner for someone on foot on <paramref name="here"/>: the local event if there is one, else the other
    /// planet's, else none. The remote one waits while the local one shows.
    /// </summary>
    // Made by Claude.
    public static Banner? For(Planet here, IReadOnlyDictionary<Planet, ClimateAlert> alerts)
    {
        if (alerts.TryGetValue(here, out var local)) return Local(local);
        return alerts.TryGetValue(Planets.Other(here), out var remote) ? Remote(remote) : null;
    }

    // Made by Claude.
    static Banner Local(ClimateAlert alert)
    {
        var title = alert.Name.ToUpperInvariant();
        return alert.Phase switch
        {
            EventPhase.Warning => new(BannerStyle.Danger, false, title, Impact(alert, alert.Place), alert.Remaining),
            EventPhase.Active => new(BannerStyle.Danger, true, title, Ending(alert), alert.Remaining),
            _ => new(BannerStyle.Notice, false, title, Dissipating, null),
        };
    }

    // Made by Claude.
    static Banner Remote(ClimateAlert alert)
    {
        var title = $"{alert.Name.ToUpperInvariant()} SUR {Planets.Of(alert.Planet).Caps}";
        var line = alert.Phase switch
        {
            EventPhase.Warning => Impact(alert, ""),
            EventPhase.Active => Ending(alert),
            _ => Dissipating,
        };
        return new(BannerStyle.Notice, false, title, line, null);
    }

    const string Dissipating = "se dissipe · kit de réparation au centre de la zone";

    // Made by Claude.
    static string Impact(ClimateAlert alert, string place) =>
        string.IsNullOrEmpty(place) ? $"impact dans {alert.SecondsLeft} s" : $"impact dans {alert.SecondsLeft} s · {place}";

    // Made by Claude.
    static string Ending(ClimateAlert alert) => $"en cours · fin dans {alert.SecondsLeft} s";
}
