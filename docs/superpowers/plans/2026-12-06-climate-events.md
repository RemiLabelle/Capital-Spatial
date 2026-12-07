# Climate events, milestone 1 (shared kit, sandstorm, tidal wave): implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for
> tracking.

**Goal:** Build the climate effects' shared kit and the two essential events, the sandstorm (Adam) and the
tidal wave (Ève). Each is one scene that plays warning, active and dissipation from one `Play()`, looks like the
preview at eye level, leaves nothing behind, and stays inside the GPU budget.

**Architecture:** There are three layers.

- **A pure C# model** with no Godot types, under `scripts/climate/model/`, tested by xUnit outside Godot. It
  holds every decision about time and every number C# needs.
- **Thin C# nodes** under `scripts/climate/`. They read the place once at `Play()`, own the run, send uniforms,
  and tint and restore the world.
- **`.gdshader` files** under `assets/climate/`. They place every billow and sprite from `INSTANCE_ID`, the
  uniforms, height maps and a curve texture.

Nothing reads `TIME` except the sea's own normal waves.

**Tech Stack:**

- Godot 4.7.2 .NET (C#, net8.0), GL Compatibility (native OpenGL and ANGLE), Jolt physics.
- xUnit 2.9.2, coverlet 6.0.2, Stryker.NET 4.6.0.
- GDScript `-s` test runners.

**Spec:** `docs/superpowers/specs/2026-12-06-climate-events-design.md` (approved 2026-12-06). Read it before
any task. Every look number comes from it or from the preview it cites,
`docs/superpowers/specs/2026-12-06-disaster-fx-concepts.html`. "Preview L367" means line 367 of that file.

**Later plans:** the eruption (milestone 2) and the cyclone (milestone 3) get their own plans once this kit
exists, so that they are planned against real interfaces.

**Reviewed:** three independent reviewers checked this plan before it was handed over. They recomputed every
number, built the model from these signatures, and checked coverage and test teeth. Their 51 findings are
folded in.

## Global Constraints

- **Paths.** The worktree is `C:/Users/Remi/Downloads/jeux-3d-02-esc-remilabelle/.claude/worktrees/climate-fx`
  (branch `climate-fx`). The game project is its `nouveau-projet-de-jeu/`; the model's tests are its
  `unit-tests/`.
- **Shell.** The session refuses compound shell commands (`cd … && …`). Run one command per call, and give
  Godot and dotnet absolute paths.
- **Godot.**
  - `G=C:/Users/Remi/Downloads/Godot_v4.7.2-stable_mono_win64/Godot_v4.7.2-stable_mono_win64_console.exe`.
  - `P=<worktree>/nouveau-projet-de-jeu`.
  - Before any `-s` run: `dotnet build "$P/Nouveau projet de jeu.sln" -nologo -v q`.
  - After adding any script, shader or scene: `"$G" --headless --path "$P" --import`. Commit the new `.uid`
    files.
- **Picture tests** run windowed, never headless: `"$G" --path "$P" --resolution 480x270 --fixed-fps 60 -s
  tests/<file>.gd`. Each must also pass with `--rendering-driver opengl3_angle`.
- **Model tests.** `dotnet test "<worktree>/unit-tests/UnitTests.sln" -nologo -v q`, with
  `--filter FullyQualifiedName~<Class>` to narrow.
- **Namespaces.** `CapitalSpatial.Climate.Model` for the model (`#nullable enable`, file-scoped, no Godot types).
  `CapitalSpatial.Climate` for the nodes (`partial`). Write `Godot.Environment` in full: `System.Environment`
  clashes with it.
- **C# style** (from `scripts/routes/` and the HUD branch):
  - `///` summaries on public members;
  - `[Export]` range hints with units;
  - `static readonly StringName` keys;
  - no per-frame allocation;
  - no `GD.PushWarning` in the frame loop.
- **GLSL.**
  - No negative int reaches `%`; hashes and indices are `uint`.
  - No function is named `mix`.
  - Every divisor and modulus has a floor: the editor sends zero uniforms.
  - No climate shader reads `TIME` or `hint_depth_texture`.
- **Transparent priorities:** sea 0, ash blanket 1 (milestone 2), warning disc 2, water patch 3
  (`depth_draw_always`, `cull_disabled`), ribbons 4 (milestone 2), alpha sprites 5, additive sprites 6.
- **Shore angle.** It is Godot's turn about +Y: `Basis(Vector3.Up, a) * Vector3.Right == (cos a, 0, −sin a)`.
  `ShoreAngle = Mathf.Atan2(−Seaward.Y, Seaward.X)`, where `Seaward` is a `Vector2` whose Y is the event frame's
  z. Shaders and the sea cut apply the inverse turn to (point − centre).
- **Picture tests measure the effect's own contribution.** Each look measure compares a shot with the part
  visible against the same shot with it hidden, or against the frame before `Play()`. Each first asserts that
  frame is not trivial (a guard).
- **Colours.** Red (`#ff3b30`) only in the warning disc.
- **Git.** Stage named files only. Each commit message says why, what changed and how it was proved, and ends
  with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Action log.** Keep the ub-mode action log (what you did and why) and report it at the end.

## Review Focus

These are the failure modes most likely to bite that the goals alone would not exercise. Each is pinned by a
named test.

1. **A field without its peak rate.** Every field would spawn about 1 particle a second. Pinned by
   `Acceptance_gives_the_preview_s_rate` (Task 4) and `test_the_fields_carry_the_preview_rates` (Tasks 14
   and 17).
2. **Something pops at Gone or at `Play()`:** a sprite still alive, the crest with a short Active phase, the
   billows' delayed grow-in. Pinned by `test_nothing_pops_at_gone` and `test_nothing_pops_in_at_play` (Tasks 14
   and 17), and by `Wave_curves_end_at_zero_for_any_durations` (Task 5).
3. **Tests at phase ends reached by summed 1/60 steps.** 1980 steps sum to 32.99999999999941 s, which is still
   Dissipating. Pinned by the harness's landing step and `test_is_playing_spans_the_run` (Task 8).
4. **A uniform key that reaches no material** (a typo is silent in Godot). Pinned by
   `test_every_sent_uniform_reaches_a_material` (Tasks 14 and 17).
5. **A wave at a spawn by the ground's ±100 m edge** (Ève ClimateSpawn6). The patch must draw past the ground,
   with a sensible seaward side. Pinned by `test_a_wave_by_the_edge_of_the_ground_draws_cleanly` (Task 17),
   which has a hide-the-patch guard.

---

## Task 1: Unit-test projects and the event timeline

**Files:**
- Create, as byte copies of the HUD branch (`git show hud:unit-tests/<f>`, written as is):
  - `unit-tests/.config/dotnet-tools.json`
  - `unit-tests/.gitignore`
  - `unit-tests/coverage.runsettings`
  - `unit-tests/tools/crap.py`
  - `unit-tests/tools/dry.py`
  - `unit-tests/tools/survivors.py`
- Create:
  - `unit-tests/ClimateModel/ClimateModel.csproj`
  - `unit-tests/ClimateModel.Tests/ClimateModel.Tests.csproj`
  - `unit-tests/UnitTests.sln`
  - `unit-tests/stryker-climate.json`
- Create in `nouveau-projet-de-jeu/scripts/climate/model/`: `ClimatePhase.cs`, `Ease.cs`, `EventTimeline.cs`.
- Test: `unit-tests/ClimateModel.Tests/TimelineTests.cs`

**Interfaces:**
- Produces:
  - `enum ClimatePhase { Idle, Warning, Active, Dissipating, Gone }`
  - `static class Ease`:
    - `double Clamp01(double x)`
    - `double Smooth(double from, double to, double x)`: the preview's `sm`. It works with `from > to`, and
      gives 0 or 1, never NaN, for ±∞.
    - `double Lerp(double a, double b, double t)`
  - `sealed class EventTimeline`:
    - `const double MinSeconds = 0.05`
    - `EventTimeline(double warning, double active, double dissipation)`, flooring each at `MinSeconds`
    - properties `Warning`, `Active`, `Dissipation`, `Total`
    - `ClimatePhase PhaseAt(double t)`
    - `double PhaseStart(ClimatePhase p)`: Idle −∞; Warning 0; Active W; Dissipating W + A; Gone Total
    - `double PhaseLength(ClimatePhase p)`: 0 for Idle and Gone
    - `(ClimatePhase First, ClimatePhase Last)? Entered(double before, double after)`
    - `double Build(double t)`, `Strength(double t)`, `Clearing(double t)`, `Presence(double t)`

- [ ] **Step 1: Check whether the HUD branch is on `main`** (`git log --oneline main` mentions the HUD). If it is,
  run `git merge main`, add the climate projects to its `unit-tests/UnitTests.sln`, and skip the byte copies.
  Write in the log which case applied.
- [ ] **Step 2: Create the projects.**
  - `ClimateModel.csproj` is `hud:unit-tests/HudModel/HudModel.csproj` with the glob
    `../../nouveau-projet-de-jeu/scripts/climate/model/**/*.cs` and its comment naming the climate model.
  - `ClimateModel.Tests.csproj` is `HudModel.Tests.csproj` with `<Using Include="CapitalSpatial.Climate.Model" />`
    and a reference to `../ClimateModel/ClimateModel.csproj`.
  - The solution: `dotnet new sln -n UnitTests -o <unit-tests>`, then `dotnet sln <sln> add <csproj>` for each
    project.
  - `stryker-climate.json`:
    `{"stryker-config":{"project":"ClimateModel.csproj","test-projects":["ClimateModel.Tests/ClimateModel.Tests.csproj"],"reporters":["progress","html","json"],"thresholds":{"high":100,"low":90,"break":0}}}`.
  - Run `dotnet tool restore` in `unit-tests/`.
- [ ] **Step 3: Write the failing tests** (`Sand = new EventTimeline(10, 20, 3)`):

