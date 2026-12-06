# HUD: design and build notes

Date: 2026-12-06. Source: the « Capital Spatial HUD Design » canvas (two handoff sheets and fifteen screen boards).
Contract: docs/GDD_CapitalSpatial.pdf, sections 4 and 5. Size: a new, self-contained layer; nothing else in the game
changes, apart from the InputMap actions the GDD lists.

## What is built

One CanvasLayer, `assets/hud/hud.tscn` (script `scripts/hud/Hud.cs`), with the parts the handoff names: SpaceHud,
ColonyHud (TopBar, AlertBanner, ObjectiveCard, ToolTag, Toast, Prompt, Hotbar with its hint strip, ReasonLabel,
TargetRing, crosshair), Dim, Tablet (config panels, menus, endings) and CinematicBars. It listens to one node,
`HudFeed`, and changes the game only through its own signals.

`assets/hud/hud_preview.tscn` runs it on `HudStandIn`, which emits sample values: one scenario per screen board
(PageDown, PageUp). The simulation (inventories, colonists, events, tools, GameManager) does not exist yet.

## The signal contract

The simulation emits these on a `HudFeed` (or forwards its own signals to one) and gives that node to `Hud.Feed`.
Names follow GDD table 11 and section 5.7; values are plain (enums of `scripts/hud/model`, ints, floats); -1 means
« nothing chosen yet » for a panel's stored choice.

| Signal | When |
| --- | --- |
| GameStateChanged(state) | GameManager changes state (Menu, Cinematic, Space, Planet, Paused, Victory, Defeat) |
| PlanetEntered(planet) | On landing, before GameStateChanged(Planet) |
| WarpChanged(playing) | The time warp or zone fade starts or ends; the HUD hides while it plays |
| ResourceChanged(planet, resource, amount) | An inventory changes |
| CapacityChanged(planet, capacity) | A Réserve is placed or destroyed (100 + 100 per Réserve) |
| PopulationChanged(planet, present, places) | A colonist arrives or dies, a house is built or lost |
| ObjectiveChanged(eveFounded, adamFounded, docks, batteries) | A step advances |
| EventStarted(planet, kind, place) · EventPhaseChanged(planet, phase, seconds) · EventEnded(planet) | Climate event states (GDD table 6); the HUD counts each phase down itself |
| ToolChanged(tool) · BuildSlotChanged(slot, rotation) · PlacementChanged(placement) | Tools and the build ghost |
| AimChanged(kind, building, hp, maxHp) · HealthChanged(hp, maxHp) · RayFiringChanged(firing) | What the RayCast3D hits within 12 m, its HealthComponent, the ray |
| MaterialsCollected(iron, plastic) · RepairKitCollected() · SaveFailed() · SaveStatusChanged(status) | Toasts and the main menu |
| DockOpened(planet, resource, receiverReady) · RefineryOpened(planet, recipe, busy) · ResearchOpened(research) | interact on a configurable building |
| BatteryProduced(seconds, population, buildings) · ColonyLost(planet) | Before GameStateChanged(Victory or Defeat) |
| SpaceViewChanged(camera, ship, eve, eveRadius, adam, adamRadius) · ShipMoved(speed) · AtmosphereEntered/Exited(planet) | Spaceflight: the nodes the marks are projected from, then the speed every frame |

The HUD's own signals: DockResourceChosen, RecipeChosen, ResearchChosen (one click applies at once), PanelClosed
(cancel_action or pause_game), MenuChosen (Continue, NewGame, Quit, Resume, SaveAndMenu, QuitGame, KeepBuilding,
Restart, MainMenu). A new game over a readable save asks « Écraser la sauvegarde ? » before sending NewGame.

## Glossary

- **Feed**: the node whose signals carry every dynamic value the HUD shows (`HudFeed`).
- **Stand-in**: a feed that emits sample values until the simulation exists (`HudStandIn`).
- **Reference frame**: the 1280 x 720 space every measurement of the design is in; scaled to the window.
- **Bandeau, Visière, Tablette**: the design's three treatments: glass bars and cards; outlined marks with no panel;
  the white Neon tablet over a dimmed world.
- **Stage, overlay**: what the game shows (menu, cinematic, space, planet) and the tablet over it (panel, pause,
  victory, defeat). `Screen` folds them, the tool and the warp into the layers shown.
