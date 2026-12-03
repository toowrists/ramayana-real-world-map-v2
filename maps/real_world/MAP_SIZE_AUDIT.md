# RMAP Real-World Map — Complete Pre-Compression Size Audit

**Project Root:** `C:\Users\anils\Gamedev\Rmap\ramayana-real-world-map-feature-map-real-world`  
**Target Map Directory:** `maps/real_world`  
**Audit Date:** 2026-12-03  
**Mode:** Read-only audit (no files modified, compressed, moved, or deleted).

---

## Executive Summary

- **Why the workspace is ~421 MB:** The entire project root totals **421.25 MB** across **1,430 files**, split between **`maps/real_world` (252.85 MB, 1,079 files)** and **`.godot/` local editor/import cache (168.40 MB, 348 files)**.
- **Root cause of bloat:** **92.47% of `maps/real_world` (233.80 MB)** comes from just **9 raw 4K source `.glb` files** in `maps/real_world/assets/imported/new_ass/`, and **84.47% of `.godot/imported` (142.24 MB)** consists of Godot's cached `.scn` imports of those same 9 `.glb` files. Together, those raw source GLBs and their `.godot` import caches account for **376.04 MB (89.3% of the entire 421.25 MB project)**.
- **Runtime reality:** **Zero** runtime scenes, materials, shaders, or scripts load `new_ass/*.glb`. The active map already renders exclusively from pre-baked `.res` meshes (**4.77 MB** across `meshes/`) and `.png` textures (**8.56 MB** across 67 maps).
- **Target Feasibility (`~50 MB`):** **Easily achievable with zero visual loss.** Excluding or archiving the 9 raw source GLBs (`233.80 MB`) and local `.godot/` cache (`168.40 MB`) immediately brings `maps/real_world` to **~15.2 MB** (Plan A), **~11.8 MB** (Plan B, or ~24 MB if lightweight decimated GLBs are retained), or **~6.5 MB** (Plan C) — all well below 50 MB. Even including a regenerated `.godot/` cache, Plan A keeps the entire workspace around **~41.4 MB**.

---

## 1. Actual Size Breakdown

### 1.1 Top-Level Project Breakdown (`421.25 MB`)

| Path | Files | Size (MB) | Exact Bytes | Share of 421.25 MB | Notes |
| :--- | ---: | ---: | ---: | ---: | :--- |
| `maps/real_world/` | 1,079 | **252.85 MB** | 265,134,624 | 60.02% | Map assets, scenes, meshes, textures, backups, tools |
| `.godot/` | 348 | **168.40 MB** | 176,575,494 | 39.98% | Local Godot import & shader cache (gitignored; outside `maps/real_world`) |
| `project.godot`, `.gitignore`, `.gitattributes` | 3 | 0.00 MB | 1,282 | <0.01% | Root project config |
| **Total Project** | **1,430** | **421.25 MB** | **441,711,400** | **100.00%** | Matches reported ~421 MB |

> **Note on `.godot/` (168.40 MB):** `.godot/imported` = **160.06 MB** (`219` files, of which **142.24 MB** is 7 raw `.glb-*.scn` cache files), `.godot/shader_cache` = **8.26 MB** (`108` files), `.godot/editor` = **0.06 MB** (`17` files).

### 1.2 `maps/real_world` Subfolder Breakdown (`252.85 MB`)

| Subfolder / File | Files | Size (MB) | Exact Bytes | Share of Map |
| :--- | ---: | ---: | ---: | ---: |
| `assets/` | 63 | **233.84 MB** | 245,203,256 | 92.48% |
| └─ `assets/imported/` (`new_ass/*.glb`, `.import`, `readme.txt`) | 23 | **233.81 MB** | 245,165,650 | 92.47% |
| └─ `assets/vegetation/`, `rocks/`, `props/`, `environment/` | 40 | 0.04 MB | 37,606 | 0.01% |
| `textures/` | 134 | **8.63 MB** | 9,050,987 | 3.41% |
| `meshes/` (incl. `meshes/imported/`) | 129 | **4.77 MB** | 5,005,439 | 1.89% |
| `resources/` | 408 | **2.93 MB** | 3,071,454 | 1.16% |
| `backups_pre_dense_forest/` | 93 | **0.81 MB** | 846,666 | 0.32% |
| `backups_pre_upgrade/` | 84 | **0.48 MB** | 501,968 | 0.19% |
| `scenes/` | 8 | **0.53 MB** | 553,953 | 0.21% |
| `greybox/` | 29 | **0.43 MB** | 447,070 | 0.17% |
| `tools/` | 32 | **0.32 MB** | 332,819 | 0.13% |
| `materials/` | 67 | **0.04 MB** | 39,968 | 0.02% |
| `debug/` | 12 | **0.04 MB** | 42,041 | 0.02% |
| `shaders/` | 14 | **0.01 MB** | 10,670 | <0.01% |
| `scripts/` | 4 | **0.00 MB** | 1,512 | <0.01% |
| `RealWorld.tscn` + `README_MAP_INTEGRATION.md` | 2 | **0.03 MB** | 26,821 | 0.01% |
| **Total `maps/real_world`** | **1,079** | **252.85 MB** | **265,134,624** | **100.00%** |

