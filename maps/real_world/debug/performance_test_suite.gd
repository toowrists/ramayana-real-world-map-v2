extends Node3D

## Isolated performance benchmark & scene audit for RealWorld.tscn.
## Strictly inside maps/real_world/debug/ and never referenced by RealWorld.tscn.

const VIEWS := [
	{"name": "1_CampExterior", "pos": Vector3(0.0, 3.15, 11.5), "target": Vector3(0.0, 2.2, -2.0), "fov": 72.0},
	{"name": "2_HutInterior", "pos": Vector3(0.0, 3.55, 0.45), "target": Vector3(-0.1, 2.55, -4.6), "fov": 78.0},
	{"name": "3_ForestGround", "pos": Vector3(-15.0, 2.3, 21.0), "target": Vector3(-3.0, 2.0, 5.0), "fov": 68.0},
	{"name": "4_TempleFront", "pos": Vector3(24.2, 6.0, -24.2), "target": Vector3(30.22, 3.4, -36.68), "fov": 62.0},
	{"name": "5_IslandOverview", "pos": Vector3(0.0, 82.0, 108.0), "target": Vector3(0.0, 0.0, 0.0), "fov": 56.0},
]

func _ready() -> void:
	var rw := $RealWorld
	var cam := $BenchmarkCamera as Camera3D
	var vp_rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)

	# 1. Static scene audit
	var counts := {
		"mesh_instances": 0,
		"mesh_shadow_casters": 0,
		"multimesh_nodes": 0,
		"multimesh_instances": 0,
		"multimesh_shadow_casters": 0,
		"omni_lights": 0,
		"dir_lights": 0,
		"shadow_lights": 0,
		"collision_shapes": 0,
	}
	_audit_tree(rw, counts)
	print("=== REALWORLD SCENE AUDIT ===")
	for k in counts:
		print("  %s: %d" % [k, counts[k]])

	# Wait initial shader/pipeline warmup
	for _w in range(15):
		await get_tree().process_frame

	print("\n=== PER-VIEW D3D12 RENDER BENCHMARK ===")
	var total_dc := 0
	var total_prims := 0
	var total_ms := 0.0

	for v in VIEWS:
		cam.fov = v["fov"]
		cam.global_position = v["pos"]
		cam.look_at(v["target"], Vector3.UP)
		cam.make_current()

		# Warm 5 frames on this camera
		for _i in range(5):
			await get_tree().process_frame

		var samples := 20
		var sum_us := 0
		var dc := 0
		var prims := 0
		var objs := 0
		var shadow_dc := 0
		var shadow_prims := 0
		var gpu_ms_sum := 0.0

		var t0 := Time.get_ticks_usec()
		for _s in range(samples):
			await get_tree().process_frame
			gpu_ms_sum += RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
		sum_us = Time.get_ticks_usec() - t0

		dc = RenderingServer.viewport_get_render_info(vp_rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		prims = RenderingServer.viewport_get_render_info(vp_rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		objs = RenderingServer.viewport_get_render_info(vp_rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
		shadow_dc = RenderingServer.viewport_get_render_info(vp_rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		shadow_prims = RenderingServer.viewport_get_render_info(vp_rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)

		var avg_frame_ms := float(sum_us) / float(samples) / 1000.0
		var avg_gpu_ms := gpu_ms_sum / float(samples)
		var est_fps := 1000.0 / maxf(avg_frame_ms, 0.01)
		total_dc += dc
		total_prims += prims
		total_ms += avg_frame_ms

		print("  [%s] frame=%.2fms (~%.1f FPS) gpu=%.2fms | visible: dc=%d objs=%d prims=%d | shadow: dc=%d prims=%d" % [
			v["name"], avg_frame_ms, est_fps, avg_gpu_ms, dc, objs, prims, shadow_dc, shadow_prims
		])

	var vram_mb := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
	var static_mem_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	print("\n=== SUMMARY ===")
	print("  Avg across 5 views: frame=%.2fms | visible_dc=%.1f | visible_prims=%.0f" % [
		total_ms / float(VIEWS.size()),
		float(total_dc) / float(VIEWS.size()),
		float(total_prims) / float(VIEWS.size()),
	])
	print("  Memory: video_mem=%.2f MB | static_mem=%.2f MB" % [vram_mb, static_mem_mb])
	get_tree().quit(0)

func _audit_tree(node: Node, counts: Dictionary) -> void:
	if node is MeshInstance3D:
		counts["mesh_instances"] += 1
		if (node as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			counts["mesh_shadow_casters"] += 1
	elif node is MultiMeshInstance3D:
		var mm := node as MultiMeshInstance3D
		counts["multimesh_nodes"] += 1
		if mm.multimesh:
			counts["multimesh_instances"] += mm.multimesh.instance_count
		if mm.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			counts["multimesh_shadow_casters"] += 1
	elif node is OmniLight3D:
		counts["omni_lights"] += 1
		if (node as Light3D).shadow_enabled:
			counts["shadow_lights"] += 1
	elif node is DirectionalLight3D:
		counts["dir_lights"] += 1
		if (node as Light3D).shadow_enabled:
			counts["shadow_lights"] += 1
	elif node is CollisionShape3D:
		counts["collision_shapes"] += 1

	for child in node.get_children():
		_audit_tree(child, counts)
