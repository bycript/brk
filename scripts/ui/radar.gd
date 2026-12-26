## Radar (Control): minimapa liviano del HUD competitive. Dibuja por codigo
## (_draw): fondo cuadrado con borde, jugador local en el centro con cono de
## vision, companeros de equipo (azul CT / naranja T) y la C4 plantada en rojo.
## Orientacion norte-arriba, escala fija (RANGE metros -> RADAR px). Se
## actualiza a ~15 Hz desde hud.gd (queue_redraw) para mantener el costo bajo.
extends Control

const RADAR_PX := 132.0
const RANGE := 38.0           # metros visibles de lado a lado
const CENTER := RADAR_PX * 0.5

var _accum := 0.0
var _points := []             # [{pos: Vector2, color: Color, me: bool, yaw: float}]
var _c4_pos := Vector2.ZERO
var _has_c4 := false


func _ready() -> void:
        custom_minimum_size = Vector2(RADAR_PX, RADAR_PX)
        mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
        _accum += delta
        if _accum < 0.066:
                return
        _accum = 0.0
        _refresh()
        queue_redraw()


func _refresh() -> void:
        _points.clear()
        _has_c4 = false
        var mm: Node = GameEvents.match_manager
        if mm == null or not is_instance_valid(mm):
                return
        var me: Node = mm.actors.get(NetworkManager.local_id())
        if me == null or not is_instance_valid(me):
                return
        var my_team: int = me.team
        for pid in mm.actors:
                var a: Node = mm.actors[pid]
                if a == null or not is_instance_valid(a):
                        continue
                if a == me:
                        if a.alive:
                                _points.append({"pos": Vector2.ZERO, "color": Color(0.95, 0.95, 0.9),
                                                "me": true, "yaw": a.look_yaw})
                        continue
                if not a.alive:
                        continue
                # Solo companeros de equipo: el radar no revela enemigos.
                if a.team != my_team:
                        continue
                _points.append({"pos": _world_to_radar(a.global_position, me),
                                "color": Color(0.45, 0.68, 1.0) if my_team == Utils.TEAM_CT else Color(1.0, 0.66, 0.3),
                                "me": false, "yaw": a.look_yaw})
        if mm.bomb_state == Utils.BOMB_PLANTED:
                _has_c4 = true
                _c4_pos = _world_to_radar(mm.bomb_pos, me)


func _world_to_radar(world_pos: Vector3, me: Node) -> Vector2:
        var rel := Vector2(world_pos.x - me.global_position.x,
                        world_pos.z - me.global_position.z)
        var px := rel * (RADAR_PX / RANGE)
        # Clamp al borde del cuadrado (los companeros lejanos quedan en el marco).
        var half := CENTER - 6.0
        px.x = clampf(px.x, -half, half)
        px.y = clampf(px.y, -half, half)
        return px


func _draw() -> void:
        # Fondo semitransparente oscuro + borde.
        draw_rect(Rect2(Vector2.ZERO, Vector2(RADAR_PX, RADAR_PX)), Color(0.05, 0.05, 0.06, 0.78))
        draw_rect(Rect2(Vector2(1, 1), Vector2(RADAR_PX - 2, RADAR_PX - 2)),
                        Color(0.30, 0.30, 0.33, 0.9), false, 1.0)
        var c := Vector2(CENTER, CENTER)
        # Cruz de referencia.
        draw_line(Vector2(CENTER, 4), Vector2(CENTER, RADAR_PX - 4), Color(1, 1, 1, 0.06))
        draw_line(Vector2(4, CENTER), Vector2(RADAR_PX - 4, CENTER), Color(1, 1, 1, 0.06))
        # C4 plantada.
        if _has_c4:
                draw_circle(c + _c4_pos, 4.0, Color(1.0, 0.25, 0.15, 0.95))
        # Companeros.
        for p in _points:
                if p["me"]:
                        # Cono de vision del jugador local.
                        var dir := Vector2(-sin(p["yaw"]), -cos(p["yaw"]))
                        var pts := PackedVector2Array([
                                        c, c + dir.rotated(0.45) * 20.0, c + dir.rotated(-0.45) * 20.0])
                        draw_colored_polygon(pts, Color(0.95, 0.95, 0.9, 0.18))
                        draw_circle(c, 5.0, Color(0.95, 0.95, 0.9))
                        draw_arc(c, 7.0, 0, TAU, 20, Color(0, 0, 0, 0.5), 1.5)
                else:
                        draw_circle(c + p["pos"], 4.0, p["color"])
