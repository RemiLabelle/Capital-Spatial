#nullable enable
using System;
using System.Collections.Generic;
using System.Linq;
using CapitalSpatial.Hud.Model;

namespace CapitalSpatial.Colony.Model;

/// <summary>
/// One planet's colony, simulated without the engine: its stock, buildings, colonists, climate events and cargoes.
/// Observer pattern: every change is an event; nodes, HUD and audio listen, and none of them is known here.
/// The GDD keeps both planets running while the player is elsewhere, so the simulation ticks whatever the zone.
/// </summary>
public sealed class PlanetColony
{
    readonly Random _random;
    readonly Dictionary<ResourceKind, int> _stock = new();
    readonly List<BuildingRecord> _buildings = new();
    readonly List<ColonistRecord> _colonists = new();
    readonly List<DepositSpot> _deposits = new();
    readonly List<(float X, float Z)> _spawns = new();
    float _arrivalClock;
    float _eventCountdown = -1f;
    int _nextBuildingId = 1;
    int _nextColonistId = 1;
    bool _everHadColonist;
    float _extractionBonus;
    int _colonistHpBonus;
    float _buildingHpBonus;

    // Made by Claude.
    public PlanetColony(Planet planet, Random random)
    {
        Planet = planet;
        _random = random;
    }

    public Planet Planet { get; }
    public bool Founded { get; private set; }
    public IReadOnlyList<BuildingRecord> Buildings => _buildings;
    public IReadOnlyList<ColonistRecord> Colonists => _colonists;
    public ClimateEventRecord? Event { get; private set; }
    public IReadOnlyList<DepositSpot> Deposits => _deposits;
    public int Population => _colonists.Count;
    public int Places => _buildings.Count(b => b.Kind == BuildingKind.House && !b.Destroyed) * ColonyRules.HouseCapacity;
    public int Capacity => Stocks.BaseCapacity + Stocks.BaseCapacity * _buildings.Count(b => b.Kind == BuildingKind.Storage && !b.Destroyed);
    public bool HasLost => _everHadColonist && _colonists.Count == 0;
    public float ColonistMaxHp => ColonyRules.ColonistMaxHp + _colonistHpBonus;

    public event Action<ResourceKind, int>? StockChanged;
    public event Action? CapacityChanged;
    public event Action? PopulationChanged;
    public event Action<BuildingRecord>? BuildingPlaced;
    public event Action<BuildingRecord>? BuildingHurt;
    public event Action<BuildingRecord>? BuildingDestroyed;
    public event Action<ColonistRecord>? ColonistArrived;
    public event Action<ColonistRecord>? ColonistDied;
    public event Action<float, float, int, int>? MaterialsDropped;
    public event Action<float, float>? RepairKitDropped;
    public event Action<ClimateEventRecord>? EventStarted;
    public event Action<ClimateEventRecord>? EventPhaseChanged;
    public event Action<ClimateEventRecord>? EventEnded;
    public event Action<BuildingRecord, ResourceKind, int>? Produced;

    /// <summary>The deposits the level has, so that an extractor knows what it stands on.</summary>
    // Made by Claude.
    public void SetDeposits(IEnumerable<DepositSpot> deposits)
    {
        _deposits.Clear();
        _deposits.AddRange(deposits);
    }

    /// <summary>Where the eruption's zone is centred, if the planet has a volcano.</summary>
    // Made by Claude.
    public (float X, float Z)? EruptionSpawn { get; set; }

    /// <summary>Where a climate event may appear (Marker3D points of the level).</summary>
    // Made by Claude.
    public void SetEventSpawns(IEnumerable<(float X, float Z)> spawns)
    {
        _spawns.Clear();
        _spawns.AddRange(spawns);
    }

    // Made by Claude.
    public int Amount(ResourceKind kind) => _stock.GetValueOrDefault(kind);

    /// <summary>Adds up to the capacity; returns what was kept.</summary>
    // Made by Claude.
    public int Add(ResourceKind kind, int amount)
    {
        int kept = Math.Max(0, Math.Min(amount, Capacity - Amount(kind)));
        if (kept > 0) Set(kind, Amount(kind) + kept);
        return kept;
    }

