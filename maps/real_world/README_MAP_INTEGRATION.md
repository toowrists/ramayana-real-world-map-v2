# Reality World Map Module — *Lakshman's Night Vigil*

## Purpose
This module contains the standalone 3D **Reality World** environment map (`~120m x 100m` low-poly fantasy forest island) for *Lakshman's Night Vigil*. It is intentionally decoupled from all gameplay systems so other team members can instance and integrate it cleanly into the main project.

> **Important Scope Note:** Character models, first-person camera, movement controls, combat systems, enemy AI, Rama/Sita character logic, Dream World systems, and UI are **not** included in this module.

---

## Engine & Configuration
- **Godot Version:** `4.7.2-stable (official)`
- **Renderer:** `Forward Plus` (`d3d12` on Windows)
- **3D Physics Engine:** `Jolt Physics`
- **Main Map Scene:** `res://maps/real_world/RealWorld.tscn`
- **Debug Test Runner (Dev-Only):** `res://maps/real_world/debug/MapTestRunner.tscn` *(never referenced by `RealWorld.tscn`)*

---

## Folder Structure
```text
res://maps/real_world/
├── RealWorld.tscn                 # Primary self-contained map scene
├── README_MAP_INTEGRATION.md      # This integration guide
├── scenes/                        # Sub-scenes (terrain, water, boundaries, landmarks, etc.)
├── assets/
│   ├── environment/               # Mountains, cliffs, ruins
│   ├── props/                     # Fences, palisades, standing stones, campfires
│   ├── rocks/                     # Boulders and rock clusters
│   └── vegetation/                # Trees, palms, bushes, grass
├── materials/                     # Shared low-poly materials
├── shaders/                       # Terrain, water, waterfall, and foliage shaders
├── resources/                     # Environment, NavMesh, and MultiMesh resources
├── meshes/                        # Saved static mesh resources
├── scripts/                       # Map-local cosmetic scripts only
├── tools/                         # Editor-only builder scripts (e.g., greybox mesh builder)
├── greybox/                       # Step 2 greybox scenes, meshes, and placeholder materials
└── debug/                         # Non-shipped testing scenes (MapTestRunner.tscn)
```

---

## Integration Anchors (`IntegrationAnchors`)
All integration spawn/reference points are `Marker3D` nodes under `RealWorld/IntegrationAnchors` (zero scripts attached):

| Anchor Name | Purpose | Greybox Coordinates (`X, Y, Z`) |
| :--- | :--- | :--- |
| `PlayerStart` | Initial player (Lakshman) spawn point | `(0.0, 1.5, 7.5)` |
| `RamaSitaHut_Anchor` | Central camp / thatched hut anchor | `(0.0, 1.5, 0.0)` |
| `Arena1_Waterfall_Center` | Area 1: Northwest waterfall clearing | `(-35.0, 0.6, -28.0)` |
| `Arena2_Temple_Center` | Area 2: Northeast temple clearing | `(35.0, 1.0, -28.0)` |
| `Arena3_West_Center` | Area 3: Western forest clearing | `(-43.0, 0.8, 0.0)` |
| `Arena4_East_Center` | Area 4: Eastern standing-stone clearing | `(43.0, 1.0, 0.0)` |
| `Arena5_South_Center` | Area 5: Southern forest clearing | `(0.0, 0.5, 34.0)` |

### Landmark Interior Marker (`CentralCamp`)
- **`HutInteriorAccessPoint` (`Marker3D`):** Located inside the Central Camp hut immediately left of the entrance doorway (`RealWorld/Landmarks/CentralCamp/Hut/HutInteriorAccessPoint`, local `(-1.52, 1.45, 2.82)`, world `(-1.52, 2.95, 0.22)`), paired with a physical wooden wall plaque & contrasting turquoise button (`AccessPlaque/InteractButton`) for future teammate interaction binding. Keep using `RamaSitaHut_Anchor` for exterior camp/NPC anchoring.

---

