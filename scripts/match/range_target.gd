## RangeTarget: blanco del campo de practica (aim_range). Modelo GLB real
## (Jeh3no shooting_range_target, MIT). Se desplaza entre dos extremos
## (opcional) y se abate al recibir un impacto de bala, volviendo a alzarse.
extends Node3D

@export var move_span := 0.0          # 0 = estatico; >0 = vaivena +/- span en X local
@export var move_speed := 1.6
@export var fall_on_hit := true

var _t := 0.0
var _origin_x := 0.0
var _down := false
var _down_timer := 0.0
var _hits := 0

@onready var _pivot: Node3D = $Pivot
@onready var _hitbox: Area3D = $Pivot/Hitbox


func _ready() -> void:
        _origin_x = position.x
        if _hitbox != null:
                _hitbox.set_meta("zone", "target")
                _hitbox.set_meta("owner_player", null)
                _hitbox.add_to_group("range_target")


func _process(delta: float) -> void:
        _t += delta
        if move_span > 0.0:
                position.x = _origin_x + sin(_t * move_speed) * move_span
        if _down:
                _down_timer -= delta
                if _down_timer <= 0.0:
                        _down = false
                        var tw := create_tween()
                        tw.tween_property(_pivot, "rotation_degrees:x", 0.0, 0.25) \
                                        .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Registrado por la bala via request_damage -> MatchManager no toca blancos;
## el impacto se detecta aqui con el raycast de la bala (FX) + esta llamada.
func register_hit() -> void:
        if not fall_on_hit or _down:
                return
        _hits += 1
        _down = true
        _down_timer = 1.5
        var tw := create_tween()
        tw.tween_property(_pivot, "rotation_degrees:x", 88.0, 0.12) \
                        .set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
        SoundPlayer.play_at_3d("impacts/impact_wood_light_%03d" % (randi() % 3),
                        global_position, -4.0, 30.0, randf_range(0.95, 1.1))
