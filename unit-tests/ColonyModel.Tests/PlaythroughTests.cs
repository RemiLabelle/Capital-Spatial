namespace ColonyModel.Tests;

/// <summary>The whole game's loop, played by a bot that only uses what the player can: place, configure, wait.</summary>
public class PlaythroughTests
{
    [Fact]
    public void ABotReachesTheFirstBatteryWithinThirtyMinutesOfPlay()
    {
        var sim = new ColonySimulation(3);
        sim.Eve.SetDeposits(new DepositSpot[] { new(30, 0, ResourceKind.Fe), new(30, 20, ResourceKind.Fe), new(-30, 0, ResourceKind.Pe), new(-30, 20, ResourceKind.Pe), new(0, 40, ResourceKind.Gr), new(20, 40, ResourceKind.Gr), new(0, -40, ResourceKind.Co) });
        sim.Adam.SetDeposits(new DepositSpot[] { new(30, 0, ResourceKind.Fe), new(-30, 0, ResourceKind.Pe), new(0, 40, ResourceKind.Ph), new(20, 40, ResourceKind.Li), new(40, 40, ResourceKind.Li) });
        sim.Found(Planet.Eve, 0, 0);
        var bot = new Bot(sim);
        bool won = false;
        sim.BatteryProduced += (_, _, _) => won = true;
        for (float t = 0; t < 30 * 60 && !won; t += 1f)
        {
            bot.Step();
            for (int i = 0; i < 10; i++) sim.Tick(0.1f);
        }
        Assert.True(won, bot.Report());
        Assert.False(sim.Lost);
        Assert.InRange(sim.PlaySeconds, 600, 30 * 60);
    }

    sealed class Bot
    {
        readonly ColonySimulation _sim;
        int _slot;
        public Bot(ColonySimulation sim) => _sim = sim;

        public string Report() => $"t={_sim.PlaySeconds:F0}s eve fe={_sim.Eve.Amount(ResourceKind.Fe)} pl={_sim.Eve.Amount(ResourceKind.Pl)} pe={_sim.Eve.Amount(ResourceKind.Pe)} gr={_sim.Eve.Amount(ResourceKind.Gr)} co={_sim.Eve.Amount(ResourceKind.Co)} an={_sim.Eve.Amount(ResourceKind.An)} ct={_sim.Eve.Amount(ResourceKind.Ct)} pop={_sim.Eve.Population}/{_sim.Adam.Population} adamFe={_sim.Adam.Amount(ResourceKind.Fe)} li={_sim.Adam.Amount(ResourceKind.Li)} ph={_sim.Adam.Amount(ResourceKind.Ph)} co={_sim.Adam.Amount(ResourceKind.Co)} ct={_sim.Adam.Amount(ResourceKind.Ct)} eveIdx={_eve} adamIdx={_adam} adamPl={_sim.Adam.Amount(ResourceKind.Pl)} adamPe={_sim.Adam.Amount(ResourceKind.Pe)} aWorkers={string.Join(",", _sim.Adam.Colonists.Select(c => c.State))}";

        // The shopping list is the order a player would build in; the next item waits until it can be paid.
        public void Step()
        {
            if (_sim.Eve.Amount(ResourceKind.Fe) == 0 && _sim.Eve.Amount(ResourceKind.Pl) == 0) { }
            if (!_sim.IsLocked(Planet.Adam) && !_sim.Adam.Founded) _sim.Found(Planet.Adam, 0, 0);
            if (_dock is not null && _sim.Adam.Amount(ResourceKind.Pl) >= 60) { _sim.Configure(Planet.Eve, _dock.Id, (int)ResourceKind.Co); _dock = null; }
            Eve();
            if (_sim.Adam.Founded) Adam();
        }

        void Eve()
        {
            Build(_sim.Eve, ref _eve, new (BuildingKind, float, float, int)[]
            {
                (BuildingKind.Extractor, 30, 1, -1), (BuildingKind.Extractor, -30, 1, -1), (BuildingKind.House, 10, 10, -1),
                (BuildingKind.Refinery, 10, -10, (int)Recipe.Plastic), (BuildingKind.Extractor, 1, 40, -1),
                (BuildingKind.DeliveryDock, -10, 10, (int)ResourceKind.Co), (BuildingKind.House, -10, -10, -1),
                (BuildingKind.Extractor, 1, -40, -1), (BuildingKind.ReceivingDock, 20, -10, -1), (BuildingKind.Refinery, -20, -20, (int)Recipe.Anode),
                (BuildingKind.Storage, 30, -30, -1), (BuildingKind.Extractor, 30, 21, -1), (BuildingKind.House, 20, 20, -1),
                (BuildingKind.Refinery, -20, 20, (int)Recipe.Battery), (BuildingKind.Extractor, -30, 21, -1),
            });
        }

        void Adam()
        {
            Build(_sim.Adam, ref _adam, new (BuildingKind, float, float, int)[]
            {
                (BuildingKind.House, 10, 10, -1), (BuildingKind.Extractor, 30, 1, -1), (BuildingKind.Extractor, -30, 1, -1),
                (BuildingKind.Refinery, -20, -20, (int)Recipe.Plastic), (BuildingKind.House, -10, -10, -1), (BuildingKind.Extractor, 21, 40, -1),
                (BuildingKind.Extractor, 1, 40, -1), (BuildingKind.ReceivingDock, 20, -10, -1), (BuildingKind.Refinery, 10, -20, (int)Recipe.Cathode),
                (BuildingKind.Extractor, 41, 40, -1), (BuildingKind.DeliveryDock, -10, 10, (int)ResourceKind.Ct), (BuildingKind.House, 20, 20, -1),
                (BuildingKind.Storage, 30, -30, -1),
            });
        }

        int _eve, _adam;
        BuildingRecord? _dock;

        void Build(PlanetColony colony, ref int next, (BuildingKind Kind, float X, float Z, int Setting)[] list)
        {
            if (next >= list.Length) return;
            var (kind, x, z, setting) = list[next];
            var placed = colony.Place(kind, x, z, 0);
            if (placed is null) return;
            _slot++;
            next++;
            if (kind == BuildingKind.DeliveryDock && colony.Planet == Planet.Eve) _dock = placed;
            if (setting >= 0) _sim.Configure(colony.Planet, placed.Id, setting);
        }
    }
}
