extends SceneTree

## Calibracion de orientacion de armas: renderiza cada GLB con gizmo de ejes
## (X rojo, Y verde, Z azul) visto desde +Z (la camara mira hacia -Z).
## Si el cano apunta hacia la camara-> el modelo ya mira a -Z (yaw 0).
## Si apunta a la izquierda -> mira a -X (necesita yaw -90 en Godot: -X -> -Z? no:
## girar el MODELO +90 en Y mapea -X -> +Z... ver tabla en CREDITS).

var jobs := {
	"ak47": "res://assets/models/weapons/wp/wp_ak47.glb",
	"m4a1": "res://assets/models/weapons/wp/wp_m4a1.glb",
	"p226": "res://assets/models/weapons/wp/wp_p226.glb",
	"m1911": "res://assets/models/weapons/wp/wp_m1911.glb",
	"m24": "res://assets/models/weapons/wp/wp_m24.glb",
	"awm": "res://assets/models/weapons/wp/wp_awm.glb",
	"shotgun": "res://assets/models/weapons/wp/wp_shotgun.glb",
	"knife": "res://assets/models/weapons/vm_knife.glb",
	"he": "res://assets/models/weapons/vm_hegrenade.glb",
	"flash": "res://assets/models/weapons/vm_flashbang.glb",
	"smoke": "res://assets/models/weapons/vm_smokegrenade.glb",
	"jeh3no_rifle": "res://assets/models/weapons/jeh3no/assault_rifle.glb",
	"jeh3no_pistol": "res://assets/models/weapons/jeh3no/pistol.glb",
	"jeh3no_shotgun": "res://assets/models/weapons/jeh3no/shotgun.glb",
	"jeh3no_sniper": "res://assets/models/weapons/jeh3no/sniper.glb",
}

var frames := 0


func _init() -> void:
	var scene_root := Node3D.new()
	root.add_child(scene_root)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.13, 0.13, 0.15)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.85, 0.9)
	env.ambient_light_energy = 0.85
	we.environment = env
	scene_root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 20, 0)
	sun.light_energy = 1.2
	scene_root.add_child(sun)
	var i := 0
	var per_row := 5
	for k in jobs:
		var m: Node3D = (load(jobs[k]) as PackedScene).instantiate()
		scene_root.add_child(m)
		# Normalizar a caja de 1 m, base en y=0.
		var aabb := _aabb_of(m)
		var sz := aabb.size
		var sc := 1.0 / maxf(maxf(sz.x, sz.y), maxf(sz.z, 0.001))
		m.scale = Vector3.ONE * sc
		m.position = Vector3(-2.4 + (i % per_row) * 1.2, 0.55, -1.5 + floorf(i / float(per_row)) * 1.2)
		var gm := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(0.4, 0.4)
		gm.mesh = pm
		gm.position = m.position + Vector3(0, -0.05, 0)
		scene_root.add_child(gm)
		# Gizmo: eje -Z (cannon esperado) como cono azul apuntando a -Z local.
		_add_arrow(scene_root, m.position, Color(0.3, 0.5, 1.0), Vector3(0, 0, -0.3))
		_add_arrow(scene_root, m.position, Color(1.0, 0.3, 0.3), Vector3(0.3, 0, 0))
		i += 1
	var cam := Camera3D.new()
	scene_root.add_child(cam)
	cam.position = Vector3(0, 1.6, 4.6)
	cam.look_at(Vector3(0, 0.5, -1.0))
	cam.current = true
	print("[calib] filas=", ceilf(i / float(per_row)))


func _add_arrow(parent: Node3D, pos: Vector3, color: Color, dir: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.008
	cyl.bottom_radius = 0.008
	cyl.height = dir.length()
	mi.mesh = cyl
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	parent.add_child(mi)
	mi.position = pos + dir * 0.5
	# Orientar el cilindro (Y) hacia dir.
	var up := Vector3.UP
	var axis := up.cross(dir)
	if axis.length_squared() < 0.0001:
		return
	axis = axis.normalized()
	var ang := acos(clampf(up.dot(dir.normalized()), -1.0, 1.0))
	mi.rotation = Basis(axis, ang).get_euler()


func _aabb_of(root: Node3D) -> AABB:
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
		return AABB(Vector3(-0.5, 0, -0.5), Vector3(1, 1, 1))
	return total


func _process(_d: float) -> bool:
	frames += 1
	if frames == 20:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("/tmp/render/calib_weapons.png")
		print("[calib] saved")
		quit(0)
	return false
