extends SceneTree

func _init() -> void:
	await process_frame
	for id in ["ct_soldier", "mp_soldier"]:
		var model: Node3D = load("res://scripts/gameplay/character_model.gd").new()
		root.add_child(model)
		model.build(id, "default", 1)
		var ap: AnimationPlayer = model.anim_player
		if ap != null:
			ap.play("Idle" if ap.has_animation("Idle") else "aim_idle")
		for i in range(25):
			await process_frame
		var mn := Vector3(1e9, 1e9, 1e9)
		var mx := Vector3(-1e9, -1e9, -1e9)
		for mi in _meshes(model):
			var ab: AABB = mi.get_transformed_aabb()
			mn = mn.min(ab.position)
			mx = mx.max(ab.position + ab.size)
		print("%s visual span %s .. %s  h=%.2f  x_c=%.2f  y_min=%.2f" % [id, str(mn.round()), str(mx.round()), mx.y - mn.y, (mn.x + mx.x) * 0.5, mn.y])
		model.free()
	quit(0)

func _meshes(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes(c))
	return out
