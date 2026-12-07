# Game loop wiring (2026-12-06)

Validated with the owner against the GDD before building:

| Topic | GDD | Course now |
|---|---|---|
| Start | 25 s cinematic leaves Earth and lands on Ève | Neon-city taxi opening, then fly the Titan to Ève, E at its atmosphere, entry cutscene **once** |
| Adam | reachable from the start | Locked (HUD tag « VERROUILLÉ », no prompt, E refused) until Ève has a delivery dock |
| Docks | 4 needed for the battery | Unchanged: 2 delivery + 2 reception |
| Win | first battery produced in Ève's refinery | Unchanged (produced) |

Deviations made while building, to be re-validated: start stock may exceed the base capacity (120 iron vs 100); a refinery with inputs in stock is staffed before the nearest post; colonists walk straight lines (the NavigationAgent3D is a later swap behind `PlanetColony.StepToward`); the player respawns at the arrival marker, not in the ship; the destruction ray is hitscan, 10 pulses/s of 5 damage (no pooled projectiles); no SaveManager, so « Continuer » stays disabled; no main menu scene (Restart reloads the opening); research is a single active choice per planet.

Layout: `scripts/colony/model` (engine-free simulation,), `scripts/colony`, `scripts/surface` (planet nodes, factories, tools), `scripts/game` (GameFlow, levels), `scripts/hud/GameHudFeed.cs`.

## Cleanup and validation (2026-12-07)

Removed all dev-only material: Python/shell helpers, unit-test projects, the Blender sources (still in git history), preview scenes, plans and design specs, the headless verification driver. The tree has no .py, .sh or .gd file; every former GDScript asset script is now C# under `scripts/assets_support`.

Before the driver was removed, a headless bot played the whole loop in the real engine: opening, Adam locked and E refused, Eve entry cutscene once (none the second time), delivery dock unlocks Adam, Adam built, first battery produced → victory at 2874 s of play, no engine error.

Climate variants: half of Adam's events are the eruption (zone centred on the volcano's EruptionSpawn) and half of Ève's the cyclone. They keep the planet's damage and durations (sandstorm 20 s, 5/3 PV/s; tidal wave 15 s, 8/10 PV/s); the HUD shows their own names. Both effects were played for 40 s in the engine without errors.
