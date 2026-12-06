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

    // The Blender palette's resource colours (settlement_kit/palette.py, RESOURCE_COLOURS), as the user decided.
    [Theory]
    [InlineData(Fe, "Fe", "Fer", "fer", "#8C807A", false, false)]
    [InlineData(Pe, "Pé", "Pétrole", "pétrole", "#0F0F12", true, true)]
    [InlineData(Pl, "Pl", "Plastique", "plastique", "#FAC72E", false, false)]
    [InlineData(Gr, "Gr", "Graphite", "graphite", "#33363B", true, true)]
    [InlineData(Co, "Co", "Cobalt", "cobalt", "#295CDB", true, false)]
    [InlineData(Ph, "Ph", "Phosphate", "phosphate", "#85C76B", false, false)]
    [InlineData(Li, "Li", "Lithium", "lithium", "#DB85BD", false, false)]
    [InlineData(An, "An", "Anode", "anode", "#D17A47", false, false)]
    [InlineData(Ct, "Ct", "Cathode", "cathode", "#8561D9", true, false)]
    [InlineData(Bn, "Bn", "Batterie Neon", "batterie", "#2EDBFF", false, false)]
    public void AResourceKeepsOneCodeNameAndColour(ResourceKind kind, string code, string name, string word,
        string colour, bool whiteText, bool edged)
    {
        var info = Resources.Of(kind);
        Assert.Equal((code, name, word, colour, whiteText, edged),
            (info.Code, info.Name, info.Word, info.Colour, info.WhiteText, info.Edged));
    }

    const string Ink = "#0D1B24", White = "#FFFFFF", Glass = "#0A1016"; // glass: rgba(7, 13, 19, .86) over a dark world

    [Fact]
    public void EveryTileCodeReadsInTheBetterOfInkAndWhite() =>
        Assert.All(Enum.GetValues<ResourceKind>().Select(Resources.Of), info =>
        {
            double white = Contrast(info.Colour, White), ink = Contrast(info.Colour, Ink);
            Assert.Equal(white > ink, info.WhiteText);
            Assert.True(Math.Max(white, ink) >= 3, $"{info.Code} reads at {Math.Max(white, ink):0.0}:1");
        });

    [Fact]
    public void ATileThatWouldVanishOnTheGlassHasAnEdge() =>
        Assert.All(Enum.GetValues<ResourceKind>().Select(Resources.Of), info =>
            Assert.Equal(Contrast(info.Colour, Glass) < 3, info.Edged)); // 3:1, what a UI component needs

    [Fact]
    public void TheColoursAreTheBlenderPalettes()
    {
        var palette = File.ReadAllText(Path.Combine(RepositoryRoot(), "nouveau-projet-de-jeu", "blender", "scripts",
            "settlement_kit", "palette.py"));
        var slots = System.Text.RegularExpressions.Regex.Matches(palette,
                @"Slot\.(\w+): Paint\(\(([\d.]+), ([\d.]+), ([\d.]+)\)[^)]*?(?:, \(([\d.]+), ([\d.]+), ([\d.]+)\))?\)")
            .ToDictionary(m => m.Groups[1].Value, m => m);
        var names = new Dictionary<ResourceKind, string>
        {
            [Fe] = "iron", [Pe] = "oil", [Pl] = "plastic", [Gr] = "graphite", [Co] = "cobalt", [Ph] = "phosphate",
            [Li] = "lithium", [An] = "anode", [Ct] = "cathode", [Bn] = "battery",
        };
        foreach (var (kind, name) in names)
        {
            var slot = System.Text.RegularExpressions.Regex.Match(palette, $@"""{name}"": Slot\.(\w+)").Groups[1].Value;
            var paint = slots[slot];
            int first = kind == Bn ? 5 : 2; // the battery wears its glow: Neon's cyan
            string hex = "#" + string.Concat(Enumerable.Range(first, 3).Select(i =>
                ((int)Math.Round(double.Parse(paint.Groups[i].Value, System.Globalization.CultureInfo.InvariantCulture) * 255)).ToString("X2")));
            Assert.Equal((kind, hex), (kind, Resources.Of(kind).Colour));
        }
    }

    static string RepositoryRoot()
    {
        var folder = new DirectoryInfo(AppContext.BaseDirectory);
        while (!Directory.Exists(Path.Combine(folder.FullName, "nouveau-projet-de-jeu"))) folder = folder.Parent!;
        return folder.FullName;
    }

    static double Contrast(string a, string b)
    {
        double la = Luminance(a), lb = Luminance(b);
        return (Math.Max(la, lb) + 0.05) / (Math.Min(la, lb) + 0.05);
    }

    static double Luminance(string hex)
    {
        double Channel(int i)
        {
            double c = Convert.ToInt32(hex.Substring(i, 2), 16) / 255.0;
            return c <= 0.04045 ? c / 12.92 : Math.Pow((c + 0.055) / 1.055, 2.4);
        }
        return 0.2126 * Channel(1) + 0.7152 * Channel(3) + 0.0722 * Channel(5);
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
