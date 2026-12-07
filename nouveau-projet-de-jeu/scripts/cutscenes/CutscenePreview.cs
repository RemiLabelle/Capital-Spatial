using System;
using System.Threading.Tasks;
using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>
/// Plays the Eve entry cutscene on its own, for looking at it or rendering it: the preview scene holds this node with
/// the cutscene under it. The Cover, a black full-screen layer above every other, hides the opening shot and the
/// warm-up's pixel from the scene's entering the tree until the cutscene's Warmup has finished (it goes at once while
/// there is none), so a render never starts with them. Then it plays the opening, and with the user argument
/// --quit-after-finished quits 0.3 s after the cutscene finishes. It is never placed in a game scene.
/// </summary>
[GlobalClass]
public partial class CutscenePreview : Node
{
    const string QuitArgument = "--quit-after-finished";
    const double QuitDelay = 0.3;

    /// <summary>The cutscene to play.</summary>
    [Export] public CutsceneController Cutscene { get; set; }

    /// <summary>The black layer that covers the picture while the warm-up runs; hidden once it is done.</summary>
    [Export] public CanvasLayer Cover { get; set; }

    public override void _Ready() => Run();

    async void Run() => await Guarded(PlayWhenWarm, "the run");

    async Task PlayWhenWarm()
    {
        await WaitForWarmup();
        Cover.Visible = false;
        QuitWhenFinished();
        await Cutscene.PlayOpening();
    }

    // An exception in an async void method would go unseen; this reports it to the log instead.
    static async Task Guarded(Func<Task> work, string what)
    {
        try
        {
            await work();
        }
        catch (Exception exception)
        {
            GD.PushError($"CutscenePreview: {what} failed: {exception}");
        }
    }

    // A warm-up that has finished already (it has no Stage, or it ran in the editor) never emits WarmedUp again.
    async Task WaitForWarmup()
    {
        if (Cutscene.GetNodeOrNull("Warmup") is CutsceneWarmup { Done: false } warmup)
            await ToSignal(warmup, CutsceneWarmup.SignalName.WarmedUp);
    }

    void QuitWhenFinished()
    {
        if (Array.IndexOf(OS.GetCmdlineUserArgs(), QuitArgument) >= 0)
            Cutscene.Finished += Quit;
    }

    async void Quit() => await Guarded(QuitAfterDelay, "quitting");

    async Task QuitAfterDelay()
    {
        await ToSignal(GetTree().CreateTimer(QuitDelay), SceneTreeTimer.SignalName.Timeout);
        QuitIfInTree();
    }

    void QuitIfInTree()
    {
        if (IsInsideTree()) GetTree().Quit();
    }
}