    // Made by Claude.
    public bool Take(ResourceKind kind, int amount)
    {
        if (Amount(kind) < amount) return false;
        Set(kind, Amount(kind) - amount);
        return true;
    }

    // Made by Claude.
    void Set(ResourceKind kind, int amount)
    {
        _stock[kind] = amount;
        StockChanged?.Invoke(kind, amount);
    }

    /// <summary>The start of GDD 5.4: Ève's starting stock and house, Adam's cargo dropped by Neon.</summary>
    // Made by Claude.
    public void Found(float startX, float startZ)
    {
        if (Founded) return;
        Founded = true;
        _eventCountdown = ColonyRules.FirstEventDelay;
        if (Planet == Planet.Eve)
        {
            // The GDD's 120 iron is over the base capacity of 100: the start stock is given as it is, and extraction
            // waits until the player has spent it under the capacity.
            Set(ResourceKind.Fe, 120);
            Set(ResourceKind.Pl, 40);
            Set(ResourceKind.Pe, 20);
            var house = PlaceBuilding(BuildingKind.House, startX, startZ, 0f, null);
            for (int i = 0; i < ColonyRules.StartingColonists; i++)
                SpawnColonist(house);
        }
        else
        {
            Set(ResourceKind.Fe, 100);
            Set(ResourceKind.Pl, 40);
        }
    }

    // Made by Claude.
    public PlacementCheck Check(BuildingKind kind, float x, float z)
    {
        if (Planet == Planet.Eve)
        {
            int island = IslandOf(x, z);
            if (island != 0)
            {
                if (PortOn(0) is null)
                    return new(Placement.PortRequired, null);
                if (kind != BuildingKind.Port && PortOn(island) is null)
                    return new(Placement.IslandPortRequired, null);
            }
        }
        var cost = Buildings_Cost(kind);
        if (_stock.GetValueOrDefault(ResourceKind.Fe) < cost.Iron || _stock.GetValueOrDefault(ResourceKind.Pl) < cost.Plastic)
            return new(Placement.NotEnoughMaterials, null);
        if (_buildings.Any(b => !b.Destroyed && Dist(b.X, b.Z, x, z) < ColonyRules.BuildingSpacing))
            return new(Placement.Overlap, null);
        if (kind != BuildingKind.Extractor) return new(Placement.Valid, null);
        var deposit = _deposits.Where(d => Dist(d.X, d.Z, x, z) <= ColonyRules.DepositReach)
            .OrderBy(d => Dist(d.X, d.Z, x, z)).Select(d => (ResourceKind?)d.Kind).FirstOrDefault();
        return deposit is null ? new(Placement.OffDeposit, null) : new(Placement.Valid, deposit);
    }

    // Made by Claude.
    static Cost Buildings_Cost(BuildingKind kind) => Hud.Model.Buildings.Of(kind).Cost;

    /// <summary>Places a building if the check is valid: pays, records, announces. Null otherwise; nothing is spent.</summary>
    // Made by Claude.
    public BuildingRecord? Place(BuildingKind kind, float x, float z, float rotation)
    {
        var check = Check(kind, x, z);
        if (check.Result != Placement.Valid) return null;
        var cost = Buildings_Cost(kind);
        Take(ResourceKind.Fe, cost.Iron);
        Take(ResourceKind.Pl, cost.Plastic);
        return PlaceBuilding(kind, x, z, rotation, check.Deposit);
    }

    // Made by Claude.
    BuildingRecord PlaceBuilding(BuildingKind kind, float x, float z, float rotation, ResourceKind? deposit)
    {
        int baseHp = Hud.Model.Buildings.Of(kind).MaxHp;
        int maxHp = (int)Math.Round(baseHp * (1f + _buildingHpBonus));
        var record = new BuildingRecord { Id = _nextBuildingId++, Kind = kind, X = x, Z = z, Rotation = rotation, Hp = maxHp, MaxHp = maxHp, Deposit = deposit };
        _buildings.Add(record);
        BuildingPlaced?.Invoke(record);
        if (kind == BuildingKind.Storage) CapacityChanged?.Invoke();
        if (kind == BuildingKind.House) PopulationChanged?.Invoke();
        return record;
    }

    // Made by Claude.
    public BuildingRecord? BuildingById(int id) => _buildings.FirstOrDefault(b => b.Id == id && !b.Destroyed);