```csharp
[Theory]
[InlineData(-0.001, ClimatePhase.Idle)] [InlineData(0.0, ClimatePhase.Warning)] [InlineData(10.0, ClimatePhase.Active)]
[InlineData(30.0, ClimatePhase.Dissipating)] [InlineData(33.0, ClimatePhase.Gone)]
[InlineData(double.PositiveInfinity, ClimatePhase.Gone)] [InlineData(double.NegativeInfinity, ClimatePhase.Idle)]
public void PhaseAt_follows_the_GDD_states(double t, ClimatePhase expected)
[Fact] public void The_last_moment_of_each_phase_is_still_in_it()
// BitDecrement(10) → Warning, (30) → Active, (33) → Dissipating; and new(0.05, 0.05 * 23, 0.05 * 55): BitDecrement(Total) → Dissipating
[Fact] public void Durations_are_floored_at_a_twentieth_of_a_second()   // new(0, 0, 0).Total == 0.15 (1e-12)
[Fact] public void Phase_starts_and_lengths_add_up()
// PhaseStart: Warning 0, Active 10, Dissipating 30, Gone 33; PhaseLength: Warning 10, Active 20, Dissipating 3, Idle 0, Gone 0
[Theory]
[InlineData(double.NegativeInfinity, 0.0, ClimatePhase.Warning, ClimatePhase.Warning)]
[InlineData(9.9, 60.0, ClimatePhase.Active, ClimatePhase.Gone)]
[InlineData(double.NegativeInfinity, 60.0, ClimatePhase.Warning, ClimatePhase.Gone)]
public void Entered_spans_the_phases_crossed(double before, double after, ClimatePhase first, ClimatePhase last)
[Fact] public void Entered_is_null_when_no_phase_starts()   // Entered(5, 5), (5, 6), (33, 40) are null
[Theory] // preview: pre × (1 − dis), inten, dis — 1e-6
[InlineData(5.0, 0.5, 0.0, 0.0)] [InlineData(11.0, 1.0, 0.740741, 0.0)] [InlineData(20.0, 1.0, 1.0, 0.0)]
[InlineData(31.0, 0.666667, 0.740741, 0.333333)] [InlineData(32.5, 0.166667, 0.074074, 0.833333)]
public void Envelopes_match_the_preview(double t, double build, double strength, double clearing)
[Fact] public void Everything_is_exactly_zero_at_and_after_Gone()   // Build, Strength, Presence == 0.0 at 33, 40, +∞; Clearing == 1
[Fact] public void Presence_ends_over_the_last_second()   // Sand: (32) 1, (32.5) 0.5, (33) 0; new(10, 20, 0.5): Presence(Total − 0.25) == 0.5
[Fact] public void Envelopes_are_continuous()             // |f(b + 1e-9) − f(b − 1e-9)| < 1e-3 at 0, 10, 11.5, 30, 32, 33, for all four
[Fact] public void Nothing_is_NaN_before_Play()           // all four finite at −∞; Build, Strength, Clearing == 0 there
[Fact] public void Short_durations_stay_finite_and_end_at_zero()
// new(1, 1, 0.5): every envelope finite and in [0, 1] for t in −1..4 step 0.001; Build, Strength, Presence == 0 at Total
```

- [ ] **Step 4: Run them and see them fail** (the types are missing).
- [ ] **Step 5: Implement.**
  - Build = `Clamp01(t / W) × (1 − Clearing(t))`.
  - Strength = `Smooth(W, W + 1.5, t) × (1 − Smooth(W + A, Total, t))`.
  - Clearing = `Clamp01((t − W − A) / D)`.
  - Presence = `1 − Smooth(Total − Math.Min(1, D), Total, t)`.
  - `PhaseAt` alone decides Gone (`t >= Total`). Phase ends are the next phase's starts, summed in one order.
  - `Entered` returns null when `PhaseAt(after) <= PhaseAt(before)`, otherwise (`PhaseAt(before) + 1`,
    `PhaseAt(after)`).
- [ ] **Step 6: Run them and see them pass.** Then build the game's solution: 0 errors.
- [ ] **Step 7: Commit**: "Add the climate model's timeline and its unit-test projects".

## Task 2: Colours and moods

**Files:**
- Create in `scripts/climate/model/`: `Rgb.cs`, `Mood.cs` (`SkyBase`, `MoodLook`, `MoodFrame`, `Moods`),
  `SandstormLook.cs`, `TidalWaveLook.cs`.
- Test: `unit-tests/ClimateModel.Tests/MoodTests.cs`

**Interfaces:**
- Produces:
  - `readonly record struct Rgb(double R, double G, double B)`, with `static Rgb FromHex(uint rgb)` and
    `Rgb Lerp(Rgb to, double t)`.
  - `sealed record SkyBase(Rgb Top, Rgb Haze, Rgb GroundBottom)`.
  - `sealed record MoodLook(Rgb Colour, double BuildWeight, double StrengthWeight, double FogPerStrength, double
    LightPerK, double LightPerStrength, double LightPerBuild, double BaseDensity)`.
  - `readonly record struct MoodFrame(Rgb SkyTop, Rgb Haze, Rgb GroundBottom, double FogScale, double Light)`.
  - `static class Moods`. It is plural because the look classes and `ClimateEffect` own members named `Mood`,
    which would hide a type of that name.
    - `const double AdamDensity = 0.0058`, `EveDensity = 0.0052`
    - `MoodFrame Frame(MoodLook look, SkyBase sky, double build, double strength)`
  - `SandstormLook`:
    - `Durations = new EventTimeline(10, 20, 3)`
    - `Mood = new MoodLook(Rgb.FromHex(0xd9a968), 0.12, 0.42, 0.0022, 0.3, 0, 0, Moods.AdamDensity)`
    - `const double Ambient = 0.52` (preview L293)
  - `TidalWaveLook`:
    - `Durations = new EventTimeline(10, 15, 3)`
    - `Mood = new MoodLook(Rgb.FromHex(0x8fb7c4), 0, 0.2, 0, 0.3, 0, 0, Moods.EveDensity)`
    - `const double Ambient = 0.56` (preview L295)

- [ ] **Step 1: Write the failing tests.**
  - Adam's base: `new SkyBase(new(0.86, 0.86, 0.84), new(0.95, 0.84, 0.66), new(0.98, 0.88, 0.63))`.
  - Ève's base: `new SkyBase(new(0.13, 0.42, 0.86), new(0.66, 0.84, 0.95), new(0.66, 0.84, 0.95))`.
  - Both are the `.tres` values; tolerance 1e-6.

```csharp
[Fact] public void FromHex_reads_bytes()                         // FromHex(0xd9a968) == (0.850980, 0.662745, 0.407843)
[Fact] public void Sandstorm_at_its_peak_matches_the_preview()   // Frame(SandstormLook.Mood, Adam, 1, 1):
// SkyTop (0.855129, 0.753482, 0.606635); Haze (0.904550, 0.758640, 0.544260); GroundBottom (0.920780, 0.780280, 0.528030); FogScale 0.725; Light 0.838
[Fact] public void Sandstorm_at_the_end_of_its_warning()         // (1, 0): SkyTop (0.858918, 0.836329, 0.788141); Haze (0.939900, 0.821920, 0.634280); FogScale 1; Light 0.964
[Fact] public void Wave_at_its_height()                          // Frame(TidalWaveLook.Mood, Eve, 1, 1): SkyTop (0.216157, 0.479529, 0.841725); Haze (0.643133, 0.819200, 0.919167); FogScale 1; Light 0.94
[Fact] public void No_mood_leaves_the_sky_as_it_is()             // (0, 0) → the base colours, FogScale 1, Light 1, for both looks
[Fact] public void The_haze_and_the_ground_bottom_move_together_on_Eve()   // equal bases stay equal for (0.3, 0.7) and (1, 1)
```

- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement.**
  - k = BuildWeight·build + StrengthWeight·strength.
  - SkyTop = Top.Lerp(Colour, k); Haze and GroundBottom lerp by 0.85k.
  - FogScale = BaseDensity / (BaseDensity + FogPerStrength·strength).
  - Light = 1 − LightPerK·k − LightPerStrength·strength − LightPerBuild·build.
- [ ] **Step 4: Run them and see them pass.**
- [ ] **Step 5: Commit**: "Give the climate model its colours and the moods of the sandstorm and the wave".

## Task 3: The preview's generators and the sand wall's table

**Files:**
- Create: `scripts/climate/model/PreviewRandom.cs` (`Mulberry32` and `PreviewRandom.Hash`).
- Modify: `SandstormLook.cs`, adding `WallBillow` and `Wall()`.
- Test: `unit-tests/ClimateModel.Tests/WallTests.cs`

**Interfaces:**
- Produces:
  - `sealed class Mulberry32`: `Mulberry32(uint seed)` and `double Next()`. An exact port of preview L159, with
    `unchecked` `uint` arithmetic, where a `uint` product is `Math.imul`.
  - `static class PreviewRandom`: `static double Hash(double n)`, the preview's L157 in double precision.
  - `readonly record struct WallBillow(double Angle, int Layer, double Radius, double Height, double Size,
    double Phase, double Across, double Delay, double Shade)`.
  - `static WallBillow[] SandstormLook.Wall()`: 54 billows.

- [ ] **Step 1: Write the failing tests** (1e-6 unless stated):

```csharp
[Fact] public void Mulberry32_gives_the_preview_s_stream()   // 1234: 0.073295, 0.703412, 0.902856; 1454: 0.483237, 0.787306
[Fact] public void Hash_gives_the_preview_s_values()         // Hash(0) 0.819311730, Hash(1) 0.104682426, Hash(19) 0.199092020 (1e-9)
[Fact] public void The_wall_is_the_preview_s_own()           // Length 54;
// [0]  = (0.014659, 0, 16.110236, 2.783427, 4.367604, 0.257384, -33.0, 0.188421, 0.048535)
// [1]  = (0.276907, 1, 15.196789, 5.152989, 3.548737, 2.003722, -31.777778, 1.590789, 0.663033)
// [53] = (6.314214, 2, 16.839479, 9.017408, 3.473308, 1.399941, 31.777778, 1.539568, 1.181844)
[Fact] public void The_top_layer_reaches_12_to_13_metres()   // over Layer 2: min(Height + Size) == 11.357042, max == 12.871208
```

- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement.** `Wall()` follows preview L370's draw order. For i in 0..53, with `l = i % 3`, draw
  from `new Mulberry32(1234)`:
  - Angle = i/54·τ + 0.2·next
  - Radius = 14 + 3·next
  - Height = 1.7 + 3.3l + 1.2·next
  - Size = 3.3 − 0.35l + 1.1·next
  - Phase = τ·next
  - Across = (i/54 − 0.5)·66, no draw
  - Delay = 1.6·next
  - Shade = l/2 + 0.3·next
- [ ] **Step 4: Run them and see them pass.**
- [ ] **Step 5: Commit**: "Port the preview's generators and rebuild the sand wall from them".

## Task 4: Emitters and the curve table

**Files:**
- Create in `scripts/climate/model/`: `Emitter.cs` (with its enums and `Span`), `CurveTable.cs`.
- Modify: `SandstormLook.cs` (`Haze`, `Grit`), `TidalWaveLook.cs` (`Spray`, `Mist`).
- Test: `unit-tests/ClimateModel.Tests/EmitterTests.cs`, `CurveTableTests.cs`

