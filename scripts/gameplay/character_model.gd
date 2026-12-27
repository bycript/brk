## CharacterModel: modelo 3D del personaje (GLB riggeado) con maquina de
## animacion mapeada al estado del jugador: idle / walk / sprint / jump / fall
## / crouch + acciones (disparar, recargar, melee, morir).
##
## Operadores reales (v1.7): SOLO humanos 3D riggeados con animaciones.
##  - char_soldier_ct.glb / char_soldier_t.glb  (TinyStrike, ISC) con 17 anims
##  - char_soldier.glb (Magdump, MIT) con 50 anims (crouch_walk reales)
##  - char_soldier_tac.glb (Magdump, MIT): soldado tactico con 17 texturas
##    militares PBR; animaciones retargeteadas del soldado Magdump en runtime.
##  - KayKit Adventurers (CC0): humanoides low-poly tipo "Fortnite" (76 anims).
## Los maniquies cuadrados Kenney/Quaternius (character_male/female/universal)
## fueron ELIMINADOS por pedido del usuario. Cero primitivas: nunca se
## construyen CapsuleMesh/BoxMesh para el cuerpo (el fallback de Skins monta
## el GLB del soldado real).
##
## Correcciones integradas:
##  - El facing se ajusta por familia de rig (Kenney mira +Z: yaw 180).
##  - Se normaliza la altura a MODEL_HEIGHT usando el AABB de la escena.
##  - Si el GLB no estuviera disponible, se cae al fallback de Skins.
class_name CharacterModel
extends Node3D

const MODEL_HEIGHT := 1.75

## Id de modelo interno -> ruta GLB (todos reales, ninguno primitivo).
const MODEL_PATHS := {
	"ct_soldier": "res://assets/models/characters/char_soldier_ct.glb",
	"t_soldier": "res://assets/models/characters/char_soldier_t.glb",
	"mp_soldier": "res://assets/models/characters/char_soldier.glb",
	# Soldado tactico real (Magdump, MIT): rig Mixamo de 88 huesos con
	# texturas militares PBR. No trae animaciones embebidas: el runtime
	# le RETARGETEA las del soldado Magdump (mismo esqueleto base Mixamo).
	"tac_soldier": "res://assets/models/characters/char_soldier_tac.glb",
	# Operadores estilizados tipo "Fortnite" (KayKit Adventurers, CC0): rig
	# propio con 76 animaciones y handslot.r como ancla de armas.
	"kaykit_knight": "res://assets/models/characters/kaykit/kaykit_knight.glb",
	"kaykit_rogue": "res://assets/models/characters/kaykit/kaykit_rogue.glb",
	"kaykit_barbarian": "res://assets/models/characters/kaykit/kaykit_barbarian.glb",
	"kaykit_mage": "res://assets/models/characters/kaykit/kaykit_mage.glb",
}

## Familias de rig para el mapeo de animaciones / facing. KENNEY y UNIVERSAL
## fueron retirados en v1.7 (maniquies cuadrados, pedido del usuario).
enum Rig { MP, TINY, KAYKIT }

const RIG_OF := {
	"ct_soldier": Rig.TINY, "t_soldier": Rig.TINY, "mp_soldier": Rig.MP,
	"tac_soldier": Rig.MP,
	"kaykit_knight": Rig.KAYKIT, "kaykit_rogue": Rig.KAYKIT,
	"kaykit_barbarian": Rig.KAYKIT, "kaykit_mage": Rig.KAYKIT,
}

## Familias que miran a +Z en su GLB (necesitan yaw 180 para el juego).
## Verificado por probe headless (v1.6): en los 6 GLB el hueso derecho queda
## en x NEGATIVA (RightHand/arm-right/hand_r), o sea que TODOS miran a +Z.
const NEEDS_YAW := ["ct_soldier", "t_soldier", "mp_soldier", "tac_soldier",
	"kaykit_knight", "kaykit_rogue", "kaykit_barbarian", "kaykit_mage"]

