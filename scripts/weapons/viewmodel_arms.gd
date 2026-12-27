## Viewmodel de brazos FPS realistas (estilo CS:GO) para el jugador local.
## Usa el rig `fps_arms.glb` (MIT, GDQuest "godot-4-FPS-arms"): brazos con
## guantes tácticos skinned, animaciones Fire / ReloadMag / ReloadTop / Walk /
## Idle / Shake / GroundImpact. Las manos agarran el arma por el hueso
## DEF-hand.R (BoneAttachment3D), asi el arma sigue la mano en la recarga y
## en el retroceso, igual que en el demo original.
##
## Material: shader MIT del demo (arms_color.gdshader) recoloreado a guantes
## tactico oscuros + piel realista, con rim sutil.
class_name ViewModelArms
extends Node3D

signal rig_ready

const ARMS_SCENE := preload("res://assets/models/arms/fps_arms.glb")
const ARMS_SHADER := preload("res://scripts/weapons/arms_color.gdshader")

## Posicion del conjunto respecto a la camara: el rig se acerca para que las
## manos queden a ~35 cm (pose Idle con brazos extendidos 0.7 m).
const ARMS_CAM_POS := Vector3(0, -0.26, 0.02)
const ARMS_CAM_ROT_Y := 180.0
## Offset del arma respecto al hueso de la mano derecha, medido con probe
## (v1.6): el pivot del arma esta en la EMPUNADURA (grip), la mano agarra
## justo ahi: palma + 5 cm a lo largo de los dedos (eje +Y del hueso).
const GUN_OFFSET := Vector3(0.0, 0.05, 0.01)

var _anim: AnimationPlayer = null
var _skeleton: Skeleton3D = null
var _gun_anchor: Node3D = null
var _gun_offset: Node3D = null
var _current := "Idle"
var _fire_cooldown := 0.0
var _bone_idx := -1

const BONE_HAND_R := "DEF-hand.R"


func _process(_delta: float) -> void:
        # Seguir el hueso de la mano derecha (como BoneAttachment3D pero
        # manual): el arma acompana la mano en Fire/ReloadMag/Walk.
        if _skeleton != null and _gun_anchor != null and _bone_idx >= 0:
                var gt: Transform3D = _skeleton.global_transform \
                                * _skeleton.get_bone_global_pose(_bone_idx)
                _gun_anchor.global_transform = gt


func _ready() -> void:
        var inst: Node3D = ARMS_SCENE.instantiate()
        add_child(inst)
        inst.rotation_degrees = Vector3(0, ARMS_CAM_ROT_Y, 0)
        _skeleton = inst.find_child("Skeleton3D", true, false) as Skeleton3D
        _anim = inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
        if _anim != null:
                for anim_name in ["Idle", "Walk"]:
                        if _anim.has_animation(anim_name):
                                (_anim.get_animation(anim_name) as Animation).loop_mode = Animation.LOOP_LINEAR
                if _anim.has_animation("Idle"):
                        _anim.play("Idle", 0.1)
                        _current = "Idle"
                _anim.animation_finished.connect(_on_anim_finished)
        _apply_material()
        _build_gun_anchor()
        # Arranque del viewmodel: saca el arma (animacion Shake) .
        pump_animation("Shake")
        # Avisar al arma que ya puede colgarse del hueso de la mano.
        rig_ready.emit()


func _apply_material() -> void:
        if _skeleton == null:
                return
        var mesh_node := _skeleton.find_child("ArmsMesh", true, false) as MeshInstance3D
        if mesh_node == null:
                for c in _skeleton.get_children():
                        if c is MeshInstance3D:
                                mesh_node = c
                                break
        if mesh_node == null:
                return
        var mat := ShaderMaterial.new()
        mat.shader = ARMS_SHADER
        # Guantes tacticos oscuros (estilo CS:GO) + piel realista.
        mat.set_shader_parameter("skin_color", Color(0.45, 0.31, 0.24))
        mat.set_shader_parameter("extremity_color", Color(0.72, 0.52, 0.42))
        mat.set_shader_parameter("nails_color", Color(0.78, 0.62, 0.52))
        mat.set_shader_parameter("gloves_color", Color(0.15, 0.15, 0.165))
        mesh_node.material_override = mat
        mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        # El viewmodel no debe ocluirse por paredes cercanas (layers de armas).
        mesh_node.layers = 2


func _build_gun_anchor() -> void:
        if _skeleton == null:
                return
        # Node3D simple (no BoneAttachment3D): el transform del hueso se copia
        # cada frame en _process, que es determinista e independiente del
        # estado del arbol (el BoneAttachment externo no actualizaba fiable
        # cuando el rig se crea durante la carga del mapa).
        _gun_anchor = Node3D.new()
        _gun_anchor.name = "GunAnchor"
        add_child(_gun_anchor)
        _gun_offset = Node3D.new()
        _gun_offset.name = "GunOffset"
        _gun_offset.position = GUN_OFFSET
        _gun_anchor.add_child(_gun_offset)
        _bone_idx = _skeleton.find_bone(BONE_HAND_R)


## Punto donde colgar el modelo del arma (siguiendo la mano derecha).
func gun_slot() -> Node3D:
        return _gun_offset


## Ajusta el ancla del arma por arma (tuning de pose de agarre).
func set_gun_tuning(pos: Vector3, rot_deg: Vector3) -> void:
        if _gun_offset != null:
                _gun_offset.position = GUN_OFFSET + pos
                _gun_offset.rotation_degrees = rot_deg


func _on_anim_finished(anim_name: StringName) -> void:
        # Al terminar Fire/Reload/Shake vuelve a la animacion de locomocion.
        if str(anim_name) in ["Fire", "ReloadMag", "ReloadTop", "Shake", "GroundImpact"]:
                if _anim != null and _anim.has_animation(_current):
                        _anim.play(_current, 0.15)


func pump_animation(anim_name: String) -> void:
        if _anim != null and _anim.has_animation(anim_name):
                _anim.play(anim_name, 0.12)


func fire() -> void:
        _fire_cooldown = 0.35
        pump_animation("Fire")


func reload() -> void:
        pump_animation("ReloadMag")


func draw() -> void:
        pump_animation("Shake")


func impact_ground() -> void:
        pump_animation("GroundImpact")


## Locomocion: mezcla Idle/Walk segun velocidad (se llama desde player.gd).
func update_locomotion(delta: float, hspeed: float, on_floor: bool) -> void:
        _fire_cooldown = maxf(0.0, _fire_cooldown - delta)
        var want := "Idle"
        if on_floor and hspeed > 0.6:
                want = "Walk"
        elif not on_floor:
                want = "Walk"
        if want != _current and _fire_cooldown <= 0.0:
                _current = want
                pump_animation(want)


## Sway de brazos al girar la camara y al caer (como el demo: clamps suaves).
func apply_sway(look_delta: Vector2, vertical_vel: float, delta: float) -> void:
        var max_angle_x := deg_to_rad(8.0)
        var max_angle_y := deg_to_rad(12.0)
        rotation.x = clampf(rotation.x - look_delta.y * 6.0 * delta + vertical_vel * 0.008 * delta,
                        -max_angle_x, max_angle_x)
        rotation.y = clampf(rotation.y - look_delta.x * 6.0 * delta, -max_angle_y, max_angle_y)
        rotation.x = lerpf(rotation.x, 0.0, minf(1.0, delta * 6.0))
        rotation.y = lerpf(rotation.y, 0.0, minf(1.0, delta * 6.0))
