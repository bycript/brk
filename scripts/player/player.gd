## Player (CharacterBody3D): cuerpo del jugador humano o bot.
##  - Movimiento FPS tactico estilo CS 1.6: correr / caminar / agacharse /
##    saltar con air-control, colisiones precisas.
##  - Armas (rifle / pistola / cuchillo) con retroceso y dispersion.
##  - Granadas HE / Flash / Smoke y el sistema de C4 (llevar, tirar G,
##    plantar E en zona, desactivar E).
##  - Sincronizacion de red: el peer con autoridad envia su estado a 20 Hz;
##    los peers remotos interpolan.
extends CharacterBody3D

const BULLET_SCENE := preload("res://scenes/weapons/bullet.tscn")
const GRENADE_SCENE := preload("res://scenes/weapons/grenade.tscn")

const RUN_SPEED := 5.2
const WALK_SPEED := 2.7
const CROUCH_SPEED := 1.5
const JUMP_VELOCITY := 4.8
const GRAVITY := 14.0
const ACCEL_GROUND := 12.0
const ACCEL_AIR := 2.6
const STATE_RATE := 0.05          # 20 Hz
const PLANT_TIME := 3.2
const DEFUSE_TIME := 10.0
const EYE_STAND := 1.55
const EYE_CROUCH := 1.05

# ---------------------------------------------------------------- identidad
var net_id := 0
var player_name := "Player"
var team := Utils.TEAM_CT
var character_id := "male"
var skin_character := "default"
var skin_rifle := "rifle_default"
var skin_pistol := "pistol_default"
var skin_knife := "knife_default"
var skin_backpack := "bp_none"
var is_bot := false
var difficulty := Utils.DIFF_MEDIUM
var is_local := false

# ---------------------------------------------------------------- estado
var alive := true
var health := 100.0
var armor := 100.0
var has_c4 := false
var grenades := {Utils.GRENADE_HE: 1, Utils.GRENADE_FLASH: 2, Utils.GRENADE_SMOKE: 1}
var throw_cooldown := 0.0

# ---------------------------------------------------------------- input
var in_move := Vector2.ZERO
var in_jump := false
var in_crouch := false
var in_walk := false
var in_fire := false
var in_use := false
var look_yaw := 0.0
var look_pitch := 0.0
var recoil_offset := 0.0

# ---------------------------------------------------------------- armas
var weapon_nodes := {}
var current_slot := 1
var current_weapon: Node3D = null

# ---------------------------------------------------------------- red/interp
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _net_pitch := 0.0
var _net_crouch := false
var _net_weapon := "rifle"
var _send_accum := 0.0
var _plant_progress := 0.0
var _defuse_progress := 0.0
var _step_accum := 0.0
var _model_built := false

@onready var _collision := $Collision
@onready var _head := $Head
@onready var _camera := $Head/Camera
@onready var _viewmodel := $Head/Viewmodel
@onready var _model := $Model
@onready var _sensor := $SiteSensor


func _ready() -> void:
        # Shape propio por instancia (para agacharse sin tocar el recurso global).
        _collision.shape = _collision.shape.duplicate()
        _build_hitboxes()
        _build_model()
        _setup_weapons()
        if is_local:
                _camera.current = true
                Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
                GameEvents.local_health_changed.emit(health, armor)
                GameEvents.local_c4_changed.emit(has_c4)
                GameEvents.local_grenades_changed.emit(grenades)
        _set_alive_state(alive)


## Llamar ANTES de add_child por el spawner (MatchManager).
func setup(info: Dictionary, id: int, local: bool, diff: String = Utils.DIFF_MEDIUM) -> void:
        net_id = id
        player_name = str(info.get("name", "Player"))
        team = int(info.get("team", Utils.TEAM_CT))
        character_id = str(info.get("character_id", "male"))
        skin_character = str(info.get("skin_character", "default"))
        skin_rifle = str(info.get("skin_rifle", "rifle_default"))
        skin_pistol = str(info.get("skin_pistol", "pistol_default"))
        skin_knife = str(info.get("skin_knife", "knife_default"))
        skin_backpack = str(info.get("skin_backpack", "bp_none"))
        is_bot = bool(info.get("is_bot", false))
        difficulty = diff
        is_local = local and not is_bot
        name = "P%d" % net_id


func _is_authority() -> bool:
        if is_bot:
                return NetworkManager.is_host()
        return multiplayer.multiplayer_peer != null and net_id == multiplayer.get_unique_id()


