extends SceneTree

## Replica EXACTA del visor del menu: SubViewportContainer + SubViewport
## (own_world_3d) + WE + luces + camara current + CharacterModel.

var frames := 0


func _init() -> void:
	# Autoloads manuales (modo -s no los registra).
	var autoloads := {
		"SettingsManager": "res://scripts/autoload/settings_manager.gd",
		"GameEvents": "res://scripts/autoload/game_events.gd",
		"SoundPlayer": "res://scripts/autoload/sound_player.gd",
		"ServerResolver": "res://scripts/autoload/server_resolver.gd",
		"NetworkManager": "res://scripts/autoload/network_manager.gd",
		"AdminManager": "res://scripts/autoload/admin_manager.gd",
		"StoreManager": "res://scripts/autoload/store_manager.gd",
		"PluginManager": "res://scripts/autoload/plugin_manager.gd",
	}
	for k in autoloads:
		var sc: GDScript = load(autoloads[k])
		if sc != null and sc.can_instantiate():
			var n: Node = sc.new()
			n.name = k
			root.add_child(n)
	var ui := Control.new()
	root.add_child(ui)
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(360, 470)
	svc.position = Vector2(460, 120)
	ui.add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.handle_input_locally = false
	vp.size = Vector2i(360, 470)
	svc.add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.10, 0.10, 0.115)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.63, 0.68)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, 32, 0)
	key.light_energy = 1.25
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-18, 148, 0)
	rim.light_energy = 0.5
	rim.light_color = Color(1.0, 0.8, 0.55)
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.32, 3.1)
	cam.fov = 38.0
	vp.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0, 0.86, 0), Vector3.UP)
	cam.current = true
	var model_root := Node3D.new()
	vp.add_child(model_root)
	var model: Node3D = load("res://scripts/gameplay/character_model.gd").new()
	model_root.add_child(model)
	var op: Dictionary = Skins.OPERATORS["op_ct_sgt"]
	model.build("op_ct_sgt", str(op.get("skin", "default")), int(op.get("team", 1)))
	var ap: AnimationPlayer = model.anim_player
	if ap != null and ap.has_animation("Idle"):
		ap.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
		ap.play("Idle")


func _process(_d: float) -> bool:
	frames += 1
	if frames == 40:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("/tmp/render/calib_ops3.png")
		print("[calib] saved")
		quit(0)
	return false
