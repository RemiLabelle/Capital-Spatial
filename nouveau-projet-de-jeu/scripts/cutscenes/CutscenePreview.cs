using System;
using System.Threading.Tasks;
using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>
/// Plays the Eve entry cutscene on its own, for looking at it or rendering it: the preview scene holds this node with
/// the cutscene under it. The Cover, a black full-screen layer above every other, hides the opening shot and the
/// warm-up's pixel from the scene's entering the tree until the cutscene's Warmup has finished (it goes at once while
/// there is none), so a render never starts with them. Then it plays the opening, and with the user argument --quit-after-finished quits 0.3 s after the cutscene finishes. It is never
/// placed in a game scene.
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

    // Made by Claude.
    public override void _Ready() => Run();

    // Made by Claude.
    async void Run()
    {
        await WaitForWarmup();
        Cover.Visible = false;
        QuitWhenFinished();
        await Cutscene.PlayOpening();
    }

    // Made by Claude.
    async Task WaitForWarmup()
    {
        var warmup = Cutscene.GetNodeOrNull("Warmup");
        if (warmup != null)
            await ToSignal(warmup, "WarmedUp");
    }

    // Made by Claude.
    void QuitWhenFinished()
    {
        if (Array.IndexOf(OS.GetCmdlineUserArgs(), QuitArgument) >= 0)
            Cutscene.Finished += Quit;
    }

    // Made by Claude.
    async void Quit()
    {
        await ToSignal(GetTree().CreateTimer(QuitDelay), SceneTreeTimer.SignalName.Timeout);
        GetTree().Quit();
    }
}
