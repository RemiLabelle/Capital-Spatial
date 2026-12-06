using System;
using System.Threading.Tasks;
using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>
/// Plays the Eve entry cutscene on its own, for looking at it or rendering it: the preview scene holds this node with
/// the cutscene under it. It waits for the cutscene's Warmup to finish (at once while there is none), plays the
/// opening, and with the user argument --quit-after-finished quits 0.3 s after the cutscene finishes. It is never
/// placed in a game scene.
/// </summary>
[GlobalClass]
public partial class CutscenePreview : Node
{
    const string QuitArgument = "--quit-after-finished";
    const double QuitDelay = 0.3;

    /// <summary>The cutscene to play.</summary>
    [Export] public CutsceneController Cutscene { get; set; }

    public override void _Ready() => Run();

    async void Run()
    {
        await WaitForWarmup();
        QuitWhenFinished();
        await Cutscene.PlayOpening();
    }

    async Task WaitForWarmup()
    {
        var warmup = Cutscene.GetNodeOrNull("Warmup");
        if (warmup != null)
            await ToSignal(warmup, "WarmedUp");
    }

    void QuitWhenFinished()
    {
        if (Array.IndexOf(OS.GetCmdlineUserArgs(), QuitArgument) >= 0)
            Cutscene.Finished += Quit;
    }

    async void Quit()
    {
        await ToSignal(GetTree().CreateTimer(QuitDelay), SceneTreeTimer.SignalName.Timeout);
        GetTree().Quit();
    }
}
