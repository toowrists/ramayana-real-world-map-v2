extends Node3D

## Automated NavigationMesh and NavigationServer3D verification suite.
## Strictly isolated inside maps/real_world/debug/ and never referenced by RealWorld.tscn.

const ARENAS := [
	{"name": "CombatArea01 (NW Waterfall)", "anchor": "Arena1_Waterfall_Center"},
	{"name": "CombatArea02 (NE Temple)", "anchor": "Arena2_Temple_Center"},
	{"name": "CombatArea03 (West Forest)", "anchor": "Arena3_West_Center"},
	{"name": "CombatArea04 (East Stones)", "anchor": "Arena4_East_Center"},
	{"name": "CombatArea05 (South Forest)", "anchor": "Arena5_South_Center"},
]

var _failures: Array[String] = []
var _results: Array[String] = []

func _ready() -> void:
	# Wait for NavigationServer3D map sync + physics registration
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame

	var rw := $RealWorld
	var nav_region := rw.get_node("Navigation") as NavigationRegion3D
	var nav_mesh := nav_region.navigation_mesh
	var map_rid := nav_region.get_navigation_map()

	# Wait for async region upload, then ensure NavigationServer3D map iteration advances
	for _i in range(30):
		await get_tree().physics_frame
		if NavigationServer3D.region_get_bounds(nav_region.get_rid()).size.length() > 0.1:
			break
	for _j in range(10):
		NavigationServer3D.map_force_update(map_rid)
		await get_tree().physics_frame
		if NavigationServer3D.map_get_closest_point(map_rid, Vector3(0.0, 1.5, 7.5)) != Vector3.ZERO:
			break
	print("NavDebug: map_iter=%d regions=%d bounds=%s map_cell=(%.2f, %.2f) mesh_cell=(%.2f, %.2f) polys=%d verts=%d" % [
		NavigationServer3D.map_get_iteration_id(map_rid),
		NavigationServer3D.map_get_regions(map_rid).size(),
		str(NavigationServer3D.region_get_bounds(nav_region.get_rid())),
		NavigationServer3D.map_get_cell_size(map_rid),
		NavigationServer3D.map_get_cell_height(map_rid),
		nav_mesh.cell_size,
		nav_mesh.cell_height,
		nav_mesh.get_polygon_count(),
		nav_mesh.get_vertices().size()
	])

	_test_navmesh_integrity(nav_mesh)
	_test_camp_and_arenas_reachable(rw, map_rid)
	_test_camp_to_arena_paths(rw, map_rid)
	_test_obstacles_and_water_excluded(rw, map_rid)
	_test_hut_interior_and_temple_navmesh(rw, map_rid)
	_test_navigation_agent_query(rw)

	print("\n=== NAVIGATION TEST SUITE SUMMARY ===")
	for line in _results:
		print(line)
	if _failures.is_empty():
		print("ALL NAVIGATION TESTS PASSED (0 failures).")
		get_tree().quit(0)
	else:
		printerr("NAVIGATION TEST FAILURES (%d):" % _failures.size())
		for f in _failures:
			printerr("  - " + f)
		get_tree().quit(1)

func _edge_point(angle: float) -> Vector2:
	var mod := 1.0 + 0.055 * cos(angle * 3.0 + 0.4) + 0.038 * sin(angle * 5.0 - 0.8) + 0.025 * cos(angle * 2.0)
	return Vector2(cos(angle) * 60.0 * mod, sin(angle) * 50.0 * mod)

func _norm_r(p: Vector3) -> float:
	var angle := atan2(p.z, p.x)
	var edge := _edge_point(angle)
	var rx := edge.x / cos(angle) if absf(cos(angle)) > 0.001 else 60.0
	var rz := edge.y / sin(angle) if absf(sin(angle)) > 0.001 else 50.0
	return sqrt((p.x / rx) * (p.x / rx) + (p.z / rz) * (p.z / rz))

