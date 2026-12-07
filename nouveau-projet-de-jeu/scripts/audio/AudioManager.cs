#nullable enable
using Godot;

namespace CapitalSpatial.Audio;

public partial class AudioManager : Node
{
    private const int EffectPoolSize = 8;
    private static readonly StringName MusicBus = "Music";
    private static readonly StringName SfxBus = "SFX";

    public static AudioManager Instance { get; private set; } = null!;

    [Export] private AudioStreamPlayer _musicPlayer = null!;
    [Export] private AudioCue? _initialMusic;

    private AudioPlayerPool _effects = null!;

    // Made by Claude.
    public override void _Ready()
    {
        Instance = this;
        _musicPlayer.Bus = MusicBus;
        _effects = new AudioPlayerPool(this, SfxBus, EffectPoolSize);
        PlayMusic(_initialMusic);
    }

    // Made by Claude.
    public void PlayMusic(AudioCue? cue)
    {
        if (cue?.Stream is null)
            return;

        _musicPlayer.Stream = cue.Stream;
        _musicPlayer.VolumeDb = cue.VolumeDb;
        _musicPlayer.Play();
    }

    // Made by Claude.
    public void StopMusic() => _musicPlayer.Stop();

    // Made by Claude.
    public void PlayEffect(AudioCue? cue, Vector3 position) => _effects.Play(cue, position);
}