    /// <summary>Damage to a building; at 0 it collapses and leaves half its cost on the ground. Nothing for a destroyed one.</summary>
    // Made by Claude.
    public void DamageBuilding(int id, float amount)
    {
        var building = BuildingById(id);
        if (building is null || amount <= 0) return;
        // Damage is fractional (a storm hurts per frame): the building keeps the remainder until it adds up to a point.
        building.Wear += amount;
        int whole = (int)building.Wear;
        if (whole == 0) return;
        building.Wear -= whole;
        building.Hp = Math.Max(0, building.Hp - whole);
        BuildingHurt?.Invoke(building);
        if (building.Hp > 0) return;
        Collapse(building);
    }

    // Made by Claude.
    void Collapse(BuildingRecord building)
    {
        var half = Hud.Model.Buildings.Of(building.Kind).Cost.Half;
        foreach (var worker in building.Workers.ToList()) ReleasePost(worker);
        _buildings.Remove(building);
        BuildingDestroyed?.Invoke(building);
        if (half.Iron + half.Plastic > 0) MaterialsDropped?.Invoke(building.X, building.Z, half.Iron, half.Plastic);
        if (building.Kind == BuildingKind.Storage)
        {
            CapacityChanged?.Invoke();
            foreach (var kind in _stock.Keys.ToList())
                if (_stock[kind] > Capacity) Set(kind, Capacity);
        }
        if (building.Kind == BuildingKind.House)
        {
            foreach (var colonist in _colonists.Where(c => c.HouseId == building.Id).ToList())
                Kill(colonist);
            PopulationChanged?.Invoke();
        }
    }

    // Made by Claude.
    void ReleasePost(int colonistId)
    {
        var colonist = _colonists.FirstOrDefault(c => c.Id == colonistId);
        if (colonist is null) return;
        colonist.PostId = -1;
        if (colonist.State is ColonistState.Moving or ColonistState.Working)
            colonist.State = ColonistState.Idle;
    }

    // Made by Claude.
    public void CollectMaterials(int iron, int plastic)
    {
        Add(ResourceKind.Fe, iron);
        Add(ResourceKind.Pl, plastic);
    }

    // Made by Claude.
    public void UseRepairKit(float x, float z)
    {
        foreach (var building in _buildings.Where(b => Dist(b.X, b.Z, x, z) <= ColonyRules.RepairKitReach))
        {
            building.Hp = Math.Min(building.MaxHp, building.Hp + ColonyRules.RepairKitHeal);
            BuildingHurt?.Invoke(building);
        }
    }

    // Made by Claude.
    public void ApplyResearch(Research research)
    {
        _extractionBonus = research == Research.Extraction ? ColonyRules.ResearchBonus : 0f;
        _colonistHpBonus = research == Research.ColonistHp ? ColonyRules.ResearchColonistHp : 0;
        float buildingBonus = research == Research.BuildingHp ? ColonyRules.ResearchBonus : 0f;
        if (buildingBonus == _buildingHpBonus) return;
        _buildingHpBonus = buildingBonus;
        foreach (var building in _buildings)
        {
            int maxHp = (int)Math.Round(Hud.Model.Buildings.Of(building.Kind).MaxHp * (1f + _buildingHpBonus));
            building.Hp = Math.Min(maxHp, building.Hp + Math.Max(0, maxHp - building.MaxHp));
            building.MaxHp = maxHp;
            BuildingHurt?.Invoke(building);
        }
    }

    // Made by Claude.
    public void Tick(float dt)
    {
        if (!Founded) return;
        TickArrivals(dt);
        TickEvent(dt);
        foreach (var colonist in _colonists.ToList()) TickColonist(colonist, dt);
        foreach (var building in _buildings.ToList()) TickBuilding(building, dt);
    }

    // Made by Claude.
    void TickArrivals(float dt)
    {
        var house = _buildings.FirstOrDefault(b => b.Kind == BuildingKind.House && Residents(b.Id) < ColonyRules.HouseCapacity);
        if (house is null) { _arrivalClock = 0f; return; }
        _arrivalClock += dt;
        if (_arrivalClock < ColonyRules.ArrivalSeconds) return;
        _arrivalClock = 0f;
        SpawnColonist(house);
    }

