@tool
extends SceneTree

const MESH_OUT_DIR := "res://maps/real_world/greybox/meshes"
const BOUNDARIES_SCENE_PATH := "res://maps/real_world/scenes/InvisiblePerimeterWalls.tscn"

const CLEARINGS := [
	{"name": "CombatArea01", "pos": Vector3(-35.0, 0.6, -28.0)},
	{"name": "CombatArea02", "pos": Vector3(35.0, 1.0, -28.0)},
	{"name": "CombatArea03", "pos": Vector3(-43.0, 0.8, 0.0)},
	{"name": "CombatArea04", "pos": Vector3(43.0, 1.0, 0.0)},
	{"name": "CombatArea05", "pos": Vector3(0.0, 0.5, 34.0)},
]

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://maps/real_world/scenes"))

	# 1. River collision shapes (Layer 6: Water)
	# Placed at norm_r >= 0.992 so they strictly follow the shoreline outside playable ground.
	var river_surface_shape := _build_river_surface_shape()
	ResourceSaver.save(river_surface_shape, MESH_OUT_DIR + "/river_surface_shape.res")

	var river_wall_shape := _build_river_wall_shape()
	ResourceSaver.save(river_wall_shape, MESH_OUT_DIR + "/river_wall_shape.res")

	# 2. Continuous invisible perimeter boundary wall scene (Layer 5: InvisibleBoundaries)
	var walls_scene := _build_invisible_perimeter_scene()
	ResourceSaver.save(walls_scene, BOUNDARIES_SCENE_PATH)

	print("Step 3 collision assets generated successfully.")
	quit(0)

func _edge_point_at_angle(angle: float) -> Vector2:
	var mod := 1.0 + 0.055 * cos(angle * 3.0 + 0.4) + 0.038 * sin(angle * 5.0 - 0.8) + 0.025 * cos(angle * 2.0)
	return Vector2(cos(angle) * 60.0 * mod, sin(angle) * 50.0 * mod)

func _build_river_surface_shape() -> ConcavePolygonShape3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 96
	var water_y := -0.35
	var inner_scale := 0.992
	var outer_scale := 1.32

	for i in range(segments):
		var a0 := (float(i) / float(segments)) * TAU
		var a1 := (float(i + 1) / float(segments)) * TAU
		var r0 := _edge_point_at_angle(a0)
		var r1 := _edge_point_at_angle(a1)

		var in0 := Vector3(r0.x * inner_scale, water_y, r0.y * inner_scale)
		var out0 := Vector3(r0.x * outer_scale, water_y, r0.y * outer_scale)
		var in1 := Vector3(r1.x * inner_scale, water_y, r1.y * inner_scale)
		var out1 := Vector3(r1.x * outer_scale, water_y, r1.y * outer_scale)

		_add_tri(st, in0, out0, out1)
		_add_tri(st, in0, out1, in1)

	var mesh := st.commit()
	return mesh.create_trimesh_shape()

func _build_river_wall_shape() -> ConcavePolygonShape3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 96
	var inner_scale := 0.992
	var y_bottom := -2.5
	var y_top := 4.5

	for i in range(segments):
		var a0 := (float(i) / float(segments)) * TAU
		var a1 := (float(i + 1) / float(segments)) * TAU
		var r0 := _edge_point_at_angle(a0) * inner_scale
		var r1 := _edge_point_at_angle(a1) * inner_scale

		var b0 := Vector3(r0.x, y_bottom, r0.y)
		var b1 := Vector3(r1.x, y_bottom, r1.y)
		var t0 := Vector3(r0.x, y_top, r0.y)
		var t1 := Vector3(r1.x, y_top, r1.y)

		# Double-sided wall faces so both inward and outward checks are blocked cleanly
		_add_tri(st, b0, t0, t1)
		_add_tri(st, b0, t1, b1)
		_add_tri(st, b0, t1, t0)
		_add_tri(st, b0, b1, t1)

	var mesh := st.commit()
	return mesh.create_trimesh_shape()

func _build_invisible_perimeter_scene() -> PackedScene:
	var root := StaticBody3D.new()
	root.name = "InvisiblePerimeterWalls"
	root.collision_layer = 16 # Layer 5: InvisibleBoundaries
	root.collision_mask = 0

	var segments := 64
	var wall_scale := 0.975
	var wall_thickness := 1.6
	var wall_height := 16.0
	var wall_center_y := 5.5 # Spans Y = -2.5m to +13.5m

	var min_clearances := {}
	for c in CLEARINGS:
		min_clearances[c["name"]] = 999.0

	for i in range(segments):
		var a0 := (float(i) / float(segments)) * TAU
		var a1 := (float(i + 1) / float(segments)) * TAU
		var p0 := _edge_point_at_angle(a0) * wall_scale
		var p1 := _edge_point_at_angle(a1) * wall_scale

		var mid := (p0 + p1) * 0.5
		var seg_vec := p1 - p0
		var seg_len := seg_vec.length()
		var tangent := seg_vec.normalized()
		# Outward normal in XZ plane (tangent rotated -90 deg since angle increases CW from +X toward +Z)
		var outward := Vector2(tangent.y, -tangent.x).normalized()
		# Push wall center outward by half thickness so inner face sits right at wall_scale
		var center_xz := mid + outward * (wall_thickness * 0.5)

		for c in CLEARINGS:
			var cp: Vector3 = c["pos"]
			var d := mid.distance_to(Vector2(cp.x, cp.z))
			if d < min_clearances[c["name"]]:
				min_clearances[c["name"]] = d

		var box := BoxShape3D.new()
		# Overlap adjacent segments by +1.2m total to guarantee zero corner gaps
		box.size = Vector3(seg_len + 1.2, wall_height, wall_thickness)

		var col := CollisionShape3D.new()
		col.name = "PerimeterWall_%02d" % i
		col.shape = box

		# Local +X along tangent, local +Y up, local +Z inward (det = +1 right-handed)
		var basis := Basis(
			Vector3(tangent.x, 0.0, tangent.y),
			Vector3.UP,
			Vector3(-outward.x, 0.0, -outward.y)
		).orthonormalized()
		col.transform = Transform3D(basis, Vector3(center_xz.x, wall_center_y, center_xz.y))

		root.add_child(col)
		col.owner = root

	for c_name in min_clearances:
		print("Min wall clearance from %s center: %.2fm (pad radius=8.5m)" % [c_name, min_clearances[c_name]])

	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	return packed

func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a).normalized()
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_normal(n)
	st.add_vertex(c)
