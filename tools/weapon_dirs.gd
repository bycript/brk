extends SceneTree

## Calcula la direccion del cano (nodo Muzzle*) de cada arma respecto al
## centro de su AABB, para fijar el yaw correcto en MODEL_TUNE.

const JOBS := {
	"wp_ak47": "res://assets/models/weapons/wp/wp_ak47.glb",
	"wp_m4a1": "res://assets/models/weapons/wp/wp_m4a1.glb",
	"wp_p226": "res://assets/models/weapons/wp/wp_p226.glb",
	"wp_m1911": "res://assets/models/weapons/wp/wp_m1911.glb",
	"wp_m24": "res://assets/models/weapons/wp/wp_m24.glb",
	"wp_awm": "res://assets/models/weapons/wp/wp_awm.glb",
	"wp_shotgun": "res://assets/models/weapons/wp/wp_shotgun.glb",
	"vm_knife": "res://assets/models/weapons/vm_knife.glb",
	"vm_he": "res://assets/models/weapons/vm_hegrenade.glb",
	"vm_flash": "res://assets/models/weapons/vm_flashbang.glb",
	"vm_smoke": "res://assets/models/weapons/vm_smokegrenade.glb",
	"jeh3no_rifle": "res://assets/models/weapons/jeh3no/assault_rifle.glb",
	"jeh3no_pistol": "res://assets/models/weapons/jeh3no/pistol.glb",
	"jeh3no_shotgun": "res://assets/models/weapons/jeh3no/shotgun.glb",
	"jeh3no_sniper": "res://assets/models/weapons/jeh3no/sniper.glb",
}


func _aabb_and_muzzle(root: Node3D) -> Dictionary:
	var total := AABB(Vector3.ZERO, Vector3.ZERO)
	var first := true
	var muzzle_pos := Vector3.INF
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		var n: Node = e[0]
		var xf: Transform3D = e[1]
		if n is Node3D and n != root:
			xf = xf * (n as Node3D).transform
		var lname := str(n.name).to_lower()
		if lname.begins_with("muzzle") and muzzle_pos == Vector3.INF:
			muzzle_pos = xf.origin
		if lname.begins_with("spare"):
			continue
		if n is MeshInstance3D:
			var ab: AABB = xf * (n as MeshInstance3D).get_aabb()
			total = ab if first else total.merge(ab)
			first = false
		for c in n.get_children():
			stack.append([c, xf])
	return {"aabb": total, "muzzle": muzzle_pos}


func _init() -> void:
	for k in JOBS:
		var m: Node3D = (load(JOBS[k]) as PackedScene).instantiate()
		root.add_child(m)
		var r := _aabb_and_muzzle(m)
		var aabb: AABB = r["aabb"]
		var mz: Vector3 = r["muzzle"]
		var line := "%-14s size=%s" % [k, str(aabb.size.round())]
		if mz != Vector3.INF:
			var dir := mz - aabb.get_center()
			var yaw := rad_to_deg(atan2(dir.x, -dir.z))
			line += " muzzle@%s dir=%s yaw_corregir=%.1f" % [str(mz.round()), str(dir.round()), yaw]
		else:
			line += " SIN muzzle"
		print(line)
	quit(0)
