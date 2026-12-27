## Player (CharacterBody3D): cuerpo del jugador humano o bot.
##  - Movimiento FPS tactico estilo CS 1.6: correr / caminar / agacharse con
##    chequeo de techo para levantarse / saltar con air-control y conservacion
##    de momentum en el aire.
##  - Armas (rifle / pistola / cuchillo) con retroceso, dispersion y recarga
##    animada (viewmodel + personaje tercera persona, disparo bloqueado).
##  - Modelo tercera persona animado (idle/walk/sprint/jump/fall/crouch/shoot/
##    reload/die) sincronizado para otros jugadores y bots.
##  - Al morir: cadaver visible + suelta loot (armas/granadas/C4) y el jugador
##    local pasa a camara espectador restringida a companeros de equipo.
##  - Camaras: primera persona (viewmodel) y tercera persona (SpringArm3D con
##    colision, cuerpo completo visible y animado), alternables con la tecla V
##    y con modo por defecto configurable en Settings. El disparo sale siempre
##    desde el ojo hacia el centro de la mira (crosshair), con bullet drop.
##  - Spray (tecla T): decal en la superficie apuntada (1 activo por jugador,
##    replicado en red, limpiado entre rondas).
##  - Sincronizacion de red: el peer con autoridad envia su estado a 20 Hz;
##    los peers remotos interpolan.
extends CharacterBody3D

const BULLET_SCENE := preload("res://scenes/weapons/bullet.tscn")
const GRENADE_SCENE := preload("res://scenes/weapons/grenade.tscn")
const CHARACTER_MODEL := preload("res://scripts/gameplay/character_model.gd")

const RUN_SPEED := 5.2
const WALK_SPEED := 2.7
const CROUCH_SPEED := 1.5
const JUMP_VELOCITY := 4.8
const GRAVITY := 14.0
const ACCEL_GROUND := 12.0
const ACCEL_AIR := 3.5
const STATE_RATE := 0.05          # 20 Hz
const PLANT_TIME := 3.2
const DEFUSE_TIME := 10.0
const EYE_STAND := 1.55
const EYE_CROUCH := 1.05
const HEIGHT_STAND := 1.75
const HEIGHT_CROUCH := 1.25
const SPAWN_LIFT := 0.15          # offset vertical anti-clip al respawnear
const SPRAY_RANGE := 5.0
const SPRAY_COOLDOWN := 8.0
const VM_WPOS := Vector3(0.26, -0.22, -0.42)
const VM_WROT := Vector3(0, 4, 0)
## Posicion del viewmodel cuando usa brazos FPS (rig de gdquest): centrado
## bajo la camara (el rig trae su propio offset respecto a la camara).
const VM_WPOS_ARMS := Vector3(0.0, -0.26, 0.02)
const SLOT_SNIPER := 5
const SLOT_SHOTGUN := 4
const BASE_FOV := 90.0
## Lanzamiento de granadas estilo CS: velocidad larga (click izq, arco
## controlado ~22 m) y corta/baja (click der, lob a los pies ~8 m).
const GRENADE_THROW_LONG := Vector3(13.0, 4.4, 0.0)
const GRENADE_THROW_LOB := Vector3(6.6, 2.8, 0.0)
## Gracia anti-superposicion: tras el spawn, la colision jugador-contra-jugador
## queda desactivada 0.3 s para no quedar trabados uno dentro del otro.
const SPAWN_GRACE := 0.3
const LAYER_PLAYERS := 2

# ---------------------------------------------------------------- identidad
var net_id := 0
var player_name := "Player"
var team := Utils.TEAM_CT
var character_id := "op_ct_recon"
var skin_character := "default"
var skin_rifle := "rifle_default"
var skin_pistol := "pistol_default"
var skin_knife := "knife_default"
var skin_grenade := "grenade_default"
var skin_backpack := "bp_none"
var is_bot := false
var difficulty := Utils.DIFF_MEDIUM
var is_local := false

# ---------------------------------------------------------------- estado
var alive := true
var health := 100.0
var armor := 100.0
var has_c4 := false
var has_rifle := true
var has_pistol := true
var has_shotgun := true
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
var has_sniper := true

# ---------------------------------------------------------------- granadas CS
## Granada equipada en la mano (0 = ninguna; en la mano no se dispara, se
## lanza con click izq fuerte o click der corto, estilo CS).
var grenade_equipped := 0
var _grenade_prev_slot := 1
var _grenade_vm: ViewModelArms = null

# ---------------------------------------------------------------- zoom sniper
## 0 = sin zoom, 1 = 1x, 2 = 2x (solo sniper, click derecho alterna).
var zoom_stage := 0
var _zoom_tween: Tween = null

# ---------------------------------------------------------------- espectador
var spectating := false
var _spectate_target: Node = null
var _spectate_free := false

# ---------------------------------------------------------------- camara
## "1p" (primera persona, viewmodel) o "3p" (tercera persona, SpringArm3D).
var camera_mode := "1p"

# ---------------------------------------------------------------- spray
var spray_cooldown := 0.0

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
var _vis_speed := 0.0
var _last_vis_pos := Vector3.ZERO
var _loot_hint_key := ""

@onready var _collision := $Collision
@onready var _head := $Head
@onready var _camera := $Head/Camera
@onready var _viewmodel := $Head/Viewmodel
@onready var _model := $Model
@onready var _sensor := $SiteSensor

var _model_anim: Node = null
var _stand_check: ShapeCast3D = null
var _stuck_check: ShapeCast3D = null
var _loot_sensor: Area3D = null
var _spring: SpringArm3D = null
var _camera3p: Camera3D = null
var _was_on_floor := true
var _sway_look := Vector2.ZERO
var _bob_time := 0.0
var _fall_speed := 0.0
var _spawn_grace_left := 0.0


