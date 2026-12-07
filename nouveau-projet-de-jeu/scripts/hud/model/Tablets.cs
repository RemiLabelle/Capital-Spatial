#nullable enable
using System.Collections.Generic;
using System.Linq;
using ResearchKind = CapitalSpatial.Hud.Model.Research;

namespace CapitalSpatial.Hud.Model;

// The Tablette: config panels (dock, refinery, research centre), menus and endings. One click picks an option and
// applies it at once; the HUD sends the choice back to the simulation and changes nothing itself.

public enum Recipe { Plastic, Anode, Cathode, Battery }

public sealed record RecipeInfo(IReadOnlyList<Quantity> Inputs, Quantity Output, int Seconds)
{
    /// <summary>« 2 pétrole → 1 plastique · 4 s ».</summary>
    public string Line =>
        $"{string.Join(" + ", Inputs.Select(Words))} → {Words(Output)} · {Seconds} s";

    // Made by Claude.
    static string Words(Quantity q) => $"{q.Amount} {Resources.Of(q.Kind).Word}";
}

public static class Recipes
{
    // Made by Claude.
    static Quantity Q(int amount, ResourceKind kind) => new(kind, amount);

    static readonly Dictionary<Recipe, RecipeInfo> All = new()
    {
        [Recipe.Plastic] = new(new[] { Q(2, ResourceKind.Pe) }, Q(1, ResourceKind.Pl), 4),
        [Recipe.Anode] = new(new[] { Q(3, ResourceKind.Gr) }, Q(1, ResourceKind.An), 6),
        [Recipe.Cathode] = new(new[] { Q(2, ResourceKind.Li), Q(1, ResourceKind.Ph), Q(1, ResourceKind.Co) },
            Q(1, ResourceKind.Ct), 8),
        [Recipe.Battery] = new(new[] { Q(1, ResourceKind.An), Q(1, ResourceKind.Ct), Q(2, ResourceKind.Pl) },
            Q(1, ResourceKind.Bn), 10),
    };

    // Made by Claude.
    public static RecipeInfo Of(Recipe recipe) => All[recipe];

    /// <summary>What a refinery on the planet can run (GDD table 8).</summary>
    // Made by Claude.
    public static IReadOnlyList<Recipe> On(Planet planet) => planet == Planet.Eve
        ? new[] { Recipe.Plastic, Recipe.Anode, Recipe.Battery }
        : new[] { Recipe.Plastic, Recipe.Cathode };
}

public enum Research { Extraction, ColonistHp, BuildingHp }

/// <param name="Choice">The option's value, sent back when it is clicked: a ResourceKind, Recipe or Research.</param>
/// <param name="Tile">The resource tile at its left; null for none.</param>
public sealed record PanelOption(int Choice, string Title, string Line, ResourceKind? Tile, bool Pressed);

public abstract record Preview;

/// <summary>« Ève [Co] 20 par envoi → Adam ».</summary>
public sealed record DockPreview(string From, ResourceKind Kind, string PerShipment, string To, string Note) : Preview;

/// <param name="Stock">« 6 en stock », or « manque » when the planet has less than the recipe needs.</param>
public sealed record PreviewInput(Quantity Need, string Stock, bool Enough);

public sealed record RecipePreview(IReadOnlyList<PreviewInput> Inputs, Quantity Output, string Note) : Preview;

/// <param name="Footer">The footer before « Clic droit : fermer »; may be empty.</param>
/// <param name="FooterAlert">The footer reads in alert ink.</param>
public sealed record PanelView(string Title, string Subtitle, string Section, int Columns,
    IReadOnlyList<PanelOption> Options, Preview? Preview, string Footer, bool FooterAlert);

public static class Panels
{
    // GDD table 9: a delivery dock sends at most 20 units every 60 s; they arrive 20 s after leaving.
    public const int UnitsPerShipment = 20;
    public const int SecondsBetweenShipments = 60;
    public const int SecondsInTransit = 20;

