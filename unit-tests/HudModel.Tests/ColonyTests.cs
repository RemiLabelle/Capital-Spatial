using static CapitalSpatial.Hud.Model.ResourceKind;

public class ColonyTests
{
    static readonly Stocks EveStocks = Stocks.Empty
        .With(Planet.Eve, Fe, 164).With(Planet.Eve, Pe, 58).With(Planet.Eve, Pl, 41).With(Planet.Eve, Gr, 48)
        .With(Planet.Eve, Co, 36).With(Planet.Eve, An, 6).With(Planet.Eve, Ct, 2).WithCapacity(Planet.Eve, 200);

    [Fact]
    public void StocksStartEmptyWithTheBaseCapacity()
    {
        Assert.Equal(0, Stocks.Empty.Amount(Planet.Adam, Li));
        Assert.Equal(100, Stocks.Empty.Capacity(Planet.Adam));
    }

    [Fact]
    public void EachPlanetKeepsItsOwnStock()
    {
        var stocks = Stocks.Empty.With(Planet.Eve, Fe, 10).With(Planet.Adam, Fe, 3);
        Assert.Equal((10, 3), (stocks.Amount(Planet.Eve, Fe), stocks.Amount(Planet.Adam, Fe)));
    }

    [Fact]
    public void TheTopBarListsThePlanetsStocksInOrder()
    {
        var bar = TopBar.For(Planet.Eve, EveStocks, new Population(12, 16));
        Assert.Equal("ÈVE Fe164 Pé58 Pl41 Gr48 Co36 An6 Ct2 Bn0 200 12/16",
            $"{bar.Planet} {string.Join(" ", bar.Items.Select(i => Resources.Of(i.Kind).Code + i.Amount))} " +
            $"{bar.Capacity} {bar.Present}/{bar.Places}");
    }

    [Fact]
    public void AStockAtCapacityIsFull()
    {
        var stocks = Stocks.Empty.With(Planet.Adam, Li, 100).With(Planet.Adam, Ph, 99);
        var bar = TopBar.For(Planet.Adam, stocks, new Population(5, 8));
        Assert.Equal(new[] { Li }, bar.Items.Where(i => i.Full).Select(i => i.Kind));
    }

    [Fact]
    public void TheHotbarOffersThePlanetsEightBuildingsWithTheirCosts()
    {
        var slots = Hotbar.For(Planet.Adam, EveStocks, 3);
        Assert.Equal(Enumerable.Range(1, 8), slots.Select(s => s.Number));
        Assert.Equal("Hangar", slots[6].Name);
        Assert.Equal(new[] { new Quantity(Fe, 20), new Quantity(Pl, 10) }, slots[0].Cost);
        Assert.Equal(new[] { new Quantity(Fe, 30) }, slots[1].Cost);
    }

    [Fact]
    public void OnlyTheChosenSlotIsSelected() =>
        Assert.Equal(new[] { 3 }, Hotbar.For(Planet.Eve, EveStocks, 3).Where(s => s.Selected).Select(s => s.Number));

    [Fact]
    public void ASlotIsAffordableWhenThePlanetHasTheIronAndThePlastic()
    {
        var stocks = Stocks.Empty.With(Planet.Adam, Fe, 50).With(Planet.Adam, Pl, 25);
        var slots = Hotbar.For(Planet.Adam, stocks, 1);
        Assert.Equal(new[] { true, true, true, true, false, false, true, false }, slots.Select(s => s.Affordable));
    }

    [Fact]
    public void IronAloneDoesNotPayForABuildingThatNeedsPlastic() =>
        Assert.False(Hotbar.For(Planet.Eve, Stocks.Empty.With(Planet.Eve, Fe, 500).With(Planet.Eve, Pl, 9), 1)[0].Affordable);

    [Fact]
    public void AnUnaffordableCostReadsAsText() =>
        Assert.Equal("Fe 60 · Pl 30", Hotbar.For(Planet.Adam, Stocks.Empty, 1)[4].CostText);

    [Fact]
    public void TheTargetRingShowsHealthAndHalfTheCostToRecover()
    {
        var ring = Rings.For(new BuildingAimed(BuildingKind.Extractor, 85, 120));
        Assert.Equal(("EXTRACTEUR", "85 / 120 PV", false), (ring.Name, ring.Health, ring.Destroyed));
        Assert.Equal(85.0 / 120, ring.Fraction, 3);
        Assert.Equal(new[] { new Quantity(Fe, 12), new Quantity(Pl, 2) }, ring.Recovery);
    }

    [Fact]
    public void ADestroyedTargetReadsDestroyedWithAnEmptyRing()
    {
        var ring = Rings.For(new BuildingAimed(BuildingKind.Storage, 0, 200));
        Assert.Equal(("RÉSERVE", "DÉTRUIT", true, 0.0), (ring.Name, ring.Health, ring.Destroyed, ring.Fraction));
        Assert.Equal(new[] { new Quantity(Fe, 15) }, ring.Recovery);
    }

    [Fact]
    public void TheRingNeverOverfills() =>
        Assert.Equal(1.0, Rings.For(new BuildingAimed(BuildingKind.House, 200, 150)).Fraction, 3);

    [Fact]
    public void APickupToastNamesWhatWasGained()
    {
        var toast = Toasts.Materials(12, 2)!;
        Assert.False(toast.Failure);
        Assert.Equal(new[] { new ToastPart(Fe, "+12 Fer"), new ToastPart(Pl, "+2 Plastique") }, toast.Parts);
        Assert.Equal(new[] { new ToastPart(Pl, "+4 Plastique") }, Toasts.Materials(0, 4)!.Parts);
        Assert.Null(Toasts.Materials(0, 0));
    }

    [Fact]
    public void TheRepairAndSaveToastsAreWords()
    {
        Assert.Equal(new[] { new ToastPart(null, "Bâtiments réparés") }, Toasts.RepairKit.Parts);
        Assert.Equal((true, "Progression non enregistrée"), (Toasts.SaveFailed.Failure, Toasts.SaveFailed.Parts[0].Text));
        Assert.False(Toasts.RepairKit.Failure);
    }
}
