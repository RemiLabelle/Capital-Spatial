public class SpaceTests
{
    const float W = 1280, H = 720;

    [Theory]
    [InlineData(0f, 0f)]
    [InlineData(20f, 111.5f)]
    [InlineData(40f, 223f)]
    [InlineData(55f, 223f)]
    [InlineData(-3f, 0f)]
    public void TheSpeedArcSweepsWithSpeedUpToTheTopSpeed(float speed, float sweep) =>
        Assert.Equal(sweep, SpeedArc.Sweep(speed), 3);

    [Theory]
    [InlineData(27.4f, "27")]
    [InlineData(26.5f, "27")]
    [InlineData(0.2f, "0")]
    public void TheSpeedReadsRounded(float speed, string label) => Assert.Equal(label, SpeedArc.Label(speed));

    [Theory]
    [InlineData(212f, 27f, "212 m · 8 s")]
    [InlineData(188.4f, 27f, "188 m · 7 s")]
    [InlineData(212f, 0f, "212 m · à l'arrêt")]
    [InlineData(212f, 0.4f, "212 m · à l'arrêt")]
    public void ArrivalTimeIsDistanceOverSpeedAndAStoppedShipSaysSo(float distance, float speed, string line) =>
        Assert.Equal(line, Arrival.Line(distance, speed));

    static ClimateAlert Storm(EventPhase phase) => new(Planet.Adam, EventKind.Sandstorm, "", phase, 10, 2);

    [Fact]
    public void ABracketAlertsOverBeingSelected()
    {
        Assert.Equal(BracketLook.Idle, Brackets.Look(false, null));
        Assert.Equal(BracketLook.Selected, Brackets.Look(true, null));
        Assert.Equal(BracketLook.Alert, Brackets.Look(true, Storm(EventPhase.Warning)));
        Assert.Equal(BracketLook.Selected, Brackets.Look(true, Storm(EventPhase.Dissipating)));
    }

    [Fact]
    public void ABracketSurroundsThePlanetWithFourteenToSpare() =>
        Assert.Equal(new Box(196, 146, 208, 208), Brackets.Around(new Box(210, 160, 180, 180), W, H));

    [Fact]
    public void AnOffScreenPlanetsBracketStaysOnTheEdge()
    {
        Assert.Equal(new Box(1144, 300, 108, 108), Brackets.Around(new Box(1400, 314, 80, 80), W, H));
        Assert.Equal(new Box(28, 28, 108, 108), Brackets.Around(new Box(-500, -900, 80, 80), W, H));
    }

    [Fact]
    public void ABracketBiggerThanTheScreenShrinksToTheMargins() =>
        Assert.Equal(new Box(28, 28, 1224, 664), Brackets.Around(new Box(-100, -100, 2000, 2000), W, H));

    [Theory]
    [InlineData(208f, 22f)]
    [InlineData(40f, 8f)]
    public void ArmsAreTwentyTwoOrFortyPercentOfTheHalfSize(float size, float arm) =>
        Assert.Equal(arm, Brackets.Arm(new Box(0, 0, size, size + 10)), 3);

    [Fact]
    public void TheTagStartsTwelveRightOfTheBracketTop() =>
        Assert.Equal((416f, 146f), Brackets.TagAt(new Box(196, 146, 208, 208), 90, 60, W, H));

    [Fact]
    public void ATagThatWouldLeaveTheScreenGoesBelowTheBracket() =>
        Assert.Equal((936f, 284f), Brackets.TagAt(new Box(936, 126, 148, 148), 160, 60, W, H));

    [Fact]
    public void ATagThatJustFitsStaysRight() =>
        Assert.Equal((1012f, 100f), Brackets.TagAt(new Box(800, 100, 200, 200), 240, 60, W, H));

    [Fact]
    public void ATagNeverLeavesTheScreen() =>
        Assert.Equal((1092f, 632f), Brackets.TagAt(new Box(1144, 600, 108, 108), 160, 60, W, H));

    [Fact]
    public void ATagReadsDistanceAndColonists()
    {
        var tag = PlanetTags.For(Planet.Eve, 212, 27, false, null, new Population(12, 16));
        Assert.Equal(("ÈVE", "212 m · 8 s", TagLine.Arrival, "12/16 colons"), (tag.Name, tag.Line, tag.Kind, tag.Colonists));
    }

    [Fact]
    public void InsideThePlanetsAreaTheTagPromptsToEnter()
    {
        var tag = PlanetTags.For(Planet.Eve, 40, 12, true, null, new Population(12, 16));
        Assert.Equal((TagLine.Prompt, "Entrer dans l'atmosphère"), (tag.Kind, tag.Line));
    }

    [Fact]
    public void AnAlertTakesTheMiddleLine()
    {
        var tag = PlanetTags.For(Planet.Adam, 188, 12, false, Storm(EventPhase.Warning), new Population(5, 8));
        Assert.Equal((TagLine.Alert, "Tempête de sable · 8 s"), (tag.Kind, tag.Line));
    }

    [Fact]
    public void InsideThePlanetsAreaThePromptStaysThroughAnAlert() =>
        Assert.Equal(TagLine.Prompt,
            PlanetTags.For(Planet.Adam, 40, 12, true, Storm(EventPhase.Active), new Population(5, 8)).Kind);

    [Fact]
    public void AnUncolonisedPlanetShowsNoColonists() =>
        Assert.Null(PlanetTags.For(Planet.Adam, 188, 12, false, null, new Population(0, 0)).Colonists);
}
