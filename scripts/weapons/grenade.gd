## Granada (RigidBody3D) con rebote y mecha. Tipos: HE / Flash / Smoke.
## Cada peer simula su copia local (misma velocidad inicial); la detonacion la
## reporta la instancia del tirador al servidor, que calcula dano/efectos y
## los broadcastea (ver MatchManager). Visual: modelo GLB low-poly por tipo
## (Kenney CC0) recoloreado, con fallback a esfera primitiva.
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
        var mat := StandardMaterial3D.new()
        match gtype:
                Utils.GRENADE_HE:
                        mat.albedo_color = Color(0.55, 0.16, 0.12)
                Utils.GRENADE_FLASH:
                        mat.albedo_color = Color(0.75, 0.75, 0.78)
                _:
                        mat.albedo_color = Color(0.25, 0.38, 0.22)
        mat.roughness = 0.6
        # Modelo GLB low-poly por tipo (fallback: esfera primitiva).
        var suffix := "he"
        if gtype == Utils.GRENADE_FLASH:
                suffix = "flash"
        elif gtype == Utils.GRENADE_SMOKE:
                suffix = "smoke"
        var model_path := "res://assets/models/weapons/grenade_%s.glb" % suffix
        if ResourceLoader.exists(model_path):
                var packed: PackedScene = load(model_path)
                if packed != null:
                        var inst: Node3D = packed.instantiate()
                        inst.scale = Vector3.ONE * 0.6
                        add_child(inst)
                        for c in _find_meshes(inst):
                                (c as MeshInstance3D).material_override = mat
                if body != null:
                        body.visible = false
        elif body != null:
                body.material_override = mat


func _find_meshes(n: Node) -> Array:
        var out := []
        if n is MeshInstance3D:
                out.append(n)
        for c in n.get_children():
                out.append_array(_find_meshes(c))
        return out


func _ready() -> void:
        contact_monitor = true
        max_contacts_reported = 4
        body_entered.connect(_on_bounce)


func _on_bounce(_body: Node) -> void:
        if linear_velocity.length() > 1.2:
                # Rebote realista por material: metal (ping) / concreto / tierra.
                var r := randf()
                var snd := "bounce_concrete"
                if r < 0.35:
                        snd = "bounce_metal"
                elif r > 0.85:
                        snd = "bounce_dirt"
                var pitch := clampf(0.85 + linear_velocity.length() * 0.06, 0.85, 1.25)
                SoundPlayer.play_at_3d(snd, global_position, -8.0, 18.0, pitch)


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