    // Made by Claude.
    int Residents(int houseId) => _colonists.Count(c => c.HouseId == houseId);

    // Made by Claude.
    ColonistRecord SpawnColonist(BuildingRecord house)
    {
        var colonist = new ColonistRecord { Id = _nextColonistId++, X = house.X, Z = house.Z, Hp = ColonistMaxHp, HouseId = house.Id, Inside = true };
        _colonists.Add(colonist);
        _everHadColonist = true;
        ColonistArrived?.Invoke(colonist);
        PopulationChanged?.Invoke();
        return colonist;
    }

    // Made by Claude.
    void TickColonist(ColonistRecord colonist, float dt)
    {
        if (Planet == Planet.Adam && !colonist.Inside) Heat(colonist, dt);
        if (colonist.Hp <= 0) { Kill(colonist); return; }
        if (Event is { Phase: EventPhase.Warning or EventPhase.Active } e) ShelterFrom(colonist, e);
        else if (colonist.State == ColonistState.Sheltering) colonist.State = ColonistState.Idle;
        switch (colonist.State)
        {
            case ColonistState.Idle: Seek(colonist); break;
            case ColonistState.Moving: Walk(colonist, dt, colonist.PostId); break;
            case ColonistState.Working: Work(colonist); break;
            case ColonistState.Resting: Rest(colonist, dt); break;
            case ColonistState.Sheltering: Hide(colonist, dt); break;
        }
    }

    // Made by Claude.
    void Heat(ColonistRecord colonist, float dt)
    {
        colonist.Heat += dt;
        while (colonist.Heat >= ColonyRules.HeatSeconds) { colonist.Heat -= ColonyRules.HeatSeconds; colonist.Hp -= 1f; }
    }

    // Made by Claude.
    void Kill(ColonistRecord colonist)
    {
        ReleasePost(colonist.Id);
        foreach (var b in _buildings) b.Workers.Remove(colonist.Id);
        _colonists.Remove(colonist);
        ColonistDied?.Invoke(colonist);
        PopulationChanged?.Invoke();
    }

    /// <summary>Identifies which island on Ève a point lies on (0 = main, 1 = NE graphite, 2 = SE cobalt); Adam is 0.</summary>
    public int IslandOf(float x, float z)
    {
        if (Planet != Planet.Eve) return 0;
        if (x >= 18f && z <= -25f) return 1;
        if (x >= 18f && z >= 25f) return 2;
        return 0;
    }

    BuildingRecord? PortOn(int island) =>
        _buildings.FirstOrDefault(b => b.Kind == BuildingKind.Port && !b.Destroyed && IslandOf(b.X, b.Z) == island);

    /// <summary>True when a colonist can travel between two points without crossing deep water (GDD 5.3: requires a Port on both islands on Ève).</summary>
    public bool CanReach(float fromX, float fromZ, float toX, float toZ)
    {
        if (Planet != Planet.Eve) return true;
        int fromIsland = IslandOf(fromX, fromZ), toIsland = IslandOf(toX, toZ);
        return fromIsland == toIsland || (PortOn(fromIsland) is not null && PortOn(toIsland) is not null);
    }

    // Made by Claude.
    void Seek(ColonistRecord colonist)
    {
        if (colonist.Hp < ColonyRules.ColonistRestBelow) { GoHome(colonist); return; }
        var post = _buildings.Where(b => b.Posts > b.Workers.Count && IsStaffed(b) && CanReach(colonist.X, colonist.Z, b.X, b.Z))
            .OrderBy(b => HasInputs(b) ? 0 : 1).ThenBy(b => TravelDist(colonist.X, colonist.Z, b.X, b.Z)).FirstOrDefault();
        if (post is null) return;
        post.Workers.Add(colonist.Id);
        colonist.PostId = post.Id;
        colonist.State = ColonistState.Moving;
        colonist.Inside = false;
    }

    // Effective walking distance, accounting for Adam's Hangar shuttle shortcut when >= 2 Hangars stand.
    float TravelDist(float fromX, float fromZ, float toX, float toZ)
    {
        float direct = Dist(fromX, fromZ, toX, toZ);
        if (Planet != Planet.Adam || !TryGetHangarShortcut(fromX, fromZ, toX, toZ, out var departure, out var arrival))
            return direct;
        return Dist(fromX, fromZ, departure.X, departure.Z) + Dist(arrival.X, arrival.Z, toX, toZ);
    }