func _ready() -> void:
        # Shape propio por instancia (para agacharse sin tocar el recurso global).
        _collision.shape = _collision.shape.duplicate()
        # Gracia de spawn tambien en el primer spawn (no solo en respawn).
        _spawn_grace_left = SPAWN_GRACE
        collision_mask = int(collision_mask) & ~LAYER_PLAYERS
        _build_hitboxes()
        _build_stand_check()
        _build_stuck_check()
        _build_loot_sensor()
        _build_third_person_camera()
        _build_model()
        _setup_weapons()
        set_camera_mode(SettingsManager.camera_mode, false)
        if is_local:
                _camera.current = camera_mode == "1p"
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
        character_id = str(info.get("character_id", "op_ct_recon"))
        skin_character = str(info.get("skin_character", "default"))
        skin_rifle = str(info.get("skin_rifle", "rifle_default"))
        skin_pistol = str(info.get("skin_pistol", "pistol_default"))
        skin_knife = str(info.get("skin_knife", "knife_default"))
        skin_grenade = str(info.get("skin_grenade", "grenade_default"))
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
        spray_cooldown = maxf(0.0, spray_cooldown - delta)
        recoil_offset = lerpf(recoil_offset, 0.0, minf(1.0, delta * 8.0))

        if _is_authority():
                if is_local and alive:
                        _read_input()
                        _handle_loot_detection(delta)
                elif is_bot:
                        pass  # bot_controller escribe los campos in_* y look_*
                _handle_movement(delta)
                _handle_weapons(delta)
                _handle_use(delta)
                _handle_footsteps(delta)
                _apply_local_camera(delta)
                if not is_local:
                        # FIX v1.7 "avatar mirando para otro lado": los bots son
                        # autoridad en el host, pero NADIE aplicaba su look_yaw
                        # al cuerpo: el modelo quedaba mirando a -Z mundial
                        # mientras caminaba/disparaba hacia otro lado. El torso
                        # y la cabeza siguen su aim igual que el jugador local.
                        rotation.y = look_yaw
                        _head.rotation.x = clampf(look_pitch + recoil_offset, -1.55, 1.55)
                _send_accum += delta
                if _send_accum >= STATE_RATE:
                        _send_accum = 0.0
                        _send_state()
        else:
                _interpolate_state(delta)
        _update_remote_visuals(delta)
        _update_animation(delta)
        _pose_weapons_3p()
        if is_local and not alive:
                _update_spectator(delta)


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
                # Estilo CS: presionar 1 de nuevo con el rifle en mano alterna al sniper.
                if current_slot == 1 and has_sniper and current_weapon != null \
                                        and str(current_weapon.weapon_id) != "sniper":
                        switch_slot(SLOT_SNIPER)
                elif current_slot == SLOT_SNIPER:
                        switch_slot(1)
                else:
                        switch_slot(1)
        elif Input.is_action_just_pressed("slot2"):
                switch_slot(2)
        elif Input.is_action_just_pressed("slot3"):
                switch_slot(3)
        elif Input.is_action_just_pressed("slot4"):
                switch_slot(SLOT_SHOTGUN)
        elif Input.is_action_just_pressed("next_weapon"):
                _cycle_slot(1)
        elif Input.is_action_just_pressed("prev_weapon"):
                _cycle_slot(-1)
        elif Input.is_action_just_pressed("reload"):
                if current_weapon != null:
                        current_weapon.try_reload()
                        _set_zoom(0)
        elif Input.is_action_just_pressed("grenade_he"):
                equip_grenade(Utils.GRENADE_HE)
        elif Input.is_action_just_pressed("grenade_flash"):
                equip_grenade(Utils.GRENADE_FLASH)
        elif Input.is_action_just_pressed("grenade_smoke"):
                equip_grenade(Utils.GRENADE_SMOKE)
        elif Input.is_action_just_pressed("drop"):
                _drop_c4()
        elif Input.is_action_just_pressed("toggle_camera"):
                toggle_camera_mode()
        elif Input.is_action_just_pressed("spray"):
                _try_spray()
        if grenade_equipped != 0:
                # Granada en mano: click izq = lanzamiento largo, click der = lob corto.
                if Input.is_action_just_pressed("fire"):
                        _throw_equipped(true)
                elif Input.is_action_just_pressed("aim"):
                        _throw_equipped(false)
        else:
                # Cuchillo: click derecho = punalada fuerte (lenta, mas dano).
                if current_weapon != null and bool(current_weapon.stats.get("melee", false)) \
                                        and current_weapon.has_method("try_fire_secondary"):
                        current_weapon.try_fire_secondary()
                # Sniper: SOLO con click derecho EXPLICITO se alterna
                # sin zoom -> 1x -> 2x. Antes faltaba el chequeo de input:
                # el zoom ciclaba solo cada frame al equipar el arma
                # (bug "la mira se activa sola y bugea la camara/UI").
                elif Input.is_action_just_pressed("aim") and current_weapon != null \
                                and bool(current_weapon.stats.get("scope", false)):
                        _set_zoom((zoom_stage + 1) % 3)


func _input_locked() -> bool:
        var mm: Node = GameEvents.match_manager
        return mm != null and mm.phase == mm.PHASE_FREEZE


## ------------------------------------------------------------------ movimiento
func _handle_movement(delta: float) -> void:
        # Agachado permitido tambien en el aire (estilo CS).
        var crouching := in_crouch and alive
        var speed := RUN_SPEED
        if crouching and is_on_floor():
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
                        if _model_anim != null:
                                _model_anim.trigger_action("jump_start")
                        if is_local:
                                SoundPlayer.play_ui("jump", -10.0)
                elif in_jump:
                        in_jump = false
                var target := wish * speed
                velocity.x = lerpf(velocity.x, target.x, minf(1.0, ACCEL_GROUND * delta))
                velocity.z = lerpf(velocity.z, target.z, minf(1.0, ACCEL_GROUND * delta))
        else:
                velocity.y -= GRAVITY * delta
                if wish.length_squared() > 0.01:
                        # Air-control estilo CS: correccion lateral sin perder momentum.
                        velocity.x = lerpf(velocity.x, wish.x * speed, minf(1.0, ACCEL_AIR * delta))
                        velocity.z = lerpf(velocity.z, wish.z * speed, minf(1.0, ACCEL_AIR * delta))
                # Sin input en el aire se conserva el momentum (no se frena).

        move_and_slide()
        _update_crouch(crouching, delta)
        _update_spawn_grace(delta)
        # Sonido de aterrizaje (solo si la caida fue apreciable).
        if is_local and alive and not _was_on_floor and is_on_floor():
                SoundPlayer.play_ui("land", -8.0)
        _was_on_floor = is_on_floor()


## Gracia de spawn: ignora colisiones contra otros jugadores durante los
## primeros 0.3 s (evita quedar clavado si nacen en puntos vecinos).
func _update_spawn_grace(delta: float) -> void:
        if _spawn_grace_left <= 0.0:
                return
        _spawn_grace_left = maxf(0.0, _spawn_grace_left - delta)
        var mask := int(collision_mask)
        if _spawn_grace_left > 0.0:
                collision_mask = mask & ~LAYER_PLAYERS
        else:
                collision_mask = mask | LAYER_PLAYERS


func _update_crouch(crouching: bool, delta: float) -> void:
        var shape: CapsuleShape3D = _collision.shape
        var target_h := HEIGHT_CROUCH if crouching else HEIGHT_STAND
        var target_eye := EYE_CROUCH if crouching else EYE_STAND
        # Chequeo de techo: si no hay lugar libre no se puede levantar.
        if crouching == false and shape.height < HEIGHT_STAND - 0.05:
                if _stand_check != null:
                        _stand_check.enabled = true
                        _stand_check.force_shapecast_update()
                        if _stand_check.is_colliding():
                                target_h = shape.height
                                target_eye = lerpf(EYE_CROUCH, EYE_STAND, inverse_lerp(HEIGHT_CROUCH, HEIGHT_STAND, shape.height))
                        _stand_check.enabled = false
        var k := 1.0 - exp(-12.0 * delta)
        shape.height = lerpf(shape.height, target_h, k)
        _collision.position.y = shape.height * 0.5
        _head.position.y = lerpf(_head.position.y, target_eye, k)