**Interfaces:**
- Produces:
  - `enum RateCurve { Build, Strength, Clearing, Presence, Extra0, Extra1, Extra2, Extra3 }`: row 0, then row 1
    of the curve table.
  - `enum SpawnShape { Disc, Crest }`, `enum SpriteShape { Hard, Soft, Hex, SoftRect }`,
    `enum Facing { Billboard, Flat, Streak }`
  - `readonly record struct Span(double Min, double Max)`. It is not named `Range`, which `System.Range` takes.
  - `sealed record Emitter(double PeakRate, RateCurve Rate, double Life, SpawnShape Spawn, double Reach, double
    Along, Span Height, Span VelocityX, Span VelocityY, Span VelocityZ, double Gravity, double Size0, double
    Size1, Rgb Colour0, Rgb Colour1, double Alpha, SpriteShape Shape, Facing Facing, double StreakScale, double
    Width, double FadeIn, double FadeOut, double Spin, bool Additive)`
    - `int Slots => (int)Math.Ceiling(PeakRate * Life)`
    - `double AcceptScale => PeakRate * Life / Slots`. A slot lives in a cycle when
      `hash < curve(birth) × AcceptScale`, so the births per second are `curve × AcceptScale × Slots / Life`,
      which is the curve × the peak rate.
  - `static class CurveTable`:
    - `const int Samples = 256`
    - `static double TimeOf(int i, double total) => (i + 0.5) / Samples * total`
    - `static float[] Sample(EventTimeline tl, Func<double, (double, double, double, double)> extra)`: 2 rows ×
      256 × RGBA. Row 0 is Build, Strength, Clearing, Presence; row 1 is `extra`.
- Emitter values. Speeds are in the event frame; for the wave, +X is seaward. Blank cells take the preview's
  `PD` defaults (preview L344): Alpha 1, FadeIn 8, FadeOut 3, Width 0.05, StreakScale 0.05, Gravity 0, Spin 0,
  Additive false, and Colour1 = Colour0.

  | Emitter | Rate | Life | Spawn | Height | Velocity | Size | Look |
  |---|---|---|---|---|---|---|---|
  | `Haze` (L372) | 26 × Strength | 2.3 | Disc, Reach 14 | 0.6..8.6 | X 3..6, Y 0.4..0.4, Z −1.5..1.5 | 3.6 → 6.8 | `#d9a968`, Alpha 0.2, Soft, Billboard, FadeIn 3, FadeOut 2 |
  | `Grit` (L373) | 130 × Strength | 0.6 | Disc, Reach 14 | 0.2..5.2 | X 12..18, Y −1..1, Z −2.5..2.5 | 0.3 → 0.3 | `#f6e6c0`, Alpha 0.7, Hard, Streak, StreakScale 0.045 |
  | `Spray` (L411) | 170 × Extra0 | 1 | Crest, Reach 17, Along 1 | 2..6 | X −13..−8, Y 2..8, Z −2..2; Gravity −14 | 0.34 → 0.1 | `#f4fbfb`, Hard, Billboard, Spin 7 |
  | `Mist` (L412) | 26 × Extra0 | 1.6 | Crest, Reach 15, Along 0 | 3..6 | X −5..−5, Y 1.5..1.5, Z 0..0 | 1.6 → 4 | `#dff3f4`, Alpha 0.3, Soft, Billboard, FadeIn 4, FadeOut 2 |

  The spray's height keeps 2 m and shrinks only the span above it: 2 + 4·u·(1 − (birth − W)/3.4), with u in
  [0, 1) (preview L411). The shader applies this; the factor stays between 0.029 and 1.118 inside the crash
  window, so no clamp is needed.

- [ ] **Step 1: Write the failing tests:**

```csharp
[Theory] [InlineData("Haze", 60, 0.996667)] [InlineData("Grit", 78, 1.0)] [InlineData("Spray", 170, 1.0)] [InlineData("Mist", 42, 0.990476)]
public void Slots_and_acceptance(string name, int slots, double scale)   // 1e-6
[Fact] public void Acceptance_gives_the_preview_s_rate()
// every emitter: AcceptScale * Slots / Life == PeakRate (1e-12); and Haze with { PeakRate = 8, Life = 0.9 }: Slots == 8, Slots * AcceptScale == 7.2 (1e-12)
[Fact] public void Particles_move_the_way_the_preview_blows_them()
// Haze and Grit VelocityX.Min > 0; Spray and Mist VelocityX.Max < 0; Spray.Gravity == -14; Haze.VelocityZ == new Span(-1.5, 1.5);
// Grit.VelocityY == new Span(-1, 1); Grit.VelocityZ == new Span(-2.5, 2.5); Spray.VelocityZ == new Span(-2, 2); none Additive; Spray.FadeIn == 8 and Spray.Alpha == 1
[Fact] public void Samples_sit_at_the_middle_of_each_256th()   // TimeOf(0, 33) == 0.064453125; TimeOf(10, 33) == 1.353515625; TimeOf(255, 33) == 32.935546875 (exact)
[Fact] public void Table_holds_the_envelopes_at_its_sample_times()   // Sand: row 0, sample i == (Build, Strength, Clearing, Presence)(TimeOf(i, 33)) within 1e-7, all i
[Fact] public void Table_holds_the_extra_row()        // extra = t => (t, 2t, 3t, 4t): row 1, sample 10 == (1.353515625, 2·…, 3·…, 4·…)
[Fact] public void Table_has_two_rows_of_256_RGBA()   // Length == 2048
```

- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement** `Emitter`, `CurveTable` and the four emitters with the table's values.
- [ ] **Step 4: Run them and see them pass.**
- [ ] **Step 5: Commit**: "Describe the sandstorm's and the wave's particles as emitters, and table their
  curves".

## Task 5: The wave's curves and the palms' lean

**Files:**
- Modify: `scripts/climate/model/TidalWaveLook.cs`.
- Test: `unit-tests/ClimateModel.Tests/WaveTests.cs`

**Interfaces:**
- Produces static methods of `TidalWaveLook`, all `(EventTimeline tl, double t)`. "Along" is metres seaward of
  the waterline in the shore frame (preview x − 1); `ta = t − W`.

  | Method | Formula |
  |---|---|
  | `CrestAlong` | Warning: `Lerp(97, 7, Clamp01((t − 3)/max(W − 3, MinSeconds)))`. After: `7 − 9·ta`. |
  | `CrestHeight` | `t < 3`: 0. Warning: `Lerp(1, 8, Smooth(3, W, t))·Smooth(3, 3.5, t)`. After: `8·(1 − Smooth(0.5, 3.4, ta))·tl.Presence(t)`. |
  | `DrawBack` | `1.4·Smooth(0, 7, t)·(1 − Smooth(W − 0.5, W + 1.5, t))·tl.Presence(t)`. Metres; the water shader subtracts it. |
  | `FloodRise` | `Smooth(0.6, 3, ta)·(1 − Smooth(0, 1, tl.Clearing(t)))` |
  | `CrashWindow` | `(−0.4 < ta && ta < 3.3 ? 1 : 0)·tl.Presence(t)` |
  | `CrashAlong` | `7 − 9·ta`: where spray and mist leave, for the whole window (preview L410 `xc = 8 − ta·9`) |
  | `PalmLean` | `−0.3·exp(−(ta − 1.4)²)·tl.Build(t)`, along the shore frame's +X. Negative is landward. |
  | `Extra` | (CrashWindow, CrashAlong, CrestHeight, DrawBack), the curve table's row 1 |

- [ ] **Step 1: Write the failing tests** (`Wave = TidalWaveLook.Durations`; 1e-6 unless stated):

```csharp
[Theory] // preview L406, shore frame
[InlineData(5.0, 71.285714, 2.387755)] [InlineData(7.0, 45.571429, 5.244898)] [InlineData(9.0, 19.857143, 7.612245)]
[InlineData(10.0, 7.0, 8.0)] [InlineData(11.0, -2.0, 7.368568)] [InlineData(12.0, -11.0, 3.793185)]
public void Crest_matches_the_preview(double t, double along, double height)
[Fact] public void Crest_rises_from_nothing_at_3_s()   // CrestHeight(3) == 0; (3.25) == 0.513074; (3.5) == 1.102041; |jump| < 1e-3 across 3.5
[Fact] public void Crest_passes_the_zone_centre_at_Active_plus_0_78_s()   // |CrestAlong(10.7778)| < 0.01; CrestHeight there 7.79 ± 0.01
[Theory] [InlineData(3.5, 0.7)] [InlineData(7.0, 1.4)] [InlineData(9.5, 1.4)] [InlineData(10.5, 0.7)] [InlineData(11.5, 0.0)]
public void Draw_back_matches_the_preview(double t, double metres)
[Theory] [InlineData(10.6, 0.0)] [InlineData(11.8, 0.5)] [InlineData(13.0, 1.0)] [InlineData(25.0, 1.0)] [InlineData(26.5, 0.5)] [InlineData(28.0, 0.0)]
public void Flood_rises_and_drains(double t, double rise)
[Fact] public void Crash_window_spans_the_spray()   // 0 at 9.59; 1 at 9.61 and 13.29; 0 at 13.31; CrashAlong(9.6) == 10.6, CrashAlong(13.3) == -22.7
[Fact] public void Palms_lean_landward_once()       // PalmLean(11.4) == -0.3; (12.1) == -0.183788; (28) == 0.0 exactly
[Fact] public void Wave_curves_end_at_zero_for_any_durations()
// for tl in (1, 1, 0.5), (10, 1, 0.5), (0.05, 0.05, 0.05): every method finite for t in −1..Total+1 step 0.001;
// CrestHeight, DrawBack, FloodRise, CrashWindow, PalmLean == 0 at Total
```

- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement** the formulas in the table.
- [ ] **Step 4: Run them and see them pass.**
- [ ] **Step 5: Commit**: "Give the tidal wave its crest, draw-back, flood and palm lean".

## Task 6: Height grids from faces, and the seaward side

**Files:**
- Create in `scripts/climate/model/`: `HeightGrid.cs`, `HeightRaster.cs`, `Seaward.cs`.
- Test: `unit-tests/ClimateModel.Tests/HeightTests.cs`

**Interfaces:**
- Produces:
  - `sealed class HeightGrid`:
    - `const float Bottomless = -1000f`
    - `HeightGrid(double minX, double minZ, double step, int columns, int rows)`: every cell starts at
      `Bottomless`
    - properties `MinX`, `MinZ`, `Step`, `Columns`, `Rows`, `float[] Heights` (row-major, row = z)
    - `double CellX(int c) => MinX + (c + 0.5) * Step`, and likewise `CellZ`
    - `double Sample(double x, double z)`: bilinear between cell centres, clamped at the edges
  - `static class HeightRaster`: `static void Rasterise(ReadOnlySpan<float> faces, HeightGrid grid)`. Faces are
    xyz × 3 per triangle, in the grid's frame. Each cell centre takes the highest triangle above it, and an
    uncovered cell stays `Bottomless`.
  - `static class Seaward`: `static (double X, double Z) From(HeightGrid zone)`. It is the unit vector of the
    sum of (cell centre − grid centre) over cells below 0, or (1, 0) when that sum is shorter than 1e-9: no low
    cell, or low cells that cancel out, as in a bottomless zone.
