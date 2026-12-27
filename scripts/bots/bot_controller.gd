## BotController (solo servidor): IA que usa los MISMOS campos de input del
## Player (in_move, in_fire, look_yaw...) que un humano local, asi el arma,
## el dano y la replicacion funcionan identicas.
##
## Dificultades: Easy / Medium / Hard ajustan tiempo de reaccion, error de
## punteria, ritmo de rafaga, FOV, uso de cobertura (strafe) y punteria a cabeza.
extends Node

const PRESETS := {
        "easy": {
                "reaction": 0.9, "aim_error": 6.0, "burst": 0.35, "pause": 0.9,
                "fov": 100.0, "engage_dist": 40.0, "headshot_aim": 0.0,
                "strafe": 0.0, "move_speed": 0.75,
        },
        "medium": {
                "reaction": 0.5, "aim_error": 2.8, "burst": 0.45, "pause": 0.5,
                "fov": 120.0, "engage_dist": 60.0, "headshot_aim": 0.3,
                "strafe": 0.5, "move_speed": 0.92,
        },
        "hard": {
                "reaction": 0.28, "aim_error": 1.1, "burst": 0.6, "pause": 0.3,
                "fov": 150.0, "engage_dist": 80.0, "headshot_aim": 0.7,
                "strafe": 0.8, "move_speed": 1.0,
        },
}

const RESPAWN_SEEK := 4.0

var player: CharacterBody3D
var difficulty := Utils.DIFF_MEDIUM
var p := {}

var target: CharacterBody3D = null
var reaction_left := 0.0
var burst_left := 0.0
var pause_left := 0.0
var aim_noise := Vector2.ZERO
var noise_timer := 0.0
var last_seen := Vector3.ZERO
var seek_left := 0.0

var path: Array = []
var path_i := 0
var repath_timer := 0.0

var strafe_dir := 1.0
var strafe_timer := 0.0

## Anti-trabado en paredes (v1.6): los bots empujaban contra la geometria
## hasta quedarse clavados. Watchdog: si el input avanza y en STUCK_TIME no
## recorrio STUCK_MIN_DIST, se re-calcula el camino y se busca una direccion
## libre con raycast (evasion de pared)."
var _stuck_clock := 0.0
var _stuck_moved := 0.0
var _stuck_last_pos := Vector3.ZERO
const STUCK_TIME := 1.2
const STUCK_MIN_DIST := 0.45
const PROBE_DIST := 1.4


func _ready() -> void:
        player = get_parent() as CharacterBody3D
        set_difficulty(difficulty)


func set_difficulty(d: String) -> void:
        difficulty = d
        p = PRESETS.get(d, PRESETS[Utils.DIFF_MEDIUM])


func _physics_process(delta: float) -> void:
        if not NetworkManager.is_host():
                return
        if player == null or not player.alive:
                target = null
                return
        var mm: Node = GameEvents.match_manager
        var map: Node = GameEvents.current_map
        if mm == null or map == null:
                return
        if mm.phase == mm.PHASE_FREEZE:
                player.in_move = Vector2.ZERO
                player.in_fire = false
                player.in_use = false
                return
        _sense()
        _update_objective(mm, map, delta)
        _act(delta, mm)
        _unstick_tick(delta, map)


## ------------------------------------------------------------------ percepcion
func _sense() -> void:
        var best: CharacterBody3D = null
        var best_d := 1e9
        var eye: Vector3 = player.get_eye_pos()
        var fwd: Vector3 = player.aim_dir()
        fwd.y = 0.0
        if fwd.length() < 0.01:
                fwd = Vector3(0, 0, -1)
        fwd = fwd.normalized()
        var space := player.get_world_3d().direct_space_state
        for pid in GameEvents.match_manager.actors:
                var a: CharacterBody3D = GameEvents.match_manager.actors[pid]
                if a == player or not a.alive or a.team == player.team:
                        continue
                var d := eye.distance_to(a.global_position)
                if d > float(p["engage_dist"]):
                        continue
                var flat := Vector3(a.global_position.x - eye.x, 0, a.global_position.z - eye.z)
                if flat.length() < 0.01:
                        continue
                flat = flat.normalized()
                if fwd.dot(flat) < cos(deg_to_rad(float(p["fov"]) * 0.5)):
                        continue
                if not Utils.vision_clear(space, eye, a.get_eye_pos()):
                        continue
                if d < best_d:
                        best_d = d
                        best = a
        if best != null and best != target:
                reaction_left = float(p["reaction"])
                burst_left = float(p["burst"])
                pause_left = 0.0
        target = best
        if target != null:
                last_seen = target.global_position
                seek_left = RESPAWN_SEEK