func _physics_process(delta: float) -> void:
        throw_cooldown = maxf(0.0, throw_cooldown - delta)
        recoil_offset = lerpf(recoil_offset, 0.0, minf(1.0, delta * 8.0))

        if _is_authority():
                if is_local and alive:
                        _read_input()
                elif is_bot:
                        pass  # bot_controller escribe los campos in_* y look_*
                _handle_movement(delta)
                _handle_weapons(delta)
                _handle_use(delta)
                _handle_footsteps(delta)
                _apply_local_camera(delta)
                _send_accum += delta
                if _send_accum >= STATE_RATE:
                        _send_accum = 0.0
                        _send_state()
        else:
                _interpolate_state(delta)
        _update_remote_visuals()


## ------------------------------------------------------------------ input local
func _read_input() -> void:
        var locked := _input_locked()
        in_move = Vector2.ZERO if locked else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
        in_jump = Input.is_action_just_pressed("jump") and not locked
        in_crouch = Input.is_action_pressed("crouch") and not locked
        in_walk = Input.is_action_pressed("walk") and not locked
        in_fire = Input.is_action_pressed("fire") and not locked
        in_use = Input.is_action_pressed("use") and not locked
        if locked:
                return
        if Input.is_action_just_pressed("slot1"):
                switch_slot(1)
        elif Input.is_action_just_pressed("slot2"):
                switch_slot(2)
        elif Input.is_action_just_pressed("slot3"):
                switch_slot(3)
        elif Input.is_action_just_pressed("next_weapon"):
                switch_slot(current_slot % 3 + 1)
        elif Input.is_action_just_pressed("prev_weapon"):
                switch_slot((current_slot + 1) % 3 + 1)
        elif Input.is_action_just_pressed("reload"):
                if current_weapon != null:
                        current_weapon.try_reload()
        elif Input.is_action_just_pressed("grenade_he"):
                _try_throw_grenade(Utils.GRENADE_HE)
        elif Input.is_action_just_pressed("grenade_flash"):
                _try_throw_grenade(Utils.GRENADE_FLASH)
        elif Input.is_action_just_pressed("grenade_smoke"):
                _try_throw_grenade(Utils.GRENADE_SMOKE)
        elif Input.is_action_just_pressed("drop"):
                _drop_c4()


func _input_locked() -> bool:
        var mm: Node = GameEvents.match_manager
        return mm != null and mm.phase == mm.PHASE_FREEZE


## ------------------------------------------------------------------ movimiento
func _handle_movement(delta: float) -> void:
        var crouching := in_crouch and alive and is_on_floor()
        var speed := RUN_SPEED
        if crouching:
                speed = CROUCH_SPEED
        elif in_walk:
                speed = WALK_SPEED
        var wish := (global_transform.basis.x * in_move.x + global_transform.basis.z * in_move.y)
        wish.y = 0.0
        if wish.length_squared() > 1.0:
                wish = wish.normalized()
        if not alive or _input_locked():
                wish = Vector3.ZERO
                in_jump = false

        if is_on_floor():
                if in_jump and alive:
                        velocity.y = JUMP_VELOCITY
                        in_jump = false
                elif in_jump:
                        in_jump = false
                var target := wish * speed
                velocity.x = lerpf(velocity.x, target.x, minf(1.0, ACCEL_GROUND * delta))
                velocity.z = lerpf(velocity.z, target.z, minf(1.0, ACCEL_GROUND * delta))
        else:
                velocity.y -= GRAVITY * delta
                # Air-control estilo CS: conserva velocidad y permite correccion lateral.
                var target_air := wish * speed
                velocity.x = lerpf(velocity.x, target_air.x, minf(1.0, ACCEL_AIR * delta))
                velocity.z = lerpf(velocity.z, target_air.z, minf(1.0, ACCEL_AIR * delta))

        move_and_slide()
        _update_crouch(crouching)


func _update_crouch(crouching: bool) -> void:
        var shape: CapsuleShape3D = _collision.shape
        var target_h := 1.25 if crouching else 1.75
        var target_eye := EYE_CROUCH if crouching else EYE_STAND
        shape.height = lerpf(shape.height, target_h, 0.35)
        _collision.position.y = shape.height * 0.5
        _head.position.y = lerpf(_head.position.y, target_eye, 0.35)