func _build_stand_check() -> void:
        _stand_check = ShapeCast3D.new()
        _stand_check.name = "StandCheck"
        var cap := CapsuleShape3D.new()
        cap.radius = 0.33
        cap.height = HEIGHT_STAND - 0.06
        _stand_check.shape = cap
        _stand_check.collision_mask = 1
        _stand_check.position = Vector3(0, HEIGHT_STAND * 0.5 + 0.02, 0)
        _stand_check.enabled = false
        add_child(_stand_check)


## Deteccion de spawn trabado: mismo capsula del cuerpo contra el mundo.
func _build_stuck_check() -> void:
        _stuck_check = ShapeCast3D.new()
        _stuck_check.name = "StuckCheck"
        var cap := CapsuleShape3D.new()
        cap.radius = 0.35
        cap.height = HEIGHT_STAND
        _stuck_check.shape = cap
        _stuck_check.collision_mask = 1
        _stuck_check.position = Vector3(0, HEIGHT_STAND * 0.5, 0)
        _stuck_check.enabled = false
        add_child(_stuck_check)


func _build_loot_sensor() -> void:
        _loot_sensor = Area3D.new()
        _loot_sensor.name = "LootSensor"
        _loot_sensor.collision_layer = 0
        _loot_sensor.collision_mask = 16
        _loot_sensor.monitorable = false
        var cs := CollisionShape3D.new()
        var s := SphereShape3D.new()
        s.radius = 1.2
        cs.shape = s
        _loot_sensor.add_child(cs)
        add_child(_loot_sensor)


func _apply_local_camera(delta: float) -> void:
        if not is_local:
                return
        rotation.y = look_yaw
        _head.rotation.x = clampf(look_pitch + recoil_offset, -1.55, 1.55)
        _update_viewmodel_sway(delta)


## Sway + bob del viewmodel: el arma/brazos siguen la mirada con retardo y
## rebotan al caminar (como el viewmodel de CS). Se aplica al contenedor.
func _update_viewmodel_sway(delta: float) -> void:
        _sway_look = _sway_look.lerp(Vector2.ZERO, minf(1.0, delta * 7.0))
        var sway := Vector3(
                clampf(-_sway_look.y * 0.02, -2.0, 2.0),
                clampf(-_sway_look.x * 0.02, -2.5, 2.5),
                0.0)
        _viewmodel.rotation_degrees = _viewmodel.rotation_degrees.lerp(sway, minf(1.0, delta * 8.0))
        var hspeed := Vector2(velocity.x, velocity.z).length()
        var target_y := 0.0
        if is_on_floor() and hspeed > 0.6 and alive:
                _bob_time += delta * (4.0 + hspeed * 1.1)
                target_y = sin(_bob_time) * 0.006
        else:
                _bob_time = 0.0
        _viewmodel.position.y = lerpf(_viewmodel.position.y, target_y, minf(1.0, delta * 8.0))
        # Sway de caida: los brazos suben un poco al caer.
        _fall_speed = lerpf(_fall_speed, velocity.y, minf(1.0, delta * 4.0))


## ------------------------------------------------------------------ camara 1P/3P
## 3P: SpringArm3D sobre el hombro derecho con colision contra el mundo
## (nunca atraviesa paredes). El arma viewmodel se cuelga de la mano y el
## cuerpo completo queda visible con sus animaciones.
func _build_third_person_camera() -> void:
        if not is_local:
                return  # solo el jugador local necesita camara 3P
        _spring = SpringArm3D.new()
        _spring.name = "Spring3P"
        _spring.spring_length = 2.6
        _spring.margin = 0.25
        _spring.collision_mask = 1          # solo mundo: ignora jugadores/hitboxes
        _spring.position = Vector3(0.38, 0.0, 0.0)
        _head.add_child(_spring)
        _camera3p = Camera3D.new()
        _camera3p.name = "Camera3P"
        _camera3p.fov = 80.0
        _camera3p.near = 0.05
        _spring.add_child(_camera3p)
        _camera3p.current = false


func toggle_camera_mode() -> void:
        set_camera_mode("3p" if camera_mode == "1p" else "1p", true)


func set_camera_mode(mode: String, save := true) -> void:
        camera_mode = "3p" if mode == "3p" else "1p"
        _apply_camera_mode()
        if save and is_local:
                SettingsManager.set_camera_mode(camera_mode)
                GameEvents.camera_mode_changed.emit(camera_mode)


func _apply_camera_mode() -> void:
        if _spring == null:
                return
        if is_local:
                _camera.current = alive and camera_mode == "1p"
                if _camera3p != null:
                        _camera3p.current = alive and camera_mode == "3p"
                _viewmodel.visible = alive and camera_mode == "1p" and zoom_stage == 0
                # Cada arma cambia entre pose de viewmodel (brazos) y pose mundo.
                for s in weapon_nodes:
                        var wp: Node3D = weapon_nodes[s]
                        if wp.has_method("set_viewmodel_mode"):
                                wp.set_viewmodel_mode(camera_mode == "1p")
                        if camera_mode == "1p":
                                wp.position = VM_WPOS_ARMS
                                wp.rotation_degrees = Vector3.ZERO
                        else:
                                wp.scale = Vector3.ONE
        _model.visible = alive and (not is_local or camera_mode == "3p")
        _mount_weapons(camera_mode == "3p")


## ------------------------------------------------------------------ pose 3P del arma
## Determinista y a prueba de rigs: el arma montada en la mano derecha sigue
## la DIRECCION DE MIRA del actor (yaw + pitch), con la EMPUNADURA (pivot del
## modelo, GripPoint) clavada en la mano y el canion apuntando siempre al
## frente (nunca hacia el jugador). Esto corrige el "arma al reves" en 3P
## aunque el rig anime la muneca con convenciones de ejes distintas.
const WEAPON_3P_SCALE := 0.62

func _pose_weapons_3p() -> void:
        if not alive:
                return
        var pitch := clampf(look_pitch, -1.1, 1.1)
        for slot in weapon_nodes:
                var w: Node3D = weapon_nodes[slot]
                if w == null or not is_instance_valid(w) or not w.visible:
                        continue
                var att := w.get_parent() as BoneAttachment3D
                if att == null:
                        continue  # en viewmodel 1P el padre no es un hueso
                var desired := Basis(Vector3.UP, look_yaw) * Basis(Vector3.RIGHT, pitch)
                var parent_basis: Basis = att.global_transform.basis.orthonormalized()
                var parent_scale: float = maxf(absf(att.global_transform.basis.get_scale().x), 0.0001)
                var local_rot: Basis = parent_basis.inverse() * desired
                # La mano derecha agarra la EMPUNADURA (pivot del arma): el arma
                # se apoya apenas adelante y abajo de la muneca (porte natural).
                var target_origin: Vector3 = att.global_position + desired * Vector3(0.02, -0.03, 0.10)
                var local_pos: Vector3 = att.global_transform.affine_inverse() * target_origin
                var s := WEAPON_3P_SCALE / parent_scale
                w.transform = Transform3D(Basis(local_rot.x.normalized() * s,
                                local_rot.y.normalized() * s, local_rot.z.normalized() * s), local_pos)


