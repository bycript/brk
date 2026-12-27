extends SceneTree

## Mide la extension real del cuerpo ANIMADO (huesos del esqueleto) en Idle
## para calibrar escala/offset de los soldados riggeados.

const IDS := ["ct_soldier", "t_soldier", "mp_soldier"]


func _init() -> void:
	await process_frame
	for id in IDS:
		var model: Node3D = load("res://scripts/gameplay/character_model.gd").new()
		root.add_child(model)
		model.build(id, "default", 1)
		if model.anim_player != null:
			model.anim_player.play("Idle" if model.anim_player.has_animation("Idle") else "aim_idle")
		for i in range(30):
			await process_frame
		var skel: Skeleton3D = model.skeleton
		if skel == null:
			print(id, " SIN skeleton")
			continue
		var mn := Vector3(1e9, 1e9, 1e9)
		var mx := Vector3(-1e9, -1e9, -1e9)
		for b in skel.get_bone_count():
			var pos := (model.get_child(0).get_child(0) as Node3D).transform * skel.get_bone_global_pose(b).origin
			mn = mn.min(pos)
			mx = mx.max(pos)
		print("%s bones=%d span=%s .. %s (h=%.2f, x_center=%.2f)" % [
				id, skel.get_bone_count(), str(mn.round()), str(mx.round()),
				mx.y - mn.y, (mn.x + mx.x) * 0.5])
		model.free()
	quit(0)