func _apply_local_camera(_delta: float) -> void:
        if not is_local:
                return
        rotation.y = look_yaw
        _head.rotation.x = clampf(look_pitch + recoil_offset, -1.55, 1.55)


## ------------------------------------------------------------------ mouse look
func _unhandled_input(event: InputEvent) -> void:
        if not is_local or not alive:
                return
        if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
                var s := 0.0022 * SettingsManager.sensitivity
                look_yaw = wrapf(look_yaw - event.relative.x * s, -PI, PI)
                look_pitch = clampf(look_pitch - event.relative.y * s, -1.55, 1.55)


func apply_recoil(amount_deg: float) -> void:
        look_pitch = clampf(look_pitch + deg_to_rad(amount_deg * 0.5), -1.55, 1.55)
        recoil_offset -= deg_to_rad(amount_deg * 0.5)


## ------------------------------------------------------------------ armas
func _setup_weapons() -> void:
        var holder := _viewmodel if is_local else _model
        var scenes := {
                1: preload("res://scenes/weapons/weapon_rifle.tscn"),
                2: preload("res://scenes/weapons/weapon_pistol.tscn"),
                3: preload("res://scenes/weapons/weapon_knife.tscn"),
        }
        var skins := {1: skin_rifle, 2: skin_pistol, 3: skin_knife}
        var ids := {1: "rifle", 2: "pistol", 3: "knife"}
        for slot in scenes:
                var w: Node3D = scenes[slot].instantiate()
                w.weapon_id = ids[slot]
                holder.add_child(w)
                if is_local:
                        w.position = Vector3(0.26, -0.22, -0.42)
                        w.rotation_degrees = Vector3(0, 4, 0)
                        w.set_viewmodel_shadows(false)
                else:
                        w.position = Vector3(0.28, 0.22, -0.12)
                w.setup(self, skins[slot])
                w.visible = slot == 1
                weapon_nodes[slot] = w
        current_slot = 1
        current_weapon = weapon_nodes[1]
        if is_local:
                GameEvents.local_weapon_changed.emit("rifle", int(current_weapon.mag), int(current_weapon.reserve))


func switch_slot(slot: int) -> void:
        if not alive or not weapon_nodes.has(slot) or current_slot == slot:
                return
        for s in weapon_nodes:
                weapon_nodes[s].visible = s == slot
        current_slot = slot
        current_weapon = weapon_nodes[slot]
        if is_local and current_weapon != null:
                GameEvents.local_weapon_changed.emit(current_weapon.weapon_id, int(current_weapon.mag), int(current_weapon.reserve))


func _handle_weapons(delta: float) -> void:
        if current_weapon == null or not alive:
                return
        if in_fire:
                current_weapon.try_fire()
        current_weapon.tick(delta)


## ------------------------------------------------------------------ granadas
func _try_throw_grenade(gtype: int) -> void:
        if not alive or not _is_authority() or throw_cooldown > 0.0:
                return
        if int(grenades.get(gtype, 0)) <= 0:
                if is_local:
                        SoundPlayer.play_ui("denied", -8.0)
                return
        grenades[gtype] = int(grenades[gtype]) - 1
        throw_cooldown = 0.9
        var origin := get_eye_pos()
        var dir := aim_dir()
        var vel := dir * 16.0 + Vector3.UP * 4.0
        var gid := "%d_%d" % [net_id, randi()]
        if is_local:
                GameEvents.local_grenades_changed.emit(grenades)
                SoundPlayer.play_ui("throw")
        var mm: Node = GameEvents.match_manager
        if mm != null:
                mm.throw_grenade(gtype, origin, vel, gid, net_id)


## ------------------------------------------------------------------ C4
func _drop_c4() -> void:
        if not alive or not has_c4 or not _is_authority():
                return
        has_c4 = false
        if is_local:
                GameEvents.local_c4_changed.emit(false)
        var mm: Node = GameEvents.match_manager
        if mm != null:
                mm.request_drop_c4(net_id, global_position)


func _in_bombsite() -> String:
        for a in _sensor.get_overlapping_areas():
                if a.is_in_group("bombsite"):
                        return str(a.get_meta("site", "A"))
        return ""


func _near_planted_c4() -> bool:
        for a in _sensor.get_overlapping_areas():
                if a.is_in_group("c4_defuse"):
                        return true
        return false


