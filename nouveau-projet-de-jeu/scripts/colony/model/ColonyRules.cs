#nullable enable
namespace CapitalSpatial.Colony.Model;

/// <summary>
/// The starting values of GDD sections 5.3 and 5.4 in one place (the GDD asks for .tres resources; until those exist,
/// this static class is the single place a value is tuned). Costs, HP and recipes are not here: they stay in the HUD's
/// catalog (Buildings, Recipes), which is where the GDD's tables 8 and 9 already live.
/// </summary>
public static class ColonyRules
{
    // Made by Claude.
    public const float ColonistSpeed = 3f;          // m/s
    public const float ColonistMaxHp = 50f;
    public const float ColonistRestBelow = 20f;     // goes home to rest under this
    public const float ColonistRestRate = 5f;       // PV/s in a house
    public const float ExtractionSeconds = 5f;      // one unit per 5 s per colonist at a post
    public const float ArrivalSeconds = 40f;        // a new colonist while a house has room
    public const int HouseCapacity = 4;
    public const float HeatSeconds = 2f;            // Adam: 1 PV per 2 s outside
    public const float DepositReach = 6f;           // an extractor must stand this close to a deposit's centre
    public const float BuildingSpacing = 5f;        // two buildings closer than this overlap
    public const float DockPeriod = 60f;
    public const int DockBatch = 20;
    public const float CargoFlight = 20f;
    public const float FirstEventDelay = 240f;
    public const float EventPeriod = 120f;
    public const float EventJitter = 30f;
    public const float ZoneRadius = 15f;
    public const float WarningSeconds = 10f;
    public const float DissipationSeconds = 3f;
    public const float RepairKitReach = 10f;
    public const int RepairKitHeal = 50;
    public const float ResearchBonus = 0.25f;
    public const int ResearchColonistHp = 25;
    public const float StartingColonists = 4;
}
