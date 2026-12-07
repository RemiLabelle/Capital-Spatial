#nullable enable
using Godot;

namespace CapitalSpatial.Audio;

public sealed class AudioPlayerPool
{
    private readonly AudioStreamPlayer3D[] _players;
    private int _next;

    // Made by Claude.
    public AudioPlayerPool(Node owner, StringName bus, int size)
    {
        _players = new AudioStreamPlayer3D[size];
        for (int i = 0; i < size; i++)
        {
            _players[i] = new AudioStreamPlayer3D { Bus = bus };
            owner.AddChild(_players[i]);
        }
    }

    // Made by Claude.
    public void Play(AudioCue? cue, Vector3 position)
    {
        if (cue?.Stream is null)
            return;

        AudioStreamPlayer3D player = Acquire();
        player.Stop();
        player.GlobalPosition = position;
        player.Stream = cue.Stream;
        player.VolumeDb = cue.VolumeDb;
        player.MaxDb = cue.VolumeDb;
        player.PitchScale = 1f + (float)GD.RandRange(-cue.PitchVariation, cue.PitchVariation);
        player.Play();
    }

    // Made by Claude.
    private AudioStreamPlayer3D Acquire()
    {
        foreach (AudioStreamPlayer3D player in _players)
        {
            if (!player.Playing)
                return player;
        }
        _next = (_next + 1) % _players.Length;
        return _players[_next];
    }
}