## Physics Layer Conventions (`project.godot`)
| Layer | Bit Value | Name | Intended Usage |
| :--- | :--- | :--- | :--- |
| Layer 1 | `1` | `WorldTerrain` | Walkable island ground and slopes (`IslandGround`) |
| Layer 2 | `2` | `Player` | First-person player character body (teammate-owned) |
| Layer 3 | `4` | `Enemies` | Enemy character bodies (teammate-owned) |
| Layer 4 | `8` | `EnvironmentProps` | Solid mountains, cliffs (`MountainPerimeter`), hut, fences |
| Layer 5 | `16` | `InvisibleBoundaries` | Continuous perimeter containment walls (`InvisiblePerimeterWalls`) |
| Layer 6 | `32` | `Water` | Continuous river surface & channel barrier (`RiverWaterBody`) |

### Required Teammate Collision Masks
- **Player (`collision_layer = 2`):** Set `collision_mask` to include at least **`57`** (`1 + 8 + 16 + 32`: `WorldTerrain` + `EnvironmentProps` + `InvisibleBoundaries` + `Water`), plus Layer 3 (`+4 = 61`) if player-enemy solid body push is desired.
- **Enemies (`collision_layer = 4`):** Set `collision_mask` to include at least **`57`** (`1 + 8 + 16 + 32`: `WorldTerrain` + `EnvironmentProps` + `InvisibleBoundaries` + `Water`), plus Layer 2/3 (`+2` / `+4`) as needed for combat physics.

---

## How to Instance `RealWorld.tscn`
1. Copy `res://maps/real_world/` into the target Godot 4.x project (excluding `debug/` for production builds if desired).
2. Ensure project 3D physics layers 1–6 align with the table above (or adjust collision masks on your player/enemy scenes).
3. Instance `res://maps/real_world/RealWorld.tscn` into your main gameplay scene (via Editor or `preload("res://maps/real_world/RealWorld.tscn").instantiate()`).
4. Query `$RealWorld/IntegrationAnchors/<AnchorName>.global_transform` to position the player, Rama/Sita NPCs, and enemy wave spawners.

---

