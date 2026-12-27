## CharacterModel: modelo 3D del personaje (GLB riggeado) con maquina de
## animacion mapeada al estado del jugador: idle / walk / sprint / jump / fall
## / crouch + acciones (disparar, recargar, melee, morir).
##
## Operadores reales (v1.4): los personajes son SOLDADOS 3D reales de los
## repos descargados por terminal:
##  - char_soldier_ct.glb / char_soldier_t.glb  (TinyStrike, ISC) con 17 anims
##  - char_soldier.glb (Magdump, MIT) con 50 anims
##  - character_male/female.glb (Kenney CC0) y character_universal.glb
##    (Quaternius CC0) se conservan como operadores adicionales.
## Cero primitivas: nunca se construyen CapsuleMesh/BoxMesh para el cuerpo,
## chaleco o mochila (la mochila cosmetica usa item-luggage.glb real).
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
	"male": "res://assets/models/characters/character_male.glb",
	"female": "res://assets/models/characters/character_female.glb",
	"universal": "res://assets/models/characters/character_universal.glb",
	"ct_soldier": "res://assets/models/characters/char_soldier_ct.glb",
	"t_soldier": "res://assets/models/characters/char_soldier_t.glb",
	"mp_soldier": "res://assets/models/characters/char_soldier.glb",
	# Operadores estilizados tipo "Fortnite" (KayKit Adventurers, CC0): rig
	# propio con 76 animaciones y handslot.r como ancla de armas.
	"kaykit_knight": "res://assets/models/characters/kaykit/kaykit_knight.glb",
	"kaykit_rogue": "res://assets/models/characters/kaykit/kaykit_rogue.glb",
	"kaykit_barbarian": "res://assets/models/characters/kaykit/kaykit_barbarian.glb",
	"kaykit_mage": "res://assets/models/characters/kaykit/kaykit_mage.glb",
}

## Familias de rig para el mapeo de animaciones / facing.
enum Rig { KENNEY, UNIVERSAL, TINY, MP, KAYKIT }

const RIG_OF := {
	"male": Rig.KENNEY, "female": Rig.KENNEY, "universal": Rig.UNIVERSAL,
	"ct_soldier": Rig.TINY, "t_soldier": Rig.TINY, "mp_soldier": Rig.MP,
	"kaykit_knight": Rig.KAYKIT, "kaykit_rogue": Rig.KAYKIT,
	"kaykit_barbarian": Rig.KAYKIT, "kaykit_mage": Rig.KAYKIT,
}

## Familias que miran a +Z en su GLB (necesitan yaw 180 para el juego).
## Verificado por probe headless (v1.6): en los 6 GLB el hueso derecho queda
## en x NEGATIVA (RightHand/arm-right/hand_r), o sea que TODOS miran a +Z.
## Antes los soldados Tiny/Magdump quedaban de espaldas (bug "no se ven de
## frente" / se mueven en direccion incorrecta).
const NEEDS_YAW := ["male", "female", "universal", "ct_soldier", "t_soldier",
	"mp_soldier", "kaykit_knight", "kaykit_rogue", "kaykit_barbarian", "kaykit_mage"]

## Estado locomocion -> nombre de animacion por familia de rig.
const LOCOMOTION := {
	Rig.KENNEY: {"idle": "idle", "walk": "walk", "sprint": "sprint",
		"jump": "jump", "fall": "fall", "crouch": "crouch"},
	Rig.UNIVERSAL: {"idle": "Idle", "walk": "Walk", "sprint": "Jog_Fwd",
		"jump": "Jump", "fall": "Jump", "crouch": "Crouch_Idle"},
	Rig.TINY: {"idle": "Idle", "walk": "Run", "sprint": "Run",
		"jump": "Jump", "fall": "Jump_Idle", "crouch": "Duck"},
	Rig.MP: {"idle": "aim_idle", "walk": "aim_walk", "sprint": "aim_sprint",
		"jump": "jump_loop", "fall": "jump_loop", "crouch": "crouch_idle"},
	Rig.KAYKIT: {"idle": "Idle", "walk": "Walking_A", "sprint": "Running_A",
		"jump": "Jump_Full_Short", "fall": "Jump_Idle", "crouch": "Idle"},
}

