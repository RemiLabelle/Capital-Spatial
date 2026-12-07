#nullable enable
using CapitalSpatial.Game;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Audio;

/// <summary>
/// Singleton autoload (GDD 5.6 &amp; 5.7): routes music to the <c>Music</c> bus (with crossfade and looping) and
/// sound effects to the <c>SFX</c> bus through an <see cref="AudioPlayerPool"/> plus a speed-modulated ship engine
/// loop in space. Observes <see cref="GameManager.StateChanged"/> and unsubscribes in <see cref="_ExitTree"/>.
/// </summary>
public partial class AudioManager : Node
{
    private const int EffectPoolSize = 12;
    private const float MusicFadeSeconds = 0.6f;
    private static readonly StringName MusicBus = "Music";
    private static readonly StringName SfxBus = "SFX";

    public static readonly StringName SfxBuildPlace = "build_place";
    public static readonly StringName SfxPulseFire = "pulse_fire";
    public static readonly StringName SfxPulseHit = "pulse_hit";
    public static readonly StringName SfxBuildingCollapse = "building_collapse";
    public static readonly StringName SfxPickup = "pickup";
    public static readonly StringName SfxRepairKit = "repair_kit";
    public static readonly StringName SfxAlert = "climate_alert";

    public static AudioManager Instance { get; private set; } = null!;

    [Export] private AudioStreamPlayer _musicPlayer = null!;
    [Export] private AudioStreamPlayer? _enginePlayer;
    [Export] private AudioCue? _initialMusic;
    [Export] private AudioCue? _eveMusic;
    [Export] private AudioCue? _adamMusic;
    [Export] private AudioCue? _shipEngineLoop;
    [Export] private Godot.Collections.Dictionary<StringName, AudioCue> _sfxLibrary = new();

    private AudioPlayerPool _effects = null!;
    private AudioCue? _currentMusic;
    private Planet? _activePlanet;
    private Tween? _fadeTween;

    public override void _Ready()
    {
        Instance = this;
        ProcessMode = ProcessModeEnum.Always;
        _musicPlayer.Bus = MusicBus;
        _musicPlayer.Finished += OnMusicFinished;

        if (_enginePlayer is null)
        {
            _enginePlayer = new AudioStreamPlayer { Name = "EnginePlayer", Bus = SfxBus };
            AddChild(_enginePlayer);
        }
        else
        {
            _enginePlayer.Bus = SfxBus;
        }
        _enginePlayer.Finished += OnEngineFinished;

        _effects = new AudioPlayerPool(this, SfxBus, EffectPoolSize);

        if (IsInstanceValid(GameManager.Instance))
            GameManager.Instance.StateChanged += OnGameStateChanged;

        PlayMusic(_initialMusic);
    }

    public override void _ExitTree()
    {
        _fadeTween?.Kill();
        _currentMusic = null;
        if (IsInstanceValid(_musicPlayer))
        {
            _musicPlayer.Finished -= OnMusicFinished;
            _musicPlayer.Stop();
            _musicPlayer.Stream = null;
        }
        if (_enginePlayer is not null && IsInstanceValid(_enginePlayer))
        {
            _enginePlayer.Finished -= OnEngineFinished;
            _enginePlayer.Stop();
            _enginePlayer.Stream = null;
        }
        if (IsInstanceValid(GameManager.Instance))
            GameManager.Instance.StateChanged -= OnGameStateChanged;
    }

    /// <summary>Plays a looping music cue on the <c>Music</c> bus with a smooth fade.</summary>
    public void PlayMusic(AudioCue? cue)
    {
        if (cue?.Stream is null)
            return;

        if (_currentMusic == cue && _musicPlayer.Playing)
        {
            FadeMusicVolume(cue.VolumeDb);
            return;
        }

        _currentMusic = cue;
        if (cue.Stream is AudioStreamWav wav && wav.LoopMode == AudioStreamWav.LoopModeEnum.Disabled)
            wav.LoopMode = AudioStreamWav.LoopModeEnum.Forward;

        _musicPlayer.Stream = cue.Stream;
        _musicPlayer.VolumeDb = -36f;
        _musicPlayer.Play();
        FadeMusicVolume(cue.VolumeDb);
    }