func _test_navmesh_integrity(nav_mesh: NavigationMesh) -> void:
	if nav_mesh == null or nav_mesh.get_polygon_count() == 0:
		_failures.append("NavMesh is null or has 0 polygons.")
		return

	var p_count := nav_mesh.get_polygon_count()
	var verts := nav_mesh.get_vertices()
	var vert_to_polys := {}
	for p_idx in range(p_count):
		for vi in nav_mesh.get_polygon(p_idx):
			if not vert_to_polys.has(vi):
				vert_to_polys[vi] = []
			vert_to_polys[vi].append(p_idx)

	var visited := PackedByteArray()
	visited.resize(p_count)
	var comps := 0
	for start in range(p_count):
		if visited[start] == 1:
			continue
		comps += 1
		var q: Array[int] = [start]
		visited[start] = 1
		while not q.is_empty():
			var curr: int = q.pop_back()
			for vi in nav_mesh.get_polygon(curr):
				for nbr in vert_to_polys[vi]:
					if visited[nbr] == 0:
						visited[nbr] = 1
						q.append(nbr)

	var space := get_world_3d().direct_space_state
	var out_of_bounds := 0
	var non_walkable_polys := 0
	const WALKABLE_SURFACES := [&"IslandGround", &"HutWalkableFloor", &"TempleWalkableSurface"]
	for p_idx in range(p_count):
		var poly := nav_mesh.get_polygon(p_idx)
		var c := Vector3.ZERO
		for vi in poly:
			c += verts[vi]
		c /= float(poly.size())
		if _norm_r(c) >= 0.98 or c.y < 0.0:
			out_of_bounds += 1
		var rq := PhysicsRayQueryParameters3D.create(c + Vector3(0.0, 0.20, 0.0), c + Vector3(0.0, -1.10, 0.0), 57)
		var rhit := space.intersect_ray(rq)
		if rhit.is_empty() or not (rhit["collider"] is CollisionObject3D) or not ((rhit["collider"] as CollisionObject3D).name in WALKABLE_SURFACES):
			non_walkable_polys += 1

	if comps == 1 and out_of_bounds == 0 and non_walkable_polys == 0:
		_results.append("[PASS] NavMesh Integrity: %d polygons, %d vertices, 1 connected component, 0 out-of-bounds/roof/furniture polygons." % [p_count, verts.size()])
	else:
		_failures.append("NavMesh integrity failed: components=%d out_of_bounds=%d non_walkable=%d" % [comps, out_of_bounds, non_walkable_polys])

func _test_camp_and_arenas_reachable(rw: Node, map_rid: RID) -> void:
	var anchors := rw.get_node("IntegrationAnchors")
	var player_start := (anchors.get_node("PlayerStart") as Marker3D).global_position
	var closest_camp := NavigationServer3D.map_get_closest_point(map_rid, player_start)
	if closest_camp.distance_to(player_start) > 0.8:
		_failures.append("CentralCamp PlayerStart not on navmesh: dist=%.2fm" % closest_camp.distance_to(player_start))
	else:
		_results.append("[PASS] CentralCamp Ground: PlayerStart snapped to navmesh at %s (offset=%.2fm)." % [str(closest_camp), closest_camp.distance_to(player_start)])

	var arena_ok := 0
	for a in ARENAS:
		var pos := (anchors.get_node(a["anchor"]) as Marker3D).global_position
		var snapped := NavigationServer3D.map_get_closest_point(map_rid, pos)
		var d := snapped.distance_to(pos)
		if d > 0.8:
			_failures.append("%s center off navmesh by %.2fm" % [a["name"], d])
		else:
			arena_ok += 1
	if arena_ok == ARENAS.size():
		_results.append("[PASS] Combat Clearings: All 5 arena centers snap cleanly onto the navmesh (<0.8m).")

func _test_camp_to_arena_paths(rw: Node, map_rid: RID) -> void:
	var anchors := rw.get_node("IntegrationAnchors")
	var camp_start := (anchors.get_node("PlayerStart") as Marker3D).global_position
	var space := get_world_3d().direct_space_state
	var probe_shape := CapsuleShape3D.new()
	probe_shape.radius = 0.35
	probe_shape.height = 1.6

	for a in ARENAS:
		var target := (anchors.get_node(a["anchor"]) as Marker3D).global_position
		var path := NavigationServer3D.map_get_path(map_rid, camp_start, target, true)
		if path.size() < 2:
			_failures.append("No nav path from CentralCamp to %s" % a["name"])
			continue

		var end_err := path[path.size() - 1].distance_to(target)
		if end_err > 1.0:
			_failures.append("Path to %s ended %.2fm away from target" % [a["name"], end_err])
			continue

		# Compute total path length & check every 0.6m sample for solid collisions (Layers 4+5+6 = 56) or river crossing
		var total_len := 0.0
		var obstacle_hits := 0
		var oob_samples := 0
		for i in range(path.size() - 1):
			var p0 := path[i]
			var p1 := path[i + 1]
			var seg_len := p0.distance_to(p1)
			total_len += seg_len
			var steps := maxi(1, int(ceil(seg_len / 0.6)))
			for s in range(steps + 1):
				var pt := p0.lerp(p1, float(s) / float(steps))
				if _norm_r(pt) >= 0.975 or pt.y < 0.05:
					oob_samples += 1
				var query := PhysicsShapeQueryParameters3D.new()
				query.shape = probe_shape
				query.collision_mask = 56 # Layers 4 (EnvironmentProps) + 5 (InvisibleBoundaries) + 6 (Water)
				query.transform = Transform3D(Basis.IDENTITY, pt + Vector3(0.0, 1.05, 0.0))
				var hits := space.intersect_shape(query, 4)
				if not hits.is_empty():
					obstacle_hits += 1

		if obstacle_hits == 0 and oob_samples == 0:
			_results.append("[PASS] Path Camp -> %s: %d waypoints, length=%.2fm, end_err=%.2fm, 0 obstacle hits, 0 OOB samples." % [a["name"], path.size(), total_len, end_err])
		else:
			_failures.append("Path Camp -> %s invalid: obstacle_hits=%d oob_samples=%d" % [a["name"], obstacle_hits, oob_samples])