## ------------------------------------------------------------------ zoom sniper
## Click derecho con sniper: sin zoom -> 1x -> 2x -> sin zoom. Aplica FOV a
## la camara activa, oculta el viewmodel (el HUD dibuja la mira) y baja la
## sensibilidad. El disparo/recarga/cambio de arma sacan el zoom.
func _set_zoom(stage: int) -> void:
        if current_weapon == null or not bool(current_weapon.stats.get("scope", false)):
                stage = 0
        if zoom_stage == stage:
                _apply_zoom()
                return
        zoom_stage = clampi(stage, 0, 2)
        _apply_zoom()


func _apply_zoom() -> void:
        var target_fov := BASE_FOV
        if zoom_stage > 0 and current_weapon != null:
                var fovs: Array = current_weapon.stats.get("zoom_fovs", [65.0, 24.0])
                var idx := mini(zoom_stage - 1, fovs.size() - 1)
                target_fov = float(fovs[maxi(idx, 0)])
        if _zoom_tween != null and _zoom_tween.is_valid():
                _zoom_tween.kill()
        _zoom_tween = create_tween()
        _zoom_tween.set_parallel(true)
        _zoom_tween.tween_property(_camera, "fov", target_fov, 0.11)
        if _camera3p != null:
                _zoom_tween.tween_property(_camera3p, "fov", target_fov, 0.11)
        if is_local:
                _viewmodel.visible = alive and camera_mode == "1p" and zoom_stage == 0


## Monta las armas en el viewmodel (1P) o en la mano del personaje (3P).
func _mount_weapons(to_model: bool) -> void:
        if not is_local:
                return
        for slot in weapon_nodes:
                var w: Node3D = weapon_nodes[slot]
                if to_model:
                        var in_model := false
                        var p := w.get_parent()
                        while p != null:
                                if p == _model_anim or p == _model:
                                        in_model = true
                                        break
                                p = p.get_parent()
                        if in_model:
                                continue
                        if w.has_method("set_viewmodel_mode"):
                                w.set_viewmodel_mode(false)
                        var attached := false
                        if _model_anim != null and _model_anim.has_method("attach_to_right_hand"):
                                attached = _model_anim.attach_to_right_hand(w)
                        if not attached:
                                _model.add_child(w)
                                w.position = Vector3(0.28, 1.05, -0.25)
                else:
                        if w.get_parent() != _viewmodel:
                                if w.get_parent() != null:
                                        w.get_parent().remove_child(w)
                                _viewmodel.add_child(w)
                        if w.has_method("set_viewmodel_mode"):
                                w.set_viewmodel_mode(true)
                        w.scale = Vector3.ONE
                        w.position = VM_WPOS_ARMS
                        w.rotation_degrees = Vector3.ZERO
                        w.set_viewmodel_shadows(false)


## ------------------------------------------------------------------ mouse look
func _unhandled_input(event: InputEvent) -> void:
        if not is_local:
                return
        if spectating and not alive:
                # Ciclar objetivos con clicks mientras se especta.
                if event is InputEventMouseButton and event.pressed:
                        if event.button_index == MOUSE_BUTTON_LEFT:
                                _cycle_spectate(1)
                        elif event.button_index == MOUSE_BUTTON_RIGHT:
                                _cycle_spectate(-1)
                return
        if not alive:
                return
        if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
                var s := 0.0022 * SettingsManager.sensitivity
                # Apuntando con la mira telescopica: sensibilidad reducida por nivel.
                if zoom_stage > 0 and current_weapon != null:
                        var zs: Array = current_weapon.stats.get("zoom_sens", [0.55, 0.3])
                        var idx := mini(zoom_stage - 1, zs.size() - 1)
                        s *= float(zs[maxi(idx, 0)])
                look_yaw = wrapf(look_yaw - event.relative.x * s, -PI, PI)
                look_pitch = clampf(look_pitch - event.relative.y * s, -1.55, 1.55)
                # Acumulador para el sway del viewmodel (brazos/arma siguen la mirada).
                _sway_look = (_sway_look + event.relative * 0.5).limit_length(40.0)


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
                SLOT_SHOTGUN: preload("res://scenes/weapons/weapon_shotgun.tscn"),
                SLOT_SNIPER: preload("res://scenes/weapons/weapon_sniper.tscn"),
        }
        var skins := {1: skin_rifle, 2: skin_pistol, 3: skin_knife,
                        SLOT_SHOTGUN: skin_rifle, SLOT_SNIPER: skin_rifle}
        var ids := {1: "rifle", 2: "pistol", 3: "knife", SLOT_SHOTGUN: "shotgun", SLOT_SNIPER: "sniper"}
        for slot in scenes:
                var w: Node3D = scenes[slot].instantiate()
                w.weapon_id = ids[slot]
                holder.add_child(w)
                if is_local:
                        w.position = VM_WPOS_ARMS
                        w.rotation_degrees = Vector3.ZERO
                        w.set_viewmodel_shadows(false)
                else:
                        w.position = Vector3(0.28, 0.22, -0.12)
                w.setup(self, skins[slot])
                w.visible = slot == 1
                weapon_nodes[slot] = w
        # En tercera persona, colgar el arma de la mano derecha del personaje.
        if not is_local and _model_anim != null:
                for slot in [1, 2, 3, SLOT_SHOTGUN, SLOT_SNIPER]:
                        var wp: Node3D = weapon_nodes[slot]
                        _model_anim.attach_to_right_hand(wp)
        current_slot = 1
        current_weapon = weapon_nodes[1]
        if is_local:
                GameEvents.local_weapon_changed.emit("rifle", int(current_weapon.mag), int(current_weapon.reserve))
                # El jugador local arranca en el modo de camara guardado en Settings.
                if camera_mode == "3p":
                        _mount_weapons(true)


func switch_slot(slot: int) -> void:
        if not alive or not weapon_nodes.has(slot) or current_slot == slot:
                return
        if slot == 1 and not has_rifle:
                return
        if slot == 2 and not has_pistol:
                return
        if slot == SLOT_SHOTGUN and not has_shotgun:
                return
        if slot == SLOT_SNIPER and not has_sniper:
                return
        for s in weapon_nodes:
                weapon_nodes[s].visible = s == slot
        current_slot = slot
        current_weapon = weapon_nodes[slot]
        if is_local:
                SoundPlayer.play_ui("weapon_change", -8.0)
                if current_weapon.has_method("notify_local_draw"):
                        current_weapon.notify_local_draw()
                if current_weapon != null:
                        GameEvents.local_weapon_changed.emit(current_weapon.weapon_id, int(current_weapon.mag), int(current_weapon.reserve))
        _set_zoom(0)


## Cicla entre los slots disponibles (rueda del mouse).
func _cycle_slot(dir: int) -> void:
        var order: Array = [1]
        if has_sniper:
                order.append(SLOT_SNIPER)
        if has_shotgun:
                order.append(SLOT_SHOTGUN)
        order.append_array([2, 3])
        var idx := order.find(current_slot)
        idx = (idx + dir + order.size()) % order.size() if idx >= 0 else 0
        switch_slot(int(order[idx]))


