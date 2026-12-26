## Bus de eventos global (autoload). Desacopla HUD / menus / logica de partida:
## todos emiten y escuchan senales aqui, nadie referencia al HUD directamente.
## Tambien mantiene el registro de zonas de humo activas (para bloquear vision
## de bots y flashes) y la referencia al MatchManager de la escena actual.
extends Node

signal toast(msg: String, is_error: bool)
signal player_list_changed
signal scores_changed
signal kill_happened(killer: String, victim: String, weapon: String, headshot: bool)
signal match_state_changed(phase: int, time_left: float, score_ct: int, score_t: int)
signal flash_local(intensity: float)
signal damage_local(amount: float, from_dir: Vector3)
signal hitmarker(headshot: bool)
signal local_weapon_changed(weapon_id: String, mag: int, reserve: int)
signal local_health_changed(hp: float, armor: float)
signal local_grenades_changed(grenades: Dictionary)
signal local_c4_changed(has_c4: bool)
signal use_progress(kind: String, pct: float)
signal bomb_state_changed(state: int, site: String)
signal votemap_started(map_ids: Array, duration: float)
signal votemap_update(counts: Dictionary, time_left: float)
signal votemap_ended(winner_id: String)
signal connection_state_changed(state: String)
signal loot_hint(text_key: String)
signal spectate_state_changed(active: bool)
signal camera_mode_changed(mode: String)
signal local_respawned
signal round_banner(text: String)

## Estado de espectador para el HUD (leido cada frame): {free: bool} o
## {name: String, hp: int, weapon: String}.
var spectate_info: Dictionary = {}
var spectate_active: bool = false:
        set(v):
                if spectate_active != v:
                        spectate_active = v
                        spectate_state_changed.emit(v)

## Zonas de humo activas: [{node: Node, pos: Vector3, radius: float}]
var smoke_zones: Array = []

## MatchManager de la escena de mapa actual (null en menus).
var match_manager: Node = null

## Mapa actual (map_base) con spawns/waypoints para bots y MatchManager.
var current_map: Node = null


func _notification(what: int) -> void:
        if what == NOTIFICATION_WM_CLOSE_REQUEST:
                smoke_zones.clear()


func add_smoke_zone(node: Node, pos: Vector3, radius: float) -> void:
        smoke_zones.append({"node": node, "pos": pos, "radius": radius})


func remove_smoke_zone(node: Node) -> void:
        for i in range(smoke_zones.size() - 1, -1, -1):
                if smoke_zones[i].node == node:
                        smoke_zones.remove_at(i)


func emit_toast(msg: String, is_error: bool = false) -> void:
        toast.emit(msg, is_error)
