#nullable enable
using Godot;

namespace CapitalSpatial.Game;

public partial class CameraManager : Node
{
    public static CameraManager Instance { get; private set; } = null!;

    private Camera3D? _gameplayCamera;

    // Made by Claude.
    public override void _Ready()
    {
        Instance = this;
        GameManager.Instance.StateChanged += OnStateChanged;
    }

    public override void _ExitTree()
    {
        if (IsInstanceValid(GameManager.Instance))
            GameManager.Instance.StateChanged -= OnStateChanged;
    }

    // Made by Claude.
    public void RegisterGameplayCamera(Camera3D camera) => _gameplayCamera = camera;

    // Made by Claude.
    public void Activate(Camera3D camera) => camera.MakeCurrent();

    // Made by Claude.
    private void OnStateChanged(GameState previous, GameState current)
    {
        if (current is GameState.Space or GameState.Planet && IsInstanceValid(_gameplayCamera))
            _gameplayCamera!.MakeCurrent();
    }
}
