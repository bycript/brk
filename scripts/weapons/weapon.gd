## Arma (Node3D): logica de disparo con retroceso, dispersion acumulativa y
## caida de bala. Se usa como viewmodel (jugador local) y como arma en mano
## (peers remotos y bots, colgada del hueso de la mano). El dano lo calcula
## el peer con autoridad y lo pide al servidor via MatchManager.
##
## Visual: modelo GLB low-poly (Kenney CC0) con fallback a primitivas.
## Recarga: anima el viewmodel (inclinar + cargador), dispara la animacion
## "pick-up" del personaje en tercera persona, bloquea el disparo hasta
## terminar y sincroniza el sonido al iniciar/terminar.
extends Node3D

const BULLET_SCENE := preload("res://scenes/weapons/bullet.tscn")

@export var weapon_id := "rifle"

## Tuning del modelo GLB por arma: escalar a tamano de juego y corregir la
## orientacion (los blasters apuntan +Z; la espada y el cuchillo apuntan +Y).
const MODEL_TUNE := {
	"rifle": {"path": "res://assets/models/weapons/weapon_rifle.glb", "scale": 0.34, "yaw": 180.0, "pitch": 0.0},
	"pistol": {"path": "res://assets/models/weapons/weapon_pistol.glb", "scale": 0.32, "yaw": 180.0, "pitch": 0.0},
	"knife": {"path": "res://assets/models/weapons/weapon_knife.glb", "scale": 0.40, "yaw": 0.0, "pitch": -90.0},
}

var stats := {}
var owner_player: Node = null
var mag := 0
var reserve := 0
var cooldown := 0.0
var reloading := false
var reload_left := 0.0
var spread := 0.0
var _model_root: Node3D = null
var _base_transform := Transform3D.IDENTITY
var _base_mag_pos := Vector3.ZERO
var _reload_tween: Tween = null
var _mag_tween: Tween = null


func setup(player: Node, skin_id: String) -> void:
	owner_player = player
	stats = WeaponDB.get_stats(weapon_id)
	mag = int(stats["mag"])
	reserve = int(stats["reserve"])
	spread = float(stats["spread_base"])
	_build_visual()
	_base_transform = transform
	var mag_node := get_node_or_null("Mag")
	if mag_node != null:
		_base_mag_pos = mag_node.position
	Skins.apply_weapon_skin(self, weapon_id, skin_id)


func _build_visual() -> void:
	# Oculta las primitivas del .tscn si hay modelo GLB disponible.
	var tune: Dictionary = MODEL_TUNE.get(weapon_id, {})
	var path := str(tune.get("path", ""))
	if path != "" and ResourceLoader.exists(path):
		for c in get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).visible = false
		var packed: PackedScene = load(path)
		if packed != null:
			_model_root = Node3D.new()
			_model_root.name = "ModelGLB"
			add_child(_model_root)
			var inst: Node3D = packed.instantiate()
			_model_root.add_child(inst)
			inst.rotation_degrees = Vector3(
					float(tune.get("pitch", 0.0)), float(tune.get("yaw", 0.0)), 0.0)
			inst.scale = Vector3.ONE * float(tune.get("scale", 1.0))
			# Centrar la geometria en el origen del arma (los GLB Kenney traen
			# el origen en la punta; sin centrar el viewmodel sale de camara).
			var aabb := _merged_aabb(inst)
			inst.position = -aabb.get_center() * float(tune.get("scale", 1.0))
			_model_root.scale = Vector3.ONE * 0.62
			_apply_gunmetal()


func _merged_aabb(root: Node3D) -> AABB:
	var total := AABB(Vector3.ZERO, Vector3.ZERO)
	var first := true
	for mi in _find_meshes(root):
		var ab: AABB = mi.get_aabb()
		total = ab if first else total.merge(ab)
		first = false
	if first:
		total = AABB(Vector3(-0.2, -0.2, -0.2), Vector3(0.4, 0.4, 0.4))
	return total


func _apply_gunmetal() -> void:
	# Gris arma + acento por malla (los skins pueden recolorear luego).
	if _model_root == null:
		return
	var i := 0
	for c in _find_meshes(_model_root):
		var mi := c as MeshInstance3D
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.30, 0.30, 0.33) if i == 0 else Color(0.55, 0.55, 0.60)
		m.roughness = 0.55
		m.metallic = 0.35
		mi.material_override = m
		i += 1