## Estado locomocion -> nombre de animacion por familia de rig.
## "crouch" (agachado quieto) y "crouch_walk" (agachado avanzando) por rig:
## el soldado Magdump trae caminatas agachadas reales (crouch_walk /
## aim_crouch_walk); TinyStrike solo Duck; KayKit no tiene crouch (fallback).
const LOCOMOTION := {
	Rig.TINY: {"idle": "Idle", "walk": "Run", "sprint": "Run",
		"jump": "Jump", "fall": "Jump_Idle", "crouch": "Duck",
		"crouch_walk": "Duck"},
	Rig.MP: {"idle": "aim_idle", "walk": "aim_walk", "sprint": "aim_sprint",
		"jump": "jump_loop", "fall": "jump_loop", "crouch": "aim_crouch_idle",
		"crouch_walk": "aim_crouch_walk"},
	Rig.KAYKIT: {"idle": "Idle", "walk": "Walking_A", "sprint": "Running_A",
		"jump": "Jump_Full_Short", "fall": "Jump_Idle", "crouch": "Idle",
		"crouch_walk": "Walking_A"},
}

## Acciones one-shot por familia (el disparo/recarga del soldado Magdump son
## animaciones reales de combate; TinyStrike trae Idle_Shoot/Punch).
const ACTIONS := {
	Rig.TINY: {"shoot": "Idle_Shoot", "reload": "", "melee": "Punch",
		"pickup": ""},
	Rig.MP: {"shoot": "shoot", "reload": "reload", "melee": "melee",
		"pickup": "pickup"},
	Rig.KAYKIT: {"shoot": "1H_Ranged_Shoot", "reload": "1H_Ranged_Reload",
		"melee": "Unarmed_Melee_Attack_Punch_A", "pickup": "PickUp"},
}

const JUMP_START := {
	Rig.TINY: "Jump", Rig.MP: "jump_start", Rig.KAYKIT: "Jump_Start",
}

const DEATH_ANIM := {
	Rig.TINY: "Death", Rig.MP: "death", Rig.KAYKIT: "Death_A",
}

## Animaciones en loop por familia (se marca LOOP_LINEAR al preparar).
const LOOPS := {
	Rig.TINY: ["Idle", "Run", "Run_Gun", "Duck", "Idle_Shoot", "Jump_Idle"],
	Rig.MP: ["aim_idle", "aim_walk", "aim_sprint", "aim_crouch_idle",
		"aim_crouch_walk", "crouch_idle", "crouch_walk", "idle",
		"jump_loop", "ready_idle"],
	Rig.KAYKIT: ["Idle", "Walking_A", "Running_A", "Jump_Idle", "Unarmed_Idle",
		"1H_Ranged_Aiming", "2H_Melee_Idle", "Blocking", "Spellcasting"],
}

## Huesos de mano aceptados (KayKit "hand.r"/"handslot.r", soldados
## Mixamo/"RightHand").
## El orden importa: para KayKit matchea "hand.r" (mano real) ANTES de
## "handslot.r": la direccion wrist->hand (dedos) en cada frame da el porte
## natural del arma (abajo en reposo, al frente al apuntar).
const HAND_BONES := ["arm-right", "hand_r", "hand-right", "RightHand", "hand_R",
	"hand.R", "mixamorig_RightHand", "LowerArm.R", "hand.r", "handslot.r"]

const BACKPACK_GLB := "res://assets/models/props/item-luggage.glb"

static var _scene_cache := {}

var anim_player: AnimationPlayer = null
var skeleton: Skeleton3D = null
var _wrapper: Node3D = null
var _current_loco := ""
var _action_left := 0.0
var _action_name := ""
var _dead := false
## Familia de rig activa (mapeo de anims).
var _rig: Rig = Rig.MP
var _model_id := ""
var parts := {}   # refs: backpack, mats, hand_attachment...

## Resuelve un character_id (que puede ser operador "op_*") a modelo interno.
static func resolve_model(character_id: String) -> String:
	var op: Dictionary = Skins.OPERATORS.get(character_id, {})
	if not op.is_empty():
		return str(op.get("model", "mp_soldier"))
	return character_id


static func _get_scene(model_id: String) -> PackedScene:
	if _scene_cache.has(model_id):
		return _scene_cache[model_id]
	var path := str(MODEL_PATHS.get(model_id, ""))
	var scene: PackedScene = null
	if path != "" and ResourceLoader.exists(path):
		scene = load(path)
	_scene_cache[model_id] = scene
	return scene


