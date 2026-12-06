#nullable enable
using Godot;

namespace CapitalSpatial.Audio;

[GlobalClass]
public partial class AudioCue : Resource
{
    [Export] public AudioStream? Stream { get; set; }
    [Export] public float VolumeDb { get; set; }
    [Export] public float PitchVariation { get; set; }
}
