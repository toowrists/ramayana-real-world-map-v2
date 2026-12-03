extends Node3D

## Automated map-only Jolt physics boundary verification suite.
## Strictly isolated inside maps/real_world/debug/ and never referenced by RealWorld.tscn.

const CLEARINGS := [
	{"name": "CombatArea01", "anchor": "Arena1_Waterfall_Center", "pos": Vector3(-35.0, 0.6, -28.0)},
	{"name": "CombatArea02", "anchor": "Arena2_Temple_Center", "pos": Vector3(35.0, 1.0, -28.0)},
	{"name": "CombatArea03", "anchor": "Arena3_West_Center", "pos": Vector3(-43.0, 0.8, 0.0)},
	{"name": "CombatArea04", "anchor": "Arena4_East_Center", "pos": Vector3(43.0, 1.0, 0.0)},
	{"name": "CombatArea05", "anchor": "Arena5_South_Center", "pos": Vector3(0.0, 0.5, 34.0)},
]

var _capsule_shape := CapsuleShape3D.new()
var _failures: Array[String] = []
var _results: Array[String] = []

func _ready() -> void:
	_capsule_shape.radius = 0.4
	_capsule_shape.height = 1.8
	#Wait two physics frames so Jolt registers all static bodies cleanly
	await get_tree().physics_frame
	await get_tree().physics_frame

	await _test_1_ground_stand_and_move()
	await _test_2_river_blocks_entry_layer6()
	await _test_3_invisible_walls_block_64_angles()
	await _test_4_mountain_perimeter_blocks_layer4()
	await _test_5_clearings_accessible_and_unobstructed()
	await _test_6_paths_from_camp_to_clearings()
	await _test_7_hut_doorway_interior_and_walls()
	await _test_8_temple_stairs_and_platform_accessible()
	await _test_9_anchors_intact()

	print("\n=== BOUNDARY TEST SUITE SUMMARY ===")
	for line in _results:
		print(line)
	if _failures.is_empty():
		print("ALL 9 BOUNDARY TESTS PASSED (0 failures).")
		get_tree().quit(0)
	else:
		printerr("BOUNDARY TEST FAILURES (%d):" % _failures.size())
		for f in _failures:
			printerr("  - " + f)
		get_tree().quit(1)

func _make_probe(pos: Vector3, mask: int) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.collision_layer = 0 # Probes never collide with each other
	body.collision_mask = mask
	body.floor_max_angle = deg_to_rad(45.0)
	body.position = pos

	var col := CollisionShape3D.new()
	col.shape = _capsule_shape
	col.position = Vector3(0.0, 0.9, 0.0)
	body.add_child(col)
	add_child(body)
	return body

func _edge_point(angle: float) -> Vector2:
	var mod := 1.0 + 0.055 * cos(angle * 3.0 + 0.4) + 0.038 * sin(angle * 5.0 - 0.8) + 0.025 * cos(angle * 2.0)
	return Vector2(cos(angle) * 60.0 * mod, sin(angle) * 50.0 * mod)

func _norm_r(p: Vector3) -> float:
	var angle := atan2(p.z, p.x)
	var edge := _edge_point(angle)
	var rx := edge.x / cos(angle) if absf(cos(angle)) > 0.001 else 60.0
	var rz := edge.y / sin(angle) if absf(sin(angle)) > 0.001 else 50.0
	return sqrt((p.x / rx) * (p.x / rx) + (p.z / rz) * (p.z / rz))

func _test_1_ground_stand_and_move() -> void:
	var probe := _make_probe(Vector3(0.0, 2.5, 7.5), 57)
	var grounded := false
	for _f in range(60):
		probe.velocity = Vector3(0.0, probe.velocity.y - 18.0 * (1.0 / 60.0), 0.0)
		probe.move_and_slide()
		if probe.is_on_floor():
			grounded = true
		await get_tree().physics_frame

	var moved_ok := false
	var start_pos := probe.position
	for _f in range(30):
		probe.velocity = Vector3(3.0, -4.0, 2.0)
		probe.move_and_slide()
		await get_tree().physics_frame
	if probe.position.distance_to(start_pos) > 1.2 and probe.is_on_floor():
		moved_ok = true

	probe.queue_free()
	if grounded and moved_ok:
		_results.append("[PASS] Test 1: Probe stands and moves smoothly on IslandGround (Layer 1).")
	else:
		_failures.append("Test 1 failed: grounded=%s moved_ok=%s" % [grounded, moved_ok])

