## Bala proyectil con caida de bala (bullet drop) y trazadora VISIBLE en
## movimiento: malla elongada alineada a la velocidad + estela liviana de
## particulas. Se simula SOLO en el peer con autoridad del tirador (los demas
## ven la copia visual enviada por rpc_fire_fx, asi la trazadora es visible
## para el tirador, rivales y espectadores). Cada tick: integra gravedad y
## raycast del segmento recorrido.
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

var _streak: MeshInstance3D = null
var _trail: CPUParticles3D = null


func _ready() -> void:
        _streak = get_node_or_null("Streak") as MeshInstance3D
        _trail = get_node_or_null("Trail") as CPUParticles3D
        _align_to_velocity()
        # Ajusta el grosor de la estela segun calidad grafica.
        if _trail != null:
                _trail.amount = 8 if SettingsManager.low_graphics else 14


func _align_to_velocity() -> void:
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
                var hit_col = res.get("collider")
                if hit_col != null and hit_col is Node:
                        _last_collider_name = str((hit_col as Node).name) \
                                        + str((hit_col as Node).get_groups())
                _impact_fx(res["pos"], res["normal"])
                _on_hit(res)
                queue_free()
                return
        global_position = to
        _align_to_velocity()
        # Estirar la trazadora segun la velocidad (distancia por frame).
        if _streak != null:
                var step := from.distance_to(to)
                _streak.scale = Vector3(1.0, 1.0, clampf(step / 0.85, 0.6, 2.2))
        remaining_range -= from.distance_to(to)
        if remaining_range <= 0.0:
                queue_free()


func _on_hit(res: Dictionary) -> void:
        if visual_only:
                return
        var col: Object = res["collider"]
        if col is Area3D and (col as Area3D).has_meta("zone"):
                var zone := str((col as Area3D).get_meta("zone"))
                # Blancos del campo de practica: se abaten al recibir el impacto.
                if zone == "target":
                        var n: Node = col
                        while n != null and not n.has_method("register_hit"):
                                n = n.get_parent()
                        if n != null:
                                n.call("register_hit")
                        return
                var victim: Node = (col as Area3D).get_meta("owner_player")
                if victim != null and victim != shooter and victim.alive and shooter != null:
                        var mm: Node = GameEvents.match_manager
                        if mm != null:
                                mm.request_damage(victim.net_id, str((col as Area3D).get_meta("zone")),
                                                                weapon_id, res["pos"], shooter.net_id)


## Impacto por superficie: destello + particulas segun material (metal,
## madera, generico) + sonido de impacto real. Particulas CPU livianas
## (autolimpieza en 0.6 s) para no golpear la VRAM de PCs de 4 GB.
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
        _spawn_sparks(scene, pos, normal)
        SoundPlayer.play_at_3d(_impact_sound_for(_last_collider_name), pos, -8.0, 26.0,
                        randf_range(0.92, 1.1))


## Ultima superficie golpeada (para clasificar el sonido de impacto).
var _last_collider_name := ""

## Clasificacion de superficie por nombre del nodo golpeado: los mapas usan
## nombres tipo Cargo/Container (metal), Crate/Wood (madera), Wall/Floor.
static func _impact_sound_for(collider_name: String) -> String:
        var n := collider_name.to_lower()
        if n.contains("cargo") or n.contains("container") or n.contains("metal") \
                        or n.contains("barrel") or n.contains("pipe") or n.contains("steel"):
                return "impacts/impact_metal_light_000"
        if n.contains("crate") or n.contains("wood") or n.contains("box") \
                        or n.contains("door") or n.contains("plank"):
                return "impacts/impact_wood_light_000"
        return "impacts/impact_generic_light_000"


## Chispas/polvo del impacto: CPU particles pequeñas, gravedad y autolimpieza.
func _spawn_sparks(scene: Node, pos: Vector3, normal: Vector3) -> void:
        var p := CPUParticles3D.new()
        p.amount = 6 if SettingsManager.low_graphics else 10
        p.one_shot = true
        p.explosiveness = 1.0
        p.lifetime = 0.35
        p.direction = normal
        p.spread = 38.0
        p.initial_velocity_min = 2.2
        p.initial_velocity_max = 4.6
        p.gravity = Vector3(0, -9.0, 0)
        p.scale_amount_min = 0.5
        p.scale_amount_max = 1.0
        var qm := SphereMesh.new()
        qm.radius = 0.016
        qm.height = 0.032
        qm.radial_segments = 4
        qm.rings = 2
        p.mesh = qm
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color(1.0, 0.82, 0.45)
        mat.emission_enabled = true
        mat.emission = Color(1.0, 0.72, 0.3)
        mat.emission_energy_multiplier = 1.6
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        p.material_override = mat
        scene.add_child(p)
        p.global_position = pos + normal * 0.02
        p.emitting = true
        var tw := p.create_tween()
        tw.tween_interval(0.6)
        tw.tween_callback(p.queue_free)
