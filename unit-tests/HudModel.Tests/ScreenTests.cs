public class ScreenTests
{
    static Screen On(GameState state, Tool tool = Tool.None) => (Screen.Start with { Tool = tool }).After(state);

    [Fact]
    public void TheGameStartsOnTheMainMenuTabletOverADim()
    {
        Assert.Equal(Layer.Dim | Layer.Tablet | Layer.Toasts, Screen.Start.Layers);
        Assert.Equal(TabletKind.MainMenu, Screen.Start.Tablet);
    }

    [Fact]
    public void ACinematicShowsOnlyItsBars() => Assert.Equal(Layer.CinematicBars, On(GameState.Cinematic).Layers);

    [Fact]
    public void SpaceShowsTheSpaceflightHudAndToasts() => Assert.Equal(Layer.Space | Layer.Toasts, On(GameState.Space).Layers);

    [Theory]
    [InlineData(Tool.None, Layer.Colony | Layer.ToolTag | Layer.Toasts)]
    [InlineData(Tool.Build, Layer.Colony | Layer.Build | Layer.Toasts)]
    [InlineData(Tool.Ray, Layer.Colony | Layer.ToolTag | Layer.Ring | Layer.Toasts)]
    public void OnAPlanetTheToolDecidesTheRest(Tool tool, Layer layers) =>
        Assert.Equal(layers, On(GameState.Planet, tool).Layers);

    [Fact]
    public void APanelDimsTheWorldButKeepsTheTopBarAbove()
    {
        var screen = On(GameState.Planet).WithPanel(true);
        Assert.Equal(Layer.Colony | Layer.ToolTag | Layer.Toasts | Layer.Dim | Layer.Tablet | Layer.TopBarAboveDim, screen.Layers);
        Assert.Equal(TabletKind.Panel, screen.Tablet);
        Assert.Equal(Layer.Colony | Layer.ToolTag | Layer.Toasts, screen.WithPanel(false).Layers);
    }

    [Fact]
    public void PauseCoversWhateverWasOnScreen()
    {
        var paused = On(GameState.Space).After(GameState.Paused);
        Assert.Equal(Layer.Space | Layer.Toasts | Layer.Dim | Layer.Tablet, paused.Layers);
        Assert.Equal(TabletKind.Pause, paused.Tablet);
        Assert.Equal(Layer.Space | Layer.Toasts, paused.After(GameState.Space).Layers);
    }

    [Fact]
    public void DefeatUsesTheWarmerDim()
    {
        var lost = On(GameState.Planet).After(GameState.Defeat);
        Assert.Equal((TabletKind.Defeat, Layer.Colony | Layer.ToolTag | Layer.Toasts | Layer.Dim | Layer.WarmDim | Layer.Tablet),
            (lost.Tablet, lost.Layers));
        Assert.Equal(TabletKind.Victory, On(GameState.Planet).After(GameState.Victory).Tablet);
        Assert.False(On(GameState.Planet).After(GameState.Victory).Layers.HasFlag(Layer.WarmDim));
    }

    [Fact]
    public void NothingShowsWhileTheWarpPlays() =>
        Assert.Equal(Layer.None, (On(GameState.Space) with { Warping = true }).Layers);

    [Fact]
    public void PlayingOnAPlanetShowsNoTablet() =>
        Assert.Equal(TabletKind.None, On(GameState.Planet).Tablet);

    [Theory]
    [InlineData(1280f, 720f, 1f, 1280f, 720f)]
    [InlineData(1152f, 648f, 0.9f, 1280f, 720f)]
    [InlineData(1152f, 864f, 0.9f, 1280f, 960f)]
    [InlineData(2560f, 1080f, 1.5f, 1706.667f, 720f)]
    public void TheHudFitsItsReferenceFrameIntoTheWindow(float width, float height, float scale, float frameWidth,
        float frameHeight)
    {
        var fit = Frame.Fit(width, height);
        Assert.Equal(scale, fit.Scale, 3);
        Assert.Equal(frameWidth, fit.Width, 2);
        Assert.Equal(frameHeight, fit.Height, 2);
    }
}