func _test_obstacles_and_water_excluded(rw: Node, map_rid: RID) -> void:
	# Verify closest navmesh point is pushed OUTSIDE solid obstacles (cliff, river, trees, standing stones, beds/walls)
	var tc := rw.get_node("Landmarks/NortheastTemple/TempleComplex") as Node3D
	var hut := rw.get_node("Landmarks/CentralCamp/Hut") as Node3D
	var check_points := [
		{"label": "SurroundingRiver_East", "pos": Vector3(68.0, -0.35, 0.0), "min_horiz_dist": 6.0},
		{"label": "SurroundingRiver_West", "pos": Vector3(-68.0, -0.35, 0.0), "min_horiz_dist": 6.0},
		{"label": "SurroundingRiver_South", "pos": Vector3(0.0, -0.35, 58.0), "min_horiz_dist": 5.0},
		{"label": "WaterfallPool_Center", "pos": Vector3(-42.4, 0.6, -35.8), "min_horiz_dist": 3.0},
		{"label": "HutBedL_Center", "pos": hut.to_global(Vector3(-1.75, 0.45, -1.72)), "min_horiz_dist": 0.6},
		{"label": "HutBedR_Center", "pos": hut.to_global(Vector3(-0.25, 0.45, -1.72)), "min_horiz_dist": 0.6},
		{"label": "HutShelf_Center", "pos": hut.to_global(Vector3(2.15, 0.45, -2.56)), "min_horiz_dist": 0.45},
		{"label": "HutStove_Center", "pos": hut.to_global(Vector3(-2.75, 0.45, 1.25)), "min_horiz_dist": 0.45},
		{"label": "TempleCliffMassif_Rear", "pos": tc.to_global(Vector3(0.0, 3.5, -5.0)), "min_horiz_dist": 1.8},
	]

	var failed := 0
	for item in check_points:
		var pt: Vector3 = item["pos"]
		var closest := NavigationServer3D.map_get_closest_point(map_rid, pt)
		var horiz := Vector2(pt.x, pt.z).distance_to(Vector2(closest.x, closest.z))
		if horiz < item["min_horiz_dist"]:
			failed += 1
			_failures.append("Exclusion failed for %s: closest navmesh point only %.2fm away (expected >= %.2fm)" % [item["label"], horiz, item["min_horiz_dist"]])
		else:
			_results.append("[PASS] Excluded %s: nearest navmesh point is %.2fm away." % [item["label"], horiz])

	# Also verify sampled tree trunks & eastern standing stones push navmesh clear of center
	var tree_0 := rw.get_node_or_null("ForestVegetation/IslandForest/Trees/Tree_000") as Node3D
	if tree_0:
		var t_pos := tree_0.global_position
		var t_closest := NavigationServer3D.map_get_closest_point(map_rid, t_pos)
		var t_dist := Vector2(t_pos.x, t_pos.z).distance_to(Vector2(t_closest.x, t_closest.z))
		if t_dist < 0.45:
			failed += 1
			_failures.append("Tree_000 trunk not carved from navmesh (dist=%.2fm)" % t_dist)
		else:
			_results.append("[PASS] Tree trunk carving verified (Tree_000 clearance=%.2fm)." % t_dist)

	var stone_1 := rw.get_node_or_null("CombatAreas/CombatArea04/StandingStone01") as Node3D
	if stone_1:
		var s_pos := stone_1.global_position
		var s_closest := NavigationServer3D.map_get_closest_point(map_rid, s_pos)
		var s_dist := Vector2(s_pos.x, s_pos.z).distance_to(Vector2(s_closest.x, s_closest.z))
		if s_dist < 0.6:
			failed += 1
			_failures.append("StandingStone01 not carved from navmesh (dist=%.2fm)" % s_dist)
		else:
			_results.append("[PASS] StandingStone carving verified (StandingStone01 clearance=%.2fm)." % s_dist)