### 1.3 `maps/real_world` Breakdown by File Type

| Extension | Count | Size (MB) | Exact Bytes | Description |
| :--- | ---: | ---: | ---: | :--- |
| `.glb` | 9 | **233.80 MB** | 245,153,652 | Raw 4K source GLBs in `assets/imported/new_ass/` |
| `.png` | 67 | **8.56 MB** | 8,980,516 | Generated PBR & particle textures in `textures/` |
| `.res` | 148 | **5.42 MB** | 5,678,576 | Baked meshes, collision shapes, NavMesh, greybox/backup `.res` |
| `.tres` | 547 | **3.35 MB** | 3,516,533 | MultiMesh data, materials, environment, backups |
| `.tscn` | 130 | **1.01 MB** | 1,062,292 | Scene files (active, backups, debug, greybox) |
| `.gd` | 37 | **0.61 MB** | 636,848 | Offline build tools (`tools/`), debug suites, 2 runtime scripts |
| `.import` | 76 | **0.08 MB** | 81,484 | Godot import metadata (67 textures + 9 GLBs) |
| `.gdshader` | 10 | **0.01 MB** | 12,249 | Custom surface/foliage/water/thatch shaders |
| `.md` / `.txt` / `.uid` / `.gdignore` | 55 | **0.01 MB** | 12,474 | Docs, ImageToStl readmes, UIDs, `.gdignore` |

---

## 2. Top 30 Largest Files in `maps/real_world`

