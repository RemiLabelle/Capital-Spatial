using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>The seeded noise every shake and flicker of the cutscene reads: the same keys always wobble the same.</summary>
public static class SeededNoise
{
    /// <summary>Simplex noise at frequency 1 for the seed: read it at a position and a row, between -1 and 1.</summary>
    // Made by Claude.
    public static FastNoiseLite Simplex(int seed) => new()
    {
        Seed = seed,
        NoiseType = FastNoiseLite.NoiseTypeEnum.Simplex,
        Frequency = 1f,
    };
}