func _test_hut_interior_and_temple_navmesh(rw: Node, map_rid: RID) -> void:
	# Verify both the open Hut interior floor and elevated Temple Plaza are reachable via NavMesh paths.
	var hut := rw.get_node("Landmarks/CentralCamp/Hut") as Node3D
	var tc := rw.get_node("Landmarks/NortheastTemple/TempleComplex") as Node3D
	var player_start := (rw.get_node("IntegrationAnchors/PlayerStart") as Marker3D).global_position
	var arena2 := (rw.get_node("IntegrationAnchors/Arena2_Temple_Center") as Marker3D).global_position

	var hut_inside := hut.to_global(Vector3(0.8, 0.24, 1.0))
	var hut_closest := NavigationServer3D.map_get_closest_point(map_rid, hut_inside)
	var hut_path := NavigationServer3D.map_get_path(map_rid, NavigationServer3D.map_get_closest_point(map_rid, player_start), hut_closest, true)
	var hut_err := hut_closest.distance_to(hut_inside)
	if hut_err <= 0.7 and hut_path.size() >= 2 and hut_path[hut_path.size() - 1].distance_to(hut_inside) <= 0.8:
		_results.append("[PASS] Hut interior NavMesh reachable (%d waypoints, snap=%.2fm)." % [hut_path.size(), hut_err])
	else:
		_failures.append("Hut interior NavMesh unreachable: snap=%.2fm path_size=%d closest=%s" % [hut_err, hut_path.size(), str(hut_closest)])

	var temple_plaza := tc.to_global(Vector3(0.0, 1.38, 1.2))
	var plaza_closest := NavigationServer3D.map_get_closest_point(map_rid, temple_plaza)
	var plaza_path := NavigationServer3D.map_get_path(map_rid, NavigationServer3D.map_get_closest_point(map_rid, arena2), plaza_closest, true)
	var plaza_err := plaza_closest.distance_to(temple_plaza)
	if plaza_err <= 0.8 and plaza_path.size() >= 2 and plaza_path[plaza_path.size() - 1].distance_to(temple_plaza) <= 0.9:
		_results.append("[PASS] Temple Plaza NavMesh reachable (%d waypoints, snap=%.2fm, Y=%.2fm)." % [plaza_path.size(), plaza_err, plaza_closest.y])
	else:
		_failures.append("Temple Plaza NavMesh unreachable: snap=%.2fm path_size=%d closest=%s" % [plaza_err, plaza_path.size(), str(plaza_closest)])

	var sanctum_entry := tc.to_global(Vector3(0.0, 1.90, -2.05))
	var sanctum_closest := NavigationServer3D.map_get_closest_point(map_rid, sanctum_entry)
	var sanctum_path := NavigationServer3D.map_get_path(map_rid, NavigationServer3D.map_get_closest_point(map_rid, arena2), sanctum_closest, true)
	var sanctum_err := sanctum_closest.distance_to(sanctum_entry)
	if sanctum_err <= 0.9 and sanctum_path.size() >= 2 and sanctum_path[sanctum_path.size() - 1].distance_to(sanctum_entry) <= 1.0:
		_results.append("[PASS] Temple Sanctum entrance NavMesh reachable (%d waypoints, snap=%.2fm, Y=%.2fm)." % [sanctum_path.size(), sanctum_err, sanctum_closest.y])
	else:
		_failures.append("Temple Sanctum entrance NavMesh unreachable: snap=%.2fm path_size=%d closest=%s" % [sanctum_err, sanctum_path.size(), str(sanctum_closest)])

func _test_navigation_agent_query(rw: Node) -> void:
	var agent := $TestNavAgent as NavigationAgent3D
	var start_pos := (rw.get_node("IntegrationAnchors/PlayerStart") as Marker3D).global_position
	var target_pos := (rw.get_node("IntegrationAnchors/Arena1_Waterfall_Center") as Marker3D).global_position
	# Position a lightweight dummy Node3D parent or query from origin-aligned agent
	var dummy := Node3D.new()
	dummy.position = start_pos
	add_child(dummy)
	agent.reparent(dummy)
	agent.target_position = target_pos
	var next_pt := agent.get_next_path_position()
	var nav_path := agent.get_current_navigation_path()
	if nav_path.size() >= 2 and next_pt.distance_to(start_pos) > 0.1:
		_results.append("[PASS] NavigationAgent3D Query: TestNavAgent computed %d-point path to Arena1 (next=%s)." % [nav_path.size(), str(next_pt)])
	else:
		_failures.append("NavigationAgent3D failed to compute path (size=%d)." % nav_path.size())