| # | File Name | Full Path | Size | Type | Actively Used? | Safely Optimizable? | Necessary in Final Package? |
|---:|---|---|---:|---|---|---|---|
| 1 | `tree_small_02_4k.glb` | `maps/real_world/assets/imported/new_ass/ImageToStl.com_tree_small_02_4k/tree_small_02_4k.glb` | **121.85 MB** | `.glb` | No (offline source only) | Yes (decimate / archive) | **No** (baked `.res` already used) |
| 2 | `fir_sapling_medium_4k.glb` | `maps/real_world/assets/imported/new_ass/fir_sapling_medium_4k.glb` | **93.41 MB** | `.glb` | No (offline source only) | Yes (decimate / archive) | **No** (baked `.res` already used) |
| 3 | `moss_01_4k.glb` | `maps/real_world/assets/imported/new_ass/moss_01_4k.glb` | **10.33 MB** | `.glb` | No (offline source only) | Yes (decimate / archive) | **No** (baked `.res` already used) |
| 4 | `dead_tree_trunk_02_4k.glb` | `maps/real_world/assets/imported/new_ass/dead_tree_trunk_02_4k.glb` | **4.12 MB** | `.glb` | No (offline source only) | Yes (decimate / archive) | **No** (baked `.res` already used) |
| 5 | `quiver_tree_02_4k.glb` | `maps/real_world/assets/imported/new_ass/ImageToStl.com_quiver_tree_02_4k/quiver_tree_02_4k.glb` | **1.97 MB** | `.glb` | No (offline source only) | Yes (decimate / archive) | **No** (baked `.res` already used) |
| 6 | `rock_moss_set_02_4k.glb` | `maps/real_world/assets/imported/new_ass/ImageToStl.com_rock_moss_set_02_4k/rock_moss_set_02_4k.glb` | **1.26 MB** | `.glb` | No (offline source only) | Yes (decimate / archive) | **No** (baked `.res` already used) |
| 7 | `tree_hero_banyan_glb.res` | `maps/real_world/meshes/imported/tree_hero_banyan_glb.res` | **0.59 MB** (622 KB) | `.res` | **Yes** (`TreeHeroBanyan.tscn`) | Minor (already LOD-enabled) | **Yes** |
| 8 | `rock_granite_normal.png` | `maps/real_world/textures/rock_granite_normal.png` | **0.57 MB** (595 KB) | `.png` | **Yes** (rock shaders/mats) | Yes (WebP / 256px opt.) | **Yes** |
| 9 | `temple_stone_normal.png` | `maps/real_world/textures/temple_stone_normal.png` | **0.53 MB** (559 KB) | `.png` | **Yes** (temple materials) | Yes (WebP / keep 512px) | **Yes** |
| 10 | `island_art_mesh.res` | `maps/real_world/meshes/island_art_mesh.res` | **0.52 MB** (549 KB) | `.res` | **Yes** (`RealWorld.tscn` terrain) | No (terrain mesh) | **Yes** |
| 11 | `bark_broadleaf_normal.png` | `maps/real_world/textures/bark_broadleaf_normal.png` | **0.51 MB** (536 KB) | `.png` | **Yes** (`mat_pbr_bark_broadleaf`) | Yes (WebP / 256px opt.) | **Yes** |
| 12 | `tree_small_broadleaf.res` | `maps/real_world/meshes/imported/tree_small_broadleaf.res` | **0.45 MB** (474 KB) | `.res` | **Yes** (`TreeBroadleaf*.tscn`) | Minor (already decimated) | **Yes** |
| 13 | `deadwood_normal.png` | `maps/real_world/textures/deadwood_normal.png` | **0.41 MB** (429 KB) | `.png` | **Yes** (`mat_pbr_deadwood`) | Yes (WebP / 256px opt.) | **Yes** |
| 14 | `ForestVegetation.tscn` | `maps/real_world/scenes/ForestVegetation.tscn` | **0.38 MB** (401 KB) | `.tscn` | **Yes** (main vegetation scene) | No (scene hierarchy) | **Yes** |
| 15 | `bark_quiver_normal.png` | `maps/real_world/textures/bark_quiver_normal.png` | **0.37 MB** (392 KB) | `.png` | **Yes** (`mat_pbr_bark_quiver`) | Yes (256px opt.) | **Yes** |
| 16 | `mud_plaster_normal.png` | `maps/real_world/textures/mud_plaster_normal.png` | **0.37 MB** (391 KB) | `.png` | **Yes** (`mat_pbr_hut_mud`) | Yes (WebP / keep 512px) | **Yes** |
| 17 | `forrest_ground_01_4k.glb` | `maps/real_world/assets/imported/new_ass/ImageToStl.com_forrest_ground_01_4k/forrest_ground_01_4k.glb` | **0.36 MB** (381 KB) | `.glb` | No (unused) | Yes (archive/exclude) | **No** |
| 18 | `weed_plant_02_4k.glb` | `maps/real_world/assets/imported/new_ass/ImageToStl.com_weed_plant_02_4k/weed_plant_02_4k.glb` | **0.31 MB** (328 KB) | `.glb` | No (offline source only) | Yes (archive/exclude) | **No** |
| 19 | `bark_pine_normal.png` | `maps/real_world/textures/bark_pine_normal.png` | **0.30 MB** (314 KB) | `.png` | **Yes** (`mat_pbr_bark_pine`) | Yes (256px opt.) | **Yes** |
| 20 | `island_art_shape.res` | `maps/real_world/meshes/island_art_shape.res` | **0.26 MB** (275 KB) | `.res` | **Yes** (terrain collision) | No (physics collision) | **Yes** |
| 21 | `temple_stone_albedo.png` | `maps/real_world/textures/temple_stone_albedo.png` | **0.26 MB** (273 KB) | `.png` | **Yes** (temple materials) | Yes (WebP / keep 512px) | **Yes** |
| 22 | `rock_granite_albedo.png` | `maps/real_world/textures/rock_granite_albedo.png` | **0.26 MB** (272 KB) | `.png` | **Yes** (rock shaders/mats) | Yes (WebP / 256px opt.) | **Yes** |
| 23 | `hut_roof_thatch_mesh.res` | `maps/real_world/meshes/imported/hut_roof_thatch_mesh.res` | **0.26 MB** (271 KB) | `.res` | **Yes** (`CentralCamp.tscn` hut) | Keep intact (hero roof) | **Yes** |
| 24 | `thatch_straw_normal.png` | `maps/real_world/textures/thatch_straw_normal.png` | **0.26 MB** (269 KB) | `.png` | **Yes** (hut roof shader) | Yes (WebP / keep 512px) | **Yes** |
| 25 | `fir_pine_a.res` | `maps/real_world/meshes/imported/fir_pine_a.res` | **0.25 MB** (262 KB) | `.res` | **Yes** (`TreeFirA/TallPine`) | Minor | **Yes** |
| 26 | `wood_hewn_normal.png` | `maps/real_world/textures/wood_hewn_normal.png` | **0.24 MB** (250 KB) | `.png` | **Yes** (`mat_pbr_wood_hewn`) | Yes (256px opt.) | **Yes** |
| 27 | `island_greybox_mesh.res` | `maps/real_world/greybox/meshes/island_greybox_mesh.res` | **0.23 MB** (237 KB) | `.res` | No (`greybox/` only) | Yes (exclude) | **No** |
| 28 | `deadwood_albedo.png` | `maps/real_world/textures/deadwood_albedo.png` | **0.22 MB** (227 KB) | `.png` | **Yes** (`mat_pbr_deadwood`) | Yes (256px opt.) | **Yes** |
| 29 | `bark_quiver_albedo.png` | `maps/real_world/textures/bark_quiver_albedo.png` | **0.20 MB** (207 KB) | `.png` | **Yes** (`mat_pbr_bark_quiver`) | Yes (256px opt.) | **Yes** |
| 30 | `fir_pine_b.res` | `maps/real_world/meshes/imported/fir_pine_b.res` | **0.19 MB** (200 KB) | `.res` | **Yes** (`TreeFirB.tscn`) | Minor | **Yes** |

