#nullable enable
using System.Threading.Tasks;
using CapitalSpatial.Audio;
using CapitalSpatial.Game;
using Godot;

namespace CapitalSpatial.Cutscenes;

public partial class CutsceneController : Node3D
{
    // The skip seeks this far short of the end. Seeking exactly to the end stops the timeline without
    // AnimationFinished, so PlayOpening would never end. A plain Seek(x, true) fires the latest method and audio keys
    // again, so the start effect and the last one-shots would sound after the skip. The update-only seek applies the
    // value keys, and the timeline's next step reaches the end and emits AnimationFinished as if watched.
    // The engine compares positions with a tolerance that grows with the length (about 1e-5 of it), so on a
    // two-minute timeline 0.001 s counts as the end itself. 0.01 s is still under one frame.
    private const double SkipLead = 0.01;

    [Signal] public delegate void FinishedEventHandler();

    [Export] private AnimationPlayer _timeline = null!;
    [Export] private Camera3D _camera = null!;
    [Export] private AudioCue? _startEffect;
    [Export] private Area3D? _trigger;

    private bool _played;

    // CutsceneRun.On's instance check covers the game quitting, which frees the autoloads too.
    private bool Running => CutsceneRun.On && _timeline.CurrentAnimation == "opening";

    // Made by Claude.
    public override void _Ready()
    {
        if (_trigger is not null)
            _trigger.BodyEntered += OnTriggerBodyEntered;
    }

    // Made by Claude.
    public override void _UnhandledInput(InputEvent e)
    {
        if (!Running || !e.IsActionPressed("skip_cinematic"))
            return;

        _timeline.Seek(_timeline.CurrentAnimationLength - SkipLead, true, true);
        GetViewport().SetInputAsHandled();
    }

    // Made by Claude.
    public override void _ExitTree()
    {
        if (_trigger is not null && IsInstanceValid(_trigger))
            _trigger.BodyEntered -= OnTriggerBodyEntered;
        if (Running)
            GameManager.Instance.ResumeGameplay();
    }

    // Made by Claude.
    public async Task PlayOpening()
    {
        GameManager.Instance.SetState(GameState.Cinematic);

        _timeline.Play("opening");
        CameraManager.Instance.Activate(_camera);
        await ToSignal(_timeline, AnimationPlayer.SignalName.AnimationFinished);

        GameManager.Instance.ResumeGameplay();
        EmitSignal(SignalName.Finished);
    }

    // Made by Claude.
    public void PlayStartEffect() => AudioManager.Instance.PlayEffect(_startEffect, _camera.GlobalPosition);

    // Made by Claude.
    private async void OnTriggerBodyEntered(Node3D body)
    {
        if (_played || !GameManager.Instance.IsGameplay)
            return;

        _played = true;
        if (await CanPlayAfterWarmup())
            await PlayOpening();
    }

    // Waits for the warm-up when it has not finished; false when the scene or the game state moved on meanwhile.
    // Made by Claude.
    private async Task<bool> CanPlayAfterWarmup()
    {
        if (GetNodeOrNull("Warmup") is not CutsceneWarmup { Done: false } warmup)
            return true;

        await ToSignal(warmup, CutsceneWarmup.SignalName.WarmedUp);
        return StillInGameplay();
    }

    // Made by Claude.
    private bool StillInGameplay() =>
        IsInsideTree() && IsInstanceValid(GameManager.Instance) && GameManager.Instance.IsGameplay;
}
