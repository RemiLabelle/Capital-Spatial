namespace CapitalSpatial.Game;

/// <summary>
/// Global states of the game (State pattern, GDD 5.7): drives gameplay input, simulation,
/// cameras, cutscenes, audio and HUD without scattered booleans.
/// </summary>
public enum GameState
{
    Menu,
    Cinematic,
    Space,
    Planet,
    Paused,
    Victory,
    Defeat,
}
