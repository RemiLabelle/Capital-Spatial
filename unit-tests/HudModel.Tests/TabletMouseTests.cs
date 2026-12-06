public class TabletMouseTests
{
    enum Mode { Visible, Captured }

    [Fact]
    public void ATabletFreesTheMouseAndRemembersItsMode() =>
        Assert.Equal(((Mode?)Mode.Visible, (Mode?)Mode.Captured), TabletMouse.Step(true, null, Mode.Captured, Mode.Visible));

    [Fact]
    public void ATabletAlreadyOpenChangesNothing() =>
        Assert.Equal(((Mode?)null, (Mode?)Mode.Captured), TabletMouse.Step<Mode>(true, Mode.Captured, Mode.Visible, Mode.Visible));

    [Fact]
    public void ClosingTheTabletGivesTheModeBack() =>
        Assert.Equal(((Mode?)Mode.Captured, (Mode?)null), TabletMouse.Step<Mode>(false, Mode.Captured, Mode.Visible, Mode.Visible));

    [Fact]
    public void WithNoTabletNothingChanges() =>
        Assert.Equal(((Mode?)null, (Mode?)null), TabletMouse.Step<Mode>(false, null, Mode.Captured, Mode.Visible));
}