func _find_meshes(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_find_meshes(c))
	return out


func tick(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	if reloading:
		reload_left -= delta
		if reload_left <= 0.0:
			reloading = false
			_finish_reload()
	if not bool(stats.get("melee", false)):
		spread = maxf(spread - float(stats["spread_recovery"]) * delta, float(stats["spread_base"]))


func try_fire() -> bool:
	if owner_player == null or stats.is_empty():
		return false
	if not owner_player.alive or reloading or cooldown > 0.0:
		return false
	cooldown = float(stats["fire_rate"])
	if bool(stats["melee"]):
		_melee_attack()
		if owner_player.has_method("play_character_action"):
			owner_player.play_character_action("melee")
		return true
	if mag <= 0:
		if owner_player.is_local:
			SoundPlayer.play_ui("denied", -10.0)
		try_reload()
		return false
	mag -= 1
	spread = minf(spread + float(stats["spread_per_shot"]), float(stats["spread_max"]))
	owner_player.apply_recoil(float(stats["recoil"]))
	if owner_player.is_local:
		SoundPlayer.play_ui("shot_" + weapon_id)
	if owner_player._is_authority():
		var origin: Vector3 = owner_player.get_eye_pos()
		var dir: Vector3 = _apply_spread(owner_player.aim_dir())
		_spawn_bullet(origin, dir, false)
		owner_player.rpc("rpc_fire_fx", origin, dir, weapon_id)
	if owner_player.has_method("play_character_action"):
		owner_player.play_character_action("shoot")
	_kick()
	return true


func try_reload() -> void:
	if reloading or bool(stats.get("melee", false)):
		return
	if mag >= int(stats["mag"]) or reserve <= 0:
		return
	if owner_player == null or not owner_player.alive:
		return
	reloading = true
	reload_left = float(stats["reload_time"])
	_start_reload_anim()


func reset_ammo() -> void:
	mag = int(stats["mag"])
	reserve = int(stats["reserve"])
	reloading = false
	cooldown = 0.0
	spread = float(stats["spread_base"])
	_kill_reload_tweens()
	transform = _base_transform
	var mag_node := get_node_or_null("Mag")
	if mag_node != null:
		mag_node.position = _base_mag_pos


func _kill_reload_tweens() -> void:
	if _reload_tween != null and _reload_tween.is_valid():
		_reload_tween.kill()
		_reload_tween = null
	if _mag_tween != null and _mag_tween.is_valid():
		_mag_tween.kill()
		_mag_tween = null


## Desactiva sombras en las mallas del viewmodel (jugador local).
func set_viewmodel_shadows(off: bool) -> void:
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if off else \
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for c in get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).cast_shadow = mode
	if _model_root != null:
		for c in _find_meshes(_model_root):
			(c as MeshInstance3D).cast_shadow = mode


## ------------------------------------------------------------------ interna
## Animacion de recarga del viewmodel: inclina el arma, baja el cargador y
## lo vuelve a insertar sincronizado con el tiempo de recarga del arma.
func _start_reload_anim() -> void:
	if owner_player != null and owner_player.is_local:
		SoundPlayer.play_ui("reload")
	if owner_player != null and owner_player.has_method("play_character_action"):
		owner_player.play_character_action("reload")
	if owner_player != null and not owner_player.is_local:
		return  # tercera persona: la animacion la lleva el personaje
	var t := maxf(float(stats["reload_time"]), 0.6)
	_kill_reload_tweens()
	_reload_tween = create_tween()
	_reload_tween.tween_property(self, "rotation_degrees:x", 26.0, t * 0.22) \
			.set_trans(Tween.TRANS_SINE)
	_reload_tween.parallel().tween_property(self, "position:y",
			_base_transform.origin.y - 0.06, t * 0.22)
	_reload_tween.tween_property(self, "rotation_degrees:x", 26.0, t * 0.48)
	_reload_tween.tween_property(self, "rotation_degrees:x", 0.0, t * 0.3) \
			.set_trans(Tween.TRANS_SINE)
	_reload_tween.parallel().tween_property(self, "position:y",
			_base_transform.origin.y, t * 0.3)
	var mag_node := get_node_or_null("Mag")
	if mag_node != null:
		var base_y := _base_mag_pos.y
		_mag_tween = create_tween()
		_mag_tween.tween_property(mag_node, "position:y", base_y - 0.16, t * 0.3)
		_mag_tween.tween_property(mag_node, "position:y", base_y, t * 0.35)


