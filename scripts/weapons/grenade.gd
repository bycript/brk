## Granada (RigidBody3D) con rebote y mecha. Tipos: HE / Flash / Smoke.
## Cada peer simula su copia local (misma velocidad inicial); la detonacion la
## reporta la instancia del tirador al servidor, que calcula dano/efectos y
## los broadcastea (ver MatchManager).
extends RigidBody3D

var gtype := Utils.GRENADE_HE
var fuse := 2.5
var grenade_id := ""
var thrower_id := 0
var report_detonation := false
var detonated := false


func setup(type: int, pos: Vector3, vel: Vector3, gid: String, thrower: int, report: bool) -> void:
	gtype = type
	grenade_id = gid
	thrower_id = thrower
	report_detonation = report
	match gtype:
		Utils.GRENADE_HE:
			fuse = 2.5
		Utils.GRENADE_FLASH:
			fuse = 1.6
		_:
			fuse = 2.0
	# Color por tipo para distinguir en el aire.
	var body := get_node_or_null("Body") as MeshInstance3D
	if body != null:
		var mat := StandardMaterial3D.new()
		match gtype:
			Utils.GRENADE_HE:
				mat.albedo_color = Color(0.55, 0.16, 0.12)
			Utils.GRENADE_FLASH:
				mat.albedo_color = Color(0.75, 0.75, 0.78)
			_:
				mat.albedo_color = Color(0.25, 0.38, 0.22)
		mat.roughness = 0.6
		body.material_override = mat


func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_bounce)


func _on_bounce(_body: Node) -> void:
	if linear_velocity.length() > 1.5:
		SoundPlayer.play_at_3d("bounce", global_position, -8.0, 18.0)


func _physics_process(delta: float) -> void:
	fuse -= delta
	if fuse <= 0.0 and not detonated:
		detonated = true
		_detonate()


func _detonate() -> void:
	var mm: Node = GameEvents.match_manager
	if mm == null:
		queue_free()
		return
	if report_detonation:
		if NetworkManager.is_host():
			mm.server_report_detonation(grenade_id, gtype, global_position, thrower_id)
		else:
			mm.rpc_id(1, "rpc_report_detonation", grenade_id, gtype, global_position, thrower_id)
	queue_free()