## Disponibilidad de slots (loot). slot 1 = rifle, slot 2 = pistola,
## SLOT_SHOTGUN = escopeta (looteable igual que el rifle).
func set_slot_availability(slot: int, available: bool) -> void:
        if slot == 1:
                has_rifle = available
        elif slot == 2:
                has_pistol = available
        elif slot == SLOT_SHOTGUN:
                has_shotgun = available
        else:
                return
        var w: Node3D = weapon_nodes.get(slot)
        if w != null:
                w.visible = available and current_slot == slot
        if not available and current_slot == slot:
                _force_slot(3)


func _force_slot(slot: int) -> void:
        if not weapon_nodes.has(slot):
                return
        for s in weapon_nodes:
                weapon_nodes[s].visible = s == slot
        current_slot = slot
        current_weapon = weapon_nodes[slot]
        if is_local and current_weapon != null:
                GameEvents.local_weapon_changed.emit(current_weapon.weapon_id, int(current_weapon.mag), int(current_weapon.reserve))


func weapon_flags() -> int:
        var f := 0
        if has_rifle:
                f |= 1
        if has_pistol:
                f |= 2
        if has_sniper:
                f |= 4
        if has_shotgun:
                f |= 8
        return f


func _handle_weapons(delta: float) -> void:
        if not alive:
                return
        # Con granada en mano no se dispara el arma (solo se lanza la granada).
        if grenade_equipped != 0:
                return
        if current_weapon == null:
                return
        if in_fire:
                var fired: bool = current_weapon.try_fire()
                # El sniper pierde el zoom al disparar (como el AWP).
                if fired and bool(current_weapon.stats.get("scope", false)):
                        _set_zoom(0)
        current_weapon.tick(delta)


## ------------------------------------------------------------------ granadas CS
## La granada se EQUIPA (4/5/6) y se lanza con click: izq largo, der lob.
func equip_grenade(gtype: int) -> void:
        if not alive or not _is_authority() or throw_cooldown > 0.0:
                return
        if int(grenades.get(gtype, 0)) <= 0:
                if is_local:
                        SoundPlayer.play_ui("denied", -8.0)
                return
        if grenade_equipped == gtype:
                return
        grenade_equipped = gtype
        if current_weapon != null:
                _grenade_prev_slot = current_slot
        _set_zoom(0)
        if is_local:
                SoundPlayer.play_ui("pin_pull", -8.0, randf_range(0.95, 1.05))
                for s in weapon_nodes:
                        weapon_nodes[s].visible = false
                _build_grenade_vm()
                if _grenade_vm != null:
                        _grenade_vm.visible = true
                GameEvents.local_weapon_changed.emit(_grenade_id(gtype), int(grenades[gtype]), 0)


## Lanza la granada equipada. long = click izq (tiro fuerte y alto),
## false = click der (lob corto y bajo, para tirar por ventanas/second line).
func _throw_equipped(long: bool) -> void:
        if not alive or not _is_authority() or grenade_equipped == 0 or throw_cooldown > 0.0:
                return
        var gtype := grenade_equipped
        grenades[gtype] = int(grenades[gtype]) - 1
        throw_cooldown = 0.9
        var origin := get_eye_pos()
        var dir := aim_dir()
        var vel := dir * GRENADE_THROW_LONG.x + Vector3.UP * GRENADE_THROW_LONG.y
        if not long:
                vel = dir * GRENADE_THROW_LOB.x + Vector3.UP * GRENADE_THROW_LOB.y
        var gid := "%d_%d" % [net_id, randi()]
        if is_local:
                GameEvents.local_grenades_changed.emit(grenades)
                SoundPlayer.play_ui("throw", -6.0, randf_range(0.95, 1.05))
                if _grenade_vm != null:
                        _grenade_vm.visible = false
        var mm: Node = GameEvents.match_manager
        if mm != null:
                mm.throw_grenade(gtype, origin, vel, gid, net_id)
        grenade_equipped = 0
        # Vuelve al arma previa tras el gesto de lanzamiento.
        var prev := _grenade_prev_slot
        get_tree().create_timer(0.4).timeout.connect(func() -> void:
                if is_local and alive and grenade_equipped == 0 and weapon_nodes.has(prev):
                        switch_slot(prev))


func _grenade_id(gtype: int) -> String:
        match gtype:
                Utils.GRENADE_FLASH:
                        return "grenade_flash"
                Utils.GRENADE_SMOKE:
                        return "grenade_smoke"
        return "grenade_he"


## Viewmodel de granada: rig de brazos + modelo realista (TinyStrike) en la
## mano. Se reconstruye el modelo en cada equip (HE / flash / smoke). Si el
## rig todavia no esta ready, el modelo se cuelga cuando emita rig_ready.
func _build_grenade_vm() -> void:
        if _grenade_vm == null:
                _grenade_vm = ViewModelArms.new()
                _grenade_vm.name = "GrenadeVM"
                _viewmodel.add_child(_grenade_vm)
        _grenade_vm.position = VM_WPOS_ARMS
        _grenade_vm.visible = true
        if _grenade_vm.is_node_ready():
                _attach_grenade_model()
        else:
                if not _grenade_vm.rig_ready.is_connected(_attach_grenade_model):
                        _grenade_vm.rig_ready.connect(_attach_grenade_model)
        _grenade_vm.draw()


func _attach_grenade_model() -> void:
        if _grenade_vm == null:
                return
        var slot: Node3D = _grenade_vm.gun_slot()
        if slot == null:
                return
        var holder := slot.get_node_or_null("GrenadeHolder") as Node3D
        if holder == null:
                holder = Node3D.new()
                holder.name = "GrenadeHolder"
                slot.add_child(holder)
        for c in holder.get_children():
                c.queue_free()
        var suffix := "hegrenade"
        if grenade_equipped == Utils.GRENADE_FLASH:
                suffix = "flashbang"
        elif grenade_equipped == Utils.GRENADE_SMOKE:
                suffix = "smokegrenade"
        var model_path := "res://assets/models/weapons/vm_%s.glb" % suffix
        if ResourceLoader.exists(model_path):
                var inst: Node3D = load(model_path).instantiate()
                inst.scale = Vector3.ONE * 0.9
                holder.add_child(inst)
                inst.position = Vector3(0, 0.10, 0.10)
                Skins.tint_grenade_meshes(inst, skin_grenade)


func add_grenades(counts: Dictionary) -> Dictionary:
        ## Suma granadas respetando el maximo por tipo; devuelve lo NO recogido.
        var max_he := 1
        var max_flash := 2
        var max_smoke := 1
        var left := {}
        for t in counts:
                var cap := max_he
                if int(t) == Utils.GRENADE_FLASH:
                        cap = max_flash
                elif int(t) == Utils.GRENADE_SMOKE:
                        cap = max_smoke
                var cur := int(grenades.get(int(t), 0))
                var want := int(counts[t])
                var add := clampi(want, 0, maxi(0, cap - cur))
                if add > 0:
                        grenades[int(t)] = cur + add
                if want - add > 0:
                        left[int(t)] = want - add
        if is_local:
                GameEvents.local_grenades_changed.emit(grenades)
        return left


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