func _test_2_river_blocks_entry_layer6() -> void:
	# Test ONLY Layer 6 (Water = 32) across 32 radial directions
	var probes: Array[Dictionary] = []
	var count := 32
	for i in range(count):
		var a := (float(i) / float(count)) * TAU
		var edge := _edge_point(a)
		var start_xz := edge * 0.92
		var dir2 := edge.normalized()
		var p := _make_probe(Vector3(start_xz.x, -0.5, start_xz.y), 32)
		probes.append({"body": p, "dir": Vector3(dir2.x, 0.0, dir2.y), "hit_water": false})

	# Also test vertical landing on river water surface over the channel
	var drop_probe := _make_probe(Vector3(68.0, 3.0, 0.0), 32)

	for _f in range(60):
		for item in probes:
			var b: CharacterBody3D = item["body"]
			b.velocity = item["dir"] * 12.0
			b.move_and_slide()
			if b.get_slide_collision_count() > 0:
				item["hit_water"] = true
		drop_probe.velocity = Vector3(0.0, -10.0, 0.0)
		drop_probe.move_and_slide()
		await get_tree().physics_frame

	var escaped := 0
	var missed_hit := 0
	for item in probes:
		var b: CharacterBody3D = item["body"]
		if _norm_r(b.position) > 1.015:
			escaped += 1
		if not item["hit_water"]:
			missed_hit += 1
		b.queue_free()

	var surface_caught := drop_probe.is_on_floor() and absf(drop_probe.position.y - (-0.35)) < 0.25
	drop_probe.queue_free()

	if escaped == 0 and missed_hit == 0 and surface_caught:
		_results.append("[PASS] Test 2: Layer 6 Water blocks all 32 radial river crossings and supports water surface (Y=%.2f)." % -0.35)
	else:
		_failures.append("Test 2 failed: escaped=%d missed_hit=%d surface_caught=%s" % [escaped, missed_hit, surface_caught])

func _test_3_invisible_walls_block_64_angles() -> void:
	# Test Layer 1 (WorldTerrain) + Layer 5 (InvisibleBoundaries) = 17 across 64 radial directions
	var probes: Array[Dictionary] = []
	var count := 64
	for i in range(count):
		var a := (float(i) / float(count)) * TAU
		var edge := _edge_point(a)
		var start_xz := edge * 0.88
		var dir2 := edge.normalized()
		var p := _make_probe(Vector3(start_xz.x, 1.8, start_xz.y), 17)
		probes.append({"body": p, "dir": Vector3(dir2.x, 0.0, dir2.y), "hit_wall": false})

	for f in range(80):
		for item in probes:
			var b: CharacterBody3D = item["body"]
			var vy := b.velocity.y - 18.0 * (1.0 / 60.0)
			if f % 25 == 5 and b.is_on_floor():
				vy = 6.5 # Simulate repeated jump attempts against the wall
			b.velocity = Vector3(item["dir"].x * 11.0, vy, item["dir"].z * 11.0)
			b.move_and_slide()
			for c_idx in range(b.get_slide_collision_count()):
				var col := b.get_slide_collision(c_idx)
				var collider := col.get_collider()
				if collider and collider.name == "InvisiblePerimeterWalls":
					item["hit_wall"] = true
		await get_tree().physics_frame

	var escaped := 0
	var no_wall_hit := 0
	var max_nr := 0.0
	for item in probes:
		var b: CharacterBody3D = item["body"]
		var nr := _norm_r(b.position)
		if nr > max_nr:
			max_nr = nr
		if nr >= 0.99:
			escaped += 1
		if not item["hit_wall"]:
			no_wall_hit += 1
		b.queue_free()

	if escaped == 0 and no_wall_hit == 0:
		_results.append("[PASS] Test 3: Layer 5 InvisiblePerimeterWalls blocked all 64 radial walk+jump escape attempts (max norm_r=%.3f)." % max_nr)
	else:
		_failures.append("Test 3 failed: escaped=%d no_wall_hit=%d max_nr=%.3f" % [escaped, no_wall_hit, max_nr])

