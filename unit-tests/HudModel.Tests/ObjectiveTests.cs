public class ObjectiveTests
{
    static string Show(Objective objective) =>
        string.Join(" | ", objective.Steps.Select(s => $"{s.State} {s.Text}{(s.Count is null ? "" : " " + s.Count)}"));

    [Fact]
    public void AtTheStartTheFirstColonyIsTheCurrentStep() =>
        Assert.Equal("Current Colonie fondée sur Ève | Later Colonie fondée sur Adam | Later Quais construits 0/4 | " +
                     "Later Première batterie Neon 0/1", Show(new Objective(false, false, 0, 0)));

    [Fact]
    public void TheGameStartsWithNothingDone() => Assert.Equal(new Objective(false, false, 0, 0), Objective.Start);

    [Fact]
    public void DoneStepsComeBeforeTheCurrentOne() =>
        Assert.Equal("Done Colonie fondée sur Ève | Done Colonie fondée sur Adam | Current Quais construits 2/4 | " +
                     "Later Première batterie Neon 0/1", Show(new Objective(true, true, 2, 0)));

    [Fact]
    public void FourDocksFinishTheDockStepAndMoreDoNotCountPastFour() =>
        Assert.Equal("Done Colonie fondée sur Ève | Done Colonie fondée sur Adam | Done Quais construits 4/4 | " +
                     "Current Première batterie Neon 0/1", Show(new Objective(true, true, 5, 0)));

    [Fact]
    public void TheCurrentStepIsTheOneTheSpaceLineShows() =>
        Assert.Equal("Quais construits", new Objective(true, true, 2, 0).Current!.Text);

    [Fact]
    public void AfterTheBatteryNoStepIsCurrent()
    {
        var done = new Objective(true, true, 4, 1);
        Assert.Null(done.Current);
        Assert.All(done.Steps, s => Assert.Equal(StepState.Done, s.State));
    }
}