    bool TryGetHangarShortcut(float fromX, float fromZ, float toX, float toZ, out BuildingRecord departure, out BuildingRecord arrival)
    {
        departure = null!;
        arrival = null!;
        var hangars = _buildings.Where(b => b.Kind == BuildingKind.Hangar && !b.Destroyed).ToList();
        if (hangars.Count < 2) return false;
        var nearFrom = hangars.OrderBy(h => Dist(fromX, fromZ, h.X, h.Z)).First();
        var nearTo = hangars.OrderBy(h => Dist(toX, toZ, h.X, h.Z)).First();
        if (nearFrom.Id == nearTo.Id) return false;
        float direct = Dist(fromX, fromZ, toX, toZ);
        float viaHangars = Dist(fromX, fromZ, nearFrom.X, nearFrom.Z) + Dist(nearTo.X, nearTo.Z, toX, toZ);
        if (viaHangars + 4f >= direct) return false;
        departure = nearFrom;
        arrival = nearTo;
        return true;
    }

    // A refinery whose inputs are in stock is worth a colonist first (a deviation from « nearest post » that keeps a
    // starved colony from locking itself: no plastic, so no one to make plastic).
    // Made by Claude.
    bool HasInputs(BuildingRecord b) => b.Kind == BuildingKind.Refinery && b.Setting >= 0
        && Recipes.Of((Recipe)b.Setting).Inputs.All(q => Amount(q.Kind) >= q.Amount);

    // An extractor works on a deposit; a refinery waits until a recipe is chosen.
    // Made by Claude.
    static bool IsStaffed(BuildingRecord b) => b.Kind == BuildingKind.Extractor || (b.Kind == BuildingKind.Refinery && b.Setting >= 0);

    // Made by Claude.
    void Walk(ColonistRecord colonist, float dt, int targetId)
    {
        var target = BuildingById(targetId);
        if (target is null || !CanReach(colonist.X, colonist.Z, target.X, target.Z))
        {
            target?.Workers.Remove(colonist.Id);
            colonist.PostId = -1;
            colonist.State = ColonistState.Idle;
            return;
        }
        if (!StepTowardReachable(colonist, target.X, target.Z, dt)) return;
        colonist.State = ColonistState.Working;
    }

    /// <summary>Moves toward a reachable destination, routing via Ports on Ève or Hangar shuttles on Adam.</summary>
    bool StepTowardReachable(ColonistRecord colonist, float x, float z, float dt)
    {
        if (Planet == Planet.Eve)
        {
            int fromIsland = IslandOf(colonist.X, colonist.Z), toIsland = IslandOf(x, z);
            if (fromIsland != toIsland)
            {
                var departure = PortOn(fromIsland);
                var arrival = PortOn(toIsland);
                if (departure is null || arrival is null) return false;
                if (StepToward(colonist, departure.X, departure.Z, dt))
                {
                    colonist.X = arrival.X;
                    colonist.Z = arrival.Z;
                }
                return false;
            }
        }
        else if (Planet == Planet.Adam && TryGetHangarShortcut(colonist.X, colonist.Z, x, z, out var depHangar, out var arrHangar))
        {
            if (StepToward(colonist, depHangar.X, depHangar.Z, dt))
            {
                colonist.X = arrHangar.X;
                colonist.Z = arrHangar.Z;
            }
            return false;
        }
        return StepToward(colonist, x, z, dt);
    }

    // Moves at the colonist speed (the facade for NavigationAgent3D: straight line); true on arrival.
    // Made by Claude.
    static bool StepToward(ColonistRecord colonist, float x, float z, float dt)
    {
        float dx = x - colonist.X, dz = z - colonist.Z;
        float distance = MathF.Sqrt(dx * dx + dz * dz);
        float step = ColonyRules.ColonistSpeed * dt;
        if (distance <= step || distance < 0.01f) { colonist.X = x; colonist.Z = z; return true; }
        colonist.X += dx / distance * step;
        colonist.Z += dz / distance * step;
        return false;
    }