---

## 3. Audit of All 9 GLB Assets (`assets/imported/new_ass/`)

All 9 `.glb` files were converted without embedded textures (`embedded_tex = 0`) and contain **no internal Godot LODs** (`has_lods = false`, though several contain separate `LOD0`/`LOD1`/`LOD2` mesh nodes). None are loaded at runtime; offline scripts (`integrate_glb_assets.gd`, `prepare_dense_forest_assets.gd`) already extracted and decimated them into `meshes/imported/*.res` (totaling **4.38 MB** across all active `.res` meshes).

| GLB Asset | Original Size | Mesh Nodes | Total Triangles | Embedded Textures | Used at Runtime? | Baked Output in `meshes/imported/` | Est. Optimized Source GLB (if kept) | Geometry Reduction Impact |
|---|---:|---:|---:|---:|:---:|---|---:|---|
| `tree_small_02_4k.glb` | **121.85 MB** | 2 (`LOD0`: 2.06M, `LOD1`: 495.5k) | **2,558,020** | 0 | **No** (tool-only) | `tree_small_broadleaf.res`, `tree_hero_banyan_glb.res`, `inner/outer_broadleaf_mm_*`, `shadow_proxy_broadleaf.res` (~1.21 MB total) | ~1.5–2.5 MB (if Draco/decimated) or **0 MB** if excluded | Already decimated cleanly in `.res`; keeping 2M-tri raw GLB adds zero runtime benefit |
| `fir_sapling_medium_4k.glb` | **93.41 MB** | 44 (`a/b/c` `LOD0..2`, twigs, needles) | **1,611,451** | 0 | **No** (tool-only) | `fir_pine_a/b/c.res`, `inner/outer_fir_mm_*`, `shadow_proxy_fir.res` (~0.71 MB total) | ~1.0–1.8 MB or **0 MB** if excluded | `LOD1/LOD2` nodes already extracted into `.res` |
| `moss_01_4k.glb` | **10.33 MB** | 37 (`geometry_nodes`: 245.4k + clumps) | **245,804** | 0 | **No** (tool-only) | `moss_patch.res` (8.4 KB) | ~0.1–0.2 MB or **0 MB** | High-poly geometry-nodes mesh unnecessary; baked `moss_patch.res` is 160 tris |
| `dead_tree_trunk_02_4k.glb` | **4.12 MB** | 4 (`LOD0`: 83.1k .. `LOD3`: 10.4k) | **155,864** | 0 | **No** (tool-only) | `dead_tree_trunk.res` (51 KB), `dead_log_mm.res` (20 KB) | ~0.3 MB or **0 MB** | `LOD3`/decimated `.res` already preserves bark silhouette |
| `quiver_tree_02_4k.glb` | **1.97 MB** | 1 (`LOD0`: 82,074) | **82,074** | 0 | **No** (tool-only) | `quiver_tree.res` (108 KB), `inner/outer_quiv*`, `shadow_proxy_quiver.res` | ~0.2 MB or **0 MB** | Already decimated; further crown reduction makes rosettes spiky |
| `rock_moss_set_02_4k.glb` | **1.26 MB** | 7 (`rock07..13`: ~8k tris each) | **57,647** | 0 | **No** (tool-only) | `rock_07..13.res`, `rock_boulder_mm_a/b.res`, `small_stone_mm.res` (~235 KB total) | ~0.25 MB or **0 MB** | Already well-optimized (~492 tris for MM boulders) |
| `forrest_ground_01_4k.glb` | **0.36 MB** | 1 (`Sphere`: 16,128) | **16,128** | 0 | **No** (unused) | None (terrain uses custom shaders) | **0 MB** (not integrated) | Zero visual impact — unused asset |
| `weed_plant_02_4k.glb` | **0.31 MB** | 5 (`a..e`: 1.7k–3.0k each) | **11,116** | 0 | **No** (tool-only) | `weed_a..e.res`, `weed_a_mm.res`, `bush_glb_*.res` (~110 KB) | ~0.1 MB or **0 MB** | Minimal poly count; `.res` already compact |
| `fern_02_4k.glb` | **0.18 MB** | 4 (`a..d`: 784–2,384 each) | **6,232** | 0 | **No** (tool-only) | `fern_a..d.res`, `fern_a_mm.res` (~65 KB) | ~0.08 MB or **0 MB** | Minimal poly count; `.res` already compact |
| **Total (9 GLBs)** | **233.80 MB** | **105** | **4,744,336** | **0** | **0 at runtime** | **~2.5 MB active `.res` meshes** | **0 MB (excluded) / ~4 MB (re-packed)** | — |

