public class AlertTests
{
    static ClimateAlert Storm(EventPhase phase, double length, double elapsed) =>
        new(Planet.Adam, EventKind.Sandstorm, "près du salar", phase, length, elapsed);

    static Dictionary<Planet, ClimateAlert> On(params ClimateAlert[] alerts) => alerts.ToDictionary(a => a.Planet);

    [Fact]
    public void SecondsLeftRoundUpAndNeverGoBelowZero()
    {
        Assert.Equal(7, Storm(EventPhase.Warning, 10, 3.2).SecondsLeft);
        Assert.Equal(10, Storm(EventPhase.Warning, 10, 0).SecondsLeft);
        Assert.Equal(0, Storm(EventPhase.Warning, 10, 12).SecondsLeft);
    }

    [Fact]
    public void TheBarShrinksFromFullToEmptyOverThePhase()
    {
        Assert.Equal(1.0, Storm(EventPhase.Warning, 10, 0).Remaining, 3);
        Assert.Equal(0.7, Storm(EventPhase.Warning, 10, 3).Remaining, 3);
        Assert.Equal(0.0, Storm(EventPhase.Warning, 10, 11).Remaining, 3);
        Assert.Equal(0.0, Storm(EventPhase.Warning, 0, 0).Remaining, 3);
    }

    [Fact]
    public void TickingAdvancesThePhaseAndANewPhaseStartsFromZero()
    {
        var alert = Storm(EventPhase.Warning, 10, 0).Tick(4);
        Assert.Equal(6, alert.SecondsLeft);
        var active = alert.Enter(EventPhase.Active, 20);
        Assert.Equal((EventPhase.Active, 20), (active.Phase, active.SecondsLeft));
    }

    [Fact]
    public void ALocalWarningIsARedBannerWithThePlaceAndTheBar()
    {
        var banner = Banners.For(Planet.Adam, On(Storm(EventPhase.Warning, 10, 3)))!;
        Assert.Equal((BannerStyle.Danger, false, "TEMPÊTE DE SABLE", "impact dans 7 s · près du salar"),
            (banner.Style, banner.Pulses, banner.Title, banner.Line));
        Assert.Equal(0.7, banner.Bar!.Value, 3);
    }

    [Fact]
    public void AWarningWithNoPlaceLeavesThePlaceOut() =>
        Assert.Equal("impact dans 10 s", Banners.For(Planet.Adam, On(Storm(EventPhase.Warning, 10, 0) with { Place = "" }))!.Line);

    [Fact]
    public void ALocalActiveEventPulses()
    {
        var banner = Banners.For(Planet.Eve,
            On(new ClimateAlert(Planet.Eve, EventKind.TidalWave, "", EventPhase.Active, 15, 3)))!;
        Assert.Equal((BannerStyle.Danger, true, "RAZ-DE-MARÉE", "en cours · fin dans 12 s"),
            (banner.Style, banner.Pulses, banner.Title, banner.Line));
    }

    [Fact]
    public void ADissipatingEventIsAGlassNoticeWithNoBar()
    {
        var banner = Banners.For(Planet.Adam, On(Storm(EventPhase.Dissipating, 3, 1)))!;
        Assert.Equal((BannerStyle.Notice, false, "se dissipe · kit de réparation au centre de la zone", (double?)null),
            (banner.Style, banner.Pulses, banner.Line, banner.Bar));
    }

    [Fact]
    public void AnEventOnTheOtherPlanetIsANoticeNamingThatPlanet()
    {
        var banner = Banners.For(Planet.Eve, On(Storm(EventPhase.Warning, 10, 2)))!;
        Assert.Equal((BannerStyle.Notice, false, "TEMPÊTE DE SABLE SUR ADAM", "impact dans 8 s", (double?)null),
            (banner.Style, banner.Pulses, banner.Title, banner.Line, banner.Bar));
    }

    [Theory]
    [InlineData(EventPhase.Active, "en cours · fin dans 8 s")]
    [InlineData(EventPhase.Dissipating, "se dissipe · kit de réparation au centre de la zone")]
    public void ARemoteEventKeepsTheGlassNoticeThroughItsPhases(EventPhase phase, string line)
    {
        var banner = Banners.For(Planet.Eve, On(Storm(phase, 10, 2)))!;
        Assert.Equal((BannerStyle.Notice, false, line), (banner.Style, banner.Pulses, banner.Line));
    }

    [Fact]
    public void TheLocalEventTakesTheBannerWhenBothPlanetsHaveOne()
    {
        var wave = new ClimateAlert(Planet.Eve, EventKind.TidalWave, "", EventPhase.Active, 15, 0);
        Assert.Equal("RAZ-DE-MARÉE", Banners.For(Planet.Eve, On(wave, Storm(EventPhase.Warning, 10, 0)))!.Title);
    }

    [Fact]
    public void NoEventNoBanner() => Assert.Null(Banners.For(Planet.Eve, On()));

    [Fact]
    public void InSpaceAnAlertReadsNameAndSeconds()
    {
        Assert.Equal("Tempête de sable · 8 s", Storm(EventPhase.Warning, 10, 2).SpaceLine);
        Assert.True(Storm(EventPhase.Active, 20, 0).Threatens);
        Assert.False(Storm(EventPhase.Dissipating, 3, 0).Threatens);
    }
}
