public class BoundaryTests
{
    [Fact]
    public void AnAimParsesIntoWhatWasHit()
    {
        Assert.IsType<NothingAimed>(Aims.Parse(AimKind.Nothing, BuildingKind.House, 0, 0));
        Assert.IsType<ShipAimed>(Aims.Parse(AimKind.Ship, BuildingKind.House, 0, 0));
        Assert.Equal(new BuildingAimed(BuildingKind.Extractor, 85, 120), Aims.Parse(AimKind.Building, BuildingKind.Extractor, 85, 120));
    }

    [Fact]
    public void ABuildingWithNoMaximumIsGivenOne() =>
        Assert.Equal(new BuildingAimed(BuildingKind.House, 0, 1), Aims.Parse(AimKind.Building, BuildingKind.House, 0, 0));

    [Theory]
    [InlineData(-1, null)]
    [InlineData(0, ResourceKind.Fe)]
    [InlineData(4, ResourceKind.Co)]
    public void MinusOneMeansNothingChosenYet(int raw, ResourceKind? chosen) =>
        Assert.Equal(chosen, Choices.Optional<ResourceKind>(raw));
}
