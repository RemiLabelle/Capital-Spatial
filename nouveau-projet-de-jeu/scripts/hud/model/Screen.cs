#nullable enable
using System;

namespace CapitalSpatial.Hud.Model;

/// <summary>GameManager's states (GDD table 12).</summary>
public enum GameState { Menu, Cinematic, Space, Planet, Paused, Victory, Defeat }

/// <summary>What the game shows underneath any tablet.</summary>
public enum Stage { Menu, Cinematic, Space, Planet }

/// <summary>A tablet over the stage, if any.</summary>
public enum Overlay { None, Panel, Pause, Victory, Defeat }

public enum TabletKind { None, MainMenu, Panel, Pause, Victory, Defeat }

/// <summary>The HUD's layers. Colony is the TopBar, ObjectiveCard, crosshair, toasts, prompt and alert banner.</summary>
[Flags]
public enum Layer
{
    None = 0,
    Space = 1,
    Colony = 2,
    ToolTag = 4,
    Build = 8, // hotbar, its hint strip, the reason label
    Ring = 16, // the destruction ray's target ring and amber crosshair
    Dim = 32,
    WarmDim = 64, // the dim is the warmer one of a defeat
    Tablet = 128,
    TopBarAboveDim = 256, // a panel leaves the stocks readable
    CinematicBars = 512,
    Toasts = 1024, // everywhere but the cinematic: a failed save must show wherever it happens
}

/// <summary>Which HUD shows when (design handoff 2), from the game state, the tool held, an open panel and the warp.</summary>
public sealed record Screen(Stage Stage, Overlay Overlay, Tool Tool, bool Warping)
{
    public static readonly Screen Start = new(Stage.Menu, Overlay.None, Tool.None, false);

    /// <summary>Pause and the endings cover the stage; the other states replace it and close any tablet.</summary>
    // Made by Claude.
    public Screen After(GameState state) => state switch
    {
        GameState.Paused => this with { Overlay = Overlay.Pause },
        GameState.Victory => this with { Overlay = Overlay.Victory },
        GameState.Defeat => this with { Overlay = Overlay.Defeat },
        _ => this with { Stage = (Stage)state, Overlay = Overlay.None },
    };

    // Made by Claude.
    public Screen WithPanel(bool open) => this with { Overlay = open ? Overlay.Panel : Overlay.None };

    public TabletKind Tablet => Overlay switch
    {
        Overlay.None => Stage == Stage.Menu ? TabletKind.MainMenu : TabletKind.None,
        _ => (TabletKind)((int)Overlay + 1),
    };

    public Layer Layers => Warping ? Layer.None : StageLayers | OverlayLayers;

    Layer StageLayers => Stage switch
    {
        Stage.Space => Layer.Space | Layer.Toasts,
        Stage.Cinematic => Layer.CinematicBars,
        Stage.Planet => Layer.Colony | ToolLayers | Layer.Toasts,
        _ => Layer.Toasts,
    };

    Layer ToolLayers => Tool switch
    {
        Tool.Build => Layer.Build,
        Tool.Ray => Layer.ToolTag | Layer.Ring,
        _ => Layer.ToolTag,
    };

    Layer OverlayLayers => Tablet switch
    {
        TabletKind.None => Layer.None,
        TabletKind.Panel => Layer.Dim | Layer.Tablet | Layer.TopBarAboveDim,
        TabletKind.Defeat => Layer.Dim | Layer.Tablet | Layer.WarmDim,
        _ => Layer.Dim | Layer.Tablet,
    };
}

/// <summary>
/// The HUD is laid out in a 1280 x 720 reference frame (every measurement of the design). It is scaled to fit the
/// window and grows in the direction the window is longer, as the project's « expand » aspect does.
/// </summary>
public readonly record struct Frame(float Scale, float Width, float Height)
{
    public const float ReferenceWidth = 1280f, ReferenceHeight = 720f;

    // Made by Claude.
    public static Frame Fit(float width, float height)
    {
        float scale = Math.Min(width / ReferenceWidth, height / ReferenceHeight);
        return new(scale, width / scale, height / scale);
    }
}

/// <summary>
/// While a tablet shows the mouse is free (design handoff 2, « Input and focus »); when it goes, the mouse goes back to
/// the mode it had. Generic over the engine's mouse-mode enum so the rule stays free of Godot.
/// </summary>
public static class TabletMouse
{
    /// <returns>The mode to set now, if any, and the mode to remember for later.</returns>
    public static (T? Set, T? Remembered) Step<T>(bool tablet, T? remembered, T current, T free) where T : struct =>
        tablet
            ? remembered is null ? (free, current) : (null, remembered)
            : (remembered, null);
}
