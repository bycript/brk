## Arma (Node3D): logica de disparo con retroceso, dispersion acumulativa y
## caida de bala. Se usa como viewmodel (jugador local) y como arma en mano
## (peers remotos). El dano lo calcula el peer con autoridad y lo pide al
## servidor via MatchManager (modelo confiado, documentado en README).
extends Node3D

const BULLET_SCENE := preload("res://scenes/weapons/bullet.tscn")

@export var weapon_id := "rifle"

var stats := {}
var owner_player: Node = null
var mag := 0
var reserve := 0
var cooldown := 0.0
var reloading := false
var reload_left := 0.0
var spread := 0.0


func setup(player: Node, skin_id: String) -> void:
        owner_player = player
        stats = WeaponDB.get_stats(weapon_id)
        mag = int(stats["mag"])
        reserve = int(stats["reserve"])
        spread = float(stats["spread_base"])
        Skins.apply_weapon_skin(self, weapon_id, skin_id)


func tick(delta: float) -> void:
        cooldown = maxf(0.0, cooldown - delta)
        if reloading:
                reload_left -= delta
                if reload_left <= 0.0:
                        reloading = false
                        _finish_reload()
        if not bool(stats.get("melee", false)):
                spread = maxf(spread - float(stats["spread_recovery"]) * delta, float(stats["spread_base"]))


func try_fire() -> bool:
        if owner_player == null or stats.is_empty():
                return false
        if not owner_player.alive or reloading or cooldown > 0.0:
                return false
        cooldown = float(stats["fire_rate"])
        if bool(stats["melee"]):
                _melee_attack()
                return true
        if mag <= 0:
                if owner_player.is_local:
                        SoundPlayer.play_ui("denied", -10.0)
                try_reload()
                return false
        mag -= 1
        spread = minf(spread + float(stats["spread_per_shot"]), float(stats["spread_max"]))
        owner_player.apply_recoil(float(stats["recoil"]))
        if owner_player.is_local:
                SoundPlayer.play_ui("shot_" + weapon_id)
        if owner_player._is_authority():
                var origin: Vector3 = owner_player.get_eye_pos()
                var dir: Vector3 = _apply_spread(owner_player.aim_dir())
                _spawn_bullet(origin, dir, false)
                owner_player.rpc("rpc_fire_fx", origin, dir, weapon_id)
        _kick()
        return true


func try_reload() -> void:
        if reloading or bool(stats.get("melee", false)):
                return
        if mag >= int(stats["mag"]) or reserve <= 0:
                return
        reloading = true
        reload_left = float(stats["reload_time"])
        if owner_player != null and owner_player.is_local:
                SoundPlayer.play_ui("reload")


func reset_ammo() -> void:
        mag = int(stats["mag"])
        reserve = int(stats["reserve"])
        reloading = false
        cooldown = 0.0
        spread = float(stats["spread_base"])


## Desactiva sombras en las mallas del viewmodel (jugador local).
func set_viewmodel_shadows(off: bool) -> void:
        for c in get_children():
                if c is MeshInstance3D:
                        (c as MeshInstance3D).cast_shadow = \
                                        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if off else \
                                        GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## ------------------------------------------------------------------ interna
func _finish_reload() -> void:
        var need := int(stats["mag"]) - mag
        var take := mini(need, reserve)
        mag += take
        reserve -= take
        if owner_player != null and owner_player.is_local:
                GameEvents.local_weapon_changed.emit(weapon_id, mag, reserve)


func _effective_spread() -> float:
        var s := spread
        if owner_player != null:
                var hs := Vector2(owner_player.velocity.x, owner_player.velocity.z).length()
                s += clampf(hs * 0.35, 0.0, 1.6)
                if not owner_player.is_on_floor():
                        s += 2.0
                if owner_player.in_crouch and owner_player.is_on_floor():
                        s *= 0.6
        return s


func _apply_spread(dir: Vector3) -> Vector3:
        var deg := _effective_spread()
        if deg <= 0.01:
                return dir.normalized()
        var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
        var right := dir.cross(up).normalized()
        var upv := right.cross(dir).normalized()
        var ang := deg_to_rad(randf_range(0.0, deg))
        var phi := randf() * TAU
        return (dir + right * (sin(phi) * tan(ang)) + upv * (cos(phi) * tan(ang))).normalized()


func _spawn_bullet(origin: Vector3, dir: Vector3, visual_only: bool) -> void:
        var scene := get_tree().current_scene
        if scene == null:
                return
        var b: Node3D = BULLET_SCENE.instantiate()
        b.visual_only = visual_only
        b.velocity = dir * float(stats["bullet_speed"])
        b.drop_factor = float(stats["bullet_drop"])
        b.remaining_range = float(stats["range"])
        b.weapon_id = weapon_id
        b.damage = float(stats["damage"])
        b.shooter = owner_player
        if owner_player != null and owner_player.has_method("get_exclude_rids"):
                b.shooter_rids = owner_player.get_exclude_rids()
        scene.add_child(b)
        b.global_position = origin


func _melee_attack() -> void:
        if owner_player == null:
                return
        # Sonido + animacion de tajo (tween).
        if owner_player.is_local:
                SoundPlayer.play_ui("knife")
        owner_player.rpc("rpc_fire_fx", owner_player.get_eye_pos(), owner_player.aim_dir(), "knife")
        var tw := create_tween()
        tw.tween_property(self, "rotation_degrees:x", -28.0, 0.08)
        tw.tween_property(self, "rotation_degrees:x", 0.0, 0.16)
        if not owner_player._is_authority():
                return
        var space: PhysicsDirectSpaceState3D = owner_player.get_world_3d().direct_space_state
        var origin: Vector3 = owner_player.get_eye_pos()
        var to: Vector3 = origin + owner_player.aim_dir() * float(stats["range"])
        var res := Utils.world_ray(space, origin, to, owner_player.get_exclude_rids(), true)
        if not bool(res["hit"]):
                return
        var col: Object = res["collider"]
        if col is Area3D and (col as Area3D).has_meta("zone"):
                var victim: Node = (col as Area3D).get_meta("owner_player")
                if victim != null and victim != owner_player and victim.alive:
                        var mm: Node = GameEvents.match_manager
                        if mm != null:
                                mm.request_damage(victim.net_id, str((col as Area3D).get_meta("zone")), "knife", res["pos"], owner_player.net_id)


func _kick() -> void:
        if owner_player == null or not owner_player.is_local:
                return
        var base_z := position.z
        var tw := create_tween()
        tw.tween_property(self, "position:z", base_z + 0.06, 0.03)
        tw.tween_property(self, "position:z", base_z, 0.09)