    /// <summary>Stops the <c>Music</c> bus player cleanly.</summary>
    public void StopMusic()
    {
        _fadeTween?.Kill();
        _currentMusic = null;
        _musicPlayer.Stop();
    }

    /// <summary>Switches the active planet music track (Ève tropical / Adam desert) on the <c>Music</c> bus.</summary>
    public void PlayPlanetMusic(Planet planet)
    {
        _activePlanet = planet;
        PlayMusic(planet == Planet.Eve ? _eveMusic : _adamMusic);
    }

    /// <summary>Plays an <see cref="AudioCue"/> at a 3D world position via the pooled <c>SFX</c> players.</summary>
    public void PlayEffect(AudioCue? cue, Vector3 position) => _effects.Play(cue, position);

    /// <summary>Plays a named gameplay SFX from the configured <c>_sfxLibrary</c> on the <c>SFX</c> bus.</summary>
    public void PlayNamedEffect(StringName name, Vector3 position)
    {
        if (_sfxLibrary.TryGetValue(name, out var cue))
            _effects.Play(cue, position);
    }

    // Made by Claude.
    /// <summary>Modulates the ship engine hum on the <c>SFX</c> bus according to normalized speed (0..1, GDD 5.6).</summary>
    public void SetEngineLevel(float normalizedSpeed)
    {
        if (_enginePlayer is null || _shipEngineLoop?.Stream is null)
            return;

        if (!IsInstanceValid(GameManager.Instance) || GameManager.Instance.State != Game.GameState.Space)
        {
            StopEngine();
            return;
        }

        if (_enginePlayer.Stream != _shipEngineLoop.Stream)
        {
            if (_shipEngineLoop.Stream is AudioStreamWav wav && wav.LoopMode == AudioStreamWav.LoopModeEnum.Disabled)
                wav.LoopMode = AudioStreamWav.LoopModeEnum.Forward;
            _enginePlayer.Stream = _shipEngineLoop.Stream;
        }

        if (!_enginePlayer.Playing)
            _enginePlayer.Play();

        float level = Mathf.Clamp(normalizedSpeed, 0f, 1f);
        _enginePlayer.VolumeDb = Mathf.Lerp(_shipEngineLoop.VolumeDb - 6f, _shipEngineLoop.VolumeDb, level);
        _enginePlayer.PitchScale = Mathf.Lerp(0.85f, 1.35f, level);
    }

    public void StopEngine()
    {
        if (_enginePlayer is not null && _enginePlayer.Playing)
            _enginePlayer.Stop();
    }

    private void OnGameStateChanged(Game.GameState previous, Game.GameState current)
    {
        switch (current)
        {
            case Game.GameState.Menu:
                _activePlanet = null;
                StopEngine();
                PlayMusic(_initialMusic);
                break;
            case Game.GameState.Cinematic:
                StopEngine();
                StopMusic();
                break;
            case Game.GameState.Space:
                _activePlanet = null;
                // GDD 7.3: no music in space, only the ship engine modulated by speed.
                StopMusic();
                SetEngineLevel(0f);
                break;
            case Game.GameState.Planet:
                StopEngine();
                if (_activePlanet is { } planet)
                    PlayPlanetMusic(planet);
                break;
            case Game.GameState.Paused:
                StopEngine();
                if (_currentMusic is not null && _musicPlayer.Playing)
                    FadeMusicVolume(_currentMusic.VolumeDb - 8f);
                break;
        }
    }

    private void FadeMusicVolume(float targetDb)
    {
        _fadeTween?.Kill();
        _fadeTween = CreateTween();
        _fadeTween.TweenProperty(_musicPlayer, "volume_db", targetDb, MusicFadeSeconds);
    }

    private void OnMusicFinished()
    {
        if (_currentMusic is not null && IsInsideTree())
            _musicPlayer.Play();
    }

    private void OnEngineFinished()
    {
        if (IsInstanceValid(GameManager.Instance) && GameManager.Instance.State == Game.GameState.Space)
            _enginePlayer?.Play();
    }
}
