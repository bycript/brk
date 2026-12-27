extends SceneTree

## 3 copias de ct_soldier con offsets X distintos (-0.85, 0, +0.85) a escala
## 0.327 + y 0.466: elegir el que centra el cuerpo.

var frames := 0


func _init() -> void:
	var scene_root := Node3D.new()
	root.add_child(scene_root)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.12, 0.12, 0.14)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.ambient_light_energy = 0.9
	we.environment = env
	scene_root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 25, 0)
	scene_root.add_child(sun)
	var offsets := [-0.85, 0.0, 0.85]
	for i in offsets.size():
		var holder := Node3D.new()
		scene_root.add_child(holder)
		holder.position = Vector3(offsets[i], 0.466, 0)
		holder.scale = Vector3.ONE * 0.327
		var inst: Node3D = (load("res://assets/models/characters/char_soldier_ct.glb") as PackedScene).instantiate()
		holder.add_child(inst)
		var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
		if ap != null and ap.has_animation("Idle"):
			ap.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
			ap.play("Idle")
		var fm := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(1.2, 1.2)
		fm.mesh = pm
		fm.position = Vector3(offsets[i], 0, 0)
		scene_root.add_child(fm)
	var cam := Camera3D.new()
	scene_root.add_child(cam)
	cam.position = Vector3(0, 1.35, 3.4)
	cam.fov = 50.0
	cam.look_at(Vector3(0, 0.85, 0))
	cam.current = true


func _process(_d: float) -> bool:
	frames += 1
	if frames == 30:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("/tmp/render/calib_ops.png")
		print("[calib] saved")
		quit(0)
	return false
