extends Node
## Probe: eje del canion por heuristica geometrica (igual que weapon.gd).

const MODELS := {
	"m24": "res://assets/models/weapons/wp/wp_m24.glb",
	"p226": "res://assets/models/weapons/wp/wp_p226.glb",
	"shotgun": "res://assets/models/weapons/wp/wp_shotgun.glb",
	"ak47": "res://assets/models/weapons/wp/wp_ak47.glb",
	"m1911": "res://assets/models/weapons/wp/wp_m1911.glb",
	"awm": "res://assets/models/weapons/wp/wp_awm.glb",
	"knife": "res://assets/models/weapons/vm_knife.glb",
	"m4a1": "res://assets/models/weapons/wp/wp_m4a1.glb",
}

func _ready() -> void:
	await get_tree().process_frame
	for id in MODELS:
		var ps: PackedScene = load(MODELS[id])
		var inst: Node3D = ps.instantiate()
		add_child(inst)
		await get_tree().process_frame
		var aabb := _merged_aabb(inst)
		var pts := _mesh_points(inst)
		var line := "%s pts=%d aabb_pos=%s size=%s" % [id, pts.size(), str(aabb.position.snapped(Vector3(0.01,0.01,0.01))), str(aabb.size.snapped(Vector3(0.01,0.01,0.01)))]
		if pts.size() >= 50:
			var axis := 2
			if aabb.size.x > aabb.size.z:
				axis = 0
			var lo: float = aabb.position[axis]
			var span := maxf(aabb.size[axis], 0.0001)
			var bins := 6
			var thick := []
			for i in bins:
				thick.append([1e9, -1e9, 1e9, -1e9])
			var other := 0 if axis == 2 else 2
			for p in pts:
				var t: int = clampi(int((p[axis] - lo) / span * bins), 0, bins - 1)
				var b: Array = thick[t]
				b[0] = minf(float(b[0]), p.y)
				b[1] = maxf(float(b[1]), p.y)
				b[2] = minf(float(b[2]), p[other])
				b[3] = maxf(float(b[3]), p[other])
			var w0 := _bt(thick[0]) + _bt(thick[1])
			var w1 := _bt(thick[bins-1]) + _bt(thick[bins-2])
			var barrel := Vector3.ZERO
			if absf(w0 - w1) >= 0.03:
				if axis == 2:
					barrel = Vector3(0, 0, -1) if w1 > w0 else Vector3(0, 0, 1)
				else:
					barrel = Vector3(1, 0, 0) if w1 > w0 else Vector3(-1, 0, 0)
			line += " axis=%s w0=%.3f w1=%.3f barrel=%s yaw_necesario=%s" % [
				"X" if axis == 0 else "Z", w0, w1, str(barrel),
				"0" if barrel == Vector3(0,0,-1) else ("180" if barrel == Vector3(0,0,1) else ("+90" if barrel == Vector3(1,0,0) else "-90"))]
		else:
			line += " SIN_PUNTOS"
		print(line)
		inst.queue_free()
	get_tree().quit(0)

func _bt(b: Array) -> float:
	return (float(b[1]) - float(b[0])) + (float(b[3]) - float(b[2]))

func _merged_aabb(root: Node3D) -> AABB:
	var total := AABB(Vector3.ZERO, Vector3.ZERO)
	var first := true
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		var n: Node = e[0]
		var xf: Transform3D = e[1]
		if n is Node3D and n != root:
			xf = xf * (n as Node3D).transform
		if n is MeshInstance3D:
			var ab: AABB = xf * (n as MeshInstance3D).get_aabb()
			total = ab if first else total.merge(ab)
			first = false
		for c in n.get_children():
			stack.append([c, xf])
	if first:
		total = AABB(Vector3(-0.2,-0.2,-0.2), Vector3(0.4,0.4,0.4))
	return total

func _mesh_points(inst: Node3D) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var stack: Array = [[inst, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		var n: Node = e[0]
		var xf: Transform3D = e[1]
		if n is Node3D and n != inst:
			xf = xf * (n as Node3D).transform
		if n is MeshInstance3D:
			var mesh: Mesh = (n as MeshInstance3D).mesh
			if mesh != null:
				var faces := mesh.get_faces()
				for i in faces.size():
					pts.append(xf * faces[i])
		for c in n.get_children():
			stack.append([c, xf])
	return pts
