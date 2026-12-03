@tool
extends SceneTree

const NAVMESH_OUT := "res://maps/real_world/resources/real_world_navmesh.res"

var _rw: Node3D

func _initialize() -> void:
	var rw_scene: PackedScene = load("res://maps/real_world/RealWorld.tscn")
	_rw = rw_scene.instantiate()
	root.add_child(_rw)
	call_deferred("_bake")

func _bake() -> void:
	# Let Jolt register all static colliders so surface geometry checks work reliably
	await physics_frame
	await physics_frame
	var rw := _rw
	# Ensure WaterfallPool NavigationObstacle3D has explicit carving polygon vertices
	var wf_pool := rw.get_node_or_null("Landmarks/NorthwestWaterfall/WaterfallPool")
	if wf_pool:
		var obs := wf_pool.get_node_or_null("PoolNavObstacle") as NavigationObstacle3D
		if obs:
			var ring := PackedVector3Array()
			var segs := 14
			for i in range(segs):
				var a := (float(i) / float(segs)) * TAU
				ring.append(Vector3(cos(a) * 4.05, 0.0, sin(a) * 4.05))
			obs.vertices = ring

	var nav_region := rw.get_node("Navigation") as NavigationRegion3D
	var nav_mesh := NavigationMesh.new()

	# Agent scale & bake parameters (matching ~0.4m radius, 1.8m tall enemy scale + Godot default 0.25m map voxels)
	nav_mesh.agent_radius = 0.5
	nav_mesh.agent_height = 1.75
	nav_mesh.agent_max_climb = 0.5
	nav_mesh.agent_max_slope = 36.0
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.25
	nav_mesh.edge_max_error = 1.3
	nav_mesh.edge_max_length = 0.0
	nav_mesh.region_min_size = 4.0
	nav_mesh.region_merge_size = 20.0
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	# Layers 1 (WorldTerrain) + 4 (EnvironmentProps) + 5 (InvisibleBoundaries) = 25; excludes Layer 6 Water
	nav_mesh.geometry_collision_mask = 25
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nav_mesh.geometry_source_group_name = &"nav_source"

	var source_data := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav_mesh, source_data, rw)
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source_data)

	var raw_polys := nav_mesh.get_polygon_count()
	var raw_verts := nav_mesh.get_vertices().size()
	print("Raw baked NavMesh: polygons=%d vertices=%d" % [raw_polys, raw_verts])

	# Filter via true walkable-surface raycasts (keep only Layer 1 IslandGround / HutWalkableFloor / TempleWalkableSurface)
	_filter_outside_island_polygons(nav_mesh)
	# Keep strictly the main connected playable island component (remove tiny stray slivers)
	_keep_largest_component(nav_mesh)

	var final_polys := nav_mesh.get_polygon_count()
	var final_verts := nav_mesh.get_vertices().size()
	var components := _count_connected_components(nav_mesh)
	print("Filtered Playable NavMesh: polygons=%d vertices=%d connected_components=%d" % [final_polys, final_verts, components.size()])
	for i in range(components.size()):
		print("  Component %d: %d polygons" % [i, components[i]])

	ResourceSaver.save(nav_mesh, NAVMESH_OUT)
	print("Saved NavigationMesh to: ", NAVMESH_OUT)

	rw.queue_free()
	quit(0)

func _edge_point(angle: float) -> Vector2:
	var mod := 1.0 + 0.055 * cos(angle * 3.0 + 0.4) + 0.038 * sin(angle * 5.0 - 0.8) + 0.025 * cos(angle * 2.0)
	return Vector2(cos(angle) * 60.0 * mod, sin(angle) * 50.0 * mod)

func _norm_r(p: Vector3) -> float:
	var angle := atan2(p.z, p.x)
	var edge := _edge_point(angle)
	var rx := edge.x / cos(angle) if absf(cos(angle)) > 0.001 else 60.0
	var rz := edge.y / sin(angle) if absf(sin(angle)) > 0.001 else 50.0
	return sqrt((p.x / rx) * (p.x / rx) + (p.z / rz) * (p.z / rz))

