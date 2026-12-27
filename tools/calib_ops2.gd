extends SceneTree

## Dos copias: izquierda = CharacterModel.build("op_ct_sgt"), derecha = GLB
## directo calibrado. Si la izquierda falla, el bug esta en CharacterModel.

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

	# Izquierda: via CharacterModel (como el menu).
	var cm: Node3D = load("res://scripts/gameplay/character_model.gd").new()
	scene_root.add_child(cm)
	cm.position = Vector3(-1.0, 0, 0)
	cm.build("op_ct_sgt", "navy", 1)
	var ap: AnimationPlayer = cm.anim_player
	if ap != null and ap.has_animation("Idle"):
		ap.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
		ap.play("Idle")

	# Derecha: GLB directo con la formula calibrada.
	var holder := Node3D.new()
	scene_root.add_child(holder)
	holder.position = Vector3(1.0, 0.466, 0)
	holder.scale = Vector3.ONE * 0.327
	var inst: Node3D = (load("res://assets/models/characters/char_soldier_ct.glb") as PackedScene).instantiate()
	holder.add_child(inst)
	var ap2: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if ap2 != null and ap2.has_animation("Idle"):
		ap2.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
		ap2.play("Idle")

	var fm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6, 3)
	fm.mesh = pm
	scene_root.add_child(fm)
	var cam := Camera3D.new()
	scene_root.add_child(cam)
	cam.position = Vector3(0, 1.35, 3.6)
	cam.fov = 50.0
	cam.look_at(Vector3(0, 0.9, 0))
	cam.current = true


func _process(_d: float) -> bool:
	frames += 1
	if frames == 30:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("/tmp/render/calib_ops2.png")
		print("[calib] saved")
		quit(0)
	return false
