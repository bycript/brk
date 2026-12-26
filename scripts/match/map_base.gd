## Mapa base: colecta spawns / sitios de bomba / waypoints (por grupos),
## construye el grafo de navegacion para bots, ajusta graficos bajos y
## crea el MatchManager (mismo node path en todos los peers, requerido por RPC).
##
## Grupos requeridos en cada mapa:
##   spawn_ct / spawn_t  -> Marker3D
##   waypoints           -> Marker3D (grafo de navegacion bots)
##   bombsite_a / bombsite_b -> Area3D con meta "site" (modo bomba)
extends Node3D

const MATCH_MANAGER := preload("res://scripts/match/match_manager.gd")
const MAX_LINK_DIST := 10.0
## Respawn: leve elevacion sobre el marcador para no nacer clavado en el
## piso, y distancia minima entre spawns ocupados (evita nacer dentro de
## otro jugador, que dejaba al peer bugueado sin vision).
const SPAWN_LIFT := 0.15
const SPAWN_MIN_DIST := 2.0
const SPAWN_USED_RADIUS := 1.5

var spawn_points_ct: Array = []
var spawn_points_t: Array = []
var site_centers := {}   # "A"/"B" -> Vector3
var waypoints: Array = []
var nav_links := {}

## Estado de seleccion de spawns (solo host): cursor rotativo por equipo y
## puntos ya usados en la ronda actual.
var _spawn_cursor := {}
var _used_spawns: Array = []


func _ready() -> void:
        GameEvents.current_map = self
        GameEvents.match_manager = null
        _collect()
        _apply_environment()
        call_deferred("_build_nav_graph")
        call_deferred("_bake_navmesh")
        call_deferred("_create_match_manager")


## Intenta hornear el NavigationMesh del mapa (los CSG no siempre aportan
## geometria parseable; los bots usan el grafo de waypoints como base).
func _bake_navmesh() -> void:
        var nav := get_node_or_null("NavRegion") as NavigationRegion3D
        if nav != null:
                nav.bake_navigation_mesh(true)


func _collect() -> void:
        for n in get_tree().get_nodes_in_group("spawn_ct"):
                spawn_points_ct.append((n as Node3D).global_position)
        for n in get_tree().get_nodes_in_group("spawn_t"):
                spawn_points_t.append((n as Node3D).global_position)
        for n in get_tree().get_nodes_in_group("waypoints"):
                waypoints.append((n as Node3D).global_position)
        for n in get_tree().get_nodes_in_group("bombsite_a"):
                site_centers["A"] = (n as Node3D).global_position
        for n in get_tree().get_nodes_in_group("bombsite_b"):
                site_centers["B"] = (n as Node3D).global_position
        var actors := get_node_or_null("Actors")
        if actors == null:
                actors = Node3D.new()
                actors.name = "Actors"
                add_child(actors)


func _apply_environment() -> void:
        SettingsManager.apply_graphics_to_viewport(get_viewport())
        var lights := []
        _find_lights(self, lights)
        for l in lights:
                if SettingsManager.low_graphics:
                        l.shadow_enabled = false
                        l.light_energy *= 1.15


func _find_lights(node: Node, out: Array) -> void:
        if node is DirectionalLight3D:
                out.append(node)
        for c in node.get_children():
                _find_lights(c, out)


func _create_match_manager() -> void:
        if get_node_or_null("MatchManager") == null:
                var mm: Node = MATCH_MANAGER.new()
                mm.name = "MatchManager"
                add_child(mm)


## ------------------------------------------------------------------ navegacion de bots
func _build_nav_graph() -> void:
        nav_links.clear()
        if waypoints.is_empty():
                return
        for i in waypoints.size():
                nav_links[i] = []
        var space := get_world_3d().direct_space_state
        for i in waypoints.size():
                for j in range(i + 1, waypoints.size()):
                        if waypoints[i].distance_to(waypoints[j]) > MAX_LINK_DIST:
                                continue
                        var a: Vector3 = waypoints[i] + Vector3(0, 0.9, 0)
                        var b: Vector3 = waypoints[j] + Vector3(0, 0.9, 0)
                        if Utils.vision_clear(space, a, b):
                                nav_links[i].append(j)
                                nav_links[j].append(i)