## Construye el modelo bajo este nodo. Devuelve refs utiles para skins/loot.
func build(character_id: String, skin_id: String, team: int, backpack_id: String = "bp_none") -> Dictionary:
	_model_id = resolve_model(character_id)
	_rig = RIG_OF.get(_model_id, Rig.MP)
	# El skin del operador manda (si el id es un operador con skin propio).
	var op: Dictionary = Skins.OPERATORS.get(character_id, {})
	if not op.is_empty() and str(op.get("skin", "")) != "":
		skin_id = str(op["skin"])
	var scene := CharacterModel._get_scene(_model_id)
	if scene == null:
		parts = Skins.build_character_model(self, character_id, skin_id, team, backpack_id)
		return parts
	_wrapper = Node3D.new()
	_wrapper.name = "Wrapper"
	add_child(_wrapper)
	var inst: Node3D = scene.instantiate()
	_wrapper.add_child(inst)
	_wrapper.rotation.y = PI if NEEDS_YAW.has(_model_id) else 0.0

	# Normalizar altura por AABB real de la escena (incluye la escala de las
	# bind matrices del skin) y apoyar los pies en y=0. El eje X/Z del rig
	# animado ya centra el cuerpo: no se desplaza horizontalmente.
	var aabb := _scene_aabb(inst)
	var h := maxf(aabb.size.y, 0.01)
	var s := MODEL_HEIGHT / h
	_wrapper.scale = Vector3.ONE * s
	inst.position = Vector3(0, -aabb.position.y * s, 0)

	skeleton = inst.find_child("Skeleton3D", true, false) as Skeleton3D
	anim_player = inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	# tac_soldier: modelo riggeado real SIN animaciones embebidas. Se le
	# retargetea en runtime la libreria del soldado Magdump (mismo esqueleto
	# base Mixamo; tracks renombrados por prefijo de hueso).
	if _model_id == "tac_soldier":
		anim_player = _build_retarget_anims(inst, skeleton)
	_prepare_anims()

	parts = {"mats": [], "glb": inst}
	_apply_team_visuals(inst, skin_id, team, backpack_id)
	return parts


func _scene_aabb(root: Node) -> AABB:
	# AABB de todas las mallas EXPRESADO en el espacio de root: los GLB de
	# Sketchfab/Magdump traen escalas diminutas horneadas en los nodos
	# (char_soldier_tac: mallas de ~500.000 u con scale 5e-7 en el nodo).
	# Medir get_aabb() crudo sin acumular transforms daba una escala de
	# normalizacion absurda (personaje invisible). Igual que weapon.gd.
	# Modelos SKINNED (Sketchfab/Magdump): el AABB del mesh bind es inutil
	# (char_soldier_tac guarda mallas de ~500.000 u; el visual real lo ponen
	# los HUESOS, en este caso 1.86 m con scale 0.914 horneado). Si hay
	# esqueleto, medir el envelope de los huesos; si no, meshes acumulados.
	var skel := root.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel != null and skel.get_bone_count() > 0:
		var skel_xf := Transform3D.IDENTITY
		var chain: Array = []
		var n2: Node = skel
		while n2 != null and n2 != root:
			chain.append(n2)
			n2 = n2.get_parent()
		for i2 in range(chain.size() - 1, -1, -1):
			if chain[i2] is Node3D:
				skel_xf = skel_xf * (chain[i2] as Node3D).transform
		var mn := Vector3(1e9, 1e9, 1e9)
		var mx := Vector3(-1e9, -1e9, -1e9)
		for bi in skel.get_bone_count():
			var bp: Vector3 = (skel_xf * skel.get_bone_global_pose(bi)).origin
			mn = mn.min(bp)
			mx = mx.max(bp)
		return AABB(mn, mx - mn)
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
		total = AABB(Vector3.ZERO, Vector3(1, MODEL_HEIGHT, 1))
	return total


func _prepare_anims() -> void:
	if anim_player == null:
		return
	var looped: Array = LOOPS.get(_rig, [])
	for a in anim_player.get_animation_list():
		var anim := anim_player.get_animation(a)
		if anim != null and looped.has(a):
			anim.loop_mode = Animation.LOOP_LINEAR