func _handle_use(delta: float) -> void:
        if not alive:
                return
        var mm: Node = GameEvents.match_manager
        if mm == null or mm.mode != Utils.MODE_BOMB:
                return
        # Plantar (T con C4 dentro de la zona).
        if team == Utils.TEAM_T and has_c4 and _in_bombsite() != "" and in_use and is_on_floor():
                _plant_progress += delta / PLANT_TIME
                if is_local:
                        GameEvents.use_progress.emit("plant", _plant_progress)
                if _plant_progress >= 1.0:
                        _plant_progress = 0.0
                        if is_local:
                                GameEvents.use_progress.emit("plant", -1.0)
                        mm.request_plant(net_id, global_position)
                return
        # Desactivar (CT cerca de la bomba plantada).
        if team == Utils.TEAM_CT and _near_planted_c4() and in_use:
                _defuse_progress += delta / DEFUSE_TIME
                if is_local:
                        GameEvents.use_progress.emit("defuse", _defuse_progress)
                if _defuse_progress >= 1.0:
                        _defuse_progress = 0.0
                        if is_local:
                                GameEvents.use_progress.emit("defuse", -1.0)
                        mm.request_defuse(net_id)
                return
        if _plant_progress > 0.0:
                _plant_progress = 0.0
                if is_local:
                        GameEvents.use_progress.emit("plant", -1.0)
        if _defuse_progress > 0.0:
                _defuse_progress = 0.0
                if is_local:
                        GameEvents.use_progress.emit("defuse", -1.0)


func set_has_c4(v: bool) -> void:
        has_c4 = v
        if is_local:
                GameEvents.local_c4_changed.emit(v)


## ------------------------------------------------------------------ vida / dano
## El MatchManager del servidor llama esto en el peer victima.
@rpc("authority", "call_remote", "reliable")
func rpc_damaged(amount: float, from_dir: Vector3, hp: float, arm: float) -> void:
        health = hp
        armor = arm
        if is_local:
                GameEvents.local_health_changed.emit(health, armor)
                GameEvents.damage_local.emit(amount, from_dir)
                SoundPlayer.play_ui("hurt", -6.0)


## Flashbang: el servidor calcula intensidad segun angulo y distancia desde
## la camara del jugador y se la envia a este peer.
@rpc("authority", "call_remote", "reliable")
func rpc_flash(intensity: float) -> void:
        if is_local:
                GameEvents.flash_local.emit(clampf(intensity, 0.0, 1.0))
                SoundPlayer.play_ui("flash", -4.0)


## RIDs a excluir en raycasts de balas (cuerpo + hitboxes propios).
func get_exclude_rids() -> Array:
        var out := [get_rid()]
        for h in _hitboxes:
                out.append(h.get_rid())
        return out


func set_alive_state(a: bool) -> void:
        _set_alive_state(a)


func _set_alive_state(a: bool) -> void:
        alive = a
        _model.visible = a
        visible = a or is_local  # el cuerpo local se oculta (solo ve su viewmodel)
        _collision.set_deferred("disabled", not a)
        for zone in _hitboxes:
                zone.monitorable = a
        if not a and is_local:
                GameEvents.use_progress.emit("plant", -1.0)
                GameEvents.use_progress.emit("defuse", -1.0)


## ------------------------------------------------------------------ red
func _send_state() -> void:
        if multiplayer.multiplayer_peer == null:
                return
        rpc("rpc_state", global_position, look_yaw, look_pitch,
                        in_crouch and is_on_floor(), current_slot, alive)


@rpc("authority", "call_remote", "unreliable")
func rpc_state(pos: Vector3, yaw: float, pitch: float, crouched: bool, slot: int, a: bool) -> void:
        _net_pos = pos
        _net_yaw = yaw
        _net_pitch = pitch
        _net_crouch = crouched
        if current_slot != slot:
                switch_slot(slot)
        if alive != a:
                _set_alive_state(a)


func _interpolate_state(delta: float) -> void:
        var k := minf(1.0, delta * 12.0)
        global_position = global_position.lerp(_net_pos, k)
        look_yaw = lerp_angle(look_yaw, _net_yaw, k)
        look_pitch = lerpf(look_pitch, _net_pitch, k)


func _update_remote_visuals() -> void:
        if _is_authority():
                return
        rotation.y = look_yaw
        _head.rotation.x = clampf(look_pitch, -1.55, 1.55)
        var shape: CapsuleShape3D = _collision.shape
        var target_h := 1.25 if _net_crouch else 1.75
        shape.height = lerpf(shape.height, target_h, 0.2)