---

## 4. Audit of All 67 Map Textures (`maps/real_world/textures/`)

All **67 PNG textures** (**8.56 MB** on disk; **~7.5 MB** `.ctex`/`.s3tc.ctex` in `.godot/imported`) are **actively used** at runtime by materials and shaders. All 67 currently use `compress/mode=2` (VRAM Compressed / S3TC). There are **no 4K or 2K PNG textures** on disk — all textures are already `512x512` or smaller.

| Material Texture Set | Maps (4 PBR each: Albedo, AO, Normal, Roughness) | Current Res | Total Set Size | Used? | Recommended Res (Plan A / B / C) | Recommended Compression |
|---|---|---:|---:|:---:|---|---|
| `rock_granite_*` | 4 (`normal` 582 KB, `albedo` 266 KB, `ao` 158 KB, `rough` 146 KB) | `512x512` | **1,150.7 KB** | Yes | `512` / `512` / `256` | VRAM Compressed (BC7/S3TC) + WebP source if desired |
| `temple_stone_*` | 4 (`normal` 546 KB, `albedo` 267 KB, `ao` 157 KB, `rough` 146 KB) | `512x512` | **1,115.2 KB** | Yes | `512` / `512` / `256` | Keep `512px` for hero temple; VRAM Compressed |
| `bark_broadleaf_*` | 4 (`normal` 523 KB, `ao` 194 KB, `albedo` 173 KB, `rough` 116 KB) | `512x512` | **1,006.6 KB** | Yes | `512` / `256` / `256` | VRAM Compressed (`256px` minimal impact on trunks) |
| `deadwood_*` | 4 (`normal` 419 KB, `albedo` 222 KB, `ao` 167 KB, `rough` 108 KB) | `512x512` | **915.4 KB** | Yes | `512` / `256` / `256` | VRAM Compressed |
| `bark_quiver_*` | 4 (`normal` 383 KB, `albedo` 202 KB, `ao` 166 KB, `rough` 103 KB) | `512x512` | **853.1 KB** | Yes | `512` / `256` / `128` | VRAM Compressed (only 37 quiver trees in map) |
| `mud_plaster_*` | 4 (`normal` 382 KB, `albedo` 152 KB, `ao` 111 KB, `rough` 87 KB) | `512x512` | **731.4 KB** | Yes | `512` / `512` / `256` | Keep `512px` for hero hut walls; VRAM Compressed |
| `bark_pine_*` | 4 (`normal` 307 KB, `albedo` 131 KB, `ao` 124 KB, `rough` 77 KB) | `512x512` | **639.7 KB** | Yes | `512` / `256` / `256` | VRAM Compressed |
| `wood_hewn_*` | 4 (`normal` 245 KB, `albedo` 106 KB, `ao` 97 KB, `rough` 54 KB) | `512x512` | **501.4 KB** | Yes | `512` / `256` / `256` | VRAM Compressed |
| `thatch_straw_*` | 4 (`normal` 263 KB, `albedo` 130 KB, `ao` 74 KB, `rough` 20 KB) | `512x512` | **487.6 KB** | Yes | `512` / `512` / `512` | **Keep 512px** (hero thatched hut roof priority) |
| `pine_twig_*` | 4 (`normal` 183 KB, `ao` 113 KB, `albedo` 101 KB, `rough` 13 KB) | `512x512` | **409.0 KB** | Yes | `512` / `256` / `256` | VRAM Compressed (keep alpha crisp) |
| `fern_frond_*` | 4 (`normal` 178 KB, `albedo` 116 KB, `ao` 58 KB, `rough` 47 KB) | `512x512` | **398.2 KB** | Yes | `512` / `256` / `256` | VRAM Compressed |
| `thatch_fringe_*` | 4 (`ao` 71 KB, `normal` 69 KB, `albedo` 62 KB, `rough` 2 KB) | `512x512` | **203.6 KB** | Yes | `512` / `512` / `256` | VRAM Compressed (hero hut roof fringe) |
| `weed_leaf_*` | 4 | `256x256` | **101.2 KB** | Yes | `256` / `256` / `128` | VRAM Compressed |
| `leaf_broadleaf_*` | 4 | `256x256` | **98.5 KB** | Yes | `256` / `256` / `128` | VRAM Compressed |
| `moss_velvet_*` | 4 | `256x256` | **68.5 KB** | Yes | `256` / `256` / `128` | VRAM Compressed |
| `terracotta_*` | 4 | `256x256` | **57.2 KB** | Yes | `256` / `256` / `128` | VRAM Compressed |
| `particle_smoke_puff.png` | 1 (particle opacity/albedo) | `128x128` | **26.7 KB** | Yes | `128` / `128` / `128` | VRAM Compressed / Lossless |
| `particle_flame_wisp.png` | 1 (particle) | `128x128` | **4.8 KB** | Yes | `128` / `128` / `128` | VRAM Compressed / Lossless |
| `particle_ember_glow.png` | 1 (particle) | `64x64` | **1.4 KB** | Yes | `64` / `64` / `64` | VRAM Compressed / Lossless |
| **Total (67 PNGs)** | **16 PBR sets + 3 particles** | `64–512` | **8.56 MB** | **67/67** | — | — |