## Genera (una sola vez, cacheado) la AnimationLibrary del soldado Magdump
## renombrando cada track "Skeleton3D:mixamorig_X" al nombre equivalente del
## esqueleto del soldado tactico (mixamorig_X_0NN: mismo esqueleto Mixamo con
## sufijos de export). Verificado por probe headless: 126 tracks mapeados,
## poses coherentes (mano/cabeza a < 0.15 m normalizado del original).
const RETARGET_SRC := "res://assets/models/characters/char_soldier.glb"
const RETARGET_MAP := {"aim_idle": true, "aim_walk": true, "aim_run": true,
	"aim_sprint": true, "aim_crouch_idle": true, "aim_crouch_walk": true,
	"crouch_idle": true, "crouch_walk": true, "idle": true, "walk": true,
	"run": true, "sprint": true, "jump": true, "jump_start": true,
	"jump_loop": true, "jump_land": true, "ready_idle": true,
	"shoot": true, "reload": true, "melee": true, "death": true,
	"pickup": true, "throw": true, "hit": true, "downed": true,
	"ready_crouch_idle": true, "ready_crouch_walk": true}
static var _retarget_lib: AnimationLibrary = null


func _build_retarget_anims(inst: Node3D, skel: Skeleton3D) -> AnimationPlayer:
	if _retarget_lib != null:
		return _mount_retarget(inst, skel)
	if not ResourceLoader.exists(RETARGET_SRC) or skel == null:
		return null
	var src_scene: Node3D = (load(RETARGET_SRC) as PackedScene).instantiate()
	add_child(src_scene)
	var src_ap := src_scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var src_skel := src_scene.find_child("Skeleton3D", true, false) as Skeleton3D
	if src_ap == null or src_skel == null:
		src_scene.queue_free()
		return null
	# Mapa: nombre limpio (sin sufijo _0NN) -> indice de hueso en tac.
	var clean_map := {}
	for i in skel.get_bone_count():
		var bn := skel.get_bone_name(i)
		var clean := bn
		var us := bn.rfind("_0")
		if us > 0 and us > bn.length() - 6:
			clean = bn.substr(0, us)
		if not clean_map.has(clean):
			clean_map[clean] = i
	var lib := AnimationLibrary.new()
	for anim_name in src_ap.get_animation_list():
		if not RETARGET_MAP.has(anim_name):
			continue
		var src_anim: Animation = src_ap.get_animation(anim_name)
		var dst := Animation.new()
		dst.length = src_anim.length
		dst.loop_mode = Animation.LOOP_LINEAR if LOOPS.get(Rig.MP, []).has(anim_name) else Animation.LOOP_NONE
		for ti in src_anim.get_track_count():
			var tp := str(src_anim.track_get_path(ti))
			var ci := tp.find(":")
			if ci < 0:
				continue
			var bone_part := tp.substr(ci + 1)
			if not clean_map.has(bone_part):
				continue
			var typ := src_anim.track_get_type(ti)
			if typ != Animation.TYPE_POSITION_3D and typ != Animation.TYPE_ROTATION_3D \
					and typ != Animation.TYPE_SCALE_3D:
				continue
			var ni := dst.add_track(typ)
			dst.track_set_path(ni, NodePath(str(skel.name) + ":" + skel.get_bone_name(clean_map[bone_part])))
			for ki in src_anim.track_get_key_count(ti):
				var kt := src_anim.track_get_key_time(ti, ki)
				match typ:
					Animation.TYPE_POSITION_3D:
						dst.position_track_insert_key(ni, kt, src_anim.position_track_interpolate(ti, ki))
					Animation.TYPE_ROTATION_3D:
						dst.rotation_track_insert_key(ni, kt, src_anim.rotation_track_interpolate(ti, ki))
					Animation.TYPE_SCALE_3D:
						dst.scale_track_insert_key(ni, kt, src_anim.scale_track_interpolate(ti, ki))
		lib.add_animation(anim_name, dst)
	src_scene.queue_free()
	_retarget_lib = lib
	return _mount_retarget(inst, skel)


func _mount_retarget(inst: Node3D, skel: Skeleton3D) -> AnimationPlayer:
	var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		ap = AnimationPlayer.new()
		ap.name = "AnimationPlayer"
		inst.add_child(ap)
	var owned: AnimationLibrary = null
	if ap.has_animation_library(""):
		owned = ap.get_animation_library("")
	else:
		owned = AnimationLibrary.new()
		ap.add_animation_library("", owned)
	for anim_name in _retarget_lib.get_animation_list():
		if not ap.has_animation(anim_name):
			owned.add_animation(anim_name, _retarget_lib.get_animation(anim_name))
	return ap


