## Bala proyectil con caida de bala (bullet drop). Se simula SOLO en el peer
## con autoridad del tirador (los demas ven una bala visual sin dano).
## Cada tick: integra gravedad y hace raycast del segmento recorrido.
extends Node3D

var velocity := Vector3.ZERO
var drop_factor := 0.0
var remaining_range := 100.0
var weapon_id := "rifle"
var damage := 30.0
var shooter: Node = null
var shooter_rids: Array = []
var visual_only := false
var life := 3.0


func _ready() -> void:
	# Alinear el trazador con la velocidad inicial.
	if velocity.length_squared() > 0.0001:
		var fwd := velocity.normalized()
		if absf(fwd.dot(Vector3.UP)) < 0.99:
			look_at(global_position + fwd, Vector3.UP)


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var from := global_position
	velocity.y -= 9.8 * drop_factor * delta
	var to := from + velocity * delta
	var space := get_world_3d().direct_space_state
	var res := Utils.world_ray(space, from, to, shooter_rids, true)
	if bool(res["hit"]):
		_impact_fx(res["pos"], res["normal"])
		_on_hit(res)
		queue_free()
		return
	global_position = to
	remaining_range -= from.distance_to(to)
	if remaining_range <= 0.0:
		queue_free()


func _on_hit(res: Dictionary) -> void:
	if visual_only:
		return
	var col: Object = res["collider"]
	if col is Area3D and (col as Area3D).has_meta("zone"):
		var victim: Node = (col as Area3D).get_meta("owner_player")
		if victim != null and victim != shooter and victim.alive and shooter != null:
			var mm: Node = GameEvents.match_manager
			if mm != null:
				mm.request_damage(victim.net_id, str((col as Area3D).get_meta("zone")),
						weapon_id, res["pos"], shooter.net_id)


## Destello breve en el punto de impacto (visual local en cada peer).
func _impact_fx(pos: Vector3, normal: Vector3) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	m.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.9, 0.6)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override = mat
	scene.add_child(m)
	m.global_position = pos + normal * 0.03
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3.ONE * 0.1, 0.12)
	tw.tween_callback(m.queue_free)