## ------------------------------------------------------------------ spray (T)
## Decal sobre la superficie apuntada. El servidor valida y replica; cada
## jugador tiene SOLO 1 spray activo (el nuevo reemplaza al anterior) y se
## limpian al reiniciar la ronda.
func _try_spray() -> void:
        if not alive or not _is_authority() or spray_cooldown > 0.0:
                if is_local and spray_cooldown > 0.0:
                        SoundPlayer.play_ui("denied", -10.0)
                return
        var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
        var origin := get_eye_pos()
        var to := origin + aim_dir() * SPRAY_RANGE
        var res := Utils.world_ray(space, origin, to, get_exclude_rids(), true)
        if not bool(res["hit"]):
                return
        spray_cooldown = SPRAY_COOLDOWN
        var normal: Vector3 = res["normal"] if res.has("normal") else Vector3.UP
        var mm: Node = GameEvents.match_manager
        if mm != null:
                mm.request_spray(net_id, res["pos"] + normal * 0.02, normal,
                                SettingsManager.spray_id)
                if is_local:
                        SoundPlayer.play_ui("ui_click", -8.0)


## ------------------------------------------------------------------ loot
## Deteccion local (el peer conoce su posicion real); el servidor valida.
func _handle_loot_detection(_delta: float) -> void:
        var mm: Node = GameEvents.match_manager
        if mm == null or not alive or _loot_sensor == null:
                return
        var best: Node = null
        var best_d := 1e9
        for a in _loot_sensor.get_overlapping_areas():
                if a.is_in_group("loot") and a.has_method("loot_info"):
                        var d := global_position.distance_squared_to(a.global_position)
                        if d < best_d:
                                best_d = d
                                best = a
        var hint := ""
        if best != null:
                var info: Dictionary = best.loot_info()
                var kind := str(info.get("kind", ""))
                var want_auto := false
                var want_swap := false
                if kind == "rifle":
                        want_auto = not has_rifle
                        want_swap = has_rifle
                elif kind == "pistol":
                        want_auto = not has_pistol
                        want_swap = has_pistol
                elif kind.begins_with("grenade_"):
                        var gcount := int(info.get("count", 0))
                        var cur := int(grenades.get(_grenade_kind_int(kind), 0))
                        var cap := 1
                        if kind == "grenade_flash":
                                cap = 2
                        want_auto = gcount > 0 and cur < cap
                if want_auto:
                        mm.request_loot_pickup(str(info.get("id", "")), false)
                        # Prompt flotante [E] con el NOMBRE del item (tambien se
                        # puede tomar con E, aunque el slot libre lo toma al pasar).
                        hint = TranslationServer.translate("LOOT_PICKUP_PROMPT") % _loot_display_name(kind)
                elif want_swap:
                        hint = TranslationServer.translate("LOOT_SWAP_PROMPT") % _loot_display_name(kind)
                        if Input.is_action_just_pressed("use"):
                                mm.request_loot_pickup(str(info.get("id", "")), true)
        if hint != _loot_hint_key:
                _loot_hint_key = hint
                GameEvents.loot_hint.emit(hint)


## Nombre visible del item de loot para el prompt del HUD.
func _loot_display_name(kind: String) -> String:
        match kind:
                "rifle":
                        return WeaponDB.display_name("rifle")
                "pistol":
                        return WeaponDB.display_name("pistol")
                "grenade_he":
                        return WeaponDB.display_name("he_grenade")
                "grenade_flash":
                        return WeaponDB.display_name("flashbang")
                "grenade_smoke":
                        return WeaponDB.display_name("smoke_grenade")
                "c4":
                        return WeaponDB.display_name("c4")
        return kind


static func _grenade_kind_int(kind: String) -> int:
        match kind:
                "grenade_flash":
                        return Utils.GRENADE_FLASH
                "grenade_smoke":
                        return Utils.GRENADE_SMOKE
        return Utils.GRENADE_HE


## Aplica el resultado de un pickup broadcast por el servidor.
func apply_loot_result(result: Dictionary) -> void:
        var kind := str(result.get("kind", ""))
        match kind:
                "rifle":
                        set_slot_availability(1, true)
                "pistol":
                        set_slot_availability(2, true)
                "grenade_he", "grenade_flash", "grenade_smoke":
                        pass
        if bool(result.get("lost_rifle", false)):
                set_slot_availability(1, false)
        if bool(result.get("lost_pistol", false)):
                set_slot_availability(2, false)
        if bool(result.get("c4", false)):
                set_has_c4(true)
        var gi: Dictionary = result.get("grenades", {})
        if not gi.is_empty():
                add_grenades(gi)
        if is_local and kind != "":
                # Recogida tactica: foley + animacion de recogida en el
                # viewmodel (el arma nueva sale con gesto de dibujado).
                SoundPlayer.play_ui("foley/switch", -6.0, randf_range(0.95, 1.05))
                var cw: Node3D = current_weapon
                if cw != null and is_instance_valid(cw) and cw.has_method("notify_local_draw"):
                        cw.notify_local_draw()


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
        apply_flash_local(intensity)


## Aplica el flash EN ESTE peer. Los peers remotos lo reciben via rpc_flash;
## el jugador local del HOST se aplica DIRECTO (el rpc del host a si mismo
## con call_remote no se entrega: por eso el flashbang no flasheaba offline).
func apply_flash_local(intensity: float) -> void:
        if not is_local:
                return
        var f := clampf(intensity, 0.0, 1.0)
        GameEvents.flash_local.emit(f)
        SoundPlayer.play_ui("flash", -4.0)
        if f > 0.5:
                SoundPlayer.play_ui("tinnitus", -8.0 + f * 4.0)


## Dano: entrega el rpc a los peers remotos y aplica DIRECTO al jugador local
## del host (misma correccion que el flash).
func notify_victim_damage(amount: float, from_dir: Vector3, hp: float, arm: float) -> void:
        if is_local:
                rpc_damaged(amount, from_dir, hp, arm)
        else:
                rpc("rpc_damaged", amount, from_dir, hp, arm)


## RIDs a excluir en raycasts de balas (cuerpo + hitboxes propios).
func get_exclude_rids() -> Array:
        var out := [get_rid()]
        for h in _hitboxes:
                out.append(h.get_rid())
        return out


func set_alive_state(a: bool) -> void:
        _set_alive_state(a)


func _set_alive_state(a: bool) -> void:
        var was_alive := alive
        alive = a
        # En 1P el cuerpo local se oculta (solo ve su viewmodel); en 3P se ve
        # el personaje completo con sus animaciones.
        _model.visible = a and (not is_local or camera_mode == "3p")
        visible = a or is_local
        _collision.set_deferred("disabled", not a)
        for zone in _hitboxes:
                zone.monitorable = a
        if _model_anim != null:
                if not a and was_alive:
                        _model_anim.play_death()
        if is_local:
                if not a:
                        _set_zoom(0)
                        grenade_equipped = 0
                        if _grenade_vm != null:
                                _grenade_vm.visible = false
                # Muerto: la camara espectador usa _camera (top_level) -> siempre activa.
                _camera.current = not a or camera_mode == "1p"
                if _camera3p != null:
                        _camera3p.current = a and camera_mode == "3p"
                _viewmodel.visible = a and camera_mode == "1p" and zoom_stage == 0
        if not a and was_alive:
                if is_local:
                        GameEvents.use_progress.emit("plant", -1.0)
                        GameEvents.use_progress.emit("defuse", -1.0)
                        _start_spectate()
        else:
                _stop_spectate()