## ------------------------------------------------------------------ objetivos (C4, patrulla)
func _update_objective(mm: Node, map: Node, delta: float) -> void:
        repath_timer -= delta
        if target != null:
                return
        if seek_left > 0.0:
                seek_left -= delta
                if path.is_empty() or repath_timer <= 0.0:
                        repath_timer = 2.0
                        path = map.find_path(player.global_position, last_seen)
                        path_i = 0
                return
        var goal := Vector3.ZERO
        if mm.mode == Utils.MODE_BOMB:
                if player.team == Utils.TEAM_T and player.has_c4 and mm.bomb_state != Utils.BOMB_PLANTED:
                        goal = map.random_site()
                elif mm.bomb_state == Utils.BOMB_PLANTED:
                        goal = mm.bomb_pos
                else:
                        goal = map.random_waypoint()
        else:
                goal = map.random_waypoint()
        if goal != Vector3.ZERO and (path.is_empty() or repath_timer <= 0.0):
                repath_timer = 3.0
                path = map.find_path(player.global_position, goal)
                path_i = 0


## ------------------------------------------------------------------ acciones
func _act(delta: float, mm: Node) -> void:
        player.in_fire = false
        player.in_use = false
        if target != null:
                _combat(delta)
        else:
                # Sin objetivo: nunca queda agachado de la pelea anterior.
                player.in_crouch = false
                _navigate(delta)
                _objective_holds(mm)


func _combat(delta: float) -> void:
        reaction_left -= delta
        noise_timer -= delta
        if noise_timer <= 0.0:
                noise_timer = 0.25
                aim_noise = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * float(p["aim_error"])
        var aim_head: bool = randf() < float(p["headshot_aim"])
        var aim_pos: Vector3 = target.get_eye_pos() if aim_head else target.global_position + Vector3(0, 1.05, 0)
        var to: Vector3 = aim_pos - player.get_eye_pos()
        var flat := Vector2(to.x, to.z).length()
        var desired_yaw := atan2(-to.x, -to.z)
        var desired_pitch := atan2(to.y, maxf(flat, 0.01))
        player.look_yaw = lerp_angle(player.look_yaw, desired_yaw + deg_to_rad(aim_noise.x), minf(1.0, delta * 9.0))
        player.look_pitch = lerpf(player.look_pitch, clampf(desired_pitch + deg_to_rad(aim_noise.y), -1.4, 1.4), minf(1.0, delta * 9.0))
        var yaw_err := absf(wrapf(desired_yaw - player.look_yaw, -PI, PI))
        if yaw_err > deg_to_rad(10.0) or reaction_left > 0.0:
                player.in_move = Vector2.ZERO
                return
        # Strafe (cobertura en movimiento) segun dificultad.
        strafe_timer -= delta
        if strafe_timer <= 0.0:
                strafe_timer = randf_range(0.7, 1.5)
                strafe_dir = 1.0 if randf() < 0.5 else -1.0
                # Crouch tactico: bots medium/hard se AGACHAN mientras disparan
                # (mantienen Ctrl virtual = hold, como un humano). Se levantan
                # al cambiar de rafaga o si el objetivo esta muy cerca.
                var dist := player.global_position.distance_to(target.global_position)
                player.in_crouch = float(p["strafe"]) > 0.3 and dist > 8.0 \
                                and randf() < (0.35 if difficulty == "hard" else 0.2)
        player.in_move = Vector2(strafe_dir * float(p["strafe"]), 0.0)
        # Fuego en rafagas con pausas.
        if pause_left > 0.0:
                pause_left -= delta
        else:
                burst_left -= delta
                player.in_fire = true
                if burst_left <= 0.0:
                        burst_left = float(p["burst"])
                        pause_left = float(p["pause"])
                        player.in_crouch = false  # fin de la rafaga: se levanta