## ---------------------------------------------------------------- visual
## Tinte de uniforme por equipo/skin sobre los materiales del GLB. Los
## soldados realistas ya traen su propio equipo: SOLO se ajusta el albedo
## (mismo material PBR, distinta tonalidad de uniforme por skin).
func _apply_team_visuals(inst: Node3D, skin_id: String, team: int, backpack_id: String) -> void:
	var scheme: Dictionary = Skins.CHAR_SKINS.get(skin_id, Skins.CHAR_SKINS["default"]).get(
			"ct" if team == Utils.TEAM_CT else "t", Skins.CHAR_SKINS["default"]["ct"])
	for mi in _find_meshes(inst):
		var m: Material = (mi as MeshInstance3D).get_active_material(0)
		if m == null:
			m = (mi as MeshInstance3D).mesh.surface_get_material(0)
		if m is BaseMaterial3D:
			var bm := m as BaseMaterial3D
			var tint: Color = scheme["body"]
			bm.albedo_color = Color(tint.r * 0.75 + 0.25, tint.g * 0.75 + 0.25,
					tint.b * 0.75 + 0.25, 1.0)
			parts["mats"].append(bm)
	# Mochila cosmetica: modelo real (luggage GLB), sin primitivas.
	if backpack_id != "bp_none" and Skins.BACKPACKS.has(backpack_id) and Skins.BACKPACKS[backpack_id] != null:
		if ResourceLoader.exists(BACKPACK_GLB):
			var bp_root: Node3D = (load(BACKPACK_GLB) as PackedScene).instantiate()
			bp_root.scale = Vector3.ONE * 0.55
			bp_root.position = Vector3(0, 0.78, -0.16)
			bp_root.rotation_degrees = Vector3(0, 180, 0)
			_wrapper.add_child(bp_root)
			parts["backpack"] = bp_root
			var tint: Color = Skins.BACKPACKS[backpack_id]
			for mi in _find_meshes(bp_root):
				var m: Material = (mi as MeshInstance3D).get_active_material(0)
				if m is BaseMaterial3D:
					(m as BaseMaterial3D).albedo_color = tint


func _find_meshes(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_find_meshes(c))
	return out


## Adjunta un arma a la mano derecha si hay esqueleto; null si no se pudo.
func attach_to_right_hand(node: Node3D) -> bool:
	if skeleton == null:
		return false
	var bone := -1
	for cand in HAND_BONES:
		bone = skeleton.find_bone(cand)
		if bone >= 0:
			break
	if bone < 0:
		return false
	var att := BoneAttachment3D.new()
	att.name = "HandAttachment"
	att.bone_name = skeleton.get_bone_name(bone)
	skeleton.add_child(att)
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	att.add_child(node)
	# Orientacion/posicion del arma calculada en runtime (v1.6): cada familia
	# de rig conviene ejes distintos (Kenney apunta el hueso al hombro,
	# Mixamo por los dedos, TinyStrike por el antebrazo). Se calcula la
	# direccion "dedos" con la diferencia de posiciones hueso-hijo vs
	# hueso-padre y se arma una base ortonormal: cañon (-Z del arma) alineado
	# con los dedos, tope del arma hacia arriba en el mundo.
	var bone_pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var bone_parent := skeleton.get_bone_parent(bone)
	var fingers := Vector3(0, 1, 0)
	if bone_parent >= 0:
		var parent_pose := skeleton.get_bone_global_pose(bone_parent)
		var d: Vector3 = bone_pose.origin - parent_pose.origin
		if d.length() > 0.0001:
			fingers = d.normalized()
	var skel_scale: float = maxf(absf(skeleton.global_transform.basis.get_scale().x), 0.0001)
	var grip_world: Transform3D = (skeleton.global_transform * bone_pose)
	# KayKit: handslot.r ya trae la pose de arma del autor: identidad y ya.
	if str(skeleton.get_bone_name(bone)).to_lower().contains("handslot"):
		var s2 := 0.62 / skel_scale
		node.transform = Transform3D(Basis(Vector3(s2, 0, 0), Vector3(0, s2, 0),
				Vector3(0, 0, s2)), Vector3.ZERO)
		parts["hand_attachment"] = att
		return true
	var fwd_world: Vector3 = (grip_world.basis * fingers).normalized()
	# Base RIGHT-HANDED: z del arma = -fwd (el cañon sale por -Z), y = arriba.
	# x = fwd x UP (si fuera UP x fwd el determinante da -1: arma espejada).
	var right_world: Vector3 = fwd_world.cross(Vector3.UP).normalized()
	var up_world: Vector3 = right_world.cross(fwd_world).normalized()
	var target_rot := Basis(right_world, up_world, -fwd_world)
	# Empunadura: palma + 6 cm a lo largo de los dedos.
	var target_pos := grip_world.origin + fwd_world * 0.06
	# Local del attachment = pose del hueso (con la escala heredada del rig):
	# rotacion sin escala (ortonormalizada) y escala que cancela la heredada
	# para que el arma mida lo mismo en cualquier rig (mp_soldier es Mixamo
	# en cm, ~100x mas grande que el wrapper).
	var inv_rot: Basis = grip_world.basis.orthonormalized().inverse()
	var local_rot: Basis = inv_rot * target_rot
	var s := 0.62 / skel_scale
	var local_pos: Vector3 = grip_world.affine_inverse() * target_pos
	node.transform = Transform3D(Basis(local_rot.x.normalized() * s,
			local_rot.y.normalized() * s, local_rot.z.normalized() * s), local_pos)
	parts["hand_attachment"] = att
	return true