    // Made by Claude.
    public static PanelView Dock(Planet planet, Stocks stocks, ResourceKind? chosen, bool receiverReady)
    {
        string from = Planets.Of(planet).Name, to = Planets.Of(Planets.Other(planet)).Name;
        var options = Planets.Of(planet).Sendable.Select(kind => new PanelOption((int)kind, Resources.Of(kind).Name,
            $"{stocks.Amount(planet, kind)} en stock", kind, kind == chosen)).ToList();
        Preview? preview = chosen is { } kind
            ? new DockPreview(from, kind, $"{UnitsPerShipment} par envoi", to,
                $"Un envoi toutes les {SecondsBetweenShipments} s ; arrivée {SecondsInTransit} s après le départ.")
            : null;
        string footer = receiverReady
            ? $"Quai de réception sur {to} : en service"
            : $"Aucun quai de réception sur {to} : envoi suspendu";
        return new("Quai de livraison", $"{from} → {to} · {UnitsPerShipment} unités toutes les {SecondsBetweenShipments} s",
            "Ressource envoyée", 2, options, preview, footer, !receiverReady);
    }

    // Made by Claude.
    public static PanelView Refinery(Planet planet, Stocks stocks, Recipe? chosen, bool busy)
    {
        var options = Recipes.On(planet).Select(recipe =>
        {
            var info = Recipes.Of(recipe);
            return new PanelOption((int)recipe, Resources.Of(info.Output.Kind).Name, info.Line, info.Output.Kind,
                recipe == chosen);
        }).ToList();
        Preview? preview = chosen is { } r ? RecipePreviewOf(planet, stocks, Recipes.Of(r)) : null;
        return new("Raffinerie", busy ? "1 poste · occupé" : "1 poste · libre", "Recette", 1, options, preview,
            "Sans intrants, la raffinerie attend", false);
    }

    // Made by Claude.
    static RecipePreview RecipePreviewOf(Planet planet, Stocks stocks, RecipeInfo info)
    {
        var inputs = info.Inputs.Select(need =>
        {
            int stock = stocks.Amount(planet, need.Kind);
            bool enough = stock >= need.Amount;
            return new PreviewInput(need, enough ? $"{stock} en stock" : "manque", enough);
        }).ToList();
        return new(inputs, info.Output, $"{info.Seconds} s par unité, tant que le poste est occupé.");
    }

    // Made by Claude.
    static readonly (ResearchKind Research, string Title, string Line)[] Researches =
    {
        (ResearchKind.Extraction, "Extraction +25 %", "1 unité toutes les 4 s au lieu de 5"),
        (ResearchKind.ColonistHp, "PV des colons +25", "50 → 75 PV"),
        (ResearchKind.BuildingHp, "PV des bâtiments +25 %", "Extracteur : 120 → 150 PV"),
    };

    // Made by Claude.
    public static PanelView Research(ResearchKind? chosen) =>
        new("Centre de recherche", "Une recherche à la fois", "Recherche", 1,
            Researches.Select(r => new PanelOption((int)r.Research, r.Title, r.Line, null, r.Research == chosen)).ToList(),
            null, "", false);
}

public enum SaveStatus { None, Readable, Unreadable }

/// <summary>A button on a menu or ending. ConfirmNewGame and CancelNewGame stay inside the main menu.</summary>
public enum MenuChoice
{
    Continue, NewGame, Quit, Resume, SaveAndMenu, QuitGame, KeepBuilding, Restart, MainMenu, ConfirmNewGame, CancelNewGame,
}

/// <param name="Primary">The dark button: the first one enabled.</param>
public sealed record MenuButton(MenuChoice Choice, string Label, bool Enabled, bool Primary);

public sealed record MenuStat(string Label, string Value);

