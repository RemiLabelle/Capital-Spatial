using static CapitalSpatial.Hud.Model.ResourceKind;

public class TabletTests
{
    static readonly Stocks Eve = Stocks.Empty
        .With(Planet.Eve, Fe, 164).With(Planet.Eve, Pe, 58).With(Planet.Eve, Pl, 41).With(Planet.Eve, Gr, 48)
        .With(Planet.Eve, Co, 36).With(Planet.Eve, An, 6).With(Planet.Eve, Ct, 2);

    static string Options(PanelView panel) =>
        string.Join(" | ", panel.Options.Select(o => $"{(o.Pressed ? "*" : "")}{o.Title}: {o.Line}"));

    [Fact]
    public void TheDockPanelOffersWhatThePlanetProducesWithItsStock()
    {
        var panel = Panels.Dock(Planet.Eve, Eve, Co, receiverReady: true);
        Assert.Equal(("Quai de livraison", "Ève → Adam · 20 unités toutes les 60 s", "Ressource envoyée", 2),
            (panel.Title, panel.Subtitle, panel.Section, panel.Columns));
        Assert.Equal("Fer: 164 en stock | Pétrole: 58 en stock | Plastique: 41 en stock | Graphite: 48 en stock | " +
                     "*Cobalt: 36 en stock | Anode: 6 en stock", Options(panel));
        Assert.Equal((int)Co, panel.Options[4].Choice);
        Assert.Equal(Co, panel.Options[4].Tile);
    }

    [Fact]
    public void TheDockPreviewShowsOneShipment()
    {
        var preview = Assert.IsType<DockPreview>(Panels.Dock(Planet.Eve, Eve, Co, true).Preview);
        Assert.Equal(("Ève", Co, "20 par envoi", "Adam", "Un envoi toutes les 60 s ; arrivée 20 s après le départ."),
            (preview.From, preview.Kind, preview.PerShipment, preview.To, preview.Note));
    }

    [Fact]
    public void ADockWithNoChoiceYetHasNoPreview() => Assert.Null(Panels.Dock(Planet.Adam, Eve, null, true).Preview);

    [Fact]
    public void TheDockFooterSaysWhetherTheOtherPlanetCanReceive()
    {
        var ready = Panels.Dock(Planet.Eve, Eve, Co, true);
        Assert.Equal(("Quai de réception sur Adam : en service", false), (ready.Footer, ready.FooterAlert));
        var suspended = Panels.Dock(Planet.Adam, Eve, Li, false);
        Assert.Equal(("Aucun quai de réception sur Ève : envoi suspendu", true), (suspended.Footer, suspended.FooterAlert));
    }

    [Fact]
    public void TheRefineryOffersThePlanetsRecipes()
    {
        Assert.Equal("Plastique: 2 pétrole → 1 plastique · 4 s | Anode: 3 graphite → 1 anode · 6 s | " +
                     "*Batterie Neon: 1 anode + 1 cathode + 2 plastique → 1 batterie · 10 s",
            Options(Panels.Refinery(Planet.Eve, Eve, Recipe.Battery, busy: true)));
        Assert.Equal("Plastique: 2 pétrole → 1 plastique · 4 s | Cathode: 2 lithium + 1 phosphate + 1 cobalt → 1 cathode · 8 s",
            Options(Panels.Refinery(Planet.Adam, Eve, null, busy: false)));
    }

    [Fact]
    public void TheRefinerySaysWhetherItsPostIsTaken()
    {
        Assert.Equal("Raffinerie | 1 poste · occupé | Recette | 1 | Sans intrants, la raffinerie attend | ok",
            Head(Panels.Refinery(Planet.Eve, Eve, null, true)));
        Assert.Equal("1 poste · libre", Panels.Refinery(Planet.Eve, Eve, null, false).Subtitle);
    }

    [Fact]
    public void TheRecipePreviewShowsEachInputsStockOrThatItIsMissing()
    {
        var preview = Assert.IsType<RecipePreview>(
            Panels.Refinery(Planet.Eve, Eve.With(Planet.Eve, Ct, 0), Recipe.Battery, true).Preview);
        Assert.Equal(new[] { "1 An 6 en stock", "1 Ct manque", "2 Pl 41 en stock" },
            preview.Inputs.Select(i => $"{i.Need.Amount} {Resources.Of(i.Need.Kind).Code} {i.Stock}"));
        Assert.Equal(new[] { true, false, true }, preview.Inputs.Select(i => i.Enough));
        Assert.Equal((new Quantity(Bn, 1), "10 s par unité, tant que le poste est occupé."), (preview.Output, preview.Note));
    }

    [Theory]
    [InlineData(1, false)]
    [InlineData(2, true)]
    public void AnInputBelowTheRecipesNeedIsMissing(int plastic, bool enough) =>
        Assert.Equal(enough, Assert.IsType<RecipePreview>(Panels.Refinery(Planet.Eve, Eve.With(Planet.Eve, Pl, plastic),
            Recipe.Battery, true).Preview).Inputs[2].Enough);

