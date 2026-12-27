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
const HUD_SCENE := "res://scenes/ui/hud.tscn"
const MAX_LINK_DIST := 14.0
## Respawn: leve elevacion sobre el marcador para no nacer clavado en el
## piso, y distancia minima entre spawns ocupados (evita nacer dentro de
## otro jugador, que dejaba al peer bugueado sin vision).
const SPAWN_LIFT := 0.15
const SPAWN_MIN_DIST := 2.0
const SPAWN_USED_RADIUS := 1.5
## Grilla radial de respaldo cuando el marcador elegido queda bloqueado.
const RADIAL_RADII := [1.2, 2.0, 2.8, 3.6]
const RADIAL_DIRS := 8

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
        _ensure_hud()
        _apply_environment()
        _apply_pbr_materials()
        call_deferred("_build_nav_graph")
        call_deferred("_bake_navmesh")
        call_deferred("_create_match_manager")


## El HUD es obligatorio en TODOS los mapas (mira, vida, killfeed...). Si la
## escena no lo instancia, se agrega aqui (de_dustyard y aim_range no lo
## traian: por eso no se veia la mira al jugarlos).
func _ensure_hud() -> void:
        var existing := get_tree().root.find_child("HUD", true, false)
        if existing != null and existing is CanvasLayer:
                return
        if not ResourceLoader.exists(HUD_SCENE):
                return
        var hud: Node = (load(HUD_SCENE) as PackedScene).instantiate()
        hud.name = "HUD"
        add_child(hud)


## ------------------------------------------------------------------ materiales PBR
## Reemplaza los materiales planos por PBR realista (albedo + normal +
## roughness, CC0 de Poly Haven, 1K comprimido). La asignacion es por nombre
## de nodo: Floor/Wall/Crate/Container/Platform/etc. Triplanar para que los
## CSGBox de cualquier tamano mantengan la misma densidad de textura.
const PBR_DIR := "res://assets/textures/pbr/"
const PBR_SETS := {
        "floor": "concrete_floor_painted",
        "wall": "concrete_block_wall_02",
        "wood": "wood_planks_dirt",
        "metal": "corrugated_iron_02",
        "shutter": "painted_metal_shutter",
        "rust": "green_metal_rust",
        "asphalt": "asphalt_floor",
        "site": "chipped_concrete",
        "plywood": "plywood",
        "steel": "rusty_metal_02",
}

var _pbr_cache := {}


func _pbr_material(set_id: String, tint: Color = Color(1, 1, 1), metal := 0.0) -> StandardMaterial3D:
        var key := "%s_%s_%.2f" % [set_id, tint.to_html(), metal]
        if _pbr_cache.has(key):
                return _pbr_cache[key]
        var base := str(PBR_SETS.get(set_id, PBR_SETS["floor"]))
        var m := StandardMaterial3D.new()
        var diff := load(PBR_DIR + base + "_diff_1k.jpg")
        if diff != null:
                m.albedo_texture = diff
        var nor := load(PBR_DIR + base + "_nor_gl_1k.jpg")
        if nor != null:
                m.normal_enabled = true
                m.normal_scale = 1.0
                m.normal_texture = nor
        var rough := load(PBR_DIR + base + "_rough_1k.jpg")
        if rough != null:
                m.roughness_texture = rough
        else:
                m.roughness = 0.9
        m.albedo_color = tint
        m.metallic = metal
        # Triplanar mundial: los CSGBox grandes tilean sin estirarse.
        m.uv1_triplanar = true
        m.uv1_scale = Vector3(0.42, 0.42, 0.42)
        m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
        _pbr_cache[key] = m
        return m


func _apply_pbr_materials() -> void:
        _apply_pbr_recursive(self)