func _test_4_mountain_perimeter_blocks_layer4() -> void:
	# Test ONLY Layer 4 (EnvironmentProps = 8) around 72 radial angles across the outer mountain ring
	var probes: Array[Dictionary] = []
	var count := 72
	for i in range(count):
		var a := (float(i) / float(count)) * TAU
		var edge := _edge_point(a)
		var start_xz := edge * 1.24 # Just inside mountain ring (outer river bank)
		var dir2 := edge.normalized()
		var p := _make_probe(Vector3(start_xz.x, 1.2, start_xz.y), 8)
		probes.append({"body": p, "dir": Vector3(dir2.x, 0.0, dir2.y), "hit_mtn": false})

	for _f in range(90):
		for item in probes:
			var b: CharacterBody3D = item["body"]
			b.velocity = item["dir"] * 12.0
			b.move_and_slide()
			if b.get_slide_collision_count() > 0:
				item["hit_mtn"] = true
		await get_tree().physics_frame

	var slipped_through := 0
	for item in probes:
		var b: CharacterBody3D = item["body"]
		var nr := _norm_r(b.position)
		if not item["hit_mtn"] or nr > 1.72:
			slipped_through += 1
			print("  [Test 4 Debug] pos=%s norm_r=%.3f hit=%s" % [str(b.position), nr, str(item["hit_mtn"])])
		b.queue_free()

	if slipped_through == 0:
		_results.append("[PASS] Test 4: Layer 4 MountainPerimeter blocked all 72 radial probes with zero walk-through gaps.")
	else:
		_failures.append("Test 4 failed: %d/72 mountain ring probes slipped through or missed collision." % slipped_through)

func _test_5_clearings_accessible_and_unobstructed() -> void:
	var blocked_clearings := 0
	for c in CLEARINGS:
		var cp: Vector3 = c["pos"]
		var probe := _make_probe(cp + Vector3(0.0, 0.6, 0.0), 57)
		# Settle onto clearing pad/ground
		for _f in range(25):
			probe.velocity = Vector3(0.0, -8.0, 0.0)
			probe.move_and_slide()
			await get_tree().physics_frame

		var hit_obstacle := false
		# Sweep 4 cardinal spokes (6.5m out from center and back) inside the 8.5m radius clearing
		for dir2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			probe.position = cp + Vector3(0.0, 0.2, 0.0)
			for _f in range(30):
				probe.velocity = Vector3(dir2.x * 8.0, -4.0, dir2.y * 8.0)
				probe.move_and_slide()
				for idx in range(probe.get_slide_collision_count()):
					var col_obj := probe.get_slide_collision(idx).get_collider()
					if col_obj and col_obj.name != "IslandGround":
						hit_obstacle = true
				await get_tree().physics_frame
			if not probe.is_on_floor():
				hit_obstacle = true
		probe.queue_free()
		if hit_obstacle:
			blocked_clearings += 1
			_failures.append("Test 5 failed: obstacle or missing floor inside %s." % c["name"])

	if blocked_clearings == 0:
		_results.append("[PASS] Test 5: All 5 combat clearings (CombatArea01..05) are grounded and unobstructed.")

func _test_6_paths_from_camp_to_clearings() -> void:
	var failed_paths := 0
	for i in range(CLEARINGS.size()):
		var cp: Vector3 = CLEARINGS[i]["pos"]
		var dir_to_c := Vector2(cp.x, cp.z).normalized()
		# Start just outside CentralCamp hut/front perimeter along the path direction (9.0m from origin)
		var start_xz := dir_to_c * 9.0
		var probe := _make_probe(Vector3(start_xz.x, 2.2, start_xz.y), 57)
		for _f in range(25):
			probe.velocity = Vector3(0.0, -10.0, 0.0)
			probe.move_and_slide()
			await get_tree().physics_frame

		var blocked := false
		for _f in range(300):
			var to_target := Vector2(cp.x - probe.position.x, cp.z - probe.position.z)
			if to_target.length() < 1.0:
				break
			var step_dir := to_target.normalized()
			probe.velocity = Vector3(step_dir.x * 10.0, -6.0, step_dir.y * 10.0)
			probe.move_and_slide()
			for idx in range(probe.get_slide_collision_count()):
				var col_obj := probe.get_slide_collision(idx).get_collider()
				if col_obj and col_obj.name != "IslandGround":
					blocked = true
			await get_tree().physics_frame

		var final_dist := Vector2(cp.x - probe.position.x, cp.z - probe.position.z).length()
		probe.queue_free()
		if blocked or final_dist > 1.2:
			failed_paths += 1
			_failures.append("Test 6 failed for %s: blocked=%s final_dist=%.2fm" % [CLEARINGS[i]["name"], blocked, final_dist])

	if failed_paths == 0:
		_results.append("[PASS] Test 6: All 5 pathways from CentralCamp to CombatArea01..05 are walkable and unobstructed.")