    // Made by Claude.
    void Work(ColonistRecord colonist)
    {
        if (colonist.Hp < ColonyRules.ColonistRestBelow)
        {
            ReleasePost(colonist.Id);
            foreach (var b in _buildings) b.Workers.Remove(colonist.Id);
            GoHome(colonist);
        }
    }

    // Made by Claude.
    void GoHome(ColonistRecord colonist)
    {
        colonist.State = ColonistState.Resting;
        colonist.PostId = -1;
        colonist.Inside = false;
    }

    // Made by Claude.
    BuildingRecord? HouseOf(ColonistRecord colonist)
    {
        var own = BuildingById(colonist.HouseId);
        if (own is not null && CanReach(colonist.X, colonist.Z, own.X, own.Z)) return own;
        return _buildings.Where(b => b.Kind == BuildingKind.House && CanReach(colonist.X, colonist.Z, b.X, b.Z))
            .OrderBy(b => Dist(b.X, b.Z, colonist.X, colonist.Z)).FirstOrDefault();
    }

    // Made by Claude.
    void Rest(ColonistRecord colonist, float dt)
    {
        var house = HouseOf(colonist);
        if (house is null) { colonist.State = ColonistState.Idle; return; }
        if (!colonist.Inside)
        {
            if (!StepTowardReachable(colonist, house.X, house.Z, dt)) return;
            colonist.Inside = true;
        }
        colonist.Hp = Math.Min(ColonistMaxHp, colonist.Hp + ColonyRules.ColonistRestRate * dt);
        if (colonist.Hp >= ColonistMaxHp) colonist.State = ColonistState.Idle;
    }

    // Made by Claude.
    void ShelterFrom(ColonistRecord colonist, ClimateEventRecord e)
    {
        if (colonist.State == ColonistState.Sheltering) return;
        if (colonist.Inside || Dist(colonist.X, colonist.Z, e.X, e.Z) > ColonyRules.ZoneRadius + 2f) return;
        ReleasePost(colonist.Id);
        foreach (var b in _buildings) b.Workers.Remove(colonist.Id);
        colonist.PostId = -1;
        colonist.State = ColonistState.Sheltering;
    }

    // The nearest reachable house outside the threatened zone, or any reachable house; stays put when there is none.
    // Made by Claude.
    void Hide(ColonistRecord colonist, float dt)
    {
        if (colonist.Inside) return;
        var e = Event;
        var houses = _buildings.Where(b => b.Kind == BuildingKind.House && CanReach(colonist.X, colonist.Z, b.X, b.Z)).ToList();
        var safe = houses.Where(h => e is null || Dist(h.X, h.Z, e.X, e.Z) > ColonyRules.ZoneRadius)
            .OrderBy(h => Dist(h.X, h.Z, colonist.X, colonist.Z)).FirstOrDefault()
            ?? houses.OrderBy(h => Dist(h.X, h.Z, colonist.X, colonist.Z)).FirstOrDefault();
        if (safe is null) return;
        if (StepTowardReachable(colonist, safe.X, safe.Z, dt)) colonist.Inside = true;
    }

    // Made by Claude.
    void TickBuilding(BuildingRecord building, float dt)
    {
        if (building.Destroyed) return;
        bool staffed = building.Workers.Any(id => _colonists.Any(c => c.Id == id && c.State == ColonistState.Working));
        if (building.Kind == BuildingKind.Extractor && staffed) Extract(building, dt);
        else if (building.Kind == BuildingKind.Refinery && staffed) Refine(building, dt);
    }

    // Made by Claude.
    void Extract(BuildingRecord building, float dt)
    {
        if (building.Deposit is not { } kind) return;
        int workers = _colonists.Count(c => building.Workers.Contains(c.Id) && c.State == ColonistState.Working);
        if (Amount(kind) >= Capacity) return;
        building.Progress += dt * workers * (1f + _extractionBonus);
        while (building.Progress >= ColonyRules.ExtractionSeconds && Amount(kind) < Capacity)
        {
            building.Progress -= ColonyRules.ExtractionSeconds;
            Add(kind, 1);
            Produced?.Invoke(building, kind, 1);
        }
    }