func nearest_waypoint_index(pos: Vector3) -> int:
        var best := -1
        var best_d := 1e9
        for i in waypoints.size():
                var d: float = waypoints[i].distance_to(pos)
                if d < best_d:
                        best_d = d
                        best = i
        return best


func find_path(from_pos: Vector3, to_pos: Vector3) -> Array:
        if waypoints.is_empty():
                return [to_pos]
        var s := nearest_waypoint_index(from_pos)
        var g := nearest_waypoint_index(to_pos)
        if s < 0 or g < 0 or s == g:
                return [to_pos]
        var prev := {}
        var queue := [s]
        prev[s] = -1
        while queue.size() > 0:
                var cur: int = queue.pop_front()
                if cur == g:
                        break
                for nb in nav_links.get(cur, []):
                        if not prev.has(nb):
                                prev[nb] = cur
                                queue.append(nb)
        if not prev.has(g):
                return [to_pos]
        var idxs: Array = []
        var c: int = g
        while c != -1:
                idxs.append(c)
                c = int(prev[c])
        idxs.reverse()
        var out: Array = []
        for idx in idxs:
                out.append(waypoints[idx])
        out.append(to_pos)
        return out


func random_waypoint() -> Vector3:
        if waypoints.is_empty():
                return Vector3.ZERO
        return waypoints[randi() % waypoints.size()]


func random_site() -> Vector3:
        if site_centers.is_empty():
                return random_waypoint()
        var keys := site_centers.keys()
        return site_centers[keys[randi() % keys.size()]]


func pick_spawn(team: int) -> Vector3:
        var list := spawn_points_ct if team == Utils.TEAM_CT else spawn_points_t
        if list.is_empty():
                return Vector3(0, SPAWN_LIFT + 1.0, 0)
        ## Seleccion robusta: recorre los puntos desde el cursor rotativo del
        ## equipo, puntua por distancia minima a actores vivos y prioriza los
        ## puntos que nadie uso en esta ronda. Nunca dos spawns consecutivos
        ## iguales ni spawns superpuestos con otros jugadores.
        var cursor := int(_spawn_cursor.get(team, 0))
        var actor_pos := _alive_actor_positions()
        var best_i := cursor % list.size()
        var best_score := -1e9
        for k in list.size():
                var i := (cursor + k) % list.size()
                var p: Vector3 = list[i]
                var d_min := 99.0
                for ap in actor_pos:
                        d_min = minf(d_min, p.distance_to(ap))
                var score: float = minf(d_min, 10.0) * 10.0
                if d_min < SPAWN_MIN_DIST:
                        score -= 50.0  # punto ocupado por otro actor: descartar salvo emergencia
                if _spawn_point_used(p):
                        score -= 1000.0  # ya usado en esta ronda: SIEMPRE peor que uno libre
                score += (list.size() - k) * 0.05
                if score > best_score:
                        best_score = score
                        best_i = i
        _spawn_cursor[team] = (best_i + 1) % list.size()
        var pos: Vector3 = list[best_i]
        _used_spawns.append(pos)
        return pos + Vector3(0, SPAWN_LIFT, 0)


func _spawn_point_used(p: Vector3) -> bool:
        for u in _used_spawns:
                if u.distance_to(p) < SPAWN_USED_RADIUS:
                        return true
        return false


func _alive_actor_positions() -> Array:
        var out: Array = []
        var mm: Node = GameEvents.match_manager
        if mm != null:
                for pid in mm.actors:
                        var a: Node = mm.actors[pid]
                        if a != null and is_instance_valid(a) and a.alive:
                                out.append(a.global_position)
        return out


## Limpia el tracking de spawns: se llama al reiniciar la ronda (host).
func reset_spawn_tracking() -> void:
        _spawn_cursor.clear()
        _used_spawns.clear()