## Acciones one-shot por familia (el disparo/recarga del soldado Magdump son
## animaciones reales de combate; TinyStrike trae Idle_Shoot/Punch).
const ACTIONS := {
	Rig.KENNEY: {"shoot": "holding-both-shoot", "reload": "pick-up",
		"melee": "attack-melee-right", "pickup": "interact-right"},
	Rig.UNIVERSAL: {"shoot": "Pistol_Shoot", "reload": "Pistol_Reload",
		"melee": "Sword_Attack", "pickup": "PickUp_Table"},
	Rig.TINY: {"shoot": "Idle_Shoot", "reload": "", "melee": "Punch",
		"pickup": ""},
	Rig.MP: {"shoot": "shoot", "reload": "reload", "melee": "melee",
		"pickup": "pickup"},
	Rig.KAYKIT: {"shoot": "1H_Ranged_Shoot", "reload": "1H_Ranged_Reload",
		"melee": "Unarmed_Melee_Attack_Punch_A", "pickup": "PickUp"},
}

const JUMP_START := {
	Rig.KENNEY: "jump", Rig.UNIVERSAL: "Jump_Start",
	Rig.TINY: "Jump", Rig.MP: "jump_start",
}

const DEATH_ANIM := {
	Rig.KENNEY: "die", Rig.UNIVERSAL: "Death01",
	Rig.TINY: "Death", Rig.MP: "death",
}

## Animaciones en loop por familia (se marca LOOP_LINEAR al preparar).
const LOOPS := {
	Rig.KENNEY: ["idle", "walk", "sprint", "fall", "crouch", "holding-both-shoot"],
	Rig.UNIVERSAL: ["Idle", "Walk", "Jog_Fwd", "Jump", "Crouch_Idle",
		"Crouch_Fwd", "Pistol_Idle", "Sword_Idle"],
	Rig.TINY: ["Idle", "Run", "Run_Gun", "Duck", "Idle_Shoot", "Jump_Idle"],
	Rig.MP: ["aim_idle", "aim_walk", "aim_sprint", "aim_crouch_idle",
		"crouch_idle", "idle", "jump_loop", "ready_idle"],
	Rig.KAYKIT: ["Idle", "Walking_A", "Running_A", "Jump_Idle", "Unarmed_Idle",
		"1H_Ranged_Aiming", "2H_Melee_Idle", "Blocking", "Spellcasting"],
}

## Huesos de mano aceptados (Kenney "arm-right", Quaternius "hand_r",
## soldados Mixamo/"RightHand").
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
var _rig: Rig = Rig.KENNEY
var _model_id := ""
var parts := {}   # refs: backpack, mats, hand_attachment...

## Resuelve un character_id (que puede ser operador "op_*") a modelo interno.
static func resolve_model(character_id: String) -> String:
	var op: Dictionary = Skins.OPERATORS.get(character_id, {})
	if not op.is_empty():
		return str(op.get("model", "male"))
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
	_rig = RIG_OF.get(_model_id, Rig.KENNEY)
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
	_prepare_anims()

	parts = {"mats": [], "glb": inst}
	_apply_team_visuals(inst, skin_id, team, backpack_id)
	return parts


func _scene_aabb(root: Node) -> AABB:
	var total := AABB(Vector3.ZERO, Vector3.ZERO)
	var first := true
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var ab: AABB = (n as MeshInstance3D).get_aabb()
			total = ab if first else total.merge(ab)
			first = false
		for c in n.get_children():
			stack.append(c)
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
		state = "crouch"
	elif speed < 0.35:
		state = "idle"
	elif speed < 4.4:
		state = "walk"
	else:
		state = "sprint"
	if state != _current_loco:
		_play_loop(state)
		_current_loco = state
	# Ritmo de pasos acorde a la velocidad real.
	if _current_loco == "walk":
		anim_player.speed_scale = clampf(speed / 2.7, 0.8, 1.5)
	elif _current_loco == "sprint":
		anim_player.speed_scale = clampf(speed / 5.2, 0.9, 1.35)
	else:
		anim_player.speed_scale = 1.0


func _play_loop(state: String) -> void:
	var anims: Dictionary = LOCOMOTION.get(_rig, LOCOMOTION[Rig.KENNEY])
	var anim: String = str(anims.get(state, anims.get("idle", "idle")))
	if anim_player.has_animation(anim):
		anim_player.play(anim, 0.18)
	else:
		# Fallback: cualquier animacion de idle disponible.
		for cand in ["idle", "Idle", "aim_idle"]:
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
		anim = str(ACTIONS.get(_rig, ACTIONS[Rig.KENNEY]).get(action, ""))
	if anim == "" or not anim_player.has_animation(anim):
		return
	_action_name = anim
	_action_left = maxf(anim_player.get_animation(anim).length, 0.25)
	anim_player.play(anim, 0.12)


func play_death() -> void:
	_dead = true
	var death := str(DEATH_ANIM.get(_rig, "die"))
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