func _apply_pbr_recursive(node: Node) -> void:
        if node is CSGPrimitive3D or node is MeshInstance3D:
                var node_name := str(node.name)
                var lname := node_name.to_lower()
                var mat: StandardMaterial3D = null
                if lname.contains("crate") or lname.contains("box") or lname.contains("caja"):
                        mat = _pbr_material("wood")
                elif lname.contains("container") or lname.contains("contened") \
                                or lname.contains("cargo") or lname.contains("iso"):
                        mat = _pbr_material("metal", Color(1, 1, 1), 0.35)
                elif lname.contains("shutter") or lname.contains("door"):
                        mat = _pbr_material("shutter", Color(1, 1, 1), 0.25)
                elif lname.contains("rust") or lname.contains("pipe") or lname.contains("tuber") \
                                or lname.contains("barrel"):
                        mat = _pbr_material("rust", Color(1, 1, 1), 0.4)
                elif lname.contains("asphalt") or lname.contains("street"):
                        mat = _pbr_material("asphalt")
                elif lname.contains("site") or lname.contains("sitio"):
                        # Sitios de bomba: concreto desgastado con tinte leve por sitio.
                        var tint := Color(1, 1, 1)
                        if lname.contains("a"):
                                tint = Color(1.0, 0.93, 0.86)
                        elif lname.contains("b"):
                                tint = Color(0.87, 0.94, 1.0)
                        mat = _pbr_material("site", tint)
                elif lname.contains("platform") or lname.contains("catwalk") or lname.contains("steel"):
                        mat = _pbr_material("steel", Color(1, 1, 1), 0.45)
                elif lname.contains("floor") or lname.contains("piso") or lname.contains("ground") \
                                or lname.contains("plane"):
                        mat = _pbr_material("floor")
                elif lname.contains("wall") or lname.contains("pared") or lname.contains("ramp"):
                        mat = _pbr_material("wall")
                elif lname.contains("block") or lname.contains("column") or lname.contains("pillar"):
                        mat = _pbr_material("wall", Color(0.92, 0.92, 0.94))
                if mat != null:
                        if node is CSGPrimitive3D:
                                # Los CSG no heredan material_override: usar .material.
                                (node as CSGPrimitive3D).material = mat
                        else:
                                (node as GeometryInstance3D).material_override = mat
        for c in node.get_children():
                _apply_pbr_recursive(c)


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
                else:
                        # Sombras suaves de bajo coste para el look CS:GO.
                        (l as DirectionalLight3D).directional_shadow_max_distance = 60.0
        # Atmosfera realista liviana: tonemap filmico + niebla sutil + ambiente
        # de cielo. Todo soportado por GL Compatibility sin caida de FPS.
        var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
        if we != null and we.environment != null:
                var env := we.environment as Environment
                env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
                env.tonemap_exposure = 1.0
                env.fog_enabled = true
                env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
                env.fog_density = 0.007
                env.fog_light_color = Color(0.75, 0.78, 0.82)
                env.fog_sky_affect = 0.0
                if SettingsManager.low_graphics:
                        env.fog_density = 0.008
                env.adjustment_enabled = true
                env.adjustment_contrast = 1.05
                env.adjustment_saturation = 0.96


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
        # Validacion final: si el punto elegido esta bloqueado por otro jugador
        # o por geometria, se busca una posicion libre en una grilla radial
        # alrededor (shapecast contra el mundo + distancia minima 1.6 m).
        var final_pos := _resolve_spawn_position(pos, actor_pos)
        return final_pos + Vector3(0, SPAWN_LIFT, 0)


## Grilla radial segura alrededor del spawn elegido: radios crecientes en 8
## direcciones; devuelve el primer candidato libre (sin pared con shapecast
## y a >= SPAWN_MIN_DIST de cualquier actor vivo). Si todo falla, el punto
## original con elevacion (el unstuck del jugador termina de resolver).
func _resolve_spawn_position(origin: Vector3, actor_pos: Array) -> Vector3:
        if _spawn_position_clear(origin, actor_pos):
                return origin
        for r in RADIAL_RADII:
                var radius: float = float(r)
                for d in RADIAL_DIRS:
                        var ang := TAU * float(d) / float(RADIAL_DIRS)
                        var cand := origin + Vector3(cos(ang) * radius, 0, sin(ang) * radius)
                        if _spawn_position_clear(cand, actor_pos):
                                return cand
        return origin


## Un lugar es valido si: no hay pared/geometria ocupando la capsula
## (ShapeCast contra capa 1 del mundo) y queda a >= 1.6 m de actores vivos.
func _spawn_position_clear(p: Vector3, actor_pos: Array) -> bool:
        for ap in actor_pos:
                if ap.distance_to(p) < SPAWN_MIN_DIST:
                        return false
        var space := get_world_3d().direct_space_state
        var params := PhysicsShapeQueryParameters3D.new()
        var cap := CapsuleShape3D.new()
        cap.radius = 0.35
        cap.height = 1.75
        params.shape = cap
        params.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.95, 0))
        params.collision_mask = 1
        params.exclude = []
        var hits: Array = space.intersect_shape(params, 4)
        return hits.is_empty()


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
