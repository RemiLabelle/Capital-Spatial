using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>
/// How a cutscene asks its host level to show another level: a timeline's method key calls Request, and whoever
/// hosts the cutscene listens to Requested and switches. It knows nothing of levels.
/// </summary>
[GlobalClass]
public partial class LevelCue : Node
{
    /// <summary>A level was asked for, by the name its host knows it by.</summary>
    [Signal]
    public delegate void RequestedEventHandler(StringName level);

    /// <summary>Asks for the named level: emits Requested once.</summary>
    // Made by Claude.
    public void Request(StringName level) => EmitSignal(SignalName.Requested, level);
}