func _navigate(delta: float) -> void:
        if path.is_empty():
                player.in_move = Vector2.ZERO
                return
        var wp: Vector3 = path[path_i]
        var to := wp - player.global_position
        to.y = 0.0
        if to.length() < 1.2:
                path_i += 1
                if path_i >= path.size():
                        path.clear()
                        player.in_move = Vector2.ZERO
                return
        var dir := _steer_clear_wall(to.normalized())
        var desired_yaw := atan2(-dir.x, -dir.z)
        player.look_yaw = lerp_angle(player.look_yaw, desired_yaw, minf(1.0, delta * 6.0))
        player.look_pitch = lerpf(player.look_pitch, 0.0, minf(1.0, delta * 4.0))
        var local := player.global_transform.basis.inverse() * dir
        player.in_move = Vector2(local.x, local.z) * float(p["move_speed"])


## Evasion de pared: rayo al frente a la altura del pecho; si golpea geometria
## a menos de PROBE_DIST, prueba 45/90/-90 grados y usa la direccion libre
## (antes los bots caminaban EMPUJANDO la pared hasta clavarse).
func _steer_clear_wall(dir: Vector3) -> Vector3:
        var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
        var eye: Vector3 = player.get_eye_pos() - Vector3(0, 0.55, 0)
        if not _wall_blocked(space, eye, dir):
                return dir
        for ang in [45.0, -45.0, 80.0, -80.0, 120.0, -120.0]:
                var cand := dir.rotated(Vector3.UP, deg_to_rad(ang)).normalized()
                if not _wall_blocked(space, eye, cand):
                        return cand
        return dir


func _wall_blocked(space: PhysicsDirectSpaceState3D, eye: Vector3, dir: Vector3) -> bool:
        var res := Utils.world_ray(space, eye, eye + dir * PROBE_DIST, [player.get_rid()], true)
        return bool(res.get("hit", false))


## Watchdog anti-trabado: ventana de STUCK_TIME s; si con input de avance el
## desplazamiento real fue menor que STUCK_MIN_DIST -> repath + empujon libre.
func _unstick_tick(delta: float, map: Node) -> void:
        var moving: bool = player.in_move.length_squared() > 0.04
        _stuck_clock += delta
        _stuck_moved += player.global_position.distance_to(_stuck_last_pos)
        _stuck_last_pos = player.global_position
        if _stuck_clock < STUCK_TIME:
                return
        var trapped := moving and _stuck_moved < STUCK_MIN_DIST
        _stuck_clock = 0.0
        _stuck_moved = 0.0
        if not trapped:
                return
        # 1) re-planificar el camino desde la posicion actual.
        repath_timer = 0.0
        path = []
        # 2) empujon hacia la direccion libre mas cercana (despega de la pared).
        var fwd: Vector3 = player.aim_dir()
        fwd.y = 0.0
        if fwd.length_squared() < 0.001:
                fwd = Vector3(0, 0, -1)
        fwd = fwd.normalized()
        var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
        var eye: Vector3 = player.get_eye_pos() - Vector3(0, 0.55, 0)
        var free := Vector3.ZERO
        for ang in [60.0, -60.0, 110.0, -110.0, 165.0, -165.0, 180.0]:
                var cand := fwd.rotated(Vector3.UP, deg_to_rad(ang)).normalized()
                if not _wall_blocked(space, eye, cand):
                        free = cand
                        break
        if free != Vector3.ZERO:
                var local: Vector3 = player.global_transform.basis.inverse() * free
                player.in_move = Vector2(local.x, local.z).limit_length(1.0)
                # dejo el impulso unos frames: bloqueo el repath inmediato.
                repath_timer = 0.4


## Plantar / desactivar C4 cuando corresponde.
func _objective_holds(mm: Node) -> void:
        if mm.mode != Utils.MODE_BOMB:
                return
        if player.team == Utils.TEAM_T and player.has_c4 and mm.bomb_state != Utils.BOMB_PLANTED:
                if player._in_bombsite() != "" and player.is_on_floor():
                        player.in_move = Vector2.ZERO
                        player.in_use = true
        elif player.team == Utils.TEAM_CT and mm.bomb_state == Utils.BOMB_PLANTED and player._near_planted_c4():
                player.in_move = Vector2.ZERO
                player.in_use = true
