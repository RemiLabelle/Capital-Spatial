#nullable enable
using System.Collections.Generic;

namespace CapitalSpatial.Colony.Model;

/// <summary>Serializable snapshot of the entire game for disk persistence (user://capital_spatial_save.json).</summary>
public sealed class GameSaveData
{
    public int Version { get; set; } = 1;
    public float PlaySeconds { get; set; }
    public bool Won { get; set; }
    public bool Lost { get; set; }
    public int? LostPlanet { get; set; }
    public int Batteries { get; set; }
    public bool EveEntrySeen { get; set; }
    public int CheckpointPlanet { get; set; }
    public float[] ShipPosition { get; set; } = new float[3];
    public float[] ShipRotation { get; set; } = new float[3];
    public PlanetSaveData Eve { get; set; } = new();
    public PlanetSaveData Adam { get; set; } = new();
    public List<ShipmentSaveData> Shipments { get; set; } = new();
}

public sealed class PlanetSaveData
{
    public bool Founded { get; set; }
    public bool EverHadColonist { get; set; }
    public float ArrivalClock { get; set; }
    public float EventCountdown { get; set; } = -1f;
    public int NextBuildingId { get; set; } = 1;
    public int NextColonistId { get; set; } = 1;
    public float ExtractionBonus { get; set; }
    public int ColonistHpBonus { get; set; }
    public float BuildingHpBonus { get; set; }
    public Dictionary<int, int> Stock { get; set; } = new();
    public List<BuildingSaveData> Buildings { get; set; } = new();
    public List<ColonistSaveData> Colonists { get; set; } = new();
    public ClimateEventSaveData? Event { get; set; }
    public List<MaterialPickupSaveData> MaterialPickups { get; set; } = new();
    public List<RepairKitSaveData> RepairKits { get; set; } = new();
}

public sealed class BuildingSaveData
{
    public int Id { get; set; }
    public int Kind { get; set; }
    public float X { get; set; }
    public float Z { get; set; }
    public float Rotation { get; set; }
    public int Hp { get; set; }
    public int MaxHp { get; set; }
    public int? Deposit { get; set; }
    public int Setting { get; set; } = -1;
    public float Progress { get; set; }
    public float Wear { get; set; }
    public bool Cooking { get; set; }
    public List<int> Workers { get; set; } = new();
}

public sealed class ColonistSaveData
{
    public int Id { get; set; }
    public float X { get; set; }
    public float Z { get; set; }
    public float Hp { get; set; }
    public int HouseId { get; set; } = -1;
    public int PostId { get; set; } = -1;
    public int State { get; set; }
    public float Heat { get; set; }
    public bool Inside { get; set; }
}

public sealed class ClimateEventSaveData
{
    public int Kind { get; set; }
    public float X { get; set; }
    public float Z { get; set; }
    public int Phase { get; set; }
    public float Clock { get; set; }
}

public sealed class ShipmentSaveData
{
    public int To { get; set; }
    public int Kind { get; set; }
    public int Amount { get; set; }
    public float Remaining { get; set; }
}

public sealed class MaterialPickupSaveData
{
    public float X { get; set; }
    public float Z { get; set; }
    public int Iron { get; set; }
    public int Plastic { get; set; }
}

public sealed class RepairKitSaveData
{
    public float X { get; set; }
    public float Z { get; set; }
}