    // Made by Claude.
    void Refine(BuildingRecord building, float dt)
    {
        if (building.Setting < 0) return;
        var recipe = Recipes.Of((Recipe)building.Setting);
        if (!building.Cooking)
        {
            if (recipe.Inputs.Any(q => Amount(q.Kind) < q.Amount)) return;
            foreach (var q in recipe.Inputs) Take(q.Kind, q.Amount);
            building.Cooking = true;
            building.Progress = 0f;
        }
        building.Progress += dt * (1f + _extractionBonus);
        if (building.Progress < recipe.Seconds || Amount(recipe.Output.Kind) >= Capacity) return;
        building.Cooking = false;
        building.Progress = 0f;
        Add(recipe.Output.Kind, recipe.Output.Amount);
        Produced?.Invoke(building, recipe.Output.Kind, recipe.Output.Amount);
    }

    // Made by Claude.
    void TickEvent(float dt)
    {
        if (Event is { } e) { StepEvent(e, dt); return; }
        if (_eventCountdown < 0f) return;
        _eventCountdown -= dt;
        if (_eventCountdown > 0f) return;
        StartEvent();
    }

    // No free spawn point: the event is put off by a cycle (GDD 5.3).
    // Made by Claude.
    void StartEvent()
    {
        if (_spawns.Count == 0) { _eventCountdown = ColonyRules.EventPeriod; return; }
        // Half the time the planet shows its second picture: Adam's eruption has its own spot under the volcano.
        bool second = _random.Next(2) == 0;
        var (x, z) = _spawns[_random.Next(_spawns.Count)];
        EventKind kind;
        if (Planet == Planet.Adam)
        {
            bool erupt = second && EruptionSpawn is not null;
            kind = erupt ? EventKind.Eruption : EventKind.Sandstorm;
            if (erupt) (x, z) = EruptionSpawn!.Value;
        }
        else kind = second ? EventKind.Cyclone : EventKind.TidalWave;
        Event = new ClimateEventRecord { Kind = kind, X = x, Z = z };
        EventStarted?.Invoke(Event);
    }

    // Made by Claude.
    float ActiveSeconds(EventKind kind) => kind.ActiveSeconds();

    // Made by Claude.
    void StepEvent(ClimateEventRecord e, float dt)
    {
        e.Clock += dt;
        switch (e.Phase)
        {
            case EventPhase.Warning when e.Clock >= ColonyRules.WarningSeconds:
                Advance(e, EventPhase.Active);
                break;
            case EventPhase.Active:
                Hurt(e, dt);
                if (e.Clock >= ActiveSeconds(e.Kind))
                {
                    Advance(e, EventPhase.Dissipating);
                    RepairKitDropped?.Invoke(e.X, e.Z);
                }
                break;
            case EventPhase.Dissipating when e.Clock >= ColonyRules.DissipationSeconds:
                Event = null;
                _eventCountdown = ColonyRules.EventPeriod + (float)(_random.NextDouble() * 2 - 1) * ColonyRules.EventJitter;
                EventEnded?.Invoke(e);
                break;
        }
    }

    // Made by Claude.
    void Advance(ClimateEventRecord e, EventPhase phase)
    {
        e.Phase = phase;
        e.Clock = 0f;
        EventPhaseChanged?.Invoke(e);
    }

    // Sandstorm: 5 PV/s to buildings, 3 PV/s to colonists outside. Tidal wave: 8 and 10.
    // Made by Claude.
    void Hurt(ClimateEventRecord e, float dt)
    {
        bool storm = e.Kind.Dry();
        float buildings = storm ? 5f : 8f, colonists = storm ? 3f : 10f;
        foreach (var b in _buildings.Where(b => Dist(b.X, b.Z, e.X, e.Z) <= ColonyRules.ZoneRadius).ToList())
        {
            DamageBuilding(b.Id, buildings * dt);
        }
        foreach (var c in _colonists.Where(c => !c.Inside && Dist(c.X, c.Z, e.X, e.Z) <= ColonyRules.ZoneRadius))
            c.Hp -= colonists * dt;
    }

    // Made by Claude.
    public static float Dist(float ax, float az, float bx, float bz)
    {
        float dx = ax - bx, dz = az - bz;
        return MathF.Sqrt(dx * dx + dz * dz);
    }