## ------------------------------------------------------------------ espectador
func _start_spectate() -> void:
        if not is_local or spectating:
                return
        spectating = true
        _spectate_free = false
        _spectate_target = null
        _camera.top_level = true
        _cycle_spectate(1)


func _stop_spectate() -> void:
        if not spectating:
                return
        spectating = false
        _spectate_target = null
        _camera.top_level = false
        _camera.position = Vector3.ZERO
        _camera.rotation = Vector3.ZERO
        GameEvents.spectate_active = false
        GameEvents.spectate_info = {}


func _team_living_teammates() -> Array:
        var mm: Node = GameEvents.match_manager
        var out: Array = []
        if mm == null:
                return out
        for pid in mm.actors:
                var a: Node = mm.actors[pid]
                if a != self and a.team == team and a.alive:
                        out.append(a)
        out.sort_custom(func(x: Node, y: Node) -> bool: return x.net_id < y.net_id)
        return out


func _cycle_spectate(dir: int) -> void:
        var mates := _team_living_teammates()
        if mates.is_empty():
                # Nadie vivo del equipo: camara libre en el punto de muerte.
                _spectate_free = true
                _spectate_target = null
                GameEvents.spectate_active = true
                GameEvents.spectate_info = {"free": true}
                return
        var idx := mates.find(_spectate_target)
        idx = (idx + dir + mates.size()) % mates.size() if idx >= 0 else 0
        _spectate_free = false
        _spectate_target = mates[idx]
        GameEvents.spectate_active = true


func _update_spectator(delta: float) -> void:
        if not spectating:
                return
        if Input.is_action_just_pressed("spectate_next"):
                _cycle_spectate(1)
        elif Input.is_action_just_pressed("spectate_prev"):
                _cycle_spectate(-1)
        if not _spectate_free and _spectate_target != null:
                if not is_instance_valid(_spectate_target) or not _spectate_target.alive:
                        _cycle_spectate(1)
                        if _spectate_free:
                                return
                if _spectate_target != null:
                        var t: Node3D = _spectate_target as Node3D
                        var eye: Vector3 = t.global_position + Vector3(0, EYE_STAND * 0.85, 0)
                        var back: Vector3 = t.aim_dir() * -1.0
                        var cam_pos: Vector3 = eye + back * 2.6 + Vector3(0, 0.5, 0)
                        _camera.global_position = _camera.global_position.lerp(cam_pos, minf(1.0, delta * 6.0))
                        _camera.look_at(eye + Vector3(0, 0.2, 0), Vector3.UP)
                        GameEvents.spectate_info = {
                                "name": t.player_name,
                                "hp": int(t.health),
                                "weapon": WeaponDB.display_name(str(t.current_weapon.weapon_id)) if t.current_weapon != null else "-",
                        }
        elif _spectate_free:
                # Camara libre con mouse look.
                rotation.y = look_yaw
                _camera.rotation = Vector3(look_pitch, 0.0, 0.0)
                GameEvents.spectate_info = {"free": true}


## ------------------------------------------------------------------ animacion
func _update_animation(delta: float) -> void:
        if _model_anim == null or not _model.visible:
                return
        var speed := 0.0
        var on_floor := is_on_floor()
        var crouched := false
        if _is_authority():
                speed = Vector2(velocity.x, velocity.z).length()
                crouched = in_crouch and on_floor
        else:
                speed = _vis_speed
                crouched = _net_crouch
        _model_anim.update_animation(delta, speed, on_floor, crouched)


func play_character_action(action: String) -> void:
        if _model_anim != null:
                _model_anim.trigger_action(action)


## ------------------------------------------------------------------ red
func _send_state() -> void:
        if multiplayer.multiplayer_peer == null:
                return
        rpc("rpc_state", global_position, look_yaw, look_pitch,
                        in_crouch and is_on_floor(), current_slot, alive, weapon_flags(), _grenade_flags())


## Empaqueta el inventario de granadas para el estado (host lo usa para loot).
func _grenade_flags() -> int:
        var he := clampi(int(grenades.get(Utils.GRENADE_HE, 0)), 0, 1)
        var fl := clampi(int(grenades.get(Utils.GRENADE_FLASH, 0)), 0, 3)
        var sm := clampi(int(grenades.get(Utils.GRENADE_SMOKE, 0)), 0, 1)
        return he | (fl << 1) | (sm << 3)


func _apply_grenade_flags(g: int) -> void:
        grenades[Utils.GRENADE_HE] = (g & 1)
        grenades[Utils.GRENADE_FLASH] = (g >> 1) & 3
        grenades[Utils.GRENADE_SMOKE] = (g >> 3) & 1


@rpc("authority", "call_remote", "unreliable")
func rpc_state(pos: Vector3, yaw: float, pitch: float, crouched: bool, slot: int, a: bool, wflags: int = 7, gflags: int = 7) -> void:
        _net_pos = pos
        _net_yaw = yaw
        _net_pitch = pitch
        _net_crouch = crouched
        _apply_grenade_flags(gflags)
        if int(weapon_flags()) != wflags:
                set_slot_availability(1, (wflags & 1) != 0)
                set_slot_availability(2, (wflags & 2) != 0)
                set_slot_availability(SLOT_SHOTGUN, (wflags & 8) != 0)
        if current_slot != slot and ((slot == 1 and has_rifle) or (slot == 2 and has_pistol)
                        or slot == 3 or (slot == SLOT_SHOTGUN and has_shotgun)
                        or (slot == SLOT_SNIPER and has_sniper)):
                switch_slot(slot)
        if alive != a:
                _set_alive_state(a)


func _interpolate_state(delta: float) -> void:
        var k := minf(1.0, delta * 12.0)
        global_position = global_position.lerp(_net_pos, k)
        look_yaw = lerp_angle(look_yaw, _net_yaw, k)
        look_pitch = lerpf(look_pitch, _net_pitch, k)


func _update_remote_visuals(delta: float) -> void:
        if _is_authority():
                return
        rotation.y = look_yaw
        _head.rotation.x = clampf(look_pitch, -1.55, 1.55)
        var shape: CapsuleShape3D = _collision.shape
        var target_h := HEIGHT_CROUCH if _net_crouch else HEIGHT_STAND
        shape.height = lerpf(shape.height, target_h, 0.2)
        # Velocidad visual para las animaciones de locomocion remotas.
        if delta > 0.0:
                _vis_speed = lerpf(_vis_speed, global_position.distance_to(_last_vis_pos) / delta, 0.5)
        _last_vis_pos = global_position


## FX de disparo para los demas peers (sonido + bala visual + animacion).
@rpc("authority", "call_remote", "unreliable")
func rpc_fire_fx(origin: Vector3, dir: Vector3, weapon_id: String) -> void:
        if _is_authority():
                return
        play_character_action("shoot" if weapon_id != "knife" else "melee")
        if weapon_id == "knife":
                SoundPlayer.play_at_3d("knife_swipe", origin, -4.0)
                return
        # Disparo realista con variante aleatoria y pitch (audible lejos).
        SoundPlayer.play_shot(weapon_id, origin, -4.0)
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
                b.global_position = origin + dir * 0.6


