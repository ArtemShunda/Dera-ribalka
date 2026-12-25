extends SceneTree
## Saves the boats drawn by BoatModels as mesh files:
## godot --headless --path . --script tools/bake_boats.gd

func _initialize() -> void:
	for boat: String in ["cutter", "skiff", "skiff_oar", "skiff_engine", "crabber", "smack", "tug", "trawler"]:
		var mesh: ArrayMesh = BoatModels.new().call(boat)
		mesh.resource_name = boat
		var path := "res://assets/boat/%s.res" % boat
		var error := ResourceSaver.save(mesh, path)
		print("%s: %d triangles%s" % [path, mesh.get_faces().size() / 3, "" if error == OK else ", NOT SAVED"])
	quit()