func _filter_outside_island_polygons(nav_mesh: NavigationMesh) -> void:
	const WALKABLE_SURFACES := [&"IslandGround", &"HutWalkableFloor", &"TempleWalkableSurface"]
	var space := _rw.get_world_3d().direct_space_state
	var verts := nav_mesh.get_vertices()
	var keep_polys: Array[PackedInt32Array] = []
	var used_vert_map := {}
	var new_verts := PackedVector3Array()
	var stripped_non_walkable := 0

	for p_idx in range(nav_mesh.get_polygon_count()):
		var poly := nav_mesh.get_polygon(p_idx)
		var centroid := Vector3.ZERO
		for vi in poly:
			centroid += verts[vi]
		centroid /= float(poly.size())

		# Exclude submerged riverbed, perimeter wall exterior, and waterfall pool
		if centroid.y < 0.05 or _norm_r(centroid) >= 0.975:
			continue
		if Vector2(centroid.x, centroid.z).distance_to(Vector2(-42.4, -35.8)) < 4.0:
			continue

		# True geometry surface verification: downward raycast must hit a Layer-1 walkable body directly (accounting for ~0.25-0.65m Recast voxel vertical lift on ramps)
		var q := PhysicsRayQueryParameters3D.create(
			centroid + Vector3(0.0, 0.20, 0.0),
			centroid + Vector3(0.0, -1.10, 0.0),
			57 # Layers 1 (WorldTerrain) + 4 (EnvironmentProps) + 5 (InvisibleBoundaries) + 6 (Water)
		)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			stripped_non_walkable += 1
			continue
		var collider: Object = hit["collider"]
		if not (collider is CollisionObject3D):
			stripped_non_walkable += 1
			continue
		var body := collider as CollisionObject3D
		if body.collision_layer != 1 or not (body.name in WALKABLE_SURFACES):
			stripped_non_walkable += 1
			continue

		var remapped := PackedInt32Array()
		for vi in poly:
			if not used_vert_map.has(vi):
				used_vert_map[vi] = new_verts.size()
				new_verts.append(verts[vi])
			remapped.append(used_vert_map[vi])
		keep_polys.append(remapped)

	print("Geometry filter stripped %d non-walkable surface/roof/furniture/mountain polygons." % stripped_non_walkable)
	nav_mesh.clear_polygons()
	nav_mesh.set_vertices(new_verts)
	for poly in keep_polys:
		nav_mesh.add_polygon(poly)

func _keep_largest_component(nav_mesh: NavigationMesh) -> void:
	var p_count := nav_mesh.get_polygon_count()
	if p_count == 0:
		return
	var verts := nav_mesh.get_vertices()
	var vert_to_polys := {}
	for p_idx in range(p_count):
		for vi in nav_mesh.get_polygon(p_idx):
			if not vert_to_polys.has(vi):
				vert_to_polys[vi] = []
			vert_to_polys[vi].append(p_idx)

	var visited := PackedByteArray()
	visited.resize(p_count)
	var groups: Array[Array] = []
	for start in range(p_count):
		if visited[start] == 1:
			continue
		var queue: Array[int] = [start]
		visited[start] = 1
		var comp: Array[int] = []
		while not queue.is_empty():
			var curr: int = queue.pop_back()
			comp.append(curr)
			for vi in nav_mesh.get_polygon(curr):
				for nbr in vert_to_polys[vi]:
					if visited[nbr] == 0:
						visited[nbr] = 1
						queue.append(nbr)
		groups.append(comp)

	if groups.size() <= 1:
		return

	var largest_idx := 0
	for i in range(1, groups.size()):
		if groups[i].size() > groups[largest_idx].size():
			largest_idx = i

	for i in range(groups.size()):
		if i != largest_idx:
			var avg_pos := Vector3.ZERO
			for p_idx in groups[i]:
				var poly := nav_mesh.get_polygon(p_idx)
				var c := Vector3.ZERO
				for vi in poly:
					c += verts[vi]
				avg_pos += c / float(poly.size())
			avg_pos /= float(groups[i].size())
			print("  Removed stray nav sliver (%d polys) around %s" % [groups[i].size(), str(avg_pos)])

	var keep_set := {}
	for p_idx in groups[largest_idx]:
		keep_set[p_idx] = true

	var new_verts := PackedVector3Array()
	var used_map := {}
	var keep_polys: Array[PackedInt32Array] = []
	for p_idx in range(p_count):
		if not keep_set.has(p_idx):
			continue
		var remapped := PackedInt32Array()
		for vi in nav_mesh.get_polygon(p_idx):
			if not used_map.has(vi):
				used_map[vi] = new_verts.size()
				new_verts.append(verts[vi])
			remapped.append(used_map[vi])
		keep_polys.append(remapped)

	nav_mesh.clear_polygons()
	nav_mesh.set_vertices(new_verts)
	for poly in keep_polys:
		nav_mesh.add_polygon(poly)

func _count_connected_components(nav_mesh: NavigationMesh) -> Array[int]:
	var p_count := nav_mesh.get_polygon_count()
	var vert_to_polys := {}
	for p_idx in range(p_count):
		for vi in nav_mesh.get_polygon(p_idx):
			if not vert_to_polys.has(vi):
				vert_to_polys[vi] = []
			vert_to_polys[vi].append(p_idx)

	var visited := PackedByteArray()
	visited.resize(p_count)
	var comp_sizes: Array[int] = []

	for start in range(p_count):
		if visited[start] == 1:
			continue
		var queue: Array[int] = [start]
		visited[start] = 1
		var size := 0
		while not queue.is_empty():
			var curr: int = queue.pop_back()
			size += 1
			for vi in nav_mesh.get_polygon(curr):
				for nbr in vert_to_polys[vi]:
					if visited[nbr] == 0:
						visited[nbr] = 1
						queue.append(nbr)
		comp_sizes.append(size)
	return comp_sizes