func _test_7_hut_doorway_interior_and_walls() -> void:
	# Verify PlayerStart -> porch -> open doorway -> hut interior floor works while walls & bed block penetration.
	var hut := get_node("RealWorld/Landmarks/CentralCamp/Hut") as Node3D
	var probe := _make_probe(Vector3(0.0, 2.0, 5.5), 57)
	for _f in range(20):
		probe.velocity = Vector3(0.0, -8.0, 0.0)
		probe.move_and_slide()
		await get_tree().physics_frame

	var hit_hut_floor := false
	for _f in range(85):
		probe.velocity = Vector3(0.0, -5.0, -5.0)
		probe.move_and_slide()
		for idx in range(probe.get_slide_collision_count()):
			var col_obj := probe.get_slide_collision(idx).get_collider()
			if col_obj and col_obj.name == "HutWalkableFloor":
				hit_hut_floor = true
		await get_tree().physics_frame

	for _f in range(20):
		probe.velocity = Vector3(4.0, -5.0, 0.0)
		probe.move_and_slide()
		await get_tree().physics_frame

	var entered_interior := probe.position.z < -0.5 and probe.position.x > 0.5 and probe.position.y > 1.68 and probe.is_on_floor()
	probe.queue_free()

	# Check solid interior wall (RightWall) & bed platform (BedPlatformR) block penetration
	var wall_probe := _make_probe(hut.to_global(Vector3(1.5, 0.5, 0.0)), 57)
	for _f in range(15):
		wall_probe.velocity = Vector3(0.0, -8.0, 0.0)
		wall_probe.move_and_slide()
		await get_tree().physics_frame

	var hit_wall := false
	for _f in range(45):
		wall_probe.velocity = Vector3(5.0, -5.0, 0.0)
		wall_probe.move_and_slide()
		for idx in range(wall_probe.get_slide_collision_count()):
			var col_obj := wall_probe.get_slide_collision(idx).get_collider()
			if col_obj and col_obj.name == "HutWallsAndBeams":
				hit_wall = true
		await get_tree().physics_frame
	var stopped_inside_x := wall_probe.position.x < 3.35
	wall_probe.queue_free()

	var bed_probe := _make_probe(hut.to_global(Vector3(-0.25, 0.5, 0.4)), 57)
	for _f in range(15):
		bed_probe.velocity = Vector3(0.0, -8.0, 0.0)
		bed_probe.move_and_slide()
		await get_tree().physics_frame

	var hit_bed := false
	for _f in range(45):
		bed_probe.velocity = Vector3(0.0, -5.0, -5.0)
		bed_probe.move_and_slide()
		for idx in range(bed_probe.get_slide_collision_count()):
			var col_obj := bed_probe.get_slide_collision(idx).get_collider()
			if col_obj and col_obj.name == "BedPlatformR":
				hit_bed = true
		await get_tree().physics_frame
	bed_probe.queue_free()

	var access_marker := hut.get_node_or_null("HutInteriorAccessPoint") as Marker3D
	var access_btn := hut.get_node_or_null("HutInteriorAccessPoint/AccessPlaque/InteractButton") as MeshInstance3D
	var access_ok := (
		access_marker != null
		and access_btn != null
		and absf(access_marker.position.x) < 3.5
		and absf(access_marker.position.z) < 3.0
	)

	if hit_hut_floor and entered_interior and hit_wall and stopped_inside_x and hit_bed and access_ok:
		_results.append("[PASS] Test 7: CentralCamp Hut doorway & interior walkable, walls/beds solid, HutInteriorAccessPoint + plaque present inside.")
	else:
		_failures.append(
			"Test 7 failed: hit_floor=%s entered=%s hit_wall=%s stopped_x=%s hit_bed=%s access_ok=%s" % [
				hit_hut_floor, entered_interior, hit_wall, stopped_inside_x, hit_bed, access_ok
			]
		)