---

## 5. Backups & Non-Runtime Files Classification

Classification key:
- **A:** Required for the final map.
- **B:** Safe to exclude from the final deliverable, retain separately (e.g., offline archive / repo dev branch).
- **C:** Potentially removable after dependency verification (superseded/orphan assets).
- **D:** Must not be removed (core playable map, anchors, NavMesh, colliders).

| Item / Folder | Files | Size | Class | Reason |
|---|---:|---:|:---:|---|
| `RealWorld.tscn`, `scenes/`, `assets/{environment,props,rocks,vegetation}/`, `materials/` (52 used), `shaders/`, `scripts/`, `textures/` (67 PNGs), active `meshes/` & `resources/` | ~820 | **~15.2 MB** | **A / D** | Active playable map, geometry, NavMesh, lighting, shaders, and collisions |
| `assets/imported/new_ass/` (`9` GLBs + `.import` + `readme.txt`) | 23 | **233.81 MB** | **B** | Raw 4K source GLBs used only by offline `tools/*.gd`; **0 runtime references** |
| `.godot/` (outside `maps/real_world`) | 348 | **168.40 MB** | **B** | Local Godot import/shader cache (`142.24 MB` from raw GLBs); auto-regenerated on open |
| `backups_pre_dense_forest/` | 93 | **0.81 MB** | **B** | Pre-5x-dense snapshot with `.gdignore` |
| `backups_pre_upgrade/` | 84 | **0.48 MB** | **B** | Pre-GLB-upgrade snapshot with `.gdignore` |
| `greybox/` (`island_greybox_mesh.res`, greybox scenes) | 29 | **0.43 MB** | **B** | Early greybox blockout references |
| `tools/` (`prepare_dense_forest_assets.gd`, `generate_dense_forest.gd`, `integrate_glb_assets.gd`, `bake_navmesh.gd`, etc.) | 32 | **0.32 MB** | **B** | Offline editor/CLI asset generation & baking scripts (keep in dev repo, optional in shared runtime pack) |
| `debug/` (`BoundaryTestSuite.tscn`, `NavigationTestSuite.tscn`, `PerformanceTestSuite.tscn`) | 12 | **0.04 MB** | **B** | Automated QA/benchmark suites (only `0.04 MB` — worth keeping for CI/QA) |
| `meshes/` unreferenced `.res` (`31` files: legacy low-poly `tree_*_mesh.res`, `outer*_mm.res`, `waterfall_cliff_mesh.res`, intermediate `tree_small_mm_*.res`, `bush_glb_cluster.res`, `fern_d_mm.res`) | 31 | **0.39 MB** | **C** | Not referenced by any runtime `.tscn`/`.tres`/`.gd`; 10 of them are referenced by older `tools/*.gd` scripts |
| `resources/` unreferenced `.tres`/`.res` (`78` files: pre-chunked MultiMesh `.tres` superseded by `_X_Y` chunks) | 78 | **1.42 MB** | **C** | Leftover non-chunked MultiMesh resources from pre-chunking pass |
| `materials/` unreferenced `.tres` (`15` legacy materials: `mat_thatch_roof.tres`, `mat_foliage_*`, `mat_stone_*`, etc.) | 15 | **~0.01 MB** | **C** | Superseded by PBR materials and custom shaders (`mat_pbr_thatch_*` unused because `CentralCamp.tscn` binds `hut_thatch.gdshader` directly) |

