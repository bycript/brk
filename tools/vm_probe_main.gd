extends Node
## Probe final del viewmodel: cadena real (ViewModelArms + weapon.gd) y
## producto punto del canion contra -Z de camara (debe ser > 0.9).

const WEAPON_SCRIPT := preload("res://scripts/weapons/weapon.gd")
const ARMS := preload("res://scripts/weapons/viewmodel_arms.gd")

func _ready() -> void:
	await get_tree().process_frame
	var arms: Node3D = ARMS.new()
	add_child(arms)
	await get_tree().process_frame
	await get_tree().process_frame
	for wid in ["rifle", "pistol", "sniper", "shotgun", "knife"]:
		var w: Node3D = WEAPON_SCRIPT.new()
		w.weapon_id = wid
		add_child(w)
		w.stats = WeaponDB.get_stats(wid)
		w._build_visual()
		await get_tree().process_frame
		# emular _do_attach_model con la calibracion nueva
		var slot: Node3D = arms.gun_slot()
		var tune: Dictionary = w.MODEL_TUNE.get(wid, {})
		var holder := Node3D.new()
		slot.add_child(holder)
		holder.position = tune.get("hand_pos", Vector3.ZERO)
		holder.rotation_degrees = tune.get("hand_rot", Vector3.ZERO)
		var mr: Node3D = w._model_root
		if w.get_parent() == self and mr != null:
			w.remove_child(mr)
			holder.add_child(mr)
		await get_tree().process_frame
		await get_tree().process_frame
		# direccion del canion en el espacio de la "camara" (self)
		var tip: Node3D = w._muzzle_tip
		var fwd := Vector3.ZERO
		if tip != null:
			var dir: Vector3 = (tip as Node3D).global_position - w.global_position
			fwd = (self.global_transform.basis.inverse() * dir).normalized()
		var dotv := fwd.dot(Vector3(0, 0, -1))
		# grip: posicion de la malla respecto a la mano (que no flote)
		var aabb := AABB()
		if mr != null:
			aabb = w._merged_aabb(mr)
		print("VM %s dot=%.3f fwd=%s grip_offset=%s tip=%s" % [wid, dotv, str(fwd.snapped(Vector3(0.01, 0.01, 0.01))),
				str((mr.global_position - slot.global_position).snapped(Vector3(0.01, 0.01, 0.01))) if mr != null else "-",
				tip != null])
		w.queue_free()
	get_tree().quit(0)