func _finish_reload() -> void:
	var need := int(stats["mag"]) - mag
	var take := mini(need, reserve)
	mag += take
	reserve -= take
	_kill_reload_tweens()
	transform = _base_transform
	var mag_node := get_node_or_null("Mag")
	if mag_node != null:
		mag_node.position = _base_mag_pos
	if owner_player != null and owner_player.is_local:
		GameEvents.local_weapon_changed.emit(weapon_id, mag, reserve)
		SoundPlayer.play_ui("ui_click", -6.0)


func _effective_spread() -> float:
	var s := spread
	if owner_player != null:
		var hs := Vector2(owner_player.velocity.x, owner_player.velocity.z).length()
		s += clampf(hs * 0.35, 0.0, 1.6)
		if not owner_player.is_on_floor():
			s += 2.0
		if owner_player.in_crouch and owner_player.is_on_floor():
			s *= 0.6
	return s


func _apply_spread(dir: Vector3) -> Vector3:
	var deg := _effective_spread()
	if deg <= 0.01:
		return dir.normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var right := dir.cross(up).normalized()
	var upv := right.cross(dir).normalized()
	var ang := deg_to_rad(randf_range(0.0, deg))
	var phi := randf() * TAU
	return (dir + right * (sin(phi) * tan(ang)) + upv * (cos(phi) * tan(ang))).normalized()


func _spawn_bullet(origin: Vector3, dir: Vector3, visual_only: bool) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var b: Node3D = BULLET_SCENE.instantiate()
	b.visual_only = visual_only
	b.velocity = dir * float(stats["bullet_speed"])
	b.drop_factor = float(stats["bullet_drop"])
	b.remaining_range = float(stats["range"])
	b.weapon_id = weapon_id
	b.damage = float(stats["damage"])
	b.shooter = owner_player
	if owner_player != null and owner_player.has_method("get_exclude_rids"):
		b.shooter_rids = owner_player.get_exclude_rids()
	scene.add_child(b)
	b.global_position = origin + dir * 0.5


func _melee_attack() -> void:
	if owner_player == null:
		return
	# Sonido + animacion de tajo (tween en viewmodel).
	if owner_player.is_local:
		SoundPlayer.play_ui("knife")
	owner_player.rpc("rpc_fire_fx", owner_player.get_eye_pos(), owner_player.aim_dir(), "knife")
	if owner_player.is_local:
		var tw := create_tween()
		tw.tween_property(self, "rotation_degrees:x", -28.0, 0.08)
		tw.tween_property(self, "rotation_degrees:x", 0.0, 0.16)
	if not owner_player._is_authority():
		return
	var space: PhysicsDirectSpaceState3D = owner_player.get_world_3d().direct_space_state
	var origin: Vector3 = owner_player.get_eye_pos()
	var to: Vector3 = origin + owner_player.aim_dir() * float(stats["range"])
	var res := Utils.world_ray(space, origin, to, owner_player.get_exclude_rids(), true)
	if not bool(res["hit"]):
		return
	var col: Object = res["collider"]
	if col is Area3D and (col as Area3D).has_meta("zone"):
		var victim: Node = (col as Area3D).get_meta("owner_player")
		if victim != null and victim != owner_player and victim.alive:
			var mm: Node = GameEvents.match_manager
			if mm != null:
				mm.request_damage(victim.net_id, str((col as Area3D).get_meta("zone")), "knife", res["pos"], owner_player.net_id)


func _kick() -> void:
	if owner_player == null or not owner_player.is_local:
		return
	var base_z := position.z
	var tw := create_tween()
	tw.tween_property(self, "position:z", base_z + 0.06, 0.03)
	tw.tween_property(self, "position:z", base_z, 0.09)