---

## 6. Dependency & Visual Quality Audit

- **`RealWorld.tscn` & Landmark Scenes:** Verified via full `res://` reference scan across all `.tscn`, `.tres`, `.gd`, and `.gdshader` files (excluding `backups_*`, `tools/`, `debug/`, `greybox/`).
  - `RealWorld.tscn`, `ForestVegetation.tscn`, `CentralCamp.tscn`, `NortheastTemple.tscn`, `NorthwestWaterfall.tscn`, `RiverbankDetails.tscn`, and `assets/vegetation/Tree*.tscn` load **only** `.res` meshes in `maps/real_world/meshes/` + `meshes/imported/`, `.tres` MultiMeshes in `maps/real_world/resources/`, `.tres` materials in `maps/real_world/materials/`, `.gdshader` files in `maps/real_world/shaders/`, and `.png` textures in `maps/real_world/textures/`.
  - **All 67 PNG textures** are actively referenced (either via `materials/*.tres` or directly via `CentralCamp.tscn` / custom shaders).
  - **Zero** runtime dependencies point to `assets/imported/new_ass/*.glb`.
- **NavMesh & Colliders:** `real_world_navmesh.res`, `island_art_shape.res`, `waterfall_cliff_art_shape.res`, `rock_*_shape.res`, and `ForestVegetation.tscn` inline trunk/rock `CollisionShape3D` nodes are all required (`Class D`) to preserve the verified 9/9 Boundary and Navigation test suites.

---

## 7. Compression Plans (Target: ~50 MB)

> **Honest Assessment:** Because the raw 4K GLBs (`233.80 MB`) and `.godot/` cache (`168.40 MB`) are the real cause of the 421 MB footprint, **`maps/real_world` can easily hit ~15 MB (or ~6.5–12 MB with texture optimization) — well below the 50 MB target — WITHOUT noticeable visual degradation.** Only if you strictly *must* keep raw un-decimated 4K `.glb` files inside the shared package would 50 MB be impossible.

### Plan A — Minimal Visual Impact (Recommended First Step)
- **Actions:**
  1. Archive/exclude `assets/imported/new_ass/*.glb` (`233.80 MB`) outside the active Godot map folder (retain separately in a `raw_source_assets/` archive outside the project).
  2. Delete/ignore `.godot/` (`168.40 MB`) before sharing; when reopened in Godot, `.godot/` regenerates cleanly at **~26 MB** (no raw GLBs!).
  3. Exclude `backups_pre_upgrade/` (`0.48 MB`), `backups_pre_dense_forest/` (`0.81 MB`), `greybox/` (`0.43 MB`), and prune the `109` unused `.res`/`.tres` files (`1.81 MB`).
  4. Keep all **67 PNG textures** and all **active `.res` meshes** completely untouched.
- **Estimated Final Size:**
  - **`maps/real_world/` deliverable:** **~15.2 MB** (down from `252.85 MB`, **-94.0%**)
  - **Full project incl. regenerated `.godot/`:** **~41.4 MB** (down from `421.25 MB`, **-90.2%**)
- **Visual Impact:** **Zero (0% visual change).** Pixel-identical and frame-identical to the verified map.

