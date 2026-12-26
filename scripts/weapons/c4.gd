## C4: aparece como paquete dropeado (recogible por T) o plantado con beep
## acelerando hasta explotar. La logica de timer/explosion es autoridad del
## servidor (MatchManager); el beep es local en cada peer para no enviar
## trafico constante.
extends Node3D

var mode := "dropped"  # dropped | planted
var explode_in := 40.0
var _age := 0.0
var _beep_timer := 0.0

@onready var _beep := $Beep
@onready var _light := $Blink
@onready var _pickup := $PickupArea
@onready var _defuse := $DefuseArea


func setup_dropped() -> void:
	mode = "dropped"
	_defuse.monitorable = false
	_light.visible = false


func setup_planted(_site: String) -> void:
	mode = "planted"
	_pickup.monitorable = false
	_pickup.set_deferred("monitoring", false)
	_defuse.monitorable = true
	_light.visible = true
	_beep_timer = 0.4


func _ready() -> void:
	_pickup.body_entered.connect(_on_pickup)
	_build_pack_model()


## Cuerpo del paquete: modelo GLB low-poly (Kenney CC0) con fallback a caja.
func _build_pack_model() -> void:
	var path := "res://assets/models/weapons/c4_pack.glb"
	if ResourceLoader.exists(path):
		var packed: PackedScene = load(path)
		if packed != null:
			var inst: Node3D = packed.instantiate()
			inst.scale = Vector3.ONE * 0.55
			add_child(inst)
			var body := get_node_or_null("Body") as MeshInstance3D
			if body != null:
				body.visible = false


func _process(delta: float) -> void:
	if mode != "planted":
		return
	_age += delta
	_beep_timer -= delta
	if _beep_timer <= 0.0:
		_beep.play()
		_light.visible = true
		var tw := create_tween()
		tw.tween_property(_light, "visible", false, 0.1)
		var t := clampf(_age / explode_in, 0.0, 1.0)
		_beep_timer = lerpf(1.0, 0.22, t)


## Recogida del C4 dropeado (solo servidor decide).
func _on_pickup(body: Node3D) -> void:
	if not NetworkManager.is_host() or mode != "dropped":
		return
	if body.has_method("set_has_c4") and body.team == Utils.TEAM_T and body.alive and not body.has_c4:
		var mm: Node = GameEvents.match_manager
		if mm != null:
			mm.server_assign_c4(body.net_id)
