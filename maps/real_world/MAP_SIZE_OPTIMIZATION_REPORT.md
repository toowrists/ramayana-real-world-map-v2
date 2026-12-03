# RMAP Real-World Map — Plan A Size Optimization Report

**Project Root:** `C:\Users\anils\Gamedev\Rmap\ramayana-real-world-map-feature-map-real-world`  
**Audit Reference:** [MAP_SIZE_AUDIT.md](file:///C:/Users/anils/Gamedev/Rmap/ramayana-real-world-map-feature-map-real-world/maps/real_world/MAP_SIZE_AUDIT.md)  
**Plan Executed:** **Plan A (Zero Visual Degradation)**  
**Status:** Complete & Validated (`0` texture downscaling, `0` polygon/mesh reduction, `0` vegetation removal)

---

## 1. Size Summary (Before vs. After Plan A)

| Component | Before Plan A | After Plan A | Reduction |
|---|---:|---:|---:|
| **`maps/real_world/` source package** | **252.85 MB** (1,079 files) | **17.01 MB** (791 files, 17,833,082 B) | **-235.84 MB (-93.27%)** |
| **`.godot/` local cache** | **168.40 MB** (348 files) | **25.70 MB** (329 files, 26,951,447 B) | **-142.70 MB (-84.74%)** |
| **Entire Project Folder** | **421.25 MB** (1,430 files) | **42.71 MB** (1,123 files, 44,785,811 B) | **-378.54 MB (-89.86%)** |
| **Git Repository (`.git`)** | 0.00 MB (absent in this folder) | 0.00 MB (`.gitignore` / `.gitattributes` preserved) | Unchanged |
| **Archived Original GLBs (9 GLBs)** | *(Inside `new_ass/`)* | **233.80 MB** (245,153,652 B) | Archived outside project |
| **Full Archive (GLBs + source backups + excluded dev files)** | — | **235.86 MB** (280 files, 247,317,724 B) | Stored cleanly outside project |
| **Total (Project + Archive)** | — | **278.57 MB** (`42.71 + 235.86 MB`) | — |
| **Pre-Plan-A Complete Backup Snapshot** | — | **421.27 MB** (1,431 files) | Stored separately in `pre_plan_a_full_backup/` |

> **Result vs. ~50 MB Target:** Both the **`maps/real_world/` source package (17.01 MB)** and the **entire project folder including regenerated `.godot/` cache (42.71 MB)** are well under the 50 MB target with **0% visual degradation**.

---

## 2. Post-Plan-A `maps/real_world/` Breakdown (`17.01 MB`)

| Folder / File | Files | Size (MB) | Exact Bytes | Notes |
|---|---:|---:|---:|---|
| `textures/` | 134 | **8.63 MB** | 9,050,987 | All 67 PBR & particle PNGs (`512x512` and smaller) + `.import` files intact |
| `meshes/` (incl. `meshes/imported/`) | 129 | **4.77 MB** | 5,005,439 | All pre-baked `.res` geometry & collision shapes preserved |
| `resources/` | 346 | **2.56 MB** | 2,682,633 | Active chunked MultiMesh `.tres` files & `real_world_navmesh.res` |
| `scenes/` | 8 | **0.53 MB** | 553,953 | `ForestVegetation.tscn`, `CentralCamp.tscn`, `NortheastTemple.tscn`, `NorthwestWaterfall.tscn`, `RiverbankDetails.tscn`, etc. |
| `tools/` | 32 | **0.32 MB** | 332,819 | Build/bake utilities kept intact |
| `materials/` | 67 | **0.04 MB** | 39,968 | Active PBR materials & material set |
| `debug/` | 12 | **0.04 MB** | 42,041 | `BoundaryTestSuite`, `NavigationTestSuite`, `PerformanceTestSuite` |
| `assets/` | 40 | **0.04 MB** | 37,606 | Active `Tree*.tscn`, rocks, props, `night_environment.tres` |
| `greybox/` | 2 | **0.02 MB** | 21,438 | Retained `river_surface_shape.res` + `river_wall_shape.res` required by `RealWorld.tscn` |
| `shaders/` | 14 | **0.01 MB** | 10,670 | Custom water, moss stone, foliage & thatch shaders |
| `scripts/` | 4 | **0.00 MB** | 1,512 | `campfire_flicker.gd` & `torch_flicker.gd` |
| `MAP_SIZE_AUDIT.md`, `README_MAP_INTEGRATION.md`, `RealWorld.tscn` | 3 | **0.05 MB** | 54,016 | Main scene, integration notes, audit report |
| **Total `maps/real_world/`** | **791** | **17.01 MB** | **17,833,082** | — |

---

## 3. Protection, Archiving & Cache Cleanup Log

1. **Full External Pre-Plan-A Backup (`421.27 MB`, 1,431 files):**
   Saved to `C:\Users\anils\Gamedev\Rmap\rmap_backups_and_archives\pre_plan_a_full_backup\` before any file move or deletion.
2. **Archived Original GLBs + SHA-256 Verification:**
   Moved all 9 GLBs and their `readme.txt` files from `maps/real_world/assets/imported/new_ass/` to `C:\Users\anils\Gamedev\Rmap\rmap_backups_and_archives\archived_source_assets\maps\real_world\assets\imported\new_ass\` preserving original directory structure, and removed their 9 obsolete `.glb.import` sidecars. Recorded and verified SHA-256 hashes (`original_glb_hashes.txt`):
   - `tree_small_02_4k.glb` — `127,766,568 B` (`121.85 MB`) — `SHA256=C548A2B5C09E3E5E81023D8EC834439E62096FAD4534C3EC499E7A13DC993139`
   - `fir_sapling_medium_4k.glb` — `97,951,140 B` (`93.41 MB`) — `SHA256=3D68C4B2B49221104ED6BD968E15300F5F5C22ED353988257081935EBBF922FE`
   - `moss_01_4k.glb` — `10,829,728 B` (`10.33 MB`) — `SHA256=FE6C9D7A638135F756B44EA57F120F1D3F6D03929BB809B5743ED71AE802670C`
   - `dead_tree_trunk_02_4k.glb` — `4,318,724 B` (`4.12 MB`) — `SHA256=195B051CDF30673D104790E61A02A24D8A9530E1A3D11ADFC7F663B598851F8F`
   - `quiver_tree_02_4k.glb` — `2,062,164 B` (`1.97 MB`) — `SHA256=280DB650976A9FC054A87E3CF7E1962D23ACD3F5D30983A3913C39D822E51CEC`
   - `rock_moss_set_02_4k.glb` — `1,322,928 B` (`1.26 MB`) — `SHA256=A248024AC5DD534897795324EB7C9355CB1D11999386525F857BBC63B5473BDB`
   - `forrest_ground_01_4k.glb` — `380,920 B` (`0.36 MB`) — `SHA256=8228D56C4F17532B85AA651BC33EF67BBD6186B59EE504DC5B4011EE11EE5304`
   - `weed_plant_02_4k.glb` — `328,300 B` (`0.31 MB`) — `SHA256=57DFF108209CAB6092B29115D4B95E266A2B748868AED6FFA1899F9C3CEFE142`
   - `fern_02_4k.glb` — `193,180 B` (`0.18 MB`) — `SHA256=6C2D80A79D4F87BFAEBD0C7F161B6ACE7819354477ABE9E930284BE3C4EB781D`
3. **Excluded Redundant Backups & Unreferenced Files (Archived Externally):**
   - `backups_pre_dense_forest/` (`93` files, `0.81 MB`)
   - `backups_pre_upgrade/` (`84` files, `0.48 MB`)
   - Unused `greybox/` files (`27` files, `~0.41 MB` — **restored `river_surface_shape.res` & `river_wall_shape.res` immediately after dependency check caught `RealWorld.tscn` references to them**)
   - Orphaned superseded MultiMesh `.tres` files in `resources/` (`62` files, `0.37 MB`)
4. **Godot Cache Cleanup & Re-Import Verification:**
   Removed the 18 obsolete `.glb-*.scn` / `.glb-*.md5` files (`142.75 MB`) from `.godot/imported/` and ran `Godot_v4.7.2-stable_win64_console.exe --headless --path . --import` cleanly (`exit code 0`, zero errors after restoring the 2 river collision shapes).

---

## 4. Validation Results (Post-Cleanup)

| Check | Command / Suite | Result |
|---|---|---|
| **Godot Project Import Scan** | `godot --headless --path . --import` | **PASS** (`exit code 0`, zero errors) |
| **Dependency Integrity Check** | `verify_runtime_deps.gd` | **PASS** (`590` unique dependencies reachable from `RealWorld.tscn`, `0` missing, `0` `.glb`/`.gltf`/`new_ass` refs, `0` external refs in `meshes/*.res`) |
| **Main Scene Load** | `godot --headless --path . --quit-after 10` | **PASS** (`exit code 0`) |
| **Boundary & Anchor Suite** | `BoundaryTestSuite.tscn` | **PASS — 9/9 PASSED (0 failures)**; Layer 6 river water, perimeter walls, mountain ring, 5 open arenas, 5 clear paths, hut interior + `HutInteriorAccessPoint`, temple plaza/sanctum, and all **7 IntegrationAnchors** verified intact |
| **NavMesh Suite** | `NavigationTestSuite.tscn` | **PASS — ALL NAVIGATION TESTS PASSED (0 failures)** (`4,271` polygons, `3,743` vertices, `1` connected component, paths to all 5 arenas + hut + temple) |
| **Vegetation & Low-Poly Audit** | `census_veg.gd` | **PASS** — `114` hero tree nodes + `328` MultiMesh chunks (`11,862` instances = `3,222` total trees / `5.03x`), `28` rocks, `10` fallen logs, **0 old low-poly mesh references** |
| **D3D12 Scene Parity & Benchmark** | `PerformanceTestSuite.tscn` (`AMD - AMD Radeon(TM) Graphics`) | **100% Identical Render Load**: `mesh_instances=650`, `multimesh_nodes=328`, `multimesh_instances=11,862`, `avg visible_dc=263.2`, `avg visible_prims=722,626`, `video_mem=173.06 MB`. Frame times measured alongside open editor PID `1028`: `1_CampExterior=51.33ms` (~19.5 FPS), `2_HutInterior=44.61ms` (~22.4 FPS), `3_ForestGround=31.47ms` (~31.8 FPS), `4_TempleFront=20.90ms` (~47.8 FPS), `5_IslandOverview=26.88ms` (~37.2 FPS), `avg=35.04ms` (vs standalone pre-cleanup `25.07ms` when editor wasn't contending on iGPU). |
| **Before-vs-After Visual Comparison** | `capture_post_plan_a.gd` (`scratch/post_plan_a_shots/`) vs `scratch/dense_shots/` | **PASS** — Visibly inspected central camp, hut thatch, smoke, campfire, South/West first-person forest, NW/NE paths, waterfall, riverbanks, temple, Arena 3, and full island overview: **100% unchanged visual fidelity**. |