## Navigation (`RealWorld/Navigation`)
`RealWorld/Navigation` (`NavigationRegion3D`) comes pre-baked with [real_world_navmesh.res](res://maps/real_world/resources/real_world_navmesh.res) (`1,858` polygons, `1,449` vertices, `1` single connected island covering the Central Camp, open Central Hut interior floor, all 5 pathways, all 5 combat arenas, and the Northeast Temple stairs/plaza/sanctum threshold).
- **Baked Parameters:** `agent_radius = 0.5m`, `agent_height = 1.75m`, `agent_max_climb = 0.5m`, `agent_max_slope = 36.0°`, `cell_size = 0.25m`, `cell_height = 0.25m` (matches Godot 4 default 3D navigation map voxel size).
- **Walkable Geometry & Exclusions:** `bake_navmesh.gd` verifies every NavMesh polygon with downward physics raycasts so only Layer-1 walkable surfaces (`IslandGround`, `HutWalkableFloor`, `TempleWalkableSurface`) inside `InvisiblePerimeterWalls` are kept. Surrounding river, waterfall pool (`WaterfallPool` + `PoolNavObstacle`), mountain/cliff perimeter (`CliffMassif`), `InvisiblePerimeterWalls`, hut roof, walls, beds (`BedPlatformL/R`), hearth (`CookingHearth`), shelves (`MudShelfCabinet`), chest, temple pillars/statue/altar, trees, rocks, standing stones, palisades, and shoreline fences are excluded.
- **Enemy AI Usage:** Place `NavigationAgent3D` on your enemy scenes (recommended `radius <= 0.5m`); navigation works automatically as soon as `RealWorld.tscn` enters the `SceneTree`. If you modify props and re-bake, run `res://maps/real_world/tools/bake_navmesh.gd` so non-walkable surfaces and stray slivers are stripped cleanly.

---

## Current Implementation Status
- **Step 1 (Complete):** Project setup, folder structure, `RealWorld.tscn` organizer hierarchy, `IntegrationAnchors`, isolated `MapTestRunner.tscn`, Git branch `feature/map-real-world`, and integration documentation.
- **Step 2 (Complete):** Greybox `~120m x 100m` irregular 3D island (`IslandGround` + trimesh collision), continuous surrounding river (`SurroundingRiver`), outer mountain/cliff perimeter (`MountainPerimeter`), `CombatArea01`..`CombatArea05` clearings, 5 connecting pathways, and central camp layout.
- **Step 3 (Complete):** Continuous river collision (`WaterSystem/RiverWaterBody`, Layer 6), 64-segment gap-free invisible perimeter containment walls (`Boundaries/InvisiblePerimeterWalls`, Layer 5), gap-sealed `MountainPerimeter` colliders (Layer 4), documented teammate collision masks (`57` map mask), and automated Jolt boundary test suite (`debug/BoundaryTestSuite.tscn`).
- **Step 4 (Complete):** Reusable low-poly vegetation, rock, prop, and landmark asset scenes (`assets/`, `scenes/landmarks/`) plus initial lighting and collision integration.
- **Step 5 (Complete):** Pre-baked single-component `NavigationMesh` (`resources/real_world_navmesh.res`) assigned to `RealWorld/Navigation`, verified via `debug/NavigationTestSuite.tscn` (`NavigationServer3D` + `NavigationAgent3D`).
- **Step 6 (Complete):** Full low-poly visual transformation matching target art direction: bright natural daylight (`daylight_environment.tres` + `Sunlight`), vertex-colored faceted island & outer valley terrain, winding river & rapids, outer mountains, foliage, and landmark styling.
- **Step 6.5 (Complete):** Constructed an enterable detailed interior inside `CentralCamp.tscn` (walkable earthen floor & threshold ramp, mud walls & visible timber beams, hollow thatch roof with bamboo rafters/purlins, open 2.1m doorway & barred window, two straw beds, 3 floor mats, cooking chulha hearth & firewood, cookware & wall utensil rack, 3-tier mud shelf with terracotta pots & folded cloth, hanging baskets, diya wall niche light, bamboo towel rail, wooden chest, plus `HutInteriorAccessPoint` & contrasting wall plaque/button) and redesigned `NortheastTemple.tscn` as a grand mountain-integrated stone temple (`TempleComplex` with craggy rock cliff backdrop, retaining boulders, `8.8m x 5.2m` tiled stone plaza, curb rails, 7 broad entrance steps + stair ramp, 4 carved pillars, seated guardian statue, stele, 6 perimeter torches, carved sanctum portal + stepped spire roof, hollow illuminated sanctum chamber, and accessible sacred fire altar). Re-baked `NavigationMesh` (`1,858` polys, `1` component) with geometry walkable-surface filtering and verified `9/9` boundary tests and all navigation tests pass.
- **Step 7 (Complete):** Performance optimization & isolated D3D12 benchmarking (`debug/PerformanceTestSuite.tscn`). Switched `Sunlight` to 2-split cascades (`115.0m` max shadow distance), disabled unnecessary shadow casting on `OuterSlopeVegetation` crowns, `BushesMultiMesh`, `OuterValleyFloor`, `SurroundingRiver`, `RiverbankDetails` rocks/foam, waterfall water/foam/lilies, flames, and small/flat camp props (`494 -> 439` shadow-casting meshes; `7 -> 0` shadow-casting MultiMeshes), added visibility ranges (`45–140m`) to small foliage and hut interior details, and enabled `distance_fade` on all `15` `OmniLight3D`s. Shadow primitives dropped ~`90–94%` across all 5 benchmark views while preserving full visual quality, physics boundaries (`9/9`), and NavMesh (`0` failures).
- **Pending (Future Optional Step):** GitHub PR / handoff when ready.
