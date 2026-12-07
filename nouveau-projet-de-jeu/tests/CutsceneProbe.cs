using System;
using CapitalSpatial.Cutscenes;
using CapitalSpatial.Game;
using Godot;

/// <summary>
/// For the cutscene's tests (game_flow_test.gd, eve_entry_parts_test.gd): GameManager's StateChanged is a C# event,
/// which GDScript cannot connect to, so this records each change for them; GDScript cannot call PlayOpening, a Task
/// method, so this plays it for them and records how it ended; GDScript cannot reach CutsceneTiming, a static
/// class, so this reads Position for them; and GDScript cannot take a Transform3D[], so this hands them a
/// CloudDeck's puffs as an array.
/// </summary>
public partial class CutsceneProbe : RefCounted
{
    /// <summary>The changes seen while watching, in order, each as "previous>current": "Gameplay>Cutscene".</summary>
    public Godot.Collections.Array<string> Transitions { get; } = new();

    /// <summary>Whether the PlayOpening that Play started has returned.</summary>
    public bool Done { get; private set; }

    /// <summary>What PlayOpening threw, as "type: message"; empty when it threw nothing.</summary>
    public string Error { get; private set; } = "";

    public void Watch() => GameManager.Instance.StateChanged += Record;

    public void Unwatch() => GameManager.Instance.StateChanged -= Record;

    /// <summary>
    /// Plays the controller's opening; Done or Error tells how it ended. async void, because GDScript cannot call a
    /// Task method.
    /// </summary>
    public async void Play(Node controller)
    {
        try
        {
            await ((CutsceneController)controller).PlayOpening();
            Done = true;
        }
        catch (Exception exception)
        {
            Error = $"{exception.GetType().Name}: {exception.Message}";
        }
    }

    /// <summary>
    /// Runs every pending finalizer on the calling (main) thread, for the harness to call before quitting: left to the
    /// finalizer thread, wrappers of RefCounted objects the tests dropped are disposed while the engine shuts down, and
    /// the process may print "ObjectDB instances were leaked" or "resources still in use" after the verdict.
    /// </summary>
    public void DrainFinalizers()
    {
        GC.Collect();
        GC.WaitForPendingFinalizers();
        GC.Collect();
    }

    /// <summary>CutsceneTiming.Position.</summary>
    public double TimelinePosition(AnimationPlayer timeline) => CutsceneTiming.Position(timeline);

    /// <summary>CloudDeck.PuffTransforms.</summary>
    public Godot.Collections.Array<Transform3D> PuffTransforms(CloudDeck deck) => new(deck.PuffTransforms());

    void Record(GameState previous, GameState current) => Transitions.Add($"{previous}>{current}");
}
