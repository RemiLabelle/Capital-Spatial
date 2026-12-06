using static CapitalSpatial.Hud.Model.ResourceKind;

public class CatalogTests
{
    [Fact]
    public void EveTopBarShowsTheCommonThreeThenItsOwn() =>
        Assert.Equal(new[] { Fe, Pe, Pl, Gr, Co, An, Ct, Bn }, Planets.Of(Planet.Eve).TopBar);

    [Fact]
    public void AdamTopBarShowsTheCommonThreeThenItsOwn() =>
        Assert.Equal(new[] { Fe, Pe, Pl, Li, Ph, Co, Ct }, Planets.Of(Planet.Adam).TopBar);

    [Fact]
    public void ADockSendsWhatItsPlanetProducesButNeverTheBattery()
    {
        Assert.Equal(new[] { Fe, Pe, Pl, Gr, Co, An }, Planets.Of(Planet.Eve).Sendable);
        Assert.Equal(new[] { Fe, Pe, Pl, Ph, Li, Ct }, Planets.Of(Planet.Adam).Sendable);
    }

    [Theory]
    [InlineData(Planet.Eve, "Ève", "ÈVE", "d'Ève")]
    [InlineData(Planet.Adam, "Adam", "ADAM", "d'Adam")]
    public void APlanetHasItsFrenchNames(Planet planet, string name, string caps, string of)
    {
        var info = Planets.Of(planet);
        Assert.Equal((name, caps, of), (info.Name, info.Caps, info.OfName));
    }

    [Fact]
    public void EachPlanetKnowsTheOther()
    {
        Assert.Equal(Planet.Adam, Planets.Other(Planet.Eve));
        Assert.Equal(Planet.Eve, Planets.Other(Planet.Adam));
    }

    [Theory]
    [InlineData(Fe, "Fe", "Fer", "fer", "#A9B8C8", false)]
    [InlineData(Pe, "Pé", "Pétrole", "pétrole", "#7A5FD0", true)]
    [InlineData(Pl, "Pl", "Plastique", "plastique", "#FF9ECB", false)]
    [InlineData(Gr, "Gr", "Graphite", "graphite", "#55616F", true)]
    [InlineData(Co, "Co", "Cobalt", "cobalt", "#2A62E0", true)]
    [InlineData(Ph, "Ph", "Phosphate", "phosphate", "#9AD15A", false)]
    [InlineData(Li, "Li", "Lithium", "lithium", "#F1EDE2", false)]
    [InlineData(An, "An", "Anode", "anode", "#FFA94D", false)]
    [InlineData(Ct, "Ct", "Cathode", "cathode", "#3FD6A6", false)]
    [InlineData(Bn, "Bn", "Batterie Neon", "batterie", "#19E3FF", false)]
    public void AResourceKeepsOneCodeNameAndColour(ResourceKind kind, string code, string name, string word,
        string colour, bool whiteText)
    {
        var info = Resources.Of(kind);
        Assert.Equal((code, name, word, colour, whiteText), (info.Code, info.Name, info.Word, info.Colour, info.WhiteText));
    }

    [Fact]
    public void EvesSlotSevenIsThePortAndAdamsTheHangar()
    {
        Assert.Equal(BuildingKind.Port, Planets.Of(Planet.Eve).Slots[6]);
        Assert.Equal(BuildingKind.Hangar, Planets.Of(Planet.Adam).Slots[6]);
        Assert.Equal(8, Planets.Of(Planet.Adam).Slots.Count);
    }

    [Theory]
    [InlineData(BuildingKind.House, "Maison", 20, 10, 150)]
    [InlineData(BuildingKind.Storage, "Réserve", 30, 0, 200)]
    [InlineData(BuildingKind.Extractor, "Extracteur", 25, 5, 120)]
    [InlineData(BuildingKind.Refinery, "Raffinerie", 40, 15, 200)]
    [InlineData(BuildingKind.DeliveryDock, "Quai de livraison", 60, 30, 250)]
    [InlineData(BuildingKind.ReceivingDock, "Quai de réception", 60, 30, 250)]
    [InlineData(BuildingKind.Port, "Port", 40, 20, 200)]
    [InlineData(BuildingKind.Hangar, "Hangar", 50, 25, 200)]
    [InlineData(BuildingKind.ResearchCentre, "Centre de recherche", 80, 40, 250)]
    public void ABuildingHasTheGddCostAndHitPoints(BuildingKind kind, string name, int iron, int plastic, int hp)
    {
        var info = Buildings.Of(kind);
        Assert.Equal((name, iron, plastic, hp), (info.Name, info.Cost.Iron, info.Cost.Plastic, info.MaxHp));
    }
}
