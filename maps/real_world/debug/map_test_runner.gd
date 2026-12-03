extends Node3D

## Isolated debug runner camera selector for MapTestRunner.tscn.
## Usage: -- --cam=<CameraNodeName> (e.g. --cam=TempleFrontCamera)

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--cam="):
			var cam_name := arg.substr(6)
			var cam := get_node_or_null(cam_name) as Camera3D
			if cam:
				cam.make_current()
				break