### Plan B — Balanced Optimization (Best Runtime + Package Footprint)
- **Actions:** Everything in Plan A, plus:
  1. Downscale `512x512` PBR maps for secondary surfaces (`bark_broadleaf_*`, `bark_pine_*`, `bark_quiver_*`, `deadwood_*`, `wood_hewn_*`, `fern_frond_*`, `pine_twig_*`) to `256x256`, while keeping **`512x512`** on hero focal textures (`thatch_straw_*`, `thatch_fringe_*`, `mud_plaster_*`, `temple_stone_*`, `rock_granite_*`).
  2. Optionally convert `.png` sources to lossless/high-quality WebP or keep `compress/mode=2` (VRAM BC7/S3TC) for `.godot/imported`.
  3. *(Optional if source GLBs are desired in-repo)*: Replace the 9 raw GLBs with decimated Meshopt/Draco source GLBs (~4–8 MB total).
- **Estimated Final Size:**
  - **`maps/real_world/` deliverable:** **~11.8 MB** (or **~16–20 MB** if decimated source GLBs are retained)
  - **Full project incl. regenerated `.godot/`:** **~32–36 MB** (or ~42 MB with decimated GLBs)
- **Visual Impact:** **Negligible.** Under nighttime lighting, `256x256` bark/fern maps are virtually indistinguishable from `512x512`, and lower VRAM usage slightly improves AMD Radeon iGPU frame times.

### Plan C — Aggressive Optimization (Minimum Possible Footprint)
- **Actions:** Everything in Plan B, plus:
  1. Downscale remaining `512x512` textures (except `thatch_straw_*` at `512x512`) to `256x256`, and `256x256` foliage/moss/terracotta maps to `128x128`.
  2. Strip `ao` and `normal` maps on distant outer-slope/secondary materials (keeping albedo + roughness).
  3. Further decimate hero tree meshes (`tree_small_broadleaf.res`, `tree_hero_banyan_glb.res`, `fir_pine_a/b/c.res`) by ~35–40%.
  4. Exclude `tools/` (`0.32 MB`) and `debug/` (`0.04 MB`) from the final shared package.
- **Estimated Final Size:**
  - **`maps/real_world/` deliverable:** **~6.5–7.5 MB**
  - **Full project incl. regenerated `.godot/`:** **~18–22 MB**
- **Visual Impact:** **Moderate.** Close-up rock/temple/mud surfaces lose crisp micro-relief without normal/AO detail, distant foliage silhouettes look slightly blockier, and hero tree canopies appear slightly thinner.

---

## 8. Recommended Sequence of Actions & Risks

1. **Choose Plan A (or Plan B)** — Plan A already beats the 50 MB goal by >3x (`~15.2 MB` map / `~41.4 MB` with `.godot`) with zero quality loss; Plan B trims another ~3.4 MB and reduces VRAM.
2. **Archive Raw Source GLBs Outside the Project:** Move `assets/imported/new_ass/*.glb` (and `.glb.import` / `readme.txt`) to an external backup directory so Godot stops importing `142.24 MB` of unused `.scn` caches.
3. **Clean Superseded Legacy Files:** Remove `backups_pre_*`, `greybox/`, and verified-unused legacy `.res`/`.tres`/`.mat` files (`1.81 MB` + `1.72 MB`).
4. **Clear & Regenerate `.godot/`:** Reopen the project once headless to verify clean import regeneration (~`26 MB` `.godot/`).
5. **Re-Verify:** Run `BoundaryTestSuite.tscn`, `NavigationTestSuite.tscn`, `PerformanceTestSuite.tscn`, and `RealWorld.tscn` load check to confirm 0 regressions.

### Key Risks to Watch
- **Re-running `tools/*.gd` after archiving `new_ass/`:** Scripts like `integrate_glb_assets.gd` and `prepare_dense_forest_assets.gd` reference `assets/imported/new_ass/*.glb`. Runtime gameplay is unaffected, but if you later want to re-bake meshes from source GLBs, you must restore the archived GLBs first (or keep decimated GLBs under Plan B).
- **Shader/Material `.tres` References:** Do not delete `thatch_*` PNGs even though `mat_pbr_thatch_*.tres` showed as unused — `hut_thatch.gdshader` / `CentralCamp.tscn` uses those PNGs directly.
- **Collision & NavMesh Files:** Keep `real_world_navmesh.res` and all `*_shape.res` files untouched to preserve collision and pathfinding parity.