- Simplification of the spec's `HeightRaster` row: every uncovered cell is bottomless, with no caller flag,
  because the Adam footprints never leave the ground. The spec's line is updated in the same commit.

- [ ] **Step 1: Write the failing tests:**

```csharp
[Fact] public void A_flat_square_fills_its_cells()         // two triangles at y 1.5 over x,z −5..5; grid (−4, −4, 1, 8, 8): every cell 1.5
[Fact] public void The_top_triangle_wins()                 // plus a triangle at y 3 over part: those cells 3, the rest 1.5
[Fact] public void A_slope_is_interpolated()               // plane y = 0.2x: the cell at x = 2.5 reads 0.5 (1e-6)
[Fact] public void An_uncovered_cell_is_bottomless()       // == −1000
[Fact] public void A_cell_on_a_shared_edge_takes_the_edge_height()   // no Bottomless cell along the diagonal of a split square
[Fact] public void Triangles_outside_the_box_are_skipped() // a triangle at x 50 leaves the grid unchanged
[Fact] public void Sample_is_bilinear_and_clamped()        // y = 0.2x: Sample(1.0, 0) == 0.2 (1e-6); Sample(−100, 0) == the first column's value
[Fact] public void A_grid_off_the_origin_with_a_non_unit_step_maps_cells_to_metres()
// new HeightGrid(10, −20, 1.25, 4, 4): CellX(1) == 11.875, CellZ(2) == −16.875; plane y = 0.2x + 0.1z over x 5..20, z −25..−10:
// Heights[2*4+1] == 0.2·11.875 + 0.1·(−16.875) and Sample(11.5, −17.0) == 0.2·11.5 + 0.1·(−17.0) (1e-5)
[Theory] [InlineData(0, 1)] [InlineData(1, 0)] [InlineData(0.7071, 0.7071)]
public void Seaward_points_to_the_low_side(double x, double z)   // plane y = −(x·X + z·Z) on a centred grid: From() within 1e-3 of (x, z) normalised
[Fact] public void Seaward_defaults_to_plus_X_on_dry_land()     // all cells 1.5 → (1, 0)
[Fact] public void Seaward_of_a_bottomless_zone_is_plus_X()     // new HeightGrid(−18, −18, 1, 36, 36) untouched → (1, 0)
[Fact] public void Seaward_reads_the_z_axis()                   // off-origin grid with Heights = CellZ(row) + 17.5 → (0, −1)
```

- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement.**
  - **Rasterise.** For each triangle whose x/z bounds touch the grid, visit the cells whose centres lie in those
    bounds. Take x/z barycentric weights; a centre is inside when all three are ≥ −1e-9. Keep the highest y.
  - **Seaward.** Sum the offsets of the low cells. Return (1, 0) below a length of 1e-9, else normalise.
- [ ] **Step 4: Run them and see them pass.** Update the spec's `HeightRaster.cs` row.
- [ ] **Step 5: Commit**: "Turn collision faces into height grids and find the seaward side".

## Task 7: The model's quality gate

**Files:** whatever the gate changes in `scripts/climate/model/` and `unit-tests/ClimateModel.Tests/`.

- [ ] **Step 1: CRAP.** Run `py -3.12 tools/crap.py --threshold 10` with `unit-tests/` as the working directory,
  as a call of its own.
  - Check that the list holds `CapitalSpatial.Climate.Model.` methods. In the merged-solution case there are
    two coverage reports and the tool reads one. If the climate methods are missing, score from
    `dotnet test ClimateModel.Tests --collect:"XPlat Code Coverage" --settings coverage.runsettings` instead.
  - Every climate method must score ≤ 10.
- [ ] **Step 2: Mutation.** Run `dotnet stryker --config-file stryker-climate.json`, then
  `py -3.12 tools/survivors.py`. The target is 100 %. Kill each survivor with a test, or delete the dead code it
  shows. Name any survivor you keep, with the reason, in the commit message.
- [ ] **Step 3: Duplication.** Run `py -3.12 tools/dry.py ../nouveau-projet-de-jeu/scripts/climate/model` and
  remove every block ranked 0.8 or above.
- [ ] **Step 4: Run all model tests.**
- [ ] **Step 5: Commit**: "Kill the climate model's mutants and keep its CRAP under 10". The message quotes the
  score, the worst CRAP and the dry result.

## Task 8: The test harness and the effect's run

**Files:**
- Create:
  - `scripts/climate/ClimateEffect.cs`, `scripts/climate/IEffectPart.cs`, `scripts/climate/EffectRun.cs`,
    `scripts/climate/ReadingNeeds.cs`
  - `scripts/climate/Sandstorm.cs` (a skeleton: durations only)
  - `assets/climate/sandstorm/sandstorm.tscn` (a root with the script)
- Create: `tests/climate_harness.gd`, `tests/climate_run_test.gd`

**Interfaces:**
- Consumes: `EventTimeline`, `ClimatePhase` (Task 1).
- Produces:
  - **`abstract partial class ClimateEffect : Node3D`**
    - `[Signal] delegate void FinishedEventHandler()`
    - `[Signal] delegate void PhaseChangedEventHandler(ClimatePhase phase, double seconds)`
    - `[Export(PropertyHint.Range, "0.05,600,0.05,or_greater,suffix:s")] double WarningSeconds`, and likewise
      `ActiveSeconds` and `DissipationSeconds`. Subclass defaults are set in the subclass constructor, in the
      `NpcRoute` pattern.
    - `[Export] Node3D Surface`
    - `void Play()`, `bool IsPlaying()`, `void Advance(double seconds)`, `double RunTime { get; }`
    - `protected abstract EventTimeline Defaults { get; }`
    - `protected virtual ReadingNeeds Needs => new(Patch: false)`
    - `protected virtual IEffectPart[] Begin(EffectRun run)`: the world parts (sea cut, palms), restored at the
      end. Scene nodes such as fields and the disc are configured here but are not parts: they draw from the
      shared uniforms. Empty in this task.
    - `protected virtual void OnFrame(EffectRun run, double t)`: per-event uniforms each frame. Empty here.
    - `protected void SendToAll(StringName key, Variant value)`. It sets `key` on every collected material whose
      shader declares it, and counts how many materials each key reached. The list of (material, keys) is
      collected once at `Play()`.
    - `Godot.Collections.Array SentUniforms()`, for tests. Each entry is (key, number of materials reached),
      plus each key set by `Configure` or `SetInstanceShaderParameter` with its target node.
  - **`interface IEffectPart`**: `void Update(EffectRun run, double t)` and `void Restore()`.
  - **`sealed class EffectRun`**: `EventTimeline Timeline`. Task 10 adds `Place`; Task 12 adds `Curves`.
  - **`readonly record struct ReadingNeeds(bool Patch)`**.
  - **`Play()`.** Outside the tree, or while playing, it returns at once. Otherwise:
    1. copy the durations into a new `EventTimeline`;
    2. read the place (from Task 10);
    3. `Begin`;
    4. collect the `ShaderMaterial`s under the root (from Task 12);
    5. send the once-only uniforms;
    6. `_playedAt = _clock`;
    7. `Advance(0)`.
  - **`Advance(s)`**, in this order:
    1. move the clock;
    2. send `run_time` and `light`, then call `OnFrame` (from Task 12), then update the parts;
    3. set `Visible` (true only in Warning, Active or Dissipating);
    4. on reaching Gone, restore the parts in reverse creation order;
    5. emit `PhaseChanged` for each phase in `Entered(before, after)` (Gone with length 0);
    6. emit `Finished` if Gone was entered.
  - **Harness** (`extends SceneTree`):
    - `begin()`: `Engine.time_scale = 0`, a 600 s watchdog, and the `logged_errors.gd` logger.
    - `run(test)`, `finish(tests)`, `check(ok, name, detail)`.
    - `new_surface(planet) -> Node3D`: frees `Walker`, adds a `Camera3D` "Eye".
    - `new_effect(surface, kind, spawn, mode := PROCESS_MODE_DISABLED) -> Node3D`: instantiates
      `res://assets/climate/<kind>/<kind>.tscn` under the surface root, at `Land/ClimateSpawns/<spawn>`.
    - `place_eye(effect, azimuth)`:
      - offset 28·(sin az, 0, cos az) in the event frame, turned by the effect's shore angle on Ève;
      - height: the ground under the camera from a test ray on the `ground` body, raised to sea level on Ève,
        plus 1.7 m;
      - it looks at root + (0, 6.5, 0), with fov 65.9 and keep-height aspect.
    - `run_to(effect, t)`: `Play()` then `go_on`.
    - `go_on(effect, t)`: steps of 1/60 while `RunTime + STEP < t`, then one `Advance(t − RunTime)`, so it lands
      on t. A check meant at Gone also calls `Advance(1e-6)`.
    - `settle(frames := 10)`, `shot() -> Image` (root viewport, after `frame_post_draw`).
    - `same_frame(a, b)`: bytes on GL; at most 1/255 per channel on ANGLE.
    - `is_angle()`, `hide(effect, names)`, `delta(a, b) -> Image`.

- [ ] **Step 1: Write the failing tests** in `climate_run_test.gd` (Adam `ClimateSpawn3`):
  - `test_one_run_signals_each_phase_once`: `run_to(40)` hears `[Warning 10, Active 20, Dissipating 3, Gone 0]`;
    `Finished` fires once, after `PhaseChanged(Gone)`.
  - `test_a_long_hitch_still_signals_each_phase_once`: `Play()` then `Advance(60)` hears the same, and one
    `Finished`.
  - `test_is_playing_spans_the_run`: false before `Play()`; true after `run_to(Total − STEP)`; false after
    `run_to(Total)` and `Advance(1e-6)`.
  - `test_play_during_a_run_does_nothing`: `Play()` at t = 5 leaves `RunTime` at 5.
  - `test_play_after_gone_plays_again`: four more phases.
  - `test_play_outside_the_tree_does_nothing`: an effect not yet added: `Play()` logs nothing and `IsPlaying()`
    is false.
  - `test_a_run_keeps_its_durations`: setting `WarningSeconds = 2` at t = 5 still gives Active at t = 10 with
    length 20.
  - `test_the_game_path_runs_on_its_own`: at `time_scale` 1, `PROCESS_MODE_INHERIT`, under `--fixed-fps 60`,
    `Finished` fires 33 × 60 ± 1 frames after `Play()`. `time_scale` goes back to 0 after.
  - `test_the_root_hides_outside_the_run`: hidden before `Play()` and after Gone, shown between.
- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement**, then build and import.
- [ ] **Step 4: Run them and see them pass** on GL and ANGLE.
- [ ] **Step 5: Commit**: "Give climate effects a run that signals each phase once".

## Task 9: Ève's sea: a shared look and a cut

**Files:**
- Create:
  - `assets/surface/sea/sea_look.gdshaderinc`
  - `tests/fixtures/sea_stock.gdshader`: a copy of today's `sea.gdshader`, committed
- Modify:
  - `assets/surface/sea/sea.gdshader`
  - `tests/surface_scenes_test.gd`, adding `test_eve_has_its_sea` and `test_adam_has_its_volcano`
- Test: `tests/climate_sea_test.gd`

**Interfaces:**
- Produces:
  - **`sea_look.gdshaderinc`.** It moves in, unchanged from `sea.gdshader`: the uniforms, `wave()` and the three
    waves. It adds two functions:
    - `vec3 sea_normal(vec2 place, float pixel, mat4 view_matrix)`
    - `vec4 sea_colour(vec3 normal, vec3 view, float water_through)`, which returns ALBEDO in rgb and ALPHA in a
  - **`sea.gdshader`** keeps `behind_depth` and its read, which `tools/sea_cost.gd` checks. It gains:
    - `instance uniform vec4 cut = vec4(0.0)` (centre x, centre z, half along, half across)
    - `instance uniform float cut_angle = 0.0`
    - it discards where (place − centre), turned back by `cut_angle`, lies inside the half sizes.

- [ ] **Step 1: Take the reference frames.** Run `"$G" --path "$P" --resolution 480x270 --fixed-fps 60 -s
  tools/surface_pictures.gd -- <abs %TEMP%/climate-checks/sea-before> eve`. Copy `sea.gdshader` to
  `tests/fixtures/sea_stock.gdshader`.