## FX de disparo para los demas peers (sonido + bala visual).
@rpc("authority", "call_remote", "unreliable")
func rpc_fire_fx(origin: Vector3, dir: Vector3, weapon_id: String) -> void:
        if _is_authority():
                return
        var sound := "knife" if weapon_id == "knife" else "shot_" + weapon_id
        SoundPlayer.play_at_3d(sound, origin, -4.0)
        if weapon_id == "knife":
                return
        var stats := WeaponDB.get_stats(weapon_id)
        var b: Node3D = BULLET_SCENE.instantiate()
        b.visual_only = true
        b.velocity = dir * float(stats["bullet_speed"])
        b.drop_factor = float(stats["bullet_drop"])
        b.remaining_range = float(stats["range"])
        b.weapon_id = weapon_id
        var scene := get_tree().current_scene
        if scene != null:
                scene.add_child(b)
                b.global_position = origin


## ------------------------------------------------------------------ helpers
func get_eye_pos() -> Vector3:
        return _head.global_position if is_inside_tree() else global_position + Vector3(0, EYE_STAND, 0)


func aim_dir() -> Vector3:
        var b := Basis(Vector3.UP, look_yaw) * Basis(Vector3.RIGHT, look_pitch)
        return b * Vector3(0, 0, -1)


func reset_for_round(pos: Vector3, yaw: float, keep_score: bool = true) -> void:
        global_position = pos
        look_yaw = yaw
        look_pitch = 0.0
        velocity = Vector3.ZERO
        health = 100.0
        armor = 100.0
        grenades = {Utils.GRENADE_HE: 1, Utils.GRENADE_FLASH: 2, Utils.GRENADE_SMOKE: 1}
        _plant_progress = 0.0
        _defuse_progress = 0.0
        _net_pos = pos
        _set_alive_state(true)
        for slot in weapon_nodes:
                weapon_nodes[slot].reset_ammo()
        switch_slot(1)
        if is_local:
                GameEvents.local_health_changed.emit(health, armor)
                GameEvents.local_grenades_changed.emit(grenades)
                GameEvents.local_weapon_changed.emit("rifle", int(weapon_nodes[1].mag), int(weapon_nodes[1].reserve))


func _handle_footsteps(delta: float) -> void:
        if not alive or not is_on_floor():
                return
        var hspeed := Vector2(velocity.x, velocity.z).length()
        if hspeed < 1.5 or (in_crouch and is_local):
                return
        _step_accum += delta * hspeed
        if _step_accum >= 2.2:
                _step_accum = 0.0
                $Footstep.play()


## ------------------------------------------------------------------ construccion visual
var _hitboxes: Array = []

func _build_hitboxes() -> void:
        _hitboxes.clear()
        _hitboxes.append(_make_hitbox("hitbox_head", Utils.ZONE_HEAD, _sphere(0.19), Vector3(0, 1.58, 0)))
        _hitboxes.append(_make_hitbox("hitbox_torso", Utils.ZONE_TORSO, _box(Vector3(0.44, 0.62, 0.34)), Vector3(0, 1.0, 0)))
        _hitboxes.append(_make_hitbox("hitbox_limbs", Utils.ZONE_LIMBS, _box(Vector3(0.52, 0.6, 0.4)), Vector3(0, 0.38, 0)))


func _make_hitbox(nname: String, zone: String, shape: Shape3D, pos: Vector3) -> Area3D:
        var a := Area3D.new()
        a.name = nname
        a.collision_layer = 4
        a.collision_mask = 0
        a.monitoring = false
        a.monitorable = true
        a.add_to_group("hitbox")
        var cs := CollisionShape3D.new()
        cs.shape = shape
        a.add_child(cs)
        add_child(a)
        a.position = pos
        a.set_meta("zone", zone)
        a.set_meta("owner_player", self)
        return a


func _sphere(r: float) -> SphereShape3D:
        var s := SphereShape3D.new()
        s.radius = r
        return s


func _box(size: Vector3) -> BoxShape3D:
        var b := BoxShape3D.new()
        b.size = size
        return b


func _build_model() -> void:
        if _model_built:
                return
        _model_built = true
        Skins.build_character_model(_model, character_id, skin_character, team, skin_backpack)