    /// <summary>Exports this planet's colony state for disk persistence.</summary>
    public PlanetSaveData ExportSave()
    {
        var data = new PlanetSaveData
        {
            Founded = Founded,
            EverHadColonist = _everHadColonist,
            ArrivalClock = _arrivalClock,
            EventCountdown = _eventCountdown,
            NextBuildingId = _nextBuildingId,
            NextColonistId = _nextColonistId,
            ExtractionBonus = _extractionBonus,
            ColonistHpBonus = _colonistHpBonus,
            BuildingHpBonus = _buildingHpBonus,
        };
        foreach (var (kind, amount) in _stock)
            data.Stock[(int)kind] = amount;
        foreach (var b in _buildings)
        {
            data.Buildings.Add(new BuildingSaveData
            {
                Id = b.Id,
                Kind = (int)b.Kind,
                X = b.X,
                Z = b.Z,
                Rotation = b.Rotation,
                Hp = b.Hp,
                MaxHp = b.MaxHp,
                Deposit = b.Deposit.HasValue ? (int)b.Deposit.Value : null,
                Setting = b.Setting,
                Progress = b.Progress,
                Wear = b.Wear,
                Cooking = b.Cooking,
                Workers = new List<int>(b.Workers),
            });
        }
        foreach (var c in _colonists)
        {
            data.Colonists.Add(new ColonistSaveData
            {
                Id = c.Id,
                X = c.X,
                Z = c.Z,
                Hp = c.Hp,
                HouseId = c.HouseId,
                PostId = c.PostId,
                State = (int)c.State,
                Heat = c.Heat,
                Inside = c.Inside,
            });
        }
        if (Event is { } e)
        {
            data.Event = new ClimateEventSaveData
            {
                Kind = (int)e.Kind,
                X = e.X,
                Z = e.Z,
                Phase = (int)e.Phase,
                Clock = e.Clock,
            };
        }
        return data;
    }

    /// <summary>Restores this planet's colony state from a loaded snapshot.</summary>
    public void ImportSave(PlanetSaveData data)
    {
        _stock.Clear();
        _buildings.Clear();
        _colonists.Clear();
        Founded = data.Founded;
        _everHadColonist = data.EverHadColonist;
        _arrivalClock = data.ArrivalClock;
        _eventCountdown = data.EventCountdown;
        _nextBuildingId = Math.Max(1, data.NextBuildingId);
        _nextColonistId = Math.Max(1, data.NextColonistId);
        _extractionBonus = data.ExtractionBonus;
        _colonistHpBonus = data.ColonistHpBonus;
        _buildingHpBonus = data.BuildingHpBonus;

        foreach (var (kindInt, amount) in data.Stock)
            _stock[(ResourceKind)kindInt] = amount;

        foreach (var b in data.Buildings)
        {
            var record = new BuildingRecord
            {
                Id = b.Id,
                Kind = (BuildingKind)b.Kind,
                X = b.X,
                Z = b.Z,
                Rotation = b.Rotation,
                Hp = b.Hp,
                MaxHp = b.MaxHp,
                Deposit = b.Deposit.HasValue ? (ResourceKind)b.Deposit.Value : null,
                Setting = b.Setting,
                Progress = b.Progress,
                Wear = b.Wear,
                Cooking = b.Cooking,
            };
            record.Workers.AddRange(b.Workers);
            _buildings.Add(record);
        }

        foreach (var c in data.Colonists)
        {
            _colonists.Add(new ColonistRecord
            {
                Id = c.Id,
                X = c.X,
                Z = c.Z,
                Hp = c.Hp,
                HouseId = c.HouseId,
                PostId = c.PostId,
                State = (ColonistState)c.State,
                Heat = c.Heat,
                Inside = c.Inside,
            });
        }

        Event = data.Event is { } e
            ? new ClimateEventRecord
            {
                Kind = (EventKind)e.Kind,
                X = e.X,
                Z = e.Z,
                Phase = (EventPhase)e.Phase,
                Clock = e.Clock,
            }
            : null;
    }

    /// <summary>Broadcasts current stock, capacity, population and active event to freshly subscribed listeners.</summary>
    public void BroadcastSnapshot()
    {
        CapacityChanged?.Invoke();
        foreach (var (kind, amount) in _stock)
            StockChanged?.Invoke(kind, amount);
        PopulationChanged?.Invoke();
        if (Event is { } e)
        {
            EventStarted?.Invoke(e);
            EventPhaseChanged?.Invoke(e);
        }
    }
}
