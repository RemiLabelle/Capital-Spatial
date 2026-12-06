public class HintTests
{
    // What the GDD's InputMap binds (table 4).
    static Binding? Gdd(string action) => action switch
    {
        Actions.ToggleBuildMode => Binding.Key("Tab"),
        Actions.ToggleDestructionRay => Binding.Mouse(MouseButton.WheelUp),
        Actions.UseTool => Binding.Mouse(MouseButton.Left),
        Actions.CancelAction => Binding.Mouse(MouseButton.Right),
        Actions.RotateBuilding => Binding.Key("R"),
        Actions.Interact => Binding.Key("E"),
        Actions.SkipCinematic => Binding.Key("Enter"),
        _ => null,
    };

    static string Show(IEnumerable<HintPart> parts) =>
        string.Concat(parts.Select(p => p.IsCap ? $"[{p.Text}]" : p.Text));

    [Theory]
    [InlineData("Enter", "Entrée")]
    [InlineData("Escape", "Échap")]
    [InlineData("Space", "Espace")]
    [InlineData("Tab", "Tab")]
    [InlineData("E", "E")]
    public void AKeyCapNamesTheKeyInFrench(string godotName, string label) =>
        Assert.Equal(label, Binding.Key(godotName).Label);

    [Theory]
    [InlineData(MouseButton.Left, "Clic gauche")]
    [InlineData(MouseButton.Right, "Clic droit")]
    [InlineData(MouseButton.Middle, "Clic milieu")]
    [InlineData(MouseButton.WheelUp, "Molette")]
    [InlineData(MouseButton.WheelDown, "Molette")]
    public void AMouseButtonIsNamedInWords(MouseButton button, string label) =>
        Assert.Equal(label, Binding.Mouse(button).Label);

    [Fact]
    public void EachHotbarSlotHasItsAction() => Assert.Equal("build_slot_3", Actions.BuildSlot(3));

    [Fact]
    public void WithNoToolTheTagTeachesBuildingAndTheRay()
    {
        var tag = ToolTags.For(Tool.None)!;
        Assert.Equal(("Aucun", false), (tag.Name, tag.Caution));
        Assert.Equal("[Tab]construire · Molette : rayon de destruction", Show(Hints.Line(tag.Hints, Gdd)));
    }

    [Fact]
    public void TheRayTagIsAmberAndTeachesHoldingTheButton()
    {
        var tag = ToolTags.For(Tool.Ray)!;
        Assert.Equal(("Rayon de destruction", true), (tag.Name, tag.Caution));
        Assert.Equal("Clic gauche maintenu : 10 impulsions/s · Molette : ranger", Show(Hints.Line(tag.Hints, Gdd)));
    }

    [Fact]
    public void TheBuildToolHasNoTagBecauseTheHotbarShows() => Assert.Null(ToolTags.For(Tool.Build));

    [Fact]
    public void TheBuildStripShowsTheRotation() =>
        Assert.Equal("[R]tourner (90°) · Clic gauche : placer · Clic droit : annuler",
            Show(Hints.Line(Hints.BuildStrip(90), Gdd)));

    [Fact]
    public void AnUnboundActionStillShowsItsWords() =>
        Assert.Equal("ouvrir", Show(Hints.Line(new[] { new Hint("unbound", "ouvrir") }, Gdd)));

    [Fact]
    public void ACapIsItsOwnPartAndTextsAroundItMerge()
    {
        var parts = Hints.Line(new[] { new Hint(Actions.CancelAction, "fermer"), new Hint(Actions.Interact, "ouvrir") }, Gdd);
        Assert.Equal(new[] { "Clic droit : fermer · ", "E", "ouvrir" }, parts.Select(p => p.Text));
        Assert.Equal(new[] { false, true, false }, parts.Select(p => p.IsCap));
    }

    [Theory]
    [InlineData(Placement.OffDeposit, "Placement impossible : hors gisement")]
    [InlineData(Placement.Slope, "Placement impossible : terrain en pente")]
    [InlineData(Placement.Overlap, "Placement impossible : chevauchement")]
    [InlineData(Placement.NotEnoughMaterials, "Placement impossible : matériaux insuffisants")]
    [InlineData(Placement.Valid, null)]
    [InlineData(Placement.Hidden, null)]
    public void ARefusedPlacementSaysWhy(Placement placement, string? reason) =>
        Assert.Equal(reason, Placements.Reason(placement));

    [Theory]
    [InlineData(BuildingKind.DeliveryDock, "Configurer le quai de livraison")]
    [InlineData(BuildingKind.Refinery, "Configurer la raffinerie")]
    [InlineData(BuildingKind.ResearchCentre, "Configurer le centre de recherche")]
    [InlineData(BuildingKind.ReceivingDock, null)]
    [InlineData(BuildingKind.House, null)]
    public void OnlyConfigurableBuildingsPrompt(BuildingKind kind, string? words) =>
        Assert.Equal(words, Prompts.For(new BuildingAimed(kind, 100, 100), Tool.None)?.Words);

    [Fact]
    public void TheShipPromptsTakeOffWithInteract()
    {
        var prompt = Prompts.For(new ShipAimed(), Tool.Build)!;
        Assert.Equal((Actions.Interact, "Décoller"), (prompt.Action, prompt.Words));
    }

    [Fact]
    public void NothingAimedOrTheRayOutMeansNoPrompt()
    {
        Assert.Null(Prompts.For(new NothingAimed(), Tool.None));
        Assert.Null(Prompts.For(new ShipAimed(), Tool.Ray));
    }
}