/// <param name="Header">The tablet's title beside the NEON block; « Neon Énergie » sits under it.</param>
/// <param name="Question">Replaces nothing; shows above the buttons while a new game waits for confirmation.</param>
public sealed record MenuView(string Header, string Heading, string Text, bool HeadingAlert, string? Question,
    IReadOnlyList<MenuStat> Stats, IReadOnlyList<MenuButton> Buttons, string? Footer);

/// <summary>What the victory screen reports (GDD 2): play time, population, building count.</summary>
public sealed record MissionReport(int PlaySeconds, int Population, int Buildings);

public static class PlayTime
{
    // Made by Claude.
    public static string Format(int seconds) => $"{seconds / 60:00}:{seconds % 60:00}";
}

public static class Menus
{
    public const string Company = "Neon Énergie";

    // Made by Claude.
    public static MenuView Main(SaveStatus save, bool confirming)
    {
        var buttons = confirming
            ? Buttons((MenuChoice.ConfirmNewGame, "Confirmer", true), (MenuChoice.CancelNewGame, "Annuler", true))
            : Buttons((MenuChoice.Continue, "Continuer", save == SaveStatus.Readable), (MenuChoice.NewGame, "Nouvelle partie", true),
                (MenuChoice.Quit, "Quitter", true));
        return new("Ordre de mission", "Capital Spatial",
            "Bâtissez deux colonies, reliez Ève et Adam, produisez la première batterie Neon.", false,
            confirming ? "Écraser la sauvegarde ?" : null, new MenuStat[0], buttons,
            save == SaveStatus.Unreadable ? "Sauvegarde illisible" : null);
    }

    /// <summary>
    /// What pressing a main-menu button does: whether the menu now asks for confirmation, and the choice to send to the
    /// game, if any. A new game over a save, readable or not, asks first (GDD 5.5).
    /// </summary>
    // Made by Claude.
    public static (bool Confirming, MenuChoice? Chosen) Press(SaveStatus save, bool confirming, MenuChoice pressed) =>
        pressed switch
        {
            MenuChoice.NewGame when save != SaveStatus.None => (true, null),
            MenuChoice.ConfirmNewGame => (false, MenuChoice.NewGame),
            MenuChoice.CancelNewGame => (false, null),
            _ => (confirming, pressed),
        };

    // Made by Claude.
    public static MenuView Pause() =>
        new("Mission suspendue", "Pause", "La simulation des deux planètes est en pause.", false, null, new MenuStat[0],
            Buttons((MenuChoice.Resume, "Reprendre", true), (MenuChoice.SaveAndMenu, "Sauvegarder et retourner au menu", true),
                (MenuChoice.QuitGame, "Quitter le jeu", true)), null);

    // Made by Claude.
    public static MenuView Victory(MissionReport report) =>
        new("Rapport de mission", "Mission accomplie", "La première batterie Neon sort de la raffinerie d'Ève.", false,
            null,
            new[]
            {
                new MenuStat("Temps de jeu", PlayTime.Format(report.PlaySeconds)),
                new MenuStat("Population", report.Population.ToString()),
                new MenuStat("Bâtiments", report.Buildings.ToString()),
            },
            // Made by Claude.
            Buttons((MenuChoice.KeepBuilding, "Continuer à bâtir", true)), null);

    // Made by Claude.
    public static MenuView Defeat(Planet planet) =>
        new("Avis de rappel", "Colonie perdue",
            $"Tous les colons {Planets.Of(planet).OfName} sont morts. Neon juge la mission impossible et rappelle son représentant.",
            true, null, new MenuStat[0],
            Buttons((MenuChoice.Restart, "Recommencer à zéro", true), (MenuChoice.MainMenu, "Menu principal", true)), null);

    // Made by Claude.
    static IReadOnlyList<MenuButton> Buttons(params (MenuChoice Choice, string Label, bool Enabled)[] buttons)
    {
        int primary = System.Array.FindIndex(buttons, b => b.Enabled);
        return buttons.Select((b, i) => new MenuButton(b.Choice, b.Label, b.Enabled, i == primary)).ToList();
    }
}
