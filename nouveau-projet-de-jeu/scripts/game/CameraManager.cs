#nullable enable
using Godot;

namespace CapitalSpatial.Game;

public partial class CameraManager : Node
{
    public static CameraManager Instance { get; private set; } = null!;

    private Camera3D? _gameplayCamera;

    public override void _Ready()
    {
        Instance = this;
        GameManager.Instance.StateChanged += OnStateChanged;
    }

    public void RegisterGameplayCamera(Camera3D camera) => _gameplayCamera = camera;

    public void Activate(Camera3D camera) => camera.MakeCurrent();

    private void OnStateChanged(GameState previous, GameState current)
    {
        if (current == GameState.Gameplay && IsInstanceValid(_gameplayCamera))
            _gameplayCamera!.MakeCurrent();
    }
}
