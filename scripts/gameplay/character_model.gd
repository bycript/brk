## CharacterModel: modelo 3D del personaje (GLB low-poly riggeado de Kenney,
## CC0) con maquina de animacion mapeada al estado del jugador: idle / walk /
## sprint / jump / fall / crouch + acciones (disparar, recargar, melee, morir).
##
## Correcciones integradas:
##  - Los GLB Kenney miran hacia +Z: se aplica yaw de 180 grados.
##  - Se normaliza la altura a MODEL_HEIGHT usando el AABB de la escena.
##  - Si el GLB no esta disponible, Skins.build_character_model() primitivo
##    es el fallback visual (mismo contrato de piezas).
class_name CharacterModel
extends Node3D

const MODEL_HEIGHT := 1.75
const FACING_YAW := PI

## Estado locomocion -> nombre de animacion en el GLB.
## Dos sets: Kenney Mini Characters (male/female) y Quaternius Universal
## Animation Library (character "universal", CC0, con recarga/salto/crouch
## reales). Se elige segun el character_id del modelo.
const LOCOMOTION_ANIMS := {
        "idle": "idle",
        "walk": "walk",
        "sprint": "sprint",
        "jump": "jump",
        "fall": "fall",
        "crouch": "crouch",
}
const ACTION_ANIMS := {
        "shoot": "holding-both-shoot",
        "reload": "pick-up",
        "melee": "attack-melee-right",
        "pickup": "interact-right",
}
const LOCOMOTION_ANIMS_UNIVERSAL := {
        "idle": "Idle",
        "walk": "Walk",
        "sprint": "Jog_Fwd",
        "jump": "Jump",
        "fall": "Jump",
        "crouch": "Crouch_Idle",
}
const ACTION_ANIMS_UNIVERSAL := {
        "shoot": "Pistol_Shoot",
        "reload": "Pistol_Reload",
        "melee": "Sword_Attack",
        "pickup": "PickUp_Table",
}
const LOOPED_UNIVERSAL := ["Idle", "Walk", "Jog_Fwd", "Jump",
                "Crouch_Idle", "Crouch_Fwd", "Pistol_Idle", "Sword_Idle"]
## Mapping extendible en runtime (player agrega 'jump_start').
static var action_anims_extra := {"jump_start": "jump"}
static var action_anims_extra_universal := {"jump_start": "Jump_Start"}
const DEATH_ANIM := "die"
const DEATH_ANIM_UNIVERSAL := "Death01"
const LOOPED := ["idle", "walk", "sprint", "fall", "crouch", "holding-both-shoot"]
## Huesos de mano aceptados (Kenney "arm-right", Quaternius "hand_r").
const HAND_BONES := ["arm-right", "hand_r", "hand-right", "RightHand", "hand_R"]

static var _scene_cache := {}

var anim_player: AnimationPlayer = null
var skeleton: Skeleton3D = null
var _wrapper: Node3D = null
var _current_loco := ""
var _action_left := 0.0
var _action_name := ""
var _dead := false
## Set de animaciones activo (Kenney o Quaternius Universal).
var _universal := false
var parts := {}   # refs: vest, backpack, mats, arm_attachment...

static func _get_scene(character_id: String) -> PackedScene:
        if _scene_cache.has(character_id):
                return _scene_cache[character_id]
        var path := "res://assets/models/characters/character_%s.glb" % character_id
        var scene: PackedScene = null
        if ResourceLoader.exists(path):
                scene = load(path)
        _scene_cache[character_id] = scene
        return scene


## Construye el modelo bajo este nodo. Devuelve refs utiles para skins/loot.
func build(character_id: String, skin_id: String, team: int, backpack_id: String = "bp_none") -> Dictionary:
        _universal = character_id == "universal"
        var scene := CharacterModel._get_scene(character_id)
        if scene == null:
                parts = Skins.build_character_model(self, character_id, skin_id, team, backpack_id)
                return parts
        _wrapper = Node3D.new()
        _wrapper.name = "Wrapper"
        add_child(_wrapper)
        var inst: Node3D = scene.instantiate()
        _wrapper.add_child(inst)
        _wrapper.rotation.y = FACING_YAW

        # Normalizar altura por AABB real de la escena.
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
        var looped: Array = LOOPED_UNIVERSAL if _universal else LOOPED
        for a in anim_player.get_animation_list():
                var anim := anim_player.get_animation(a)
                if anim != null and looped.has(a):
                        anim.loop_mode = Animation.LOOP_LINEAR


