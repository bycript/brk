extends SceneTree

func _init() -> void:
	await process_frame
	for id in ["ct_soldier", "t_soldier", "mp_soldier", "male", "female", "universal"]:
		var model: Node3D = load("res://scripts/gameplay/character_model.gd").new()
		root.add_child(model)
		model.build(id, "default", 1)
		var inst: Node3D = model._wrapper.get_child(0)
		var aabb: AABB = model._scene_aabb(inst)
		print("%-10s aabb P=%s S=%s -> scale=%.3f y_shift=%.3f" % [id, str(aabb.position.round()), str(aabb.size.round()), 1.75 / maxf(aabb.size.y, 0.01), -aabb.position.y * (1.75 / maxf(aabb.size.y, 0.01))])
		model.free()
	quit(0)