## ------------------------------------------------------------------ helpers
func get_eye_pos() -> Vector3:
        return _head.global_position if is_inside_tree() else global_position + Vector3(0, EYE_STAND, 0)


func aim_dir() -> Vector3:
        var b := Basis(Vector3.UP, look_yaw) * Basis(Vector3.RIGHT, look_pitch)
        return b * Vector3(0, 0, -1)


func reset_for_round(pos: Vector3, yaw: float) -> void:
        ## Respawn completo (nueva ronda o deathmatch): posicion con offset
        ## anti-clip + unstuck, y reset TOTAL de estado para nunca arrastrar
        ## fisica/agachado/recarga/flash/camara de la vida anterior.
        global_position = pos + Vector3(0, SPAWN_LIFT, 0)
        look_yaw = yaw
        look_pitch = 0.0
        velocity = Vector3.ZERO
        # Gracia anti-superposicion: sin colision contra jugadores 0.3 s.
        _spawn_grace_left = SPAWN_GRACE
        collision_mask = int(collision_mask) & ~LAYER_PLAYERS
        health = 100.0
        armor = 100.0
        grenades = {Utils.GRENADE_HE: 1, Utils.GRENADE_FLASH: 2, Utils.GRENADE_SMOKE: 1}
        _plant_progress = 0.0
        _defuse_progress = 0.0
        _net_pos = global_position
        _net_yaw = yaw
        _net_pitch = 0.0
        _vis_speed = 0.0
        _last_vis_pos = global_position
        recoil_offset = 0.0
        throw_cooldown = 0.0
        spray_cooldown = 0.0
        in_move = Vector2.ZERO
        in_jump = false
        in_crouch = false
        in_walk = false
        in_fire = false
        in_use = false
        has_sniper = true
        has_shotgun = true
        grenade_equipped = 0
        zoom_stage = 0
        _sway_look = Vector2.ZERO
        _bob_time = 0.0
        _fall_speed = 0.0
        _was_on_floor = true
        # Agachado: restaurar altura de colision normal SIN interpolar (si el
        # respawn ocurre agachado bajo una cobertura, la capsula queda del tamano
        # incorrecto durante el primer frame y se atraviesa el piso).
        var shape: CapsuleShape3D = _collision.shape
        shape.height = HEIGHT_STAND
        _collision.position.y = HEIGHT_STAND * 0.5
        _head.position.y = EYE_STAND
        # Recarga/municion e inventario de armas completo.
        for slot in weapon_nodes:
                weapon_nodes[slot].reset_ammo()
        set_slot_availability(1, true)
        set_slot_availability(2, true)
        set_slot_availability(SLOT_SHOTGUN, true)
        if _grenade_vm != null:
                _grenade_vm.visible = false
        _unstuck_check()
        _set_alive_state(true)
        if _model_anim != null and _model_anim.has_method("reset_animation"):
                _model_anim.reset_animation()
        _apply_camera_mode()
        # FOV de camara por defecto (por si la vida anterior murio con zoom).
        if _zoom_tween != null and _zoom_tween.is_valid():
                _zoom_tween.kill()
        _camera.fov = BASE_FOV
        if _camera3p != null:
                _camera3p.fov = BASE_FOV
        switch_slot(1)
        if is_local:
                GameEvents.local_health_changed.emit(health, armor)
                GameEvents.local_grenades_changed.emit(grenades)
                GameEvents.local_weapon_changed.emit("rifle", int(weapon_nodes[1].mag), int(weapon_nodes[1].reserve))
                GameEvents.local_respawned.emit()


## Chequeo anti-clipping: si la capsula queda dentro de geometria (spawn
## compartido, piso irregular), sube en pasos hasta quedar libre.
func _unstuck_check() -> void:
        if _stuck_check == null:
                return
        _stuck_check.enabled = true
        var tries := 0
        while tries < 14:
                force_update_transform()
                _stuck_check.force_shapecast_update()
                if not _stuck_check.is_colliding():
                        break
                global_position += Vector3(0, 0.12, 0)
                _net_pos = global_position
                tries += 1
        _stuck_check.enabled = false


func _handle_footsteps(delta: float) -> void:
        if not alive or not is_on_floor():
                return
        var hspeed := Vector2(velocity.x, velocity.z).length()
        if hspeed < 1.5 or (in_crouch and is_local):
                return
        _step_accum += delta * hspeed
        if _step_accum >= 2.2:
                _step_accum = 0.0
                # Pasos realistas: variantes concreto/metal con pitch leve.
                var snd: String = SoundPlayer.STEP_VARIANTS[randi() % SoundPlayer.STEP_VARIANTS.size()]
                SoundPlayer.play_at_3d(snd, global_position, -8.0, 16.0, randf_range(0.92, 1.08))


## ------------------------------------------------------------------ construccion visual
var _hitboxes: Array = []

## Hitboxes por zona del cuerpo (estilo CS:GO). Multiplicadores en
## Utils.ZONE_MULT: head 4.0 (one-shot rifle/sniper) / chest 1.0 /
## stomach 1.15 / arms 0.75 / legs 0.6.
func _build_hitboxes() -> void:
        _hitboxes.clear()
        _hitboxes.append(_make_hitbox("hitbox_head", Utils.ZONE_HEAD, _sphere(0.19), Vector3(0, 1.58, 0)))
        # Torso dividido: pecho (arriba) y estomago/cadera (abajo).
        _hitboxes.append(_make_hitbox("hitbox_chest", Utils.ZONE_CHEST, _box(Vector3(0.44, 0.40, 0.34)), Vector3(0, 1.20, 0)))
        _hitboxes.append(_make_hitbox("hitbox_stomach", Utils.ZONE_STOMACH, _box(Vector3(0.40, 0.34, 0.30)), Vector3(0, 0.86, 0)))
        # Brazos: dos cajones finos a los costados del pecho.
        _hitboxes.append(_make_hitbox("hitbox_arm_l", Utils.ZONE_ARMS, _box(Vector3(0.16, 0.48, 0.30)), Vector3(-0.30, 1.20, 0)))
        _hitboxes.append(_make_hitbox("hitbox_arm_r", Utils.ZONE_ARMS, _box(Vector3(0.16, 0.48, 0.30)), Vector3(0.30, 1.20, 0)))
        # Piernas / pies.
        _hitboxes.append(_make_hitbox("hitbox_legs", Utils.ZONE_LEGS, _box(Vector3(0.50, 0.70, 0.36)), Vector3(0, 0.42, 0)))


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
        _model_anim = CHARACTER_MODEL.new()
        _model.add_child(_model_anim)
        _model_anim.build(character_id, skin_character, team, skin_backpack)

func _find_meshes_rec(n: Node) -> Array:
        var out := []
        if n is MeshInstance3D:
                out.append(n)
        for c in n.get_children():
                out.append_array(_find_meshes_rec(c))
        return out
