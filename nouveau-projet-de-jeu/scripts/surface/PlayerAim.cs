#nullable enable
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>What the player's RayCast3D found this frame (GDD 5.2): the point, the ground's normal, the building aimed at.</summary>
public readonly record struct PlayerAim(bool Hit, Vector3 Point, Vector3 Normal, PlacedBuilding? Building, bool NearShip);