    [Fact]
    public void TheResearchPanelOffersTheThreeResearches()
    {
        var panel = Panels.Research(Research.Extraction);
        Assert.Equal("*Extraction +25 %: 1 unité toutes les 4 s au lieu de 5 | PV des colons +25: 50 → 75 PV | " +
                     "PV des bâtiments +25 %: Extracteur : 120 → 150 PV", Options(panel));
        Assert.Equal("Centre de recherche | Une recherche à la fois | Recherche | 1 |  | ok", Head(panel));
        Assert.Null(panel.Preview);
        Assert.All(panel.Options, o => Assert.Null(o.Tile));
    }

    static string Head(PanelView p) =>
        $"{p.Title} | {p.Subtitle} | {p.Section} | {p.Columns} | {p.Footer} | {(p.FooterAlert ? "alert" : "ok")}";

    static string Card(MenuView m) =>
        $"{m.Header} | {m.Heading}{(m.HeadingAlert ? " (alert)" : "")} | {m.Text} | {m.Question ?? "-"} | {m.Footer ?? "-"}";

    static string Buttons(MenuView menu) =>
        string.Join(" | ", menu.Buttons.Select(b => $"{(b.Primary ? "*" : "")}{b.Label}{(b.Enabled ? "" : " (off)")}"));

    [Fact]
    public void TheMainMenuContinuesAReadableSave()
    {
        var menu = Menus.Main(SaveStatus.Readable, confirming: false);
        Assert.Equal("Ordre de mission | Capital Spatial | Bâtissez deux colonies, reliez Ève et Adam, produisez la " +
                     "première batterie Neon. | - | -", Card(menu));
        Assert.Equal("*Continuer | Nouvelle partie | Quitter", Buttons(menu));
    }

    [Fact]
    public void WithNoSaveContinueIsOffAndNewGameLeads() =>
        Assert.Equal("Continuer (off) | *Nouvelle partie | Quitter", Buttons(Menus.Main(SaveStatus.None, false)));

    [Fact]
    public void AnUnreadableSaveIsReported()
    {
        var menu = Menus.Main(SaveStatus.Unreadable, false);
        Assert.Equal(("Continuer (off) | *Nouvelle partie | Quitter", "Sauvegarde illisible"), (Buttons(menu), menu.Footer));
    }

    [Fact]
    public void ConfirmingSwapsTheButtonsForTheQuestion()
    {
        var menu = Menus.Main(SaveStatus.Readable, confirming: true);
        Assert.Equal(("Écraser la sauvegarde ?", "*Confirmer | Annuler"), (menu.Question, Buttons(menu)));
    }

    [Theory]
    [InlineData(SaveStatus.Readable, false, MenuChoice.NewGame, true, null)]
    [InlineData(SaveStatus.None, false, MenuChoice.NewGame, false, MenuChoice.NewGame)]
    [InlineData(SaveStatus.Unreadable, false, MenuChoice.NewGame, false, MenuChoice.NewGame)]
    [InlineData(SaveStatus.Readable, true, MenuChoice.ConfirmNewGame, false, MenuChoice.NewGame)]
    [InlineData(SaveStatus.Readable, true, MenuChoice.CancelNewGame, false, null)]
    [InlineData(SaveStatus.Readable, false, MenuChoice.Continue, false, MenuChoice.Continue)]
    public void ANewGameOverASaveAsksFirst(SaveStatus save, bool confirming, MenuChoice pressed, bool nowConfirming,
        MenuChoice? chosen) =>
        Assert.Equal((nowConfirming, chosen), Menus.Press(save, confirming, pressed));

    [Fact]
    public void PauseResumesFirst()
    {
        var menu = Menus.Pause();
        Assert.Equal("Mission suspendue | Pause | La simulation des deux planètes est en pause. | - | -", Card(menu));
        Assert.Equal("*Reprendre | Sauvegarder et retourner au menu | Quitter le jeu", Buttons(menu));
    }

    [Fact]
    public void VictoryReportsTimePopulationAndBuildings()
    {
        var menu = Menus.Victory(new MissionReport(28 * 60 + 14, 23, 31));
        Assert.Equal("Rapport de mission | Mission accomplie | La première batterie Neon sort de la raffinerie d'Ève. | - | -",
            Card(menu));
        Assert.Equal(new[] { "Temps de jeu 28:14", "Population 23", "Bâtiments 31" },
            menu.Stats.Select(s => $"{s.Label} {s.Value}"));
        Assert.Equal("*Continuer à bâtir", Buttons(menu));
    }

    [Theory]
    [InlineData(0, "00:00")]
    [InlineData(59, "00:59")]
    [InlineData(75 * 60 + 3, "75:03")]
    public void PlayTimeReadsMinutesAndSeconds(int seconds, string text) => Assert.Equal(text, PlayTime.Format(seconds));

    [Fact]
    public void DefeatNamesTheLostColonyInRed()
    {
        var menu = Menus.Defeat(Planet.Adam);
        Assert.Equal(("Avis de rappel", "Colonie perdue", true), (menu.Header, menu.Heading, menu.HeadingAlert));
        Assert.StartsWith("Tous les colons d'Adam sont morts.", menu.Text);
        Assert.Equal("*Recommencer à zéro | Menu principal", Buttons(menu));
    }
}