- **Alert**: a climate event as the HUD follows it: phase, phase length, time counted since.
- **Banner**: the AlertBanner's look: Danger (red fill, where you stand) or Notice (glass, red rule).
- **Slot**: one of the eight hotbar buildings, with its cost and whether the planet can pay.
- **Aim**: what the RayCast3D hits: nothing, the ship, or a building with its PV.
- **Quantity**: an amount of one resource: a cost line, a recovery, a recipe input.

## Decisions

- **Pure model, thin parts.** Every wording and rule (`scripts/hud/model`) has no Godot type and is unit-tested in
  `unit-tests/`; the parts only lay out what the model says.
- **The window stays 1152 x 648.** The warp and route tests assume it. The HUD scales its reference frame instead:
  scale = min(width / 1280, height / 720), growing in the long direction as « expand » does.
- **Tokens in code, not a Theme file.** `HudStyle` holds the colours, type and surfaces; no part repeats a hex
  value. Parts are built in code from the spec's measurements, so only the root scene is a .tscn.
- **Resource colours come from the Blender palette** (`blender/scripts/settlement_kit/palette.py`, RESOURCE_COLOURS;
  the user's decision, GDD 7.1: one colour per resource, reused in the HUD). The battery wears the cyan glow's
  colour. A unit test reads palette.py and fails if the catalogue drifts. Tile text is ink or white, whichever
  reads better; oil and graphite, too dark for the glass (under 3:1), get a light 1 px edge. The resource icons in
  `assets/ui/resource_icons` are not used: the canvas's tiles stay.
- **Fonts.** Barlow Condensed, IBM Plex Sans and IBM Plex Mono load from `assets/hud/fonts/` when bundled (names in
  `HudStyle.Load`); until then Arial Narrow, Segoe UI and Consolas stand in. GDD 7.4 asks for the OFL files and the
  README credit.
- **Key caps read the InputMap.** No key name is written in a part; the first event of each action is named
  through the keyboard layout (« Clic droit », « Molette », « Entrée »).
- **Additions beyond the GDD.** Built: distance, arrival time and colonists on space tags, CAPACITÉ, the target
  ring, stock lines and previews in panels, the glass remote banner. Left out, since nothing could supply their
  value: the research progress bar ([DURÉE D'UNE RECHERCHE]), the dock's next-departure line, the main menu's save
  summary.
- **Where the sources disagree, the GDD wins.** Inside a planet's area the « Entrer dans l'atmosphère » prompt
  stays on its tag through an alert there (GDD 5.1); the bracket still turns red. A new game over any save,
  readable or not, asks « Écraser la sauvegarde ? » (GDD 5.5). « Progression non enregistrée » shows wherever the
  save fails (space, menus), except during the cinematic; a toast that comes during the warp waits for its end.
- **Brackets frame what the camera sees**: the circle where the sight lines touch the planet, projected; a planet
  behind the camera gets a small bracket on the edge of its side.
- **Closing a panel** reads cancel_action and pause_game in `_Input`, before the GUI: the dim and the tablet
  would otherwise take the right click.
- **A design gap.** In build mode a toast (bottom 96) overlaps the hotbar's first slot; no board shows both.

## Checks

- `unit-tests/`: `dotnet test` (model), `dotnet stryker` then `tools/survivors.py` (mutation),
  `tools/crap.py [--godot <console exe>]` (CRAP, model and parts), `tools/dry.py <folders>` (duplication, dryer's
  score). The ub-mode tools do not read C#; these apply their formulas.
- `nouveau-projet-de-jeu/`: `godot --headless --path . -s tests/hud_test.gd` (behaviour, through the feed);
  `godot --path . --resolution 1280x720 -s res://tests/hud_shots.gd -- <folder>` (renders of every board);
  `tools/godot_mutants.py` in unit-tests mutates the presenter (`Hud.cs`) against those tests (about half a minute
  per mutant; if it is interrupted, restore the file with git and rebuild, since the last mutant stays built).
- Known equivalent mutants: the silhouette's two sign flips (the same 16-point circle sampled the other way round);
  the call that sets the mouse mode in `Hud.ReleaseMouse` cannot be observed headless (its rule, `TabletMouse`, is
  unit-tested).
- An independent review (five reviewers, one skeptic per area) checked the build against the canvas and the GDD;
  the findings it confirmed are fixed in the commit « Fix what an independent review … confirmed ».
