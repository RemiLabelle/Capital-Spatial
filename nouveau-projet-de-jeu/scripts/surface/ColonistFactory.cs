#nullable enable
using CapitalSpatial.Colony.Model;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>Factory pattern (GDD 5.7): the one place a colonist's body is made.</summary>
public static class ColonistFactory
{
    const string ModelPath = "res://assets/characters/npc_miner/npc_miner.tscn";

    public static ColonistNode Create(ColonistRecord record, PlanetSession session)
    {
        var node = new ColonistNode();
        node.Setup(record, session, ResourceLoader.Load<PackedScene>(ModelPath).Instantiate<Node3D>());
        return node;
    }
}