## ---------------------------------------------------------------- animacion
## Llamar cada frame. Mantener acciones hasta que expiran; si no, locomocion.
## La velocidad de la animacion va ACOPLADA a la velocidad real de
## desplazamiento (velocity.length()) en TODOS los estados con movimiento
## (walk / sprint / crouch_walk): asi los pies no patinan sobre el suelo.
func update_animation(delta: float, speed: float, on_floor: bool, crouched: bool) -> void:
	if anim_player == null or _dead:
		return
	if _action_left > 0.0:
		_action_left -= delta
		return
	var state := "idle"
	if not on_floor:
		state = "fall"
	elif crouched:
		state = "crouch_walk" if speed > 0.5 else "crouch"
	elif speed < 0.35:
		state = "idle"
	elif speed < 4.4:
		state = "walk"
	else:
		state = "sprint"
	if state != _current_loco:
		_play_loop(state)
		_current_loco = state
	# Ritmo de pasos acorde a la velocidad real (anti foot-sliding).
	match _current_loco:
		"walk":
			anim_player.speed_scale = clampf(speed / 2.7, 0.8, 1.5)
		"sprint":
			anim_player.speed_scale = clampf(speed / 5.2, 0.9, 1.35)
		"crouch_walk":
			anim_player.speed_scale = clampf(speed / 1.5, 0.8, 1.4)
		_:
			anim_player.speed_scale = 1.0


func _play_loop(state: String) -> void:
	var anims: Dictionary = LOCOMOTION.get(_rig, LOCOMOTION[Rig.MP])
	var anim: String = str(anims.get(state, anims.get("idle", "idle")))
	if anim_player.has_animation(anim):
		anim_player.play(anim, 0.18)
	else:
		# Fallbacks por estado (rigs sin animacion exacta, ej. KayKit crouch).
		var fallbacks: Array = ["idle", "Idle", "aim_idle", "crouch"]
		if state.begins_with("crouch"):
			fallbacks = ["crouch", "Duck", "aim_crouch_idle", "idle", "Idle", "aim_idle"]
		for cand in fallbacks:
			if anim_player.has_animation(cand):
				anim_player.play(cand, 0.18)
				return


## Acciones one-shot: shoot / reload / melee / pickup / jump_start.
func trigger_action(action: String) -> void:
	if anim_player == null or _dead:
		return
	var anim: String = ""
	if action == "jump_start":
		anim = str(JUMP_START.get(_rig, ""))
	else:
		anim = str(ACTIONS.get(_rig, ACTIONS[Rig.MP]).get(action, ""))
	if anim == "" or not anim_player.has_animation(anim):
		return
	_action_name = anim
	_action_left = maxf(anim_player.get_animation(anim).length, 0.25)
	anim_player.play(anim, 0.12)


func play_death() -> void:
	_dead = true
	var death := str(DEATH_ANIM.get(_rig, "death"))
	if anim_player != null and anim_player.has_animation(death):
		anim_player.play(death, 0.15)


## Resetea el estado de animacion tras un respawn: si el personaje murio,
## quedaba congelado en la pose de muerte para siempre (bug "nazco bugueado").
func reset_animation() -> void:
	_dead = false
	_action_left = 0.0
	_action_name = ""
	_current_loco = ""
	if anim_player != null:
		anim_player.speed_scale = 1.0
		var idle := str(LOCOMOTION.get(_rig, {}).get("idle", "idle"))
		if anim_player.has_animation(idle):
			anim_player.play(idle, 0.1)
