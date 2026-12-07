# Capital Spatial

**Épreuve synthèse de cours (ESC) — Programmation de jeux 3D (420-5A4-ST)**  
Auteur : Rémi Labelle  
Moteur : Godot 4.7.2 (.NET / C# — .NET 8.0)

*Capital Spatial* est un jeu de stratégie, de colonisation et d'automatisation industrielle à thème spatial. En tant que représentant de la compagnie d'énergie Neon, le joueur fonde et développe deux colonies complémentaires — **Ève** (archipel tropical) et **Adam** (désert aride) —, pilote son vaisseau *Titan* entre les deux planètes et relie leurs lignes de production par des quais interplanétaires afin de fabriquer la première **batterie Neon** malgré les catastrophes climatiques.

---

## 1. Lancer le jeu

### Prérequis
- **Godot 4.7.2 (.NET / Mono)** (ou version 4.7+ compatible)
- **SDK .NET 8.0**

### Démarrage
1. Cloner le dépôt et ouvrir le fichier `nouveau-projet-de-jeu/project.godot` dans Godot 4 .NET.
2. Cliquer sur **Build** (ou exécuter `dotnet build nouveau-projet-de-jeu/CapitalSpatial.csproj`) afin de compiler l'assemblage C# (`CapitalSpatial`).
3. Lancer le projet (**F5**). La scène principale (`intro.tscn`) s'ouvre sur le menu principal, où le joueur peut démarrer une **Nouvelle partie**, **Continuer** une sauvegarde existante ou **Quitter**.

---

## 2. Commandes

Toutes les commandes sont configurées dans l'`InputMap` de Godot (`nouveau-projet-de-jeu/project.godot`) ; aucune touche n'est codée en dur dans le code C#.

| Action (`InputMap`) | Touche ou bouton | Effet |
| --- | --- | --- |
| `move_forward` | `W` ou `↑` | Avancer (planète) ; accélérer (vaisseau) |
| `move_backward` | `S` ou `↓` | Reculer (planète) ; freiner (vaisseau) |
| `move_left` | `A` ou `←` | Aller à gauche (planète) ; tourner à gauche (vaisseau) |
| `move_right` | `D` ou `→` | Aller à droite (planète) ; tourner à droite (vaisseau) |
| `ship_pitch_up` | `Page Haut` (`PageUp`) | Cabrer le vaisseau vers le haut (espace) |
| `ship_pitch_down` | `Page Bas` (`PageDown`) | Piquer le vaisseau vers le bas (espace) |
| `toggle_build_mode` | `Tab` | Activer ou quitter le mode construction (planète) |
| `build_slot_1` à `build_slot_8` | `1` à `8` | Sélectionner le bâtiment à placer |
| `rotate_building` | `R` | Tourner le bâtiment fantôme de 90° |
| `use_tool` | Clic gauche | Placer un bâtiment, tirer des impulsions (rayon de destruction) ou sélectionner une option d'interface |
| `toggle_destruction_ray` | Molette (haut ou bas) | Équiper ou ranger le rayon de destruction |
| `cancel_action` | Clic droit | Annuler l'outil actif ou fermer un panneau |
| `interact` | `E` | Entrer dans l'atmosphère, décoller, configurer un quai, une raffinerie ou un centre de recherche |
| `pause_game` | `Échap` | Ouvrir ou fermer le menu pause (dans l'espace ou sur une planète) |
| `skip_cinematic` | `Entrée` | Passer la cinématique en cours |
| Déplacement de la souris | Souris | Orienter la caméra lissée (1re personne sur planète, limite ±80° ; orbite autour du vaisseau dans l'espace, limite −10° à 60°) |

---

## 3. Emplacement des composantes principales

Tous les fichiers du projet Godot se trouvent dans `nouveau-projet-de-jeu/` et le document de conception se trouve dans `docs/GDD_CapitalSpatial.pdf`.

### Scènes principales
- `intro.tscn` : scène principale hébergeant le gestionnaire de niveaux (`LevelSwitcher`), la cinématique d'introduction, le vaisseau du joueur et `GameFlow`.
- `neon_city.tscn` : décor urbain de la Terre utilisé pendant le menu principal et la cinématique d'introduction.
- `outer_space.tscn` : zone spatiale contenant Ève, Adam, la ceinture d'astéroïdes et les points de contrôle d'orbite (`OrbitCheckpointEve`, `OrbitCheckpointAdam`).
- `eve_surface.tscn` et `adam_surface.tscn` : surfaces colonisables d'Ève et d'Adam, incluant les gisements, les zones d'apparition d'événements climatiques (`ClimateSpawns`) et les limites de jeu (`PlayArea`).
- `assets/cutscenes/opening/opening.tscn` et `assets/cutscenes/eve_entry/eve_entry.tscn` : cinématiques avec caméras dédiées (`CutsceneCamera`) et pistes `AnimationPlayer`.
- `assets/audio/audio_manager.tscn` : scène Autoload de gestion musicale et sonore.
- `assets/hud/hud.tscn` : interface utilisateur complète (HUD planétaire, HUD spatial, menus et panneaux de configuration).

### Scripts et architecture (`nouveau-projet-de-jeu/scripts/`)
- **Contrôle du joueur, vaisseau et caméra** : `scripts/surface/PlanetPlayer.cs` (déplacement, nage, caméra lissée ±80°, `RayCast3D` de 12 m), `scripts/ship/TitanFlight.cs`, `scripts/ship/ShipCamera.cs` (sortie de cabine et orbite lissée −10° à 60°).
- **Simulation et progression** : `scripts/colony/ColonyManager.cs`, `scripts/colony/model/ColonySimulation.cs`, `scripts/colony/model/PlanetColony.cs`, `scripts/colony/model/ColonySaveData.cs`.
- **Cycle de jeu, sauvegarde et points de contrôle** : `scripts/game/GameFlow.cs`, `scripts/game/GameManager.cs`, `scripts/game/SaveManager.cs` (`user://capital_spatial_save.json`), `scripts/game/IntroLevel.cs`, `scripts/game/LevelSwitcher.cs`, `scripts/game/CameraManager.cs`.
- **Surface, outils, santé et objets à collectionner** : `scripts/surface/PlanetSession.cs`, `scripts/surface/BuildTool.cs`, `scripts/surface/DestructionRayTool.cs`, `scripts/surface/DestructionPulse.cs`, `scripts/surface/ProjectilePool.cs`, `scripts/surface/PickupPool.cs`, `scripts/surface/MaterialPickup.cs`, `scripts/surface/RepairKitPickup.cs`, `scripts/surface/PlacedBuilding.cs`, `scripts/surface/ColonistNode.cs`, `scripts/components/HealthComponent.cs`, `scripts/components/HealthBar3D.cs`.
- **Effets climatiques** : `scripts/climate/` (`Sandstorm.cs`, `TidalWave.cs`, `Eruption.cs`, `Cyclone.cs`, `ClimateEffect.cs`).
- **Interface (HUD)** : `scripts/hud/` (`Hud.cs`, `GameHudFeed.cs`, `TopBarControl.cs`, `ObjectiveCardControl.cs`, `AlertBannerControl.cs`, `HotbarControl.cs`, `SpaceMarksControl.cs`, `TargetRingControl.cs`, `TabletControl.cs`).
- **Audio** : `scripts/audio/AudioManager.cs`, `scripts/audio/AudioPlayerPool.cs`, `scripts/audio/AudioCue.cs`, `default_bus_layout.tres` (bus `Master`, `Music` et `SFX`).

### Patrons de conception appliqués
- **State** :
  - États globaux de la partie centralisés dans `GameState` (`Menu`, `Cinematic`, `Space`, `Planet`, `Paused`, `Victory`, `Defeat`) au sein de `GameManager.cs`.
  - États comportementaux des événements climatiques (`EventPhase` / `ClimatePhase`) et des colons (`ColonistState` : `Idle`, `Moving`, `Working`, `Resting`, `Sheltering`).
- **Observer** : communication par signaux Godot (`[Signal]`) et événements entre `GameManager`, `SaveManager`, `HealthComponent`, `HudFeed` / `GameHudFeed`, `Hud`, `AudioManager` et les systèmes de surface, avec désabonnement systématique dans `_ExitTree()` (et réabonnement dans `_EnterTree()` pour les scènes persistantes).
- **Factory** : création centralisée des bâtiments (`BuildingFactory`), des événements climatiques (`ClimateEventFactory`), des colons (`ColonistFactory`) et des objets à collectionner (`PickupFactory`). Chaque fabrique choisit la scène en code, au seul endroit où elle est créée.
- **Object Pool** :
  - `scripts/surface/ProjectilePool.cs` : préallocation et réutilisation des projectiles `DestructionPulse` tirés par le rayon de destruction (10 impulsions par seconde) sans création ni libération répétées.
  - `scripts/surface/PickupPool.cs` : préallocation et recyclage des matériaux récupérables (`MaterialPickup`) et des kits de réparation (`RepairKitPickup`) au sol.
  - `scripts/audio/AudioPlayerPool.cs` : pool de lecteurs `AudioStreamPlayer3D` réutilisés par `AudioManager`.
- **Singleton (Autoload)** : `GameManager`, `SaveManager`, `ColonyManager`, `AudioManager` et `CameraManager` déclarés dans `[autoload]` de `project.godot`.
- **Strategy** : interface `IPlayerTool` implémentée par `BuildTool` et `DestructionRayTool` pour changer d'outil sans structures conditionnelles imbriquées.
- **Component** : composant réutilisable `HealthComponent` (`IDamageable`) partagé par les bâtiments (`PlacedBuilding`) et les colons (`ColonistNode`), émettant `HealthChanged` et `Died`.

---

## 4. Écarts par rapport au GDD

Conformément au contrat de réalisation, les principaux écarts entre `docs/GDD_CapitalSpatial.pdf` et la version finale sont justifiés ci-dessous :

1. **Modèles Blender originaux** : cette exigence ayant été retirée en cours de session, aucun fichier `.blend` n'est livré dans un dossier `blender/` et la Terre est représentée par une ville futuriste au sol (`neon_city.tscn`) durant la cinématique d'ouverture plutôt que par un globe 3D dans l'espace.
2. **Cinématiques enrichies** : la cinématique d'ouverture dure environ 2 minutes (passable à tout moment avec `Entrée`) et présente le départ depuis la Tour Neon ainsi que le saut hyperespace vers la ceinture d'astéroïdes ; une seconde cinématique d'entrée atmosphérique (`eve_entry.tscn`, également passable) se joue lors du premier atterrissage sur Ève.
3. **Progression vers Adam** : afin de guider la boucle de jeu, l'accès à l'atmosphère d'Adam est déverrouillé dès la construction d'un premier quai de livraison sur Ève (plutôt que d'être ouvert immédiatement).
4. **Pilotage du vaisseau en 3D** : le vaisseau *Titan* dispose d'un contrôle complet en tangage (`ship_pitch_up` / `ship_pitch_down`, limité à ±60°) en plus du lacet (`A`/`D`), ce qui rend la navigation autour de la ceinture d'astéroïdes plus naturelle qu'un déplacement strictement planaire.
5. **Déplacement des colons et événements climatiques additionnels** : la simulation de déplacement des colons fonctionne de manière déterministe indépendamment du moteur physique afin que les deux colonies tournent en continu même lorsque le joueur est sur l'autre planète ou dans l'espace. Les quatre événements climatiques (tempête de sable, éruption volcanique, raz-de-marée et cyclone) ont tous été intégrés, y compris les deux fonctionnalités classées « souhaitables » dans le GDD.
6. **Rayon de forage des colons** : l'outil `RayCast3D` est utilisé activement par le joueur (placement de bâtiments, détection de pente, visée du rayon de destruction avec occlusion par le relief et interactions contextuelles), tandis que l'extraction des colons est pilotée directement par la simulation de colonie.

---

## 5. Ressources et licences

- **Modèles 3D (`.glb`)** : bâtiments coloniaux, personnages, vaisseaux, éléments de la ville et environnements planétaires générés de façon procédurale avec l'assistance de l'IA (scripts de génération sur mesure pour le projet, libres de droits ; aucune ressource commerciale tierce).
- **Audio (`.wav`)** : trames musicales d'ambiance (`assets/audio/music/`) et effets sonores de jeu et de cinématiques (`assets/audio/sfx/`, `assets/cutscenes/*/sfx/`) synthétisés de façon procédurale avec l'assistance de l'IA spécifiquement pour *Capital Spatial* (libres de droits).
- **Polices de l'interface** : rendues à l'aide de `SystemFont` (`scripts/hud/HudStyle.cs`), utilisant les polices système disponibles (*Barlow Condensed* / *Arial Narrow*, *IBM Plex Sans* / *Segoe UI*, *IBM Plex Mono* / *Consolas*), sans police externe redistribuée.

---

## 6. Utilisation de l'intelligence artificielle

Conformément aux directives du cours, l'usage d'outils d'intelligence artificielle générative dans ce projet est déclaré ci-dessous :

- **Outils employés** : **Claude** (Anthropic) et **Antigravity / Gemini** (Google).
- **Parties du projet concernées** :
  - Mise en page et croquis du document de conception (`docs/GDD_CapitalSpatial.pdf`).
  - Architecture et écriture de scripts C# (simulation de colonie, système d'interface HUD, effets climatiques, cinématiques, système de sauvegarde, pools d'objets pour les projectiles, les objets à collectionner et les lecteurs audio, barres de santé 3D, gestion des ports/hangars et gestion audio).
  - Génération procédurale des modèles 3D (`.glb`), des pistes musicales et des effets sonores (`.wav`).
  - Audit technique, correction d'avertissements de compilation et de scènes Godot, nettoyage des fichiers inutilisés et rédaction de ce `README.md`.
- **Nature de l'aide obtenue** : conception architecturale, génération et refactorisation de code C# pour Godot 4, débogage de cycles de vie de nœuds (`_EnterTree`/`_ExitTree`), synthèse procédurale d'actifs 3D/audio et vérification de conformité par rapport à l'énoncé de l'ESC. Toutes les composantes ont été révisées, testées et comprises en vue de la démonstration orale.