- [ ] **Step 2: Write the failing tests** (Ève, `time_scale` 0):
  - `test_the_new_sea_draws_the_stock_sea`.
    - It renders from the eye and from 80 m above, twice: with `Land/Sea`'s `material_override` set to a
      `ShaderMaterial` of the fixture (with `sea_material.tres`'s values), then with the new material and the
      cut unset.
    - The two frames are `same_frame`.
    - Guard: ≥ 30 % of pixels have a sea hue (160-200°).
  - `test_a_cut_removes_the_sea_inside_its_box`. With `cut = (−18.71, 43.17, 10, 10)` and `cut_angle = 0`, seen
    from (−18.71, 20, 23.17):
    - the pixel over (−18.71, 0, 43.17) changes from its stock colour;
    - one over (−18.71, 0, 70) does not.
    - With `cut_angle = 0.6` and half sizes (20, 4), the point 15 m out along the turned +X is cut and the
      mirrored point is not.
  - `test_a_cut_set_and_cleared_leaves_the_stock_sea`: same_frame with the stock frame.
- [ ] **Step 3: Run them and see them fail.**
- [ ] **Step 4: Move the look into the include and add the cut.**
- [ ] **Step 5: Prove the refactor.** Re-run Step 1's command into `sea-after/`; every PNG must be byte-identical.
  Run `tools/sea_cost.gd` once to see its text checks pass.
- [ ] **Step 6: Run the tests** on GL and ANGLE, plus `surface_scenes_test.gd` and `surface_walker_test.gd`
  headless.
- [ ] **Step 7: Commit**: "Share the sea's look in an include and let an effect cut a hole in it". The message
  states the byte-identical proof.

## Task 10: Reading the place

**Files:**
- Create: `scripts/climate/PlaceReading.cs`.
- Modify:
  - `ClimateEffect.cs`: reads the place in `Play()`, sets `EffectRun.Place`, and adds the tests-only accessors
  - `EffectRun.cs`
- Test: `tests/climate_reading_test.gd`

**Interfaces:**
- Consumes: `HeightGrid`, `HeightRaster`, `Seaward` (Task 6); `ReadingNeeds` (Task 8).
- Produces:
  - **`sealed class PlaceReading`**
    - `HeightGrid Zone`: 36 × 36 cells at 1 m, in the event frame
    - `HeightGrid? Patch`, only with `Needs.Patch`: shore frame, 1.25 m cells, from 35 m inland to 115 m out,
      ±50 m across
    - `ImageTexture ZoneTexture`, `ImageTexture? PatchTexture` (`Image.Format.Rh`)
    - `Vector2 Seaward` (event frame), `float ShoreAngle` (see Global Constraints)
    - `float SeaLevel`: `Sea.GlobalPosition.Y − root.GlobalPosition.Y`, or −1000 with no Sea
    - `WorldEnvironment? Environment`, `DirectionalLight3D? Sun`, `GeometryInstance3D? Sea`
    - `MeshInstance3D[] Palms`
    - `static PlaceReading Read(Node3D root, Node3D? surface, ReadingNeeds needs)`
  - **`ClimateEffect.FindSurface()`**: `Surface`, else the nearest ancestor with a `WorldEnvironment` child named
    `Environment`.
  - **Tests-only accessors on `ClimateEffect`:** `float ReadingHeightAt(Vector2 eventXZ)`,
    `Vector2 ReadingSeaward()`, `float ReadingShoreAngle()`,
    `Godot.Collections.Array<MeshInstance3D> ReadingPalms()`, and `Godot.Collections.Dictionary ReadingFound()`
    with the keys `environment`, `sun` and `sea` (null when missing).
- **Faces.** They come from the `ConcavePolygonShape3D` of every `CollisionShape3D` under bodies in the group
  `ground` (`GetFaces()`), moved into the grid's frame: the root's inverse global transform, then the shore turn
  for the patch.
- **Palms.** They are the `Land/Scenery` children whose `SceneFilePath` is
  `res://assets/surface/palm/palm_eve.tscn`, with an origin within 30 m of the root. Each one's mesh is its child
  `PalmEve`.

- [ ] **Step 1: Write the failing tests:**
  - `test_zone_heights_match_the_ground`: at Adam `ClimateSpawn1` (a dune), at 20 points, `ReadingHeightAt`
    equals a test ray's hit on the `ground` body, ±0.05 m.
  - `test_the_sea_lies_south_of_eve_spawn_4`: `ReadingSeaward` is within 25° of (0, +1) there, and within 25° of
    (0, −1) at `ClimateSpawn1`.
  - `test_the_shore_angle_turns_x_seaward`: `Basis(Vector3.UP, ReadingShoreAngle()) * Vector3.RIGHT` matches the
    seaward vector within 1e-4.
  - `test_the_palms_in_reach_are_found`: at Ève `ClimateSpawn4`, `ReadingPalms` equals the brute-force set.
  - `test_no_surface_reads_nothing_quietly`: under a bare `Node3D`: a bottomless zone, every `ReadingFound`
    value null, no palms, seaward (1, 0), nothing logged.
  - `test_props_never_enter_the_map`: at Adam `ClimateSpawn3`, the cell under `Rock20` reads the ground's
    height.
- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement.** Print the reading's time once per run with `print_verbose` for Task 19.
- [ ] **Step 4: Run them and see them pass.**
- [ ] **Step 5: Commit**: "Read the ground, the sea's side and the palms once when an effect plays".

## Task 11: The sky tint

**Files:**
- Create: `scripts/climate/SkyTint.cs`.
- Modify: `ClimateEffect.cs`, `Sandstorm.cs` (`Mood`).
- Test: `tests/climate_sky_test.gd`

**Interfaces:**
- Consumes: `Moods`, `MoodLook`, `SkyBase` (Task 2); `PlaceReading.Environment`, `.Sun` (Task 10).
- Produces:
  - **`sealed class SkyTint : IEffectPart`**, built with `SkyTint(WorldEnvironment env, DirectionalLight3D? sun,
    MoodLook look)`.
    - **Constructor.** It reads a `SkyBase` (`sky_top_color`, `fog_light_color`, `ground_bottom_color`), the
      fog begin and end, the ambient energy and the Sun's energy. It sets
      `env.Environment = (Godot.Environment)original.DuplicateDeep(Resource.DeepDuplicateMode.All)`.
    - **`Update`** writes `Moods.Frame(look, base, Build, Strength)`, each value only when it changed:
      - `SkyTop` → `sky_top_color`;
      - `Haze` → `sky_horizon_color`, `ground_horizon_color` and `fog_light_color`;
      - `GroundBottom` → `ground_bottom_color`;
      - `FogScale` × base → fog begin and end;
      - `Light` × base → ambient energy and the Sun's energy.
    - **`Restore`** puts back the original Environment object and the Sun's energy, on nodes that are still
      valid (`GodotObject.IsInstanceValid`).
  - **`ClimateEffect`**: `protected virtual MoodLook? Mood => null`. When `Mood != null` and
    `Place.Environment != null`, the base builds the `SkyTint` as the first part. Subclasses never return it from
    `Begin`.
  - **`Sandstorm`**: `Mood => SandstormLook.Mood`.

- [ ] **Step 1: Write the failing tests** (sandstorm, Adam `ClimateSpawn3`):
  - `test_the_tint_follows_the_model`: at t = 20, `sky_top_color` of the Environment in use is within 1/255 of
    (0.855129, 0.753482, 0.606635). The haze is one colour in all three places, and the fog end is 101.5 ± 0.01.
  - `test_the_shared_sky_is_never_written`: during the run `load("res://assets/surface/adam_sky.tres")` still has
    sky top (0.86, 0.86, 0.84).
  - `test_gone_puts_the_sky_back`: after `run_to(Total)` and `Advance(1e-6)`:
    - the same Environment object as before `Play()`;
    - the same Sun energy;
    - after `settle()`, a frame that is `same_frame` with the pre-play frame. Guard: at t = 20 that frame
      differs on ≥ 5 % of pixels.
  - `test_freeing_the_effect_mid_run_puts_the_sky_back`: `queue_free` at t = 15 gives the same three facts.
  - `test_freeing_the_surface_mid_run_logs_nothing`.
  - `test_runs_in_a_row_do_not_stack_their_tint`: `ClimateSpawn3`, then `ClimateSpawn4`. At t = 20 the second
    sky top equals the first's, and the original object comes back after each.
  - `test_a_storm_without_a_surface_still_runs`: under a bare `Node3D` it hears four phases and one `Finished`,
    and nothing is logged.
- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run them and see them pass** on GL and ANGLE.
- [ ] **Step 5: Commit**: "Tint the planet's sky through a copy for the run and put it back".

## Task 12: The kit's fields and shaders

**Files:**
- Create in `assets/climate/common/`:
  - `climate_hash.gdshaderinc`, `climate_place.gdshaderinc`, `climate_slots.gdshaderinc`,
    `climate_light.gdshaderinc`, `billow.gdshaderinc`
  - `sprite_mix.gdshader`, `sprite_add.gdshader`
- Create in `scripts/climate/`: `IcosahedronMesh.cs`, `BillowField.cs`, `SpriteField.cs`, `CurveTexture.cs`.
- Modify: `ClimateEffect.cs` (the materials, shared uniforms and `RunCurves()`) and `EffectRun.cs` (`Curves`).
- Test: `tests/climate_fields_test.gd`, with the probes `tests/climate_slot_probe.gdshader` and
  `tests/climate_billow_probe.gdshader`.

**Interfaces:**
- Consumes: `Emitter`, `CurveTable` (Task 4); `PreviewRandom.Hash` (Task 3); `SandstormLook.Ambient` and
  `TidalWaveLook.Ambient` (Task 2); `PlaceReading` (Task 10).
- Produces:
  - **`climate_hash.gdshaderinc`**: `uint climate_bits(uint x)` (lowbias32) and
    `float climate_random(uint id, uint cycle, uint salt)`, in [0, 1).
  - **`climate_place.gdshaderinc`**:
    - uniforms `run_time`, `total`, `vec3 phase_times` (W, A, D), `sampler2D curves`;
    - `sampler2D zone_heights : filter_nearest`, `vec4 zone_box` (min x, min z, step, columns), `float zone_rows`;
    - `sampler2D patch_heights : filter_nearest`, `vec4 patch_box` (in the shore frame), `float patch_rows`;
    - `float shore_angle`, `float sea_level`;
    - `float curve(int row, int channel, float t)`;
    - `float ground_at(vec2 event_xz)` and `float patch_ground_at(vec2 shore_xz)`: a hand bilinear with
      `texelFetch` and floored divisors. `patch_ground_at` gives −1000 outside its box.
  - **`climate_slots.gdshaderinc`**: `bool slot_alive(uint id, float life, float slots, float accept_scale, int
    rate_row, int rate_channel, out uint cycle, out float age, out float birth)`.
    - oᵢ = (i + random(i, 0, 0))/N × life;
    - k = uint(floor((t − oᵢ)/life)), only when t ≥ oᵢ;
    - alive when `climate_random(i, k, 1) < curve(rate_row, rate_channel, birth) × accept_scale`.
  - **`climate_light.gdshaderinc`**: `vec3 climate_lit(vec3 base, vec3 normal, float emissive)`, from `sun_dir`,
    `ambient` and `light`.
  - **Sources of the light uniforms.**
    - `sun_dir` is `−Sun.GlobalBasis.Z` in the root's frame, normalised, or normalize(0.5, 0.75, 0.4) with no
      Sun.
    - `ambient` is the look's `Ambient`.
    - `light` is the tint's current `Light`, or 1 with no tint.
  - **`IcosahedronMesh.Build()`**: a non-indexed `ArrayMesh` from preview L311-313's vertices and faces, in
    their order. 20 faces, 60 vertices, flat normals. The vertex colour grey of face f is
    `0.9 + 0.1·PreviewRandom.Hash(f)`.
  - **`BillowField : MultiMeshInstance3D`**: `void Configure(int count, Aabb box)`, with identity transforms, a
    custom AABB and no shadow casting.
  - **`SpriteField : MultiMeshInstance3D`**: `void Configure(Emitter e, Aabb box, float nearFade = 0)`. It sends
    each emitter value once as its uniform, including `accept_scale = e.AcceptScale` and
    `slots = e.Slots`.
  - **Sprite shaders.** Alpha and size are × `curve(0, 3, run_time)` (Presence). `near_fade`, when above 0, is
    `alpha *= Smooth(near_fade·size, 3·near_fade·size, distance to the camera)`. 0 means off.
  - **`CurveTexture.From(float[] table) -> ImageTexture`** (`Image.Format.Rgbah`, 256 × 2, linear filter).
    `ClimateEffect.RunCurves()` returns it, for tests.
  - **Shared uniforms**, through `SendToAll`:
    - once at `Play()`: `curves`, `total`, `phase_times`, `zone_*`, `patch_*` (when read), `shore_angle`,
      `sea_level`, `sun_dir`, `ambient`;
    - every frame: `run_time` and `light`.

- [ ] **Step 1: Write the failing tests:**
  - `test_slots_match_the_rule`. The probe draws slot i of a 512-slot field as one pixel at x = i in a
    512 × 1 SubViewport, white when alive. It uses life 0.9, rate 8 on Strength, so
    `accept_scale = 8 × 0.9 / 512 = 0.0140625`, and the curves of a played sandstorm (`RunCurves()`).
    - At t = 15, 31 and 32.9 the white set equals the oracle's alive set. The oracle is a GDScript port of the
      rule that reads Strength from `RunCurves().get_image()` (half floats), interpolates linearly between
      texel centres, and ports lowbias32 with `& 0xFFFFFFFF`.
    - Guard: the oracle's set at t = 15 has ≥ 3 slots.
    - The distinct (i, k) births over 12..20 s number 64 ± 24.
  - `test_zero_uniforms_draw_nothing`. Every `.gdshader` under `res://assets/climate/`, except
    `palm_bend.gdshader`, drawn on its real mesh (a 64-instance MultiMesh for fields, the disc mesh, the patch
    grid) with default uniforms, leaves the grey behind it untouched and logs nothing.
    - Guard: the same node with valid uniforms (`run_time` 15, `total` 33, white curves, `light` 1) changes
      ≥ 1 % of pixels.
    - Steps 4 of Tasks 13 to 17 re-run this file.
  - `test_billows_face_the_sun`. A probe including `billow.gdshaderinc` draws one billow at yaw 0 with
    `sun_dir` (0, 1, 0), ambient 0.52, light 1 and emissive 0. Each visible face's pixel equals
    grey_f·(0.52 + 0.48·max(n_f·up, 0)) ± 2/255. Faces 1 and 2 (n·up 0.934172) read 0.881700 and 0.949045;
    faces 6, 8, 15 and 18 (horizontal normals) read 0.519061, 0.510760, 0.511178 and 0.517151.
  - `test_no_climate_shader_reads_time_or_depth`. A text scan of `res://assets/climate/` finds no `TIME` and no
    `hint_depth_texture`. Among the sea files, only `sea_look.gdshaderinc` has `TIME`.
- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run them and see them pass** on GL and ANGLE.
- [ ] **Step 5: Commit**: "Add the climate kit: stateless slots, billows and sprites".

## Task 13: The warning disc

**Files:**
- Create: `assets/climate/common/warning_disc.gdshader`, `scripts/climate/WarningDisc.cs`,
  `tests/climate_disc_probe.gdshader`.
- Modify: `sandstorm.tscn` (adds `WarningDisc`).
- Test: `tests/climate_look_test.gd` (new file)

**Interfaces:**
- Produces: `partial class WarningDisc : MeshInstance3D`. In `_Ready` it builds preview L304-308's disc: 44
  segments, rings at 0, 5, 10, 14.45 and 15 m, with rim vertices marked by vertex colour alpha 1.
  - Its shader lays each vertex at `max(ground_at(xz), sea_level) + 0.13`, at priority 2, colour `#ff3b30`.
  - Alpha (preview L600-601), with `act = Smooth(W − 0.3, W + 1.2, t)` and `pulse = 0.25 + 0.08·sin(5t)`:
    - fill: `Lerp(pulse, 0.07, act)·(1 − Clearing)·Smooth(0, 0.4, t)`
    - rim: `Lerp(0.9, 0.38, act)·(1 − Clearing)·Smooth(0, 0.4, t)`
- **Measuring the disc.** Each disc test shoots the moment twice, with `WarningDisc` visible and hidden, and every
  other child of the effect hidden. It measures the delta toward red: Δr ≥ +0.05 and Δg ≤ −0.05. The camera is
  80 m above the zone, looking 60° down.

- [ ] **Step 1: Write the failing tests:**
  - `test_the_disc_warns_in_red`: at t = 5, ≥ 2 % of pixels move toward red, in each of 8 sectors around the
    zone centre.
  - `test_the_disc_settles_when_active`: the mean delta at W + 2 is lower than at t = 5, and above 0.
  - `test_the_disc_fades_out`: the delta is 0 at Total − 0.05 s. Guard: it is above 0 at W + A + 0.5.
  - `test_the_disc_follows_the_ground_and_sea`. The probe includes `climate_place.gdshaderinc` and the disc's
    height function and draws one pixel per point for 64 zone points. A pixel is white when
    |height − (max(`ReadingHeightAt(p)`, sea level) + 0.13)| < 0.03. All 64 are white at Adam `ClimateSpawn1`
    and at Ève `ClimateSpawn4`.
- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run them and see them pass**, and re-run `climate_fields_test.gd`.
- [ ] **Step 5: Commit**: "Show the warning zone as the GDD's translucent red disc".

## Task 14: The sandstorm

**Files:**
- Create: `assets/climate/sandstorm/sand_wall.gdshader`.
- Modify:
  - `scripts/climate/Sandstorm.cs`
  - `sandstorm.tscn` (`Wall` BillowField, `Haze` and `Grit` SpriteFields)
  - `tests/climate_look_test.gd`, `tests/climate_run_test.gd`

**Interfaces:**
- Consumes: Tasks 2-4, 12 and 13.
- Produces:
  - **The wall's uniforms.** `sand_wall.gdshader` takes `vec4 wall_a[54]` = (Angle, Radius, Height, Size) and
    `vec4 wall_b[54]` = (Phase, Across, Delay, Shade); layer = i % 3.
  - **Placement** follows preview L374-375, with the size also × `Smooth(0, 1, t)` (the pop-in fix) and ×
    Presence.
  - **Look.** The colour is mix(`#cf9654`, `#e9c98a`, Shade), with an emissive share of 0.6.
  - **`Sandstorm.Begin`** configures the Wall (54), the Haze (`SandstormLook.Haze`, `nearFade` set in Task 19)
    and the Grit, and returns no parts: the base adds the tint.
- **A sand pixel** is one that differs from the pre-play frame by more than 20/255 and lies in the sand window
  (hue 25-45°, saturation 0.25-0.65).

- [ ] **Step 1: Write the failing tests:**
  - **Look tests.**
    - `test_the_wall_closes_round_the_zone`: at t = 10, seen from 80 m up looking down, each of 8 sectors has
      sand pixels at the wall's screen radius ± 25 %.
    - `test_the_wall_starts_far_upwind`: at t = 2, from 150 m up framing x −100..20, sand pixels exist more than
      70 m upwind (the guard), and none lie within 20 m of the zone.
    - `test_the_sky_turns_ochre`: with every effect child hidden, the top fifth's mean colour at W + 10 has moved
      toward `#d9a968` by ≥ 30 % of the model's sky-top share, against the pre-play frame.
    - `test_the_haze_and_grit_wait_for_the_storm`: at t = 5 the frames with Haze and Grit visible and hidden are
      `same_frame`; at W + 10 they differ on ≥ 5 % of the zone's screen pixels.
    - `test_only_the_disc_is_red`: with `WarningDisc` hidden, no pixel at t = 5, 10, 20 or 31 has a hue within
      10° of `#ff3b30` with saturation > 0.5.
  - **Run tests.**
    - `test_nothing_pops_at_gone`: at `run_to(Total − 3·STEP)` and after `settle()`, the frame is within 3/255
      of the pre-play frame on ≥ 99.5 % of pixels. Guard: at W + A + 0.5, ≥ 5 % of pixels differ by > 20/255.
    - `test_nothing_pops_in_at_play`: at t = STEP, after `settle()`, the same tolerance. Guard: at t = 3 the
      frame differs.
    - `test_the_storm_leaves_nothing`: after Gone (`run_to(Total)`, `Advance(1e-6)`, `settle()`), the frame is
      `same_frame` as the pre-play frame.
    - `test_a_storm_replays_the_same_frames`: `same_frame` at 5, W + 2 and W + A + 0.5 across two runs. Guard:
      each differs from pre-play.
    - `test_frames_do_not_depend_on_the_step`: at t = 15, 900 steps of 1/60, 375 of 1/25 and one `Advance(15)`
      are within 2/255 after `settle()`. Guard: Haze visible and hidden differ.
    - `test_a_frozen_moment_stays_still`: with `time_scale` 1 and the effect `PROCESS_MODE_DISABLED`, 60 frames
      are identical. `time_scale` goes back to 0. Guard: the frame differs from pre-play.
    - `test_the_fields_carry_the_preview_rates`: Haze `accept_scale × instance_count / life` == 26, Grit's == 130
      (1e-3).
    - `test_every_sent_uniform_reaches_a_material`:
      - `SentUniforms()` is not empty;
      - every `SendToAll` key reached ≥ 1 material;
      - every `Configure` or instance key is in its target's uniform list (for instance keys,
        `RenderingServer.instance_geometry_get_shader_parameter_list`).
    - `test_storms_make_no_garbage`: 300 frames of `Advance(STEP)` from W + 5 read 0 bytes on the
      `GarbageMeter`, after a warm second and minus the meter's own reading.
    - `test_the_storm_looks_the_same_wherever_it_stands`. Two stages, built and freed one after the other: a
      200 m flat body with a `ConcavePolygonShape3D` in group `ground`, a copy of Adam's Environment and Sun,
      and a storm at (0, 0, 0) or at (300, 0, −120), with the camera placed the same way relative to the root.
      At t = 5, 12 and 31 the frames match within 2/255 on ≥ 99.9 % of pixels. Guard: each differs from its
      stage without the storm.
    - `test_storms_in_two_worlds_are_independent`: two Adam surfaces, each in its own SubViewport with
      `own_world_3d`. A storm in one changes no pixel of the other and leaves its Environment object.
- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run them and see them pass** on GL and ANGLE, and re-run `climate_fields_test.gd`.
- [ ] **Step 5: Commit**: "Roll the wall of sand in, storm, and clear it away".

## Task 15: The water patch and the sea cut

**Files:**
- Create:
  - `assets/climate/common/water.gdshaderinc`, `water_patch.gdshader`
  - `scripts/climate/WaterPatch.cs`, `scripts/climate/SeaCut.cs`
  - `scripts/climate/TidalWave.cs` (`Needs => new(Patch: true)`, `Mood => TidalWaveLook.Mood`)
  - `assets/climate/tidal_wave/tidal_wave.tscn`, with `WaterPatch` and `WarningDisc`
- Test: `tests/climate_sea_test.gd` (adds the patch's tests)

**Interfaces:**
- Consumes: `sea_look.gdshaderinc` (Task 9); `PlaceReading.Patch`, `.ShoreAngle`, `.Sea` (Task 10); the
  `TidalWaveLook` curves (Task 5); `SendToAll`, `OnFrame` (Task 8).
- Produces:
  - **`water.gdshaderinc`**: `float water_height(vec2 shore_xz, out float foam)`, in the shore frame, from
    preview L328 and L405-409:
    - the ripples × `build`;
    - minus the draw-back, `draw_back·Smooth(43, 7, x)·exp(−z²/480)`;
    - plus the crest, `crest_height·exp(−dx²/(dx < 0 ? 14 : 80))·exp(−z²/420)` with `dx = x − crest_along`;
    - then the flood as `max(·, (2.5 + 0.22·sin(2.2t + 0.4x + 0.3z))·flood_rise·Smooth(16, 11.5, distance to
      the zone centre))`;
    - and the foam shares.

    Every term is also × the edge fade: 1 inside, 0 over the patch's last 10 m.
  - **`TidalWave.OnFrame`** sends `crest_along`, `crest_height`, `draw_back`, `flood_rise` and `build` from the
    model.
  - **`water_patch.gdshader`**: `blend_mix, depth_draw_always, cull_disabled`, priority 3.
    - On the front face: `sea_colour(normal, view, water_through)`, where
      `water_through = (water − patch_ground_at) / max(|view.y|, 0.02)`, or 1000 where the map is bottomless.
      The turquoise lift and the white foam go on top.
    - On the back face: `ALBEDO = vec3(0)`, `EMISSION = deep_color`, `ALPHA = 1`, `ROUGHNESS = 1`,
      `SPECULAR = 0`.
    - It collapses its vertices when `total <= 0.0`, so zero uniforms draw nothing.
  - **`WaterPatch.Build(PlaceReading place)`**: the grid in the shore frame, 1.5 m within 25 m of the zone and
    4 m beyond, over the patch footprint.
  - **`SeaCut : IEffectPart`**: sets the Sea's `cut` to the patch box and `cut_angle` to the shore angle;
    `Restore` zeroes both. It is added only when `Place.Sea != null`.

- [ ] **Step 1: Write the failing tests** (Ève `ClimateSpawn4`, `time_scale` 0). Each patch test also takes a
  shot with `WaterPatch` hidden and the cut still set. That shot must differ from the stock frame by > 20/255 on
  ≥ 2 % of the pixels in the cut box's screen area, and `cut` must be non-zero during the run.
  - `test_the_patch_at_rest_is_the_sea`: at t = 0 the frame differs from the stock frame by ≤ 6/255 per channel,
    from the eye and from 80 m above at 60° down.
  - `test_no_seam_at_the_patch_edge`: at W + 2, along the cut line, no pixel column steps by more than 6/255
    between its inside and outside rows, from both cameras.
  - `test_a_sprite_in_front_of_the_sea_shows`: a magenta test sprite at priority 5, 1 m above the sea in front of
    the camera, covers its pixels.
  - `test_a_sprite_behind_the_wave_is_hidden`: at W + 0.5, a magenta sprite 3 m behind the crest, at its height,
    covers no pixel.
  - `test_the_disc_shows_through_the_flood`: at W + 10 the disc's delta (Task 13's method) is above 0 inside the
    zone, and lower than at t = 5.
  - Re-run `test_the_new_sea_draws_the_stock_sea` (Task 9).
- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run them and see them pass** on GL and ANGLE, and re-run `climate_fields_test.gd`.
- [ ] **Step 5: Commit**: "Draw the wave's water as Ève's own sea and cut the sea under it".

## Task 16: Bending palms

**Files:**
- Create: `assets/climate/common/palm_bend.gdshader`, `scripts/climate/PalmBend.cs`.
- Test: `tests/climate_sea_test.gd` (adds the palm tests)

**Interfaces:**
- Consumes: `PlaceReading.Palms`, `.Seaward`, `.ShoreAngle` (Task 10); `TidalWaveLook.PalmLean` (Task 5).
- Produces:
  - **`palm_bend.gdshader`.** A hand copy of Godot 4.7.2's BaseMaterial3D template for the palm's settings:
    albedo, ORM and light 64×1 strips; metallic from B, roughness from G; emission (1, 1, 1) with the Multiply
    operator; `texture_filter` 2. A header note names the template. It adds `instance uniform vec2 lean` (world
    x/z), turns it into model space, and shears `VERTEX.xz += lean_model · VERTEX.y`.
  - **`PalmBend : IEffectPart`**, built with `PalmBend(MeshInstance3D[] palms, Func<Vector3, double, Vector2>
    leanAt)`. One shared bend material holds the palm's textures. `Restore` puts back each palm's previous
    `MaterialOverride` (null today). It is added only when there are palms.
  - **The wave's lean.** `leanAt = (pos, t) => (float)TidalWaveLook.PalmLean(run.Timeline, t) * seawardWorld`,
    where `seawardWorld` is the normalised xz of `root.GlobalBasis * (Seaward.X, 0, Seaward.Y)`, computed once.

- [ ] **Step 1: Write the failing tests:**
  - `test_a_still_bend_is_the_stock_palm`: all 45 palms with the bend material at lean 0 give the stock frame,
    byte for byte on GL and `same_frame` on ANGLE, from two cameras, shadows included.
  - `test_a_lean_tilts_the_crown_landward`: at Ève `ClimateSpawn4`, a lean of −0.3 × seawardWorld, which is
    (0, −0.3) there, moves a palm's crown pixels toward the land on screen, with the trunk base fixed.
  - `test_gone_gives_the_palms_back_their_material`: after a tidal-wave run every palm's `MaterialOverride` is
    what it was.
- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run them and see them pass.**
- [ ] **Step 5: Commit**: "Let palms lean during an event, unchanged when still".

## Task 17: The tidal wave

**Files:**
- Modify:
  - `scripts/climate/TidalWave.cs`
  - `tidal_wave.tscn` (`Spray` and `Mist` SpriteFields)
  - `sprite_mix.gdshader`, `sprite_add.gdshader` (the Crest spawn)
  - `tests/climate_look_test.gd`, `tests/climate_run_test.gd`

**Interfaces:**
- Consumes: Tasks 5, 12, 13, 15 and 16.
- Produces:
  - **`TidalWave.Begin`** configures the disc, the patch and the Spray and Mist fields, and returns the sea cut
    and the palm bend. The curve table's row 1 is `TidalWaveLook.Extra`.
  - **The Crest spawn.**
    - along = `curve(1, 1, birth)` (CrashAlong) ± `Along`;
    - across = ±`Reach`;
    - for the spray, height = `Height.Min + (Height.Max − Height.Min)·u·(1 − (birth − W)/3.4)`.

