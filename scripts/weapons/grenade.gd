## Granada (RigidBody3D) con rebote y mecha. Tipos: HE / Flash / Smoke.
## Cada peer simula su copia local (misma velocidad inicial); la detonacion la
## reporta la instancia del tirador al servidor, que calcula dano/efectos y
## los broadcastea (ver MatchManager). Visual: modelos realistas GLB de
## TinyStrike (ISC, vm_hegrenade / vm_flashbang / vm_smokegrenade) con
## materiales PBR incluidos en el GLB (oliva, acero, gunmetal).
##
## Fisica estilo CS: impulso de lanzamiento moderado (se define en player.gd),
## gravedad natural, damping de aire, PhysicsMaterial bounce ~0.5 y friction
## 0.6 para que rebote en paredes/pisos sin salir disparada. El sonido de
## rebote usa body_entered con cooldown de 0.12 s (sin spam de audio).
extends RigidBody3D

## Cooldown del sonido de rebote y velocidad minima para sonar.
const BOUNCE_SOUND_COOLDOWN := 0.12
const BOUNCE_MIN_SPEED := 1.2

var gtype := Utils.GRENADE_HE
var fuse := 2.5
var grenade_id := ""
var thrower_id := 0
var report_detonation := false
var detonated := false
var _bounce_cd := 0.0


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
        # Modelo realista por tipo (TinyStrike): HE oliva, flash metal claro,
        # smoke cilindro con banda. Los GLB traen PBR propio: sin tinte plano.
        var suffix := "hegrenade"
        if gtype == Utils.GRENADE_FLASH:
                suffix = "flashbang"
        elif gtype == Utils.GRENADE_SMOKE:
                suffix = "smokegrenade"
        var model_path := "res://assets/models/weapons/vm_%s.glb" % suffix
        if ResourceLoader.exists(model_path):
                var packed: PackedScene = load(model_path)
                if packed != null:
                        var inst: Node3D = packed.instantiate()
                        inst.scale = Vector3.ONE * 0.85
                        add_child(inst)
                        for mi in _find_meshes(inst):
                                (mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
                        # Skin de granada del tirador (sincronizado por red).
                        var skin := str(NetworkManager.players.get(thrower_id, {}).get(
                                        "skin_grenade", "grenade_default"))
                        Skins.tint_grenade_meshes(inst, skin)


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
        # Fisica de rebote realista (estilo CS): rebota y rueda sin salir disparada.
        var pm := PhysicsMaterial.new()
        pm.bounce = 0.5
        pm.friction = 0.6
        physics_material_override = pm
        linear_damp = 0.35
        angular_damp = 0.5
        can_sleep = false
        body_entered.connect(_on_bounce)


func _on_bounce(_body: Node) -> void:
        if _bounce_cd > 0.0 or linear_velocity.length() < BOUNCE_MIN_SPEED:
                return
        _bounce_cd = BOUNCE_SOUND_COOLDOWN
        # Rebote realista por superficie (raycast al piso) con grabaciones
        # CC0 de impactos; pitch segun la velocidad del golpe.
        var snd := "impacts/impact_generic_light_%03d" % (randi() % 3)
        var space := get_world_3d().direct_space_state
        var hit := Utils.world_ray(space, global_position, global_position + Vector3(0, -0.4, 0), [], false)
        if bool(hit.get("hit", false)):
                var col: Object = hit.get("collider")
                var owner_node: Node = col if col is Node else null
                var lname := ""
                if owner_node != null:
                        lname = str(owner_node.name).to_lower()
                if lname.contains("metal") or lname.contains("container") or lname.contains("steel"):
                        snd = "impacts/impact_metal_light_%03d" % (randi() % 3)
                elif lname.contains("crate") or lname.contains("box") or lname.contains("wood"):
                        snd = "impacts/impact_wood_light_%03d" % (randi() % 3)
        var pitch := clampf(0.85 + linear_velocity.length() * 0.06, 0.85, 1.25)
        var vol := clampf(-10.0 + linear_velocity.length() * 1.2, -10.0, -4.0)
        SoundPlayer.play_at_3d(snd, global_position, vol, 18.0, pitch)


func _physics_process(delta: float) -> void:
        _bounce_cd = maxf(0.0, _bounce_cd - delta)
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