## ---------------------------------------------------------------- visual
func _apply_team_visuals(inst: Node3D, skin_id: String, team: int, backpack_id: String) -> void:
        var scheme: Dictionary = Skins.CHAR_SKINS.get(skin_id, Skins.CHAR_SKINS["default"]).get(
                        "ct" if team == Utils.TEAM_CT else "t", Skins.CHAR_SKINS["default"]["ct"])
        # Tinte sutil del material base (skin por color multiplicado sobre colormap).
        for mi in _find_meshes(inst):
                var m: Material = (mi as MeshInstance3D).get_active_material(0)
                if m == null:
                        m = (mi as MeshInstance3D).mesh.surface_get_material(0)
                if m is BaseMaterial3D:
                        var bm := m as BaseMaterial3D
                        var tint: Color = scheme["body"]
                        bm.albedo_color = Color(tint.r * 0.35 + 0.65, tint.g * 0.35 + 0.65,
                                        tint.b * 0.35 + 0.65, 1.0)
                        parts["mats"].append(bm)
        # Chaleco tactico con color de equipo (identificacion CT / T).
        # Unidades en espacio del modelo (altura 0.67 ~= 1.75 m reales).
        var vest := MeshInstance3D.new()
        var vm := BoxMesh.new()
        vm.size = Vector3(0.138, 0.115, 0.054)
        vest.mesh = vm
        vest.material_override = Skins.make_mat(scheme["acc"])
        vest.position = Vector3(0, 0.46, 0.06)
        _wrapper.add_child(vest)
        parts["vest"] = vest
        # Casco rapido.
        var helm := MeshInstance3D.new()
        var hm := SphereMesh.new()
        hm.radius = 0.038
        hm.height = 0.076
        helm.mesh = hm
        helm.material_override = Skins.make_mat(scheme["acc"])
        helm.position = Vector3(0, 0.345, 0.0)
        _wrapper.add_child(helm)
        parts["helmet"] = helm
        # Mochila cosmética.
        if backpack_id != "bp_none" and Skins.BACKPACKS.has(backpack_id) and Skins.BACKPACKS[backpack_id] != null:
                var bp := MeshInstance3D.new()
                var bm := BoxMesh.new()
                bm.size = Vector3(0.107, 0.123, 0.054)
                bp.mesh = bm
                bp.material_override = Skins.make_mat(Skins.BACKPACKS[backpack_id])
                bp.position = Vector3(0, 0.44, -0.062)
                _wrapper.add_child(bp)
                parts["backpack"] = bp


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
        # Compensa la escala del wrapper para que el arma conserve su tamano real
        # y la alinea a lo largo del brazo (hueso apunta hacia abajo en reposo).
        var comp := (1.0 / maxf(_wrapper.scale.x, 0.0001)) * 0.676
        node.scale = Vector3.ONE * comp
        node.position = Vector3(0, -0.20, 0.06)
        node.rotation_degrees = Vector3(-180, 0, 0)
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
        var anims: Dictionary = LOCOMOTION_ANIMS_UNIVERSAL if _universal else LOCOMOTION_ANIMS
        var anim: String = anims.get(state, anims.get("idle", "idle"))
        if anim_player.has_animation(anim):
                anim_player.play(anim, 0.18)
        elif anim_player.has_animation("idle"):
                anim_player.play("idle", 0.18)
        elif anim_player.has_animation("Idle"):
                anim_player.play("Idle", 0.18)


## Acciones one-shot: shoot / reload / melee / pickup / jump_start.
func trigger_action(action: String) -> void:
        if anim_player == null or _dead:
                return
        var extra: Dictionary = action_anims_extra_universal if _universal else action_anims_extra
        var anim: String = (ACTION_ANIMS_UNIVERSAL if _universal else ACTION_ANIMS).get(action, extra.get(action, ""))
        if anim == "" or not anim_player.has_animation(anim):
                return
        _action_name = anim
        _action_left = maxf(anim_player.get_animation(anim).length, 0.25)
        anim_player.play(anim, 0.12)


func play_death() -> void:
        _dead = true
        var death := DEATH_ANIM_UNIVERSAL if _universal else DEATH_ANIM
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
                var idle := "Idle" if _universal else "idle"
                if anim_player.has_animation(idle):
                        anim_player.play(idle, 0.1)