func _test_8_temple_stairs_and_platform_accessible() -> void:
	# Verify probe walks up FrontStairSteps onto elevated Plaza (Y~2.38) and Sanctum ramp (Y~2.90) to Sanctum altar, stays inside boundary, while pillars & back wall stay solid.
	var tc := get_node("RealWorld/Landmarks/NortheastTemple/TempleComplex") as Node3D
	var start_pos := tc.to_global(Vector3(0.0, 0.8, 7.2))
	var up_dir := (-tc.global_transform.basis.z).normalized()
	up_dir.y = 0.0
	up_dir = up_dir.normalized()

	var probe := _make_probe(start_pos, 57)
	for _f in range(20):
		probe.velocity = Vector3(0.0, -8.0, 0.0)
		probe.move_and_slide()
		await get_tree().physics_frame

	var hit_temple_surface := false
	var hit_temple_structure := false
	var max_y := probe.position.y
	for _f in range(230):
		probe.velocity = up_dir * 5.5 + Vector3(0.0, -3.5, 0.0)
		probe.move_and_slide()
		max_y = maxf(max_y, probe.position.y)
		for idx in range(probe.get_slide_collision_count()):
			var col_obj := probe.get_slide_collision(idx).get_collider()
			if col_obj:
				if col_obj.name == "TempleWalkableSurface":
					hit_temple_surface = true
				elif col_obj.name == "TempleStructure":
					hit_temple_structure = true
		await get_tree().physics_frame

	var local_end := tc.to_local(probe.position)
	var entered_sanctum := local_end.z < -1.85
	var grounded_high := max_y >= 2.80 and probe.is_on_floor()
	probe.queue_free()

	# Also confirm carved pillar blocks horizontal passage on Plaza
	var pillar_probe := _make_probe(tc.to_global(Vector3(-1.5, 1.65, 2.25)), 57)
	var left_dir := (-tc.global_transform.basis.x).normalized()
	left_dir.y = 0.0
	left_dir = left_dir.normalized()
	for _f in range(15):
		pillar_probe.velocity = Vector3(0.0, -8.0, 0.0)
		pillar_probe.move_and_slide()
		await get_tree().physics_frame

	var hit_pillar := false
	for _f in range(40):
		pillar_probe.velocity = left_dir * 4.5 + Vector3(0.0, -6.0, 0.0)
		pillar_probe.move_and_slide()
		for idx in range(pillar_probe.get_slide_collision_count()):
			var col_obj := pillar_probe.get_slide_collision(idx).get_collider()
			if col_obj and col_obj.name == "TempleStructure":
				hit_pillar = true
		await get_tree().physics_frame
	pillar_probe.queue_free()

	var max_temple_nr := 0.0
	for corner in [
		Vector3(-4.4, 0.7, 3.2), Vector3(4.4, 0.7, 3.2),
		Vector3(-4.4, 0.7, -2.0), Vector3(4.4, 0.7, -2.0),
		Vector3(-2.4, 2.0, -3.55), Vector3(2.4, 2.0, -3.55),
		Vector3(0.0, 0.2, 6.0),
	]:
		max_temple_nr = maxf(max_temple_nr, _norm_r(tc.to_global(corner)))
	var inside_boundary := max_temple_nr < 0.975

	if hit_temple_surface and grounded_high and entered_sanctum and hit_temple_structure and hit_pillar and inside_boundary:
		_results.append("[PASS] Test 8: NortheastTemple stairs -> Plaza -> Sanctum walkable (max_y=%.2fm, max_nr=%.3f) while pillars/altar stay solid." % [max_y, max_temple_nr])
	else:
		_failures.append(
			"Test 8 failed: hit_surface=%s max_y=%.2f grounded_high=%s sanctum=%s hit_struct=%s hit_pillar=%s inside_nr=%.3f" % [
				hit_temple_surface, max_y, grounded_high, entered_sanctum, hit_temple_structure, hit_pillar, max_temple_nr
			]
		)


func _test_9_anchors_intact() -> void:
	var expected := {
		"PlayerStart": Vector3(0.0, 1.5, 7.5),
		"RamaSitaHut_Anchor": Vector3(0.0, 1.5, 0.0),
		"Arena1_Waterfall_Center": Vector3(-35.0, 0.6, -28.0),
		"Arena2_Temple_Center": Vector3(35.0, 1.0, -28.0),
		"Arena3_West_Center": Vector3(-43.0, 0.8, 0.0),
		"Arena4_East_Center": Vector3(43.0, 1.0, 0.0),
		"Arena5_South_Center": Vector3(0.0, 0.5, 34.0),
	}
	var anchors := get_node("RealWorld/IntegrationAnchors")
	var bad := 0
	for k in expected:
		var m := anchors.get_node_or_null(k) as Marker3D
		if m == null or m.global_position.distance_to(expected[k]) > 0.01:
			bad += 1
			_failures.append("Test 9 failed: IntegrationAnchor %s missing or moved." % k)
	if bad == 0:
		_results.append("[PASS] Test 9: All 7 original IntegrationAnchors remain intact at exact coordinates.")
