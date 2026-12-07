#nullable enable
using System;
using System.Collections.Generic;
using CapitalSpatial.Colony.Model;
using CapitalSpatial.Hud;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// Fixed-size Object Pool pattern (GDD table 12): pre-allocates <see cref="MaterialPickup"/> and
/// <see cref="RepairKitPickup"/> instances via <see cref="PickupFactory"/> and recycles them on collection.
/// When the pool is full, the oldest active drop on the ground is recycled for the new drop (zero runtime allocations).
/// </summary>
public partial class PickupPool : Node3D
{
    [Export] public int MaterialPoolSize { get; set; } = 16;
    [Export] public int RepairKitPoolSize { get; set; } = 8;

    readonly Queue<MaterialPickup> _availableMaterials = new();
    readonly LinkedList<MaterialPickup> _activeMaterials = new();
    readonly List<MaterialPickup> _allMaterials = new();

    readonly Queue<RepairKitPickup> _availableKits = new();
    readonly LinkedList<RepairKitPickup> _activeKits = new();
    readonly List<RepairKitPickup> _allKits = new();

    bool _initialized;

    public int ActiveMaterials => _activeMaterials.Count;
    public int ActiveRepairKits => _activeKits.Count;

    public override void _Ready()
    {
        Name = "PickupPool";
        EnsureInitialized();
    }

    void EnsureInitialized()
    {
        if (_initialized) return;
        _initialized = true;
        for (int i = 0; i < MaterialPoolSize; i++)
        {
            var pickup = PickupFactory.CreatePooledMaterials(i);
            AddChild(pickup);
            _allMaterials.Add(pickup);
            _availableMaterials.Enqueue(pickup);
        }
        for (int i = 0; i < RepairKitPoolSize; i++)
        {
            var kit = PickupFactory.CreatePooledRepairKit(i);
            AddChild(kit);
            _allKits.Add(kit);
            _availableKits.Enqueue(kit);
        }
    }

    /// <summary>Acquires an inactive material drop, or recycles the oldest active one if the pool is full.</summary>
    public MaterialPickup? SpawnMaterials(Hud.Model.Planet planet, int iron, int plastic, Vector3 at, GameHudFeed? feed)
    {
        EnsureInitialized();
        MaterialPickup pickup;
        if (_availableMaterials.Count > 0)
        {
            pickup = _availableMaterials.Dequeue();
        }
        else if (_activeMaterials.First is { } oldest)
        {
            pickup = oldest.Value;
            _activeMaterials.RemoveFirst();
            pickup.Deactivate();
        }
        else
        {
            return null;
        }

        _activeMaterials.AddLast(pickup);
        pickup.Activate(planet, iron, plastic, at, feed, ReleaseMaterial);
        return pickup;
    }

    /// <summary>Acquires an inactive repair kit, or recycles the oldest active one if the pool is full.</summary>
    public RepairKitPickup? SpawnRepairKit(Hud.Model.Planet planet, Vector3 at, GameHudFeed? feed)
    {
        EnsureInitialized();
        RepairKitPickup kit;
        if (_availableKits.Count > 0)
        {
            kit = _availableKits.Dequeue();
        }
        else if (_activeKits.First is { } oldest)
        {
            kit = oldest.Value;
            _activeKits.RemoveFirst();
            kit.Deactivate();
        }
        else
        {
            return null;
        }

        _activeKits.AddLast(kit);
        kit.Activate(planet, at, feed, ReleaseRepairKit);
        return kit;
    }

    /// <summary>Re-snaps all currently active pooled pickups to terrain height (when returning to a planet).</summary>
    public void ResnapActive(Func<float, float, float> groundY)
    {
        foreach (var mat in _activeMaterials)
            if (IsInstanceValid(mat))
                mat.Position = new Vector3(mat.Position.X, groundY(mat.Position.X, mat.Position.Z) + 0.3f, mat.Position.Z);
        foreach (var kit in _activeKits)
            if (IsInstanceValid(kit))
                kit.Position = new Vector3(kit.Position.X, groundY(kit.Position.X, kit.Position.Z) + 0.3f, kit.Position.Z);
    }

    /// <summary>Returns all active pickups to the pool (used when restoring a saved game).</summary>
    public void ReleaseAll()
    {
        EnsureInitialized();
        _activeMaterials.Clear();
        _availableMaterials.Clear();
        foreach (var mat in _allMaterials)
        {
            mat.Deactivate();
            _availableMaterials.Enqueue(mat);
        }
        _activeKits.Clear();
        _availableKits.Clear();
        foreach (var kit in _allKits)
        {
            kit.Deactivate();
            _availableKits.Enqueue(kit);
        }
    }

    /// <summary>Captures all currently active pooled pickups for disk persistence.</summary>
    public void ExportActive(PlanetSaveData target)
    {
        foreach (var mat in _activeMaterials)
        {
            if (mat.IsActive && IsInstanceValid(mat))
                target.MaterialPickups.Add(new MaterialPickupSaveData { X = mat.Position.X, Z = mat.Position.Z, Iron = mat.Iron, Plastic = mat.Plastic });
        }
        foreach (var kit in _activeKits)
        {
            if (kit.IsActive && IsInstanceValid(kit))
                target.RepairKits.Add(new RepairKitSaveData { X = kit.Position.X, Z = kit.Position.Z });
        }
    }

    void ReleaseMaterial(MaterialPickup pickup)
    {
        if (!IsInstanceValid(pickup) || pickup.IsActive) return;
        _activeMaterials.Remove(pickup);
        _availableMaterials.Enqueue(pickup);
    }

    void ReleaseRepairKit(RepairKitPickup kit)
    {
        if (!IsInstanceValid(kit) || kit.IsActive) return;
        _activeKits.Remove(kit);
        _availableKits.Enqueue(kit);
    }
}
