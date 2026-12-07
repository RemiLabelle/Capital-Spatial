namespace ColonyModel.Tests;

public class ColonyRulesTests
{
    static ColonySimulation Started()
    {
        var sim = new ColonySimulation(7);
        sim.Eve.SetDeposits(new[] { new DepositSpot(20, 0, ResourceKind.Fe), new DepositSpot(-20, 0, ResourceKind.Pe) });
        sim.Found(Planet.Eve, 0, 0);
        return sim;
    }

    [Fact]
    public void EveStartsWithTheGddStockHouseAndFourColonists()
    {
        var eve = Started().Eve;
        Assert.Equal((120, 40, 20), (eve.Amount(ResourceKind.Fe), eve.Amount(ResourceKind.Pl), eve.Amount(ResourceKind.Pe)));
        Assert.Equal(4, eve.Population);
        Assert.Equal(4, eve.Places);
    }

    [Fact]
    public void AdamIsLockedUntilEveHasADeliveryDock()
    {
        var sim = Started();
        Assert.True(sim.IsLocked(Planet.Adam));
        Assert.NotNull(sim.Eve.Place(BuildingKind.DeliveryDock, 0, 30, 0));
        Assert.False(sim.IsLocked(Planet.Adam));
    }

    [Fact]
    public void AnExtractorNeedsADepositAndPaysItsCost()
    {
        var eve = Started().Eve;
        Assert.Equal(Placement.OffDeposit, eve.Check(BuildingKind.Extractor, 0, 40).Result);
        var extractor = eve.Place(BuildingKind.Extractor, 20, 1, 0);
        Assert.NotNull(extractor);
        Assert.Equal(ResourceKind.Fe, extractor!.Deposit);
        Assert.Equal(95, eve.Amount(ResourceKind.Fe));
    }

    [Fact]
    public void AnInvalidPlacementSpendsNothing()
    {
        var eve = Started().Eve;
        Assert.Null(eve.Place(BuildingKind.Extractor, 0, 40, 0));
        Assert.Equal(120, eve.Amount(ResourceKind.Fe));
        Assert.Equal(Placement.Overlap, eve.Check(BuildingKind.House, 1, 1).Result);
    }

    [Fact]
    public void WorkersFillTheStockOneUnitPerFiveSecondsEach()
    {
        var sim = Started();
        sim.Eve.Place(BuildingKind.Extractor, -20, 1, 0);
        for (int i = 0; i < 60 * 30; i++) sim.Tick(1f / 60f);
        Assert.InRange(sim.Eve.Amount(ResourceKind.Pe), 20 + 8, 20 + 12); // 2 workers for about 30 s minus the walk
    }

    [Fact]
    public void ADestroyedBuildingLeavesHalfItsCostAndIsNotHitTwice()
    {
        var eve = Started().Eve;
        int iron = 0, plastic = 0, calls = 0;
        eve.MaterialsDropped += (_, _, i, p) => { iron += i; plastic += p; calls++; };
        var extractor = eve.Place(BuildingKind.Extractor, 20, 1, 0)!;
        for (int i = 0; i < 24; i++) eve.DamageBuilding(extractor.Id, 5f);
        eve.DamageBuilding(extractor.Id, 5f);
        Assert.Equal((12, 2, 1), (iron, plastic, calls));
        Assert.Null(eve.BuildingById(extractor.Id));
    }

    [Fact]
    public void ARepairKitHealsFiftyWithinTenMetres()
    {
        var eve = Started().Eve;
        var extractor = eve.Place(BuildingKind.Extractor, 20, 1, 0)!;
        eve.DamageBuilding(extractor.Id, 100f);
        eve.UseRepairKit(25, 1);
        Assert.Equal(70, extractor.Hp);
    }

    [Fact]
    public void ColonyWithNoColonistsLeftIsTheDefeat()
    {
        var sim = Started();
        PlanetColony? lost = null;
        sim.ColonyLost += p => lost = sim.Of(p);
        foreach (var house in sim.Eve.Buildings.Where(b => b.Kind == BuildingKind.House).ToList())
            for (int i = 0; i < 40; i++) sim.Eve.DamageBuilding(house.Id, 100f);
        foreach (var colonist in sim.Eve.Colonists.ToList()) colonist.Hp = 0;
        sim.Tick(0.1f);
        Assert.True(sim.Lost);
        Assert.Same(sim.Eve, lost);
    }
}