- [ ] **Step 1: Write the failing tests** (Ève `ClimateSpawn4`, eye from `place_eye(effect, −0.8)`):
  - **Look tests.**
    - `test_the_sea_draws_back_before_the_wave`: with `WarningDisc` hidden, a pixel that had a sea hue
      (160-200°) before `Play()` shows wet sand (hue 30-50°) at t = 7.
    - `test_the_crest_stands_8_metres_at_the_zone`: with Spray and Mist hidden, at W + 0.78 the highest
      foam-white pixel above the zone centre's screen column is 7.8 ± 0.5 m above the waterline, converted with
      the camera's projection.
    - `test_the_flood_covers_the_zone`: the ground point 6 m landward, shore (−6, 0), is not water before
      `Play()` or at t = 5, and is water at W + 10.
    - `test_the_zone_is_drained_at_gone`: that point is dry at Total − 0.05 s. Guard: it is water at
      W + A + 0.5. After Gone the frame is `same_frame` as before `Play()`.
    - `test_spray_flies_off_the_crest`: at W + 0.5 spray pixels exist above the crest line; none at t = 9.
    - `test_the_spray_and_mist_wait_for_the_crash`: identical with them hidden or shown at t = 9; different at
      W + 1.
    - `test_palms_lean_landward_as_the_wave_hits`: at W + 1.4 the crowns of the palms in reach have moved ≥ 3 px
      landward on screen since t = 0, with the bases fixed; at W + 4 they are back within 1 px.
    - `test_from_under_the_flood_the_water_shows_its_underside`: at W + 10, from 1.7 m above the ground 1 m
      landward of the waterline, looking up 30°, half the top third is within 12/255 of `#05477A`, and no pixel
      shows the sky.
    - `test_spray_under_the_flood_is_hidden`: at W + 3, a magenta sprite 0.5 m under the flood surface covers
      no pixel.
    - `test_only_the_disc_is_red`: as in Task 14.
    - `test_a_wave_by_the_edge_of_the_ground_draws_cleanly`. At Ève `ClimateSpawn6` the wave plays to Gone with
      no error, and the seaward side is within 45° of (+1, +1). At W + 0.5, from 80 m above, the patch past
      x = 100 matches the sea there within 6/255. Guard: with `WaterPatch` hidden and the cut set, the frame
      differs.
  - **Run tests.**
    - `test_a_wave_signals_each_phase_once`: [Warning 10, Active 15, Dissipating 3, Gone 0], also after
      `Advance(60)`.
    - `test_freeing_a_wave_mid_run_restores_everything`: `queue_free` at W + 1.4 restores the original
      Environment and the Sun's energy, sets the Sea's `cut` to `Vector4.ZERO` and `cut_angle` to 0, and gives
      each palm its old override. After `settle()` the frame is `same_frame`.
    - `test_freeing_eve_mid_wave_logs_nothing`.
    - `test_a_wave_replays_the_same_frames`: at 5, W + 0.78 and W + 10. Guard: each differs from pre-play.
    - `test_wave_frames_do_not_depend_on_the_step`: W + 2 by 720 × 1/60, 300 × 1/25 and `Advance(12)`.
    - `test_a_frozen_wave_stays_still`: as Task 14's, on Ève, the sea's `TIME` included. Expect identical
      frames only at `time_scale` 0; at `time_scale` 1, compare the patch area alone.
    - `test_nothing_pops_at_gone` and `test_nothing_pops_in_at_play`: as Task 14's, within 6/255.
    - `test_the_fields_carry_the_preview_rates`: Spray == 170 and Mist == 26.
    - `test_every_sent_uniform_reaches_a_material`: as Task 14's, for the wave.
    - `test_a_wave_on_adam_still_runs`: a tidal wave at Adam `ClimateSpawn3` hears four phases and one
      `Finished`, and nothing is logged.
    - `test_waves_make_no_garbage`: as Task 14's, from W + 1.
- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run them and see them pass** on GL and ANGLE, and re-run `climate_fields_test.gd`.
- [ ] **Step 5: Commit**: "Draw the sea back, break the great wave over the zone, flood it and drain it".

## Task 18: The warm-up

**Files:**
- Create: `scripts/climate/ClimateWarmup.cs`.
- Test: `tests/climate_warmup_test.gd`

**Interfaces:**
- Produces: `partial class ClimateWarmup : Node3D`.
  - `static readonly string[] Shaders`: every `.gdshader` under `res://assets/climate/`.
  - **In `_Ready`** it draws each shader once, on the node type its effect uses, inside the active camera's
    frustum, lit by the Sun with shadows:
    - a 1-instance `MultiMeshInstance3D` for the field shaders;
    - a `MeshInstance3D` with the disc mesh, and one with the patch grid;
    - a `PalmEve` mesh for `palm_bend`.
  - **Then** it waits one `RenderingServer.FramePostDraw` and frees itself. With no camera it frees itself at
    once.
- **A cold cache.** Godot 4.7.2 has no `--user-dir`. The Compatibility shader cache is `user://shader_cache`,
  and on Windows `user://` lies under `%APPDATA%`. The GPU driver keeps its own cache under `%LOCALAPPDATA%`.
  The test process therefore runs with both variables pointing at new empty folders. Nothing of the user's is
  deleted.

- [ ] **Step 1: Write the failing tests.** Run with `APPDATA` and `LOCALAPPDATA` set to two new empty folders,
  and pass the APPDATA folder after `--`.
  - `test_the_cache_is_cold`: `OS.get_user_data_dir()` starts with the folder passed after `--`. If it does not,
    Godot is reading the known-folder path rather than `APPDATA`. In that case run the file in a throwaway copy
    of the project whose `project.godot` sets `application/config/use_custom_user_dir=true` and a fresh
    `application/config/custom_user_dir_name`, and check that path instead.
  - `test_without_warmup_a_frame_freezes` (the control): in a fresh pair of folders, a tidal wave on Ève with no
    warm-up has at least one frame over 33 ms between `Play()` and t = 2. If none does, the file fails with
    "cache not cold".
  - `test_the_first_event_does_not_freeze`: with `ClimateWarmup` added to Ève two frames before, every frame of
    a tidal wave and then a sandstorm (on Adam, with its own warm-up) stays under 33 ms of wall clock from
    `Play()` to t = 12.
  - `test_the_shader_list_is_complete`: `Shaders` equals the `.gdshader` files under `res://assets/climate/`.

  Run the file on GL and on ANGLE, each time with fresh folders.
- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run them and see them pass.**
- [ ] **Step 5: Commit**: "Warm the climate shaders at load so the first event does not freeze".

## Task 19: The budget

**Files:**
- Create: `tools/climate_cost.gd` (in the pattern of `tools/sea_cost.gd`).
- Modify: the Haze `nearFade` value in `Sandstorm.cs`.

- [ ] **Step 1: Write the bench.**
  - It runs on the GUI build with vsync off and `Engine.max_fps = 0`, measuring the root viewport's render
    time.
  - It takes 60 settle frames, then 300 frames × 3 rounds, alternating the variants, and prints medians against
    the same view without the effect.
  - Cases:
    - sandstorm at W + 10, eye at 28 m;
    - sandstorm at W + 10, eye inside (centre + (−4, 1.7, 3));
    - sandstorm held at W + 10 (the plateau: no sky writes);
    - wave at W + 0.78, eye;
    - wave at W + 0.78, on the beach at 2.9 m;
    - each event's `Play()` frame;
    - the reading alone, Ève with the patch.
- [ ] **Step 2: Run it** at `--resolution 1920x1080` on native GL, twice.
- [ ] **Step 3: Compare with the budget.**
  - Each event at eye level: ≤ 0.3 ms GPU.
  - Inside the zone or on the beach: ≤ 0.5 ms.
  - The `Play()` frame: ≤ 8 ms.
  - The reading: ≤ 4 ms. The editor runs the Debug assembly, so if the reading is already ≤ 4 ms in Debug it
    passes. If not, stop and ask the user before downloading the 4.7.2 export templates to measure an
    ExportRelease build.
  - If the sandstorm inside the zone is over 0.5 ms, raise the Haze `nearFade`, re-run Task 14's tests, and
    measure again.
- [ ] **Step 4: Run it once on ANGLE** and record the wall-clock deltas (≤ +0.5 ms each).
- [ ] **Step 5: Commit**: "Measure the climate effects against their budget". The message carries the table of
  medians, the adapter and the window size.

## Task 20: Side-by-side frames against the preview

**Files:**
- Create: `tools/climate_frames.gd`.
- The outputs go to `%TEMP%/climate-frames/`, outside the repo.

- [ ] **Step 1: Write the tool.** It renders each event with the harness's `place_eye` geometry (Adam 0.45; Ève
  −0.8 in the shore frame) at 960 × 540, at the moments 5, W, W + 2, W + A/2, W + A + 0.5 and W + A + D + 1, into
  `<event>_<moment>_game.png`.
- [ ] **Step 2: Capture the preview** at the same moments in the built-in browser.
  - Open the committed HTML, click the event's tab and "Player's eye", call `window.__fx.seek(t)` and
    `window.__fx.pause()`, then screenshot the picked concept's panel.
  - Save as `<event>_<moment>_preview.png`.
- [ ] **Step 3: Publish the pairs on one page** for the user (an artifact). Label each pair, and add a line on
  what differs on purpose: the game's sky, the terrain, the wave's 0.44 s shift and the sea's look.
- [ ] **Step 4: Log any gap the pairs show**, fix it in the owning task's files with its look test re-run, and
  re-capture.

## Task 21: The hand-run proofs and the as-built notes

**Files:**
- Modify: `docs/superpowers/specs/2026-12-06-climate-events-design.md` (adds "As built" and "Known leftovers").

- [ ] **Step 1: Shader mutants**, on a throwaway copy in `%TEMP%/climate-checks/`. Each must fail its test:

  | Mutant | Test that must fail |
  |---|---|
  | the Haze rate's envelope → 1 | `test_the_haze_and_grit_wait_for_the_storm` |
  | `slot_alive` ignores `accept_scale` | `test_slots_match_the_rule` |
  | no floor on the curve lookup's divisor | `test_zero_uniforms_draw_nothing` |
  | no edge fade in `water_height` | `test_no_seam_at_the_patch_edge` |
  | `depth_draw_never` on the patch | `test_a_sprite_behind_the_wave_is_hidden` |
  | no `(1 − Clearing)` in the disc | `test_the_disc_fades_out` |
  | no Presence on sprites | `test_nothing_pops_at_gone` |
  | `SkyTint.Restore` skips the Sun | `test_gone_puts_the_sky_back` |
  | the sea cut ignores `cut_angle` | `test_a_cut_removes_the_sea_inside_its_box` |

  Record each result in the log.
- [ ] **Step 2: Run every climate and surface test on both drivers.** Also run `warp_test.gd`, `route_test.gd`
  and `test_the_new_sea_draws_the_stock_sea`. Record the PASS counts.
- [ ] **Step 3: Re-run the model gate** (Task 7) and record its numbers.
- [ ] **Step 4: Write "As built"** (budget, test counts, deviations and why) and "Known leftovers" into the
  design.
- [ ] **Step 5: Commit**: "Record how milestone 1 of the climate effects was built".
