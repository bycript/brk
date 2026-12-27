## MatchManager: logica de partida por mapa. Se crea como hijo del mapa
## (path identico en todos los peers: <mapa>/MatchManager, requerido por RPC).
##
## Autoridad: SOLO el host ejecuta la logica (dano, rondas, bomba, bots) y
## broadcastea resultados; los clientes aplican estados y efectos.
##  - Modo bomba: FREEZE -> LIVE -> (BOMB) -> END, primero a 8 rondas.
##  - Modo deathmatch: respawn 3 s, frag limit y timer de partida.
##  - Granadas: cada peer simula su copia; el servidor calcula dano/flash.
extends Node3D

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const C4_SCENE := preload("res://scenes/weapons/c4.tscn")
const GRENADE_SCENE := preload("res://scenes/weapons/grenade.tscn")
const SMOKE_SCRIPT := preload("res://scripts/weapons/smoke_zone.gd")
const LOOT_SCRIPT := preload("res://scripts/gameplay/loot_pickup.gd")
const CORPSE_SCRIPT := preload("res://scripts/gameplay/corpse.gd")
const SPRAY_SCRIPT := preload("res://scripts/gameplay/spray_decal.gd")

const PHASE_FREEZE := 0
const PHASE_LIVE := 1
const PHASE_BOMB := 2
const PHASE_END := 3
const PHASE_MATCH_END := 4

const ROUND_TIME := 115.0
const FREEZE_TIME := 3.0
const END_TIME := 5.0
const BOMB_TIME := 40.0
const MATCH_WIN_ROUNDS := 8
const DM_TIME := 600.0
const DM_RESPAWN := 3.0
const DM_FRAG_LIMIT := 30
const HE_RADIUS := 9.0
const C4_RADIUS := 12.0

var mode := Utils.MODE_BOMB
var phase := PHASE_FREEZE
var phase_time := FREEZE_TIME
var score_ct := 0
var score_t := 0
var round_num := 1
var actors := {}            # net_id -> player node
var bomb_state := Utils.BOMB_CARRIED
var bomb_pos := Vector3.ZERO
var bomb_site := ""

var _respawn_queue := {}
var _grenade_nodes := {}
var _c4_node: Node3D = null
var _dropped_node: Node3D = null
var _broadcast_accum := 0.0
var _bot_counter := 0
var _loot_nodes := {}
var _loot_counter := 0
var _weapon_flags := {}   # net_id -> int (bit0 rifle, bit1 pistola), autoridad host
var _spray_nodes := {}    # pid -> node (1 spray activo por jugador)
var _spray_cooldowns := {} # pid -> tiempo restante (validado por el host)


func _ready() -> void:
        GameEvents.match_manager = self
        mode = str(NetworkManager.server_config.get("mode", Utils.MODE_BOMB))
        if mode == Utils.MODE_BOMB:
                phase = PHASE_FREEZE
                phase_time = FREEZE_TIME
        else:
                phase = PHASE_LIVE
                phase_time = DM_TIME
        if NetworkManager.is_host():
                _host_setup()
        _broadcast_state()
        if not NetworkManager.is_host():
                call_deferred("notify_map_ready")


func _exit_tree() -> void:
        if GameEvents.match_manager == self:
                GameEvents.match_manager = null


## ------------------------------------------------------------------ host setup
func _host_setup() -> void:
        for pid in NetworkManager.players:
                var pinfo: Dictionary = NetworkManager.players[pid]
                if bool(pinfo.get("is_bot", false)):
                        continue
                if pid == 1 and bool(NetworkManager.server_config.get("dedicated", false)):
                        continue
                spawn_actor(pid)
        var bpt := int(NetworkManager.server_config.get("bots_per_team", 2))
        var diff := str(NetworkManager.server_config.get("difficulty", Utils.DIFF_MEDIUM))
        for i in bpt:
                server_add_bot(diff, Utils.TEAM_CT)
        for i in bpt:
                server_add_bot(diff, Utils.TEAM_T)
        if mode == Utils.MODE_BOMB:
                _assign_c4_random()


func _physics_process(delta: float) -> void:
        if NetworkManager.is_host():
                _host_tick(delta)
                _spray_tick(delta)
        _broadcast_accum += delta
        if _broadcast_accum >= 1.0:
                _broadcast_accum = 0.0
                _broadcast_state()


func _spray_tick(delta: float) -> void:
        for pid in _spray_cooldowns.keys():
                _spray_cooldowns[pid] = maxf(0.0, float(_spray_cooldowns[pid]) - delta)


func _host_tick(delta: float) -> void:
        if mode == Utils.MODE_BOMB:
                match phase:
                        PHASE_FREEZE:
                                phase_time -= delta
                                if phase_time <= 0.0:
                                        phase = PHASE_LIVE
                                        phase_time = ROUND_TIME
                                        _broadcast_state()
                        PHASE_LIVE:
                                phase_time -= delta
                                if phase_time <= 0.0 and bomb_state != Utils.BOMB_PLANTED:
                                        _end_round(Utils.TEAM_CT, "HUD_CT_WIN")
                        PHASE_BOMB:
                                phase_time -= delta
                                if phase_time <= 0.0:
                                        _bomb_explode()
                        PHASE_END:
                                phase_time -= delta
                                if phase_time <= 0.0:
                                        _next_round()
                        PHASE_MATCH_END:
                                phase_time -= delta
                                if phase_time <= 0.0:
                                        _reset_match()
        else:
                match phase:
                        PHASE_LIVE:
                                phase_time -= delta
                                if phase_time <= 0.0:
                                        _end_match(Utils.TEAM_CT if score_ct >= score_t else Utils.TEAM_T)
                        PHASE_MATCH_END:
                                phase_time -= delta
                                if phase_time <= 0.0:
                                        _reset_match()
                _respawn_tick(delta)


func _respawn_tick(delta: float) -> void:
        var done: Array = []
        for pid in _respawn_queue:
                _respawn_queue[pid] = float(_respawn_queue[pid]) - delta
                if float(_respawn_queue[pid]) <= 0.0:
                        done.append(pid)
        for pid in done:
                _respawn_queue.erase(pid)
                var a: Node = actors.get(pid)
                if a != null and NetworkManager.players.has(pid):
                        var pos: Vector3 = GameEvents.current_map.pick_spawn(int(NetworkManager.players[pid].get("team", 0)))
                        rpc("rpc_respawn", pid, pos, _yaw_to_center(pos))


## ------------------------------------------------------------------ spawns / actores
func _yaw_to_center(pos: Vector3) -> float:
        var d := -pos
        d.y = 0.0
        if d.length() < 0.5:
                return 0.0
        return atan2(-d.x, -d.z)


func spawn_actor(net_id: int) -> void:
        var info: Dictionary = NetworkManager.players.get(net_id, {})
        if info.is_empty():
                return
        var pos: Vector3 = GameEvents.current_map.pick_spawn(int(info.get("team", 0)))
        rpc("rpc_spawn_actor", net_id, pos, _yaw_to_center(pos), info)


@rpc("authority", "call_local", "reliable")
func rpc_spawn_actor(net_id: int, pos: Vector3, yaw: float, info: Dictionary) -> void:
        if actors.has(net_id):
                return
        var container := get_node_or_null("../Actors")
        if container == null:
                container = get_parent()
        var local := net_id == multiplayer.get_unique_id()
        var player: CharacterBody3D = PLAYER_SCENE.instantiate()
        player.setup(info, net_id, local, str(info.get("difficulty", Utils.DIFF_MEDIUM)))
        container.add_child(player)
        player.global_position = pos
        player.look_yaw = yaw
        player._net_pos = pos
        player._net_yaw = yaw
        actors[net_id] = player
        if bool(info.get("is_bot", false)) and NetworkManager.is_host():
                var ctrl: Node = preload("res://scripts/bots/bot_controller.gd").new()
                ctrl.difficulty = str(info.get("difficulty", Utils.DIFF_MEDIUM))
                player.add_child(ctrl)


@rpc("authority", "call_local", "reliable")
func rpc_despawn_actor(net_id: int) -> void:
        if actors.has(net_id):
                var a: Node = actors[net_id]
                actors.erase(net_id)
                if is_instance_valid(a):
                        a.queue_free()


## Cliente: avisa que ya cargo el mapa para recibir su spawn.
func notify_map_ready() -> void:
        if not NetworkManager.is_host():
                rpc_id(1, "rpc_client_ready")


@rpc("any_peer", "call_remote", "reliable")
func rpc_client_ready() -> void:
        if not NetworkManager.is_host():
                return
        var sender := multiplayer.get_remote_sender_id()
        if actors.has(sender):
                return
        if NetworkManager.players.has(sender):
                spawn_actor(sender)
        # Sincronizar al newcomer los actores que ya estaban en la partida.
        for pid in actors.keys():
                if pid == sender:
                        continue
                var a: Node = actors[pid]
                var info: Dictionary = NetworkManager.players.get(pid, {})
                if info.is_empty() or a == null:
                        continue
                rpc_id(sender, "rpc_spawn_actor", pid, a.global_position, a.look_yaw, info)


func on_peer_gone(peer_id: int) -> void:
        if not NetworkManager.is_host():
                return
        if actors.has(peer_id):
                rpc("rpc_despawn_actor", peer_id)
        _respawn_queue.erase(peer_id)


## ------------------------------------------------------------------ dano / kills
## Peers (clientes) piden dano al servidor. En el host es llamada directa.
## `base_damage` > 0 sobreescribe el dano de la tabla (cuchillo: tajo leve /
## punalada fuerte / backstab tienen valores propios).
func request_damage(target: int, zone: String, weapon_id: String, hit_pos: Vector3, attacker: int, base_damage: float = -1.0) -> void:
        if NetworkManager.is_host():
                server_apply_damage(target, base_damage if base_damage > 0.0 else float(WeaponDB.get_stats(weapon_id)["damage"]), zone, weapon_id, attacker)
        else:
                rpc_id(1, "rpc_request_damage", target, zone, weapon_id, hit_pos, attacker, base_damage)


@rpc("any_peer", "call_remote", "reliable")
func rpc_request_damage(target: int, zone: String, weapon_id: String, hit_pos: Vector3, attacker: int, base_damage: float = -1.0) -> void:
        if not NetworkManager.is_host():
                return
        var a: Node = actors.get(attacker)
        if a == null or not a.alive:
                return
        server_apply_damage(target, base_damage if base_damage > 0.0 else float(WeaponDB.get_stats(weapon_id)["damage"]), zone, weapon_id, attacker)


## Dano autoritativo del servidor (bots, granadas, host, requests validados).
func server_apply_damage(target: int, amount: float, zone: String, weapon_id: String, attacker: int) -> void:
        if not NetworkManager.is_host():
                return
        var victim: Node = actors.get(target)
        if victim == null or not victim.alive:
                return
        var max_d := 999.0
        if WeaponDB.STATS.has(weapon_id):
                max_d = float(WeaponDB.get_stats(weapon_id)["damage"]) * Utils.zone_mult(zone) * 1.5
        amount = maxf(0.0, minf(amount, max_d)) * Utils.zone_mult(zone)
        var hp := float(victim.health)
        var arm := float(victim.armor)
        if zone == Utils.ZONE_HEAD:
                # Headshot: rompe el chaleco pero el dano a vida es completo
                # (one-shot con rifle/sniper incluso con casco, como en CS).
                hp -= amount
                arm = maxf(0.0, arm - amount * 0.25)
        elif arm > 0.0:
                hp -= amount * 0.5
                arm = maxf(0.0, arm - amount * 0.5)
        else:
                hp -= amount
        hp = maxf(0.0, hp)
        victim.health = hp
        victim.armor = arm
        if hp <= 0.0:
                _kill(victim, attacker, weapon_id, zone == Utils.ZONE_HEAD)
        else:
                var dir := Vector3.ZERO
                if actors.has(attacker):
                        dir = (victim.global_position - actors[attacker].global_position).normalized()
                if not victim.is_bot:
                        victim.notify_victim_damage(amount, dir, hp, arm)


func _kill(victim: Node, attacker: int, weapon_id: String, headshot: bool) -> void:
        victim.health = 0.0
        var killer := attacker
        if NetworkManager.players.has(attacker) and attacker != victim.net_id:
                NetworkManager.players[attacker]["kills"] = int(NetworkManager.players[attacker].get("kills", 0)) + 1
        if NetworkManager.players.has(victim.net_id):
                NetworkManager.players[victim.net_id]["deaths"] = int(NetworkManager.players[victim.net_id].get("deaths", 0)) + 1
        NetworkManager.server_broadcast_scores()
        rpc("rpc_actor_killed", victim.net_id, killer, weapon_id, headshot)
        _server_drop_loot(victim)
        if mode == Utils.MODE_DEATHMATCH:
                if NetworkManager.players.has(killer) and killer != victim.net_id:
                        if int(NetworkManager.players[killer].get("kills", 0)) >= DM_FRAG_LIMIT:
                                _end_match(int(NetworkManager.players[killer].get("team", 0)))
                                return
                _respawn_queue[victim.net_id] = DM_RESPAWN
        else:
                _check_round_end()


@rpc("authority", "call_local", "reliable")
func rpc_actor_killed(victim_id: int, killer_id: int, weapon_id: String, headshot: bool) -> void:
        var v: Node = actors.get(victim_id)
        if v != null:
                _spawn_corpse(v)
                v.set_alive_state(false)
        var wname := WeaponDB.display_name(weapon_id)
        GameEvents.kill_happened.emit(NetworkManager.get_player_name(killer_id),
                        NetworkManager.get_player_name(victim_id), wname, headshot)


## ------------------------------------------------------------------ cadaveres
## Cada peer construye su cadaver local (mismo modelo/pose); se limpia en el
## reinicio de ronda (bombas) o se autolibera en deathmatch.
func _spawn_corpse(victim: Node) -> void:
        if victim == null or not is_instance_valid(victim):
                return
        var scene := get_tree().current_scene
        if scene == null:
                return
        var corpse: Node3D = CORPSE_SCRIPT.new()
        scene.add_child(corpse)
        corpse.global_position = victim.global_position
        corpse.rotation.y = victim.look_yaw
        corpse.setup_look(victim.character_id, victim.skin_character, victim.team, victim.skin_backpack)
        corpse.auto_free = mode == Utils.MODE_DEATHMATCH


func _clear_corpses() -> void:
        for c in get_tree().get_nodes_in_group("corpses"):
                (c as Node).queue_free()


func server_slay(target: int) -> void:
        server_apply_damage(target, 500.0, Utils.ZONE_TORSO, "rifle", target)


## ------------------------------------------------------------------ fin de ronda / partida
func _alive_count(team: int) -> int:
        var n := 0
        for pid in actors:
                if actors[pid].team == team and actors[pid].alive:
                        n += 1
        return n


func _check_round_end() -> void:
        if mode != Utils.MODE_BOMB or phase == PHASE_END or phase == PHASE_MATCH_END:
                return
        if bomb_state == Utils.BOMB_PLANTED:
                if _alive_count(Utils.TEAM_CT) == 0:
                        _end_round(Utils.TEAM_T, "HUD_T_WIN")
                return
        if _alive_count(Utils.TEAM_T) == 0:
                _end_round(Utils.TEAM_CT, "HUD_CT_WIN")
        elif _alive_count(Utils.TEAM_CT) == 0:
                _end_round(Utils.TEAM_T, "HUD_T_WIN")


func _end_round(winner: int, reason_key: String) -> void:
        if phase == PHASE_END or phase == PHASE_MATCH_END:
                return
        phase = PHASE_END
        phase_time = END_TIME
        if winner == Utils.TEAM_CT:
                score_ct += 1
        else:
                score_t += 1
        _broadcast_state()
        rpc("rpc_round_end", winner, reason_key)


@rpc("authority", "call_local", "reliable")
func rpc_round_end(winner: int, reason_key: String) -> void:
        GameEvents.emit_toast(TranslationServer.translate(reason_key), false)
        GameEvents.round_banner.emit(TranslationServer.translate(reason_key))
        GameEvents.bomb_state_changed.emit(bomb_state, bomb_site)


func _next_round() -> void:
        if score_ct >= MATCH_WIN_ROUNDS or score_t >= MATCH_WIN_ROUNDS:
                _end_match(Utils.TEAM_CT if score_ct >= MATCH_WIN_ROUNDS else Utils.TEAM_T)
                return
        round_num += 1
        phase = PHASE_FREEZE
        phase_time = FREEZE_TIME
        _round_reset_all()


func _end_match(winner: int) -> void:
        phase = PHASE_MATCH_END
        phase_time = 10.0
        _broadcast_state()
        rpc("rpc_match_end", winner)


@rpc("authority", "call_local", "reliable")
func rpc_match_end(winner: int) -> void:
        var key := "HUD_CT_WIN" if winner == Utils.TEAM_CT else "HUD_T_WIN"
        GameEvents.emit_toast(TranslationServer.translate(key), false)


func _reset_match() -> void:
        score_ct = 0
        score_t = 0
        round_num = 1
        if mode == Utils.MODE_BOMB:
                phase = PHASE_FREEZE
                phase_time = FREEZE_TIME
        else:
                phase = PHASE_LIVE
                phase_time = DM_TIME
        _round_reset_all()


func _round_reset_all() -> void:
        _respawn_queue.clear()
        bomb_state = Utils.BOMB_CARRIED
        bomb_site = ""
        bomb_pos = Vector3.ZERO
        _spray_cooldowns.clear()
        if GameEvents.current_map != null and GameEvents.current_map.has_method("reset_spawn_tracking"):
                GameEvents.current_map.reset_spawn_tracking()
        var spawns := {}
        for pid in actors:
                var team := int(NetworkManager.players.get(pid, {}).get("team", 0))
                var pos: Vector3 = GameEvents.current_map.pick_spawn(team)
                spawns[pid] = [pos, _yaw_to_center(pos)]
        rpc("rpc_round_reset", spawns)
        if mode == Utils.MODE_BOMB:
                _assign_c4_random()
        _broadcast_state()


@rpc("authority", "call_local", "reliable")
func rpc_round_reset(spawns: Dictionary) -> void:
        for pid in spawns:
                var a: Node = actors.get(pid)
                if a != null:
                        a.reset_for_round(spawns[pid][0], float(spawns[pid][1]))
        GameEvents.use_progress.emit("plant", -1.0)
        GameEvents.use_progress.emit("defuse", -1.0)
        _clear_corpses()
        rpc_sprays_clear()
        for lid in _loot_nodes.keys():
                rpc_loot_remove(str(lid))
        _loot_nodes.clear()
        GameEvents.round_banner.emit(TranslationServer.translate("HUD_ROUND") % round_num)


@rpc("authority", "call_local", "reliable")
func rpc_respawn(pid: int, pos: Vector3, yaw: float) -> void:
        var a: Node = actors.get(pid)
        if a != null:
                a.reset_for_round(pos, yaw)


## ------------------------------------------------------------------ C4
func _assign_c4_random() -> void:
        var ts: Array = []
        for pid in actors:
                if actors[pid].team == Utils.TEAM_T and actors[pid].alive:
                        ts.append(pid)
        if ts.is_empty():
                return
        var carrier: int = ts[randi() % ts.size()]
        rpc("rpc_c4_assign", carrier)


@rpc("authority", "call_local", "reliable")
func rpc_c4_assign(carrier: int) -> void:
        for pid in actors:
                actors[pid].set_has_c4(pid == carrier)
        bomb_state = Utils.BOMB_CARRIED
        GameEvents.bomb_state_changed.emit(bomb_state, "")


func server_assign_c4(carrier: int) -> void:
        if not NetworkManager.is_host():
                return
        if _dropped_node != null:
                rpc("rpc_free_c4_dropped")
        rpc("rpc_c4_assign", carrier)


func request_drop_c4(net_id: int, pos: Vector3) -> void:
        if NetworkManager.is_host():
                server_drop_c4(net_id, pos)
        else:
                rpc_id(1, "rpc_request_drop_c4", net_id, pos)


@rpc("any_peer", "call_remote", "reliable")
func rpc_request_drop_c4(net_id: int, pos: Vector3) -> void:
        if NetworkManager.is_host():
                server_drop_c4(net_id, pos)


func server_drop_c4(net_id: int, pos: Vector3) -> void:
        var a: Node = actors.get(net_id)
        if a == null or not a.has_c4:
                return
        a.set_has_c4(false)
        rpc("rpc_spawn_c4_dropped", pos + Vector3(0, 0.3, 0))


@rpc("authority", "call_local", "reliable")
func rpc_spawn_c4_dropped(pos: Vector3) -> void:
        if _dropped_node != null and is_instance_valid(_dropped_node):
                _dropped_node.queue_free()
        _dropped_node = C4_SCENE.instantiate()
        get_tree().current_scene.add_child(_dropped_node)
        _dropped_node.global_position = pos
        _dropped_node.setup_dropped()
        bomb_state = Utils.BOMB_DROPPED
        GameEvents.bomb_state_changed.emit(bomb_state, "")


@rpc("authority", "call_local", "reliable")
func rpc_free_c4_dropped() -> void:
        if _dropped_node != null and is_instance_valid(_dropped_node):
                _dropped_node.queue_free()
        _dropped_node = null


func request_plant(net_id: int, pos: Vector3) -> void:
        if NetworkManager.is_host():
                server_plant(net_id, pos)
        else:
                rpc_id(1, "rpc_request_plant", net_id, pos)


@rpc("any_peer", "call_remote", "reliable")
func rpc_request_plant(net_id: int, pos: Vector3) -> void:
        if NetworkManager.is_host():
                server_plant(net_id, pos)


func server_plant(net_id: int, pos: Vector3) -> void:
        var a: Node = actors.get(net_id)
        if a == null or not a.has_c4 or not a.alive:
                return
        var site: String = a._in_bombsite()
        if site == "":
                return
        a.set_has_c4(false)
        bomb_site = site
        bomb_pos = pos
        bomb_state = Utils.BOMB_PLANTED
        phase = PHASE_BOMB
        phase_time = BOMB_TIME
        rpc("rpc_bomb_planted", pos, site)
        _broadcast_state()


@rpc("authority", "call_local", "reliable")
func rpc_bomb_planted(pos: Vector3, site: String) -> void:
        rpc_free_c4_dropped()
        if _c4_node != null and is_instance_valid(_c4_node):
                _c4_node.queue_free()
        _c4_node = C4_SCENE.instantiate()
        get_tree().current_scene.add_child(_c4_node)
        _c4_node.global_position = pos
        _c4_node.setup_planted(site)
        GameEvents.bomb_state_changed.emit(Utils.BOMB_PLANTED, site)
        GameEvents.emit_toast(TranslationServer.translate("HUD_BOMB_PLANTED"), false)
        SoundPlayer.play_at_3d("planted", pos, 0.0, 60.0)


func request_defuse(net_id: int) -> void:
        if NetworkManager.is_host():
                server_defuse(net_id)
        else:
                rpc_id(1, "rpc_request_defuse", net_id)


@rpc("any_peer", "call_remote", "reliable")
func rpc_request_defuse(net_id: int) -> void:
        if NetworkManager.is_host():
                server_defuse(net_id)


func server_defuse(net_id: int) -> void:
        var a: Node = actors.get(net_id)
        if a == null or not a.alive or bomb_state != Utils.BOMB_PLANTED or a.team != Utils.TEAM_CT:
                return
        bomb_state = Utils.BOMB_DEFUSED
        rpc("rpc_bomb_defused")
        _end_round(Utils.TEAM_CT, "HUD_CT_WIN")


@rpc("authority", "call_local", "reliable")
func rpc_bomb_defused() -> void:
        if _c4_node != null and is_instance_valid(_c4_node):
                _c4_node.queue_free()
                _c4_node = null
        GameEvents.bomb_state_changed.emit(Utils.BOMB_DEFUSED, bomb_site)
        SoundPlayer.play_ui("defused")


func _bomb_explode() -> void:
        bomb_state = Utils.BOMB_EXPLODED
        rpc("rpc_bomb_exploded", bomb_pos)
        var space := get_world_3d().direct_space_state
        for pid in actors.keys():
                var a: Node = actors[pid]
                if a == null or not a.alive:
                        continue
                var center: Vector3 = a.global_position + Vector3(0, 0.9, 0)
                var d: float = bomb_pos.distance_to(center)
                if d > C4_RADIUS:
                        continue
                if not Utils.vision_clear(space, bomb_pos + Vector3(0, 0.4, 0), center):
                        continue
                var dmg := 160.0 * (1.0 - d / C4_RADIUS)
                server_apply_damage(pid, dmg, Utils.ZONE_TORSO, "c4", 0)
        _end_round(Utils.TEAM_T, "HUD_T_WIN")


@rpc("authority", "call_local", "reliable")
func rpc_bomb_exploded(pos: Vector3) -> void:
        if _c4_node != null and is_instance_valid(_c4_node):
                _c4_node.queue_free()
                _c4_node = null
        GameEvents.bomb_state_changed.emit(Utils.BOMB_EXPLODED, bomb_site)
        _fx_explosion(pos, 2.0)
        SoundPlayer.play_at_3d("explosion", pos, 6.0, 120.0)


## ------------------------------------------------------------------ granadas
func throw_grenade(gtype: int, origin: Vector3, vel: Vector3, gid: String, thrower_peer: int) -> void:
        if NetworkManager.is_host():
                _spawn_grenade_local(gtype, origin, vel, gid, thrower_peer, true)
                rpc("rpc_grenade_spawn", gtype, origin, vel, gid, thrower_peer)
        else:
                _spawn_grenade_local(gtype, origin, vel, gid, thrower_peer, true)
                rpc_id(1, "rpc_throw_grenade", gtype, origin, vel, gid, thrower_peer)


@rpc("any_peer", "call_remote", "reliable")
func rpc_throw_grenade(gtype: int, origin: Vector3, vel: Vector3, gid: String, thrower_peer: int) -> void:
        if not NetworkManager.is_host():
                return
        _spawn_grenade_local(gtype, origin, vel, gid, thrower_peer, true)
        rpc("rpc_grenade_spawn", gtype, origin, vel, gid, thrower_peer)


@rpc("authority", "call_remote", "reliable")
func rpc_grenade_spawn(gtype: int, origin: Vector3, vel: Vector3, gid: String, thrower_peer: int) -> void:
        if thrower_peer == multiplayer.get_unique_id():
                return
        _spawn_grenade_local(gtype, origin, vel, gid, thrower_peer, false)


func _spawn_grenade_local(gtype: int, pos: Vector3, vel: Vector3, gid: String, thrower: int, report: bool) -> void:
        var scene := get_tree().current_scene
        if scene == null:
                return
        var g: RigidBody3D = GRENADE_SCENE.instantiate()
        g.setup(gtype, pos, vel, gid, thrower, report)
        scene.add_child(g)
        g.global_position = pos
        g.linear_velocity = vel
        _grenade_nodes[gid] = g


func server_report_detonation(gid: String, gtype: int, pos: Vector3, thrower: int) -> void:
        if not NetworkManager.is_host():
                return
        rpc("rpc_grenade_detonated", gid, gtype, pos)
        var space := get_world_3d().direct_space_state
        match gtype:
                Utils.GRENADE_HE:
                        for pid in actors.keys():
                                var a: Node = actors[pid]
                                if a == null or not a.alive:
                                        continue
                                var center: Vector3 = a.global_position + Vector3(0, 0.9, 0)
                                var d: float = pos.distance_to(center)
                                if d > HE_RADIUS:
                                        continue
                                if not Utils.vision_clear(space, pos + Vector3(0, 0.15, 0), center):
                                        continue
                                server_apply_damage(pid, 98.0 * (1.0 - d / HE_RADIUS), Utils.ZONE_TORSO, "he_grenade", thrower)
                Utils.GRENADE_FLASH:
                        for pid in actors.keys():
                                var a: Node = actors[pid]
                                if a == null or not a.alive or a.is_bot:
                                        continue
                                var eye: Vector3 = a.get_eye_pos()
                                var d: float = pos.distance_to(eye)
                                if d > 20.0:
                                        continue
                                if not Utils.vision_clear(space, pos + Vector3(0, 0.15, 0), eye):
                                        continue
                                var to_flash := (pos - eye).normalized()
                                var dot: float = a.aim_dir().dot(to_flash)
                                var ang_factor := clampf(remap(dot, -0.3, 1.0, 0.15, 1.0), 0.0, 1.0)
                                var dist_factor := clampf(remap(d, 2.0, 20.0, 1.0, 0.15), 0.0, 1.0)
                                var intensity := ang_factor * dist_factor
                                if intensity > 0.05:
                                        # Host local: aplicacion directa (su propio rpc no llega).
                                        if a.is_local:
                                                a.apply_flash_local(intensity)
                                        else:
                                                a.rpc("rpc_flash", intensity)
                _:
                        pass  # Smoke: los efectos los genera cada peer abajo.


@rpc("any_peer", "call_remote", "reliable")
func rpc_report_detonation(gid: String, gtype: int, pos: Vector3, thrower: int) -> void:
        server_report_detonation(gid, gtype, pos, thrower)


@rpc("authority", "call_local", "reliable")
func rpc_grenade_detonated(gid: String, gtype: int, pos: Vector3) -> void:
        if _grenade_nodes.has(gid):
                var g: Node = _grenade_nodes[gid]
                if is_instance_valid(g):
                        g.queue_free()
                _grenade_nodes.erase(gid)
        match gtype:
                Utils.GRENADE_HE:
                        _fx_explosion(pos, 1.0)
                        SoundPlayer.play_at_3d("explosion", pos, 2.0, 90.0)
                Utils.GRENADE_FLASH:
                        SoundPlayer.play_at_3d("flash", pos, 2.0, 60.0)
                Utils.GRENADE_SMOKE:
                        var smoke: Node3D = SMOKE_SCRIPT.new()
                        var scene := get_tree().current_scene
                        if scene != null:
                                scene.add_child(smoke)
                                smoke.global_position = pos
                        SoundPlayer.play_at_3d("smoke", pos, 0.0, 40.0)


## ------------------------------------------------------------------ FX
func _fx_explosion(pos: Vector3, scale: float) -> void:
        var scene := get_tree().current_scene
        if scene == null:
                return
        var light := OmniLight3D.new()
        light.light_color = Color(1.0, 0.6, 0.2)
        light.light_energy = 6.0 * scale
        light.omni_range = 14.0 * scale
        light.shadow_enabled = false
        scene.add_child(light)
        light.global_position = pos + Vector3(0, 0.5, 0)
        var p := CPUParticles3D.new()
        p.amount = 24 if SettingsManager.low_graphics else 48
        p.one_shot = true
        p.explosiveness = 1.0
        p.lifetime = 0.7
        p.direction = Vector3.UP
        p.spread = 180.0
        p.initial_velocity_min = 6.0
        p.initial_velocity_max = 12.0 * scale
        p.gravity = Vector3(0, -9, 0)
        var pm := SphereMesh.new()
        pm.radius = 0.12
        pm.height = 0.24
        p.mesh = pm
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color(1.0, 0.55, 0.15)
        mat.emission_enabled = true
        mat.emission = Color(1.0, 0.4, 0.1)
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        p.material_override = mat
        scene.add_child(p)
        p.global_position = pos + Vector3(0, 0.5, 0)
        p.emitting = true
        var tw := create_tween()
        tw.tween_interval(1.4)
        tw.tween_callback(_fx_cleanup.bind(light, p))


func _fx_cleanup(light: Node, particles: Node) -> void:
        light.queue_free()
        particles.queue_free()


## ------------------------------------------------------------------ sprays
## 1 spray activo por jugador (el nuevo reemplaza al anterior). Validacion y
## cooldown en el host; los peers solo crean/borran el quad.
const SPRAY_COOLDOWN := 8.0

func request_spray(pid: int, pos: Vector3, normal: Vector3, tex_id: String) -> void:
        if NetworkManager.is_host():
                server_spray(pid, pos, normal, tex_id)
        else:
                rpc_id(1, "rpc_request_spray", pid, pos, normal, tex_id)


@rpc("any_peer", "call_remote", "reliable")
func rpc_request_spray(pid: int, pos: Vector3, normal: Vector3, tex_id: String) -> void:
        if not NetworkManager.is_host():
                return
        if multiplayer.get_remote_sender_id() != pid:
                return
        server_spray(pid, pos, normal, tex_id)


func server_spray(pid: int, pos: Vector3, normal: Vector3, tex_id: String) -> void:
        if not NetworkManager.is_host():
                return
        var a: Node = actors.get(pid)
        if a == null or not a.alive or float(_spray_cooldowns.get(pid, 0.0)) > 0.0:
                return
        var tex := str(tex_id).strip_edges().to_lower()
        if not tex.begins_with("spray_") or tex.contains("..") or tex.contains("/"):
                return
        _spray_cooldowns[pid] = SPRAY_COOLDOWN
        rpc("rpc_spray_spawn", pid, pos, normal, tex)


@rpc("authority", "call_local", "reliable")
func rpc_spray_spawn(pid: int, pos: Vector3, normal: Vector3, tex_id: String) -> void:
        if _spray_nodes.has(pid) and is_instance_valid(_spray_nodes[pid]):
                _spray_nodes[pid].queue_free()
        var s: Node3D = SPRAY_SCRIPT.new()
        s.add_to_group("sprays")
        get_tree().current_scene.add_child(s)
        s.setup(tex_id, pos, normal)
        _spray_nodes[pid] = s


@rpc("authority", "call_local", "reliable")
func rpc_sprays_clear() -> void:
        for pid in _spray_nodes.keys():
                var n: Node = _spray_nodes[pid]
                if is_instance_valid(n):
                        n.queue_free()
        _spray_nodes.clear()
        for n in get_tree().get_nodes_in_group("sprays"):
                (n as Node).queue_free()


## ------------------------------------------------------------------ bots (comandos admin)
func server_add_bot(difficulty: String, team: int = -1) -> void:
        if not NetworkManager.is_host():
                return
        if team < 0:
                var ct := _alive_count(Utils.TEAM_CT) + _count_bots(Utils.TEAM_CT)
                var t := _alive_count(Utils.TEAM_T) + _count_bots(Utils.TEAM_T)
                team = Utils.TEAM_CT if ct <= t else Utils.TEAM_T
        _bot_counter += 1
        var bot_name := "Bot %s" % ["Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf", "Hotel"][(_bot_counter - 1) % 8]
        var bot_id := NetworkManager.server_register_bot(bot_name, team, difficulty)
        if bot_id != 0:
                spawn_actor(bot_id)


func _count_bots(team: int) -> int:
        var n := 0
        for pid in actors:
                if actors[pid].team == team and actors[pid].is_bot:
                        n += 1
        return n


func server_remove_bot() -> void:
        if not NetworkManager.is_host():
                return
        for pid in actors.keys():
                if actors[pid].is_bot:
                        rpc("rpc_despawn_actor", pid)
                        NetworkManager.server_unregister_bot(pid)
                        return


func server_set_bot_difficulty(difficulty: String) -> void:
        if not NetworkManager.is_host():
                return
        for pid in actors:
                var a: Node = actors[pid]
                if a.is_bot:
                        a.difficulty = difficulty
                        for c in a.get_children():
                                if c.has_method("set_difficulty"):
                                        c.set_difficulty(difficulty)
                        if NetworkManager.players.has(pid):
                                NetworkManager.players[pid]["difficulty"] = difficulty


## ------------------------------------------------------------------ broadcast estado
func _broadcast_state() -> void:
        if mode == Utils.MODE_DEATHMATCH:
                _compute_dm_scores()
        rpc("rpc_match_state", phase, phase_time, score_ct, score_t)


@rpc("authority", "call_local", "reliable")
func rpc_match_state(ph: int, time_left: float, ct: int, t: int) -> void:
        GameEvents.match_state_changed.emit(ph, time_left, ct, t)


func _compute_dm_scores() -> void:
        var ct := 0
        var t := 0
        for pid in NetworkManager.players:
                var k := int(NetworkManager.players[pid].get("kills", 0))
                if int(NetworkManager.players[pid].get("team", 0)) == Utils.TEAM_CT:
                        ct += k
                else:
                        t += k
        score_ct = ct
        score_t = t


## ------------------------------------------------------------------ loot
## El host genera el loot al morir un actor y valida la recogida; el resto de
## los peers solo instancian/eliminan nodos via RPC.

func _server_drop_loot(victim: Node) -> void:
        if not NetworkManager.is_host() or victim == null or not is_instance_valid(victim):
                return
        var pos: Vector3 = victim.global_position
        var flags := int(_weapon_flags.get(victim.net_id, victim.weapon_flags()))
        if flags & 1:
                _spawn_loot("rifle", pos + Vector3(0.5, 0.1, 0), 1)
        if flags & 2:
                _spawn_loot("pistol", pos + Vector3(-0.5, 0.1, 0.2), 1)
        for gtype in victim.grenades:
                var n := int(victim.grenades[gtype])
                if n > 0:
                        _spawn_loot(_grenade_kind_name(gtype), pos + Vector3(0, 0.1, 0.6), n)
        if victim.has_c4:
                server_drop_c4(victim.net_id, pos)


func _grenade_kind_name(gtype: int) -> String:
        match int(gtype):
                Utils.GRENADE_FLASH:
                        return "grenade_flash"
                Utils.GRENADE_SMOKE:
                        return "grenade_smoke"
        return "grenade_he"


func _grenade_kind_int(kind: String) -> int:
        match kind:
                "grenade_flash":
                        return Utils.GRENADE_FLASH
                "grenade_smoke":
                        return Utils.GRENADE_SMOKE
        return Utils.GRENADE_HE


func _spawn_loot(kind: String, pos: Vector3, count: int) -> void:
        _loot_counter += 1
        var lid := "L%d" % _loot_counter
        rpc("rpc_loot_spawn", lid, kind, pos, count)


@rpc("authority", "call_local", "reliable")
func rpc_loot_spawn(lid: String, kind: String, pos: Vector3, count: int) -> void:
        if _loot_nodes.has(lid):
                return
        var scene := get_tree().current_scene
        if scene == null:
                return
        var loot: Area3D = LOOT_SCRIPT.new()
        loot.setup(lid, kind, count)
        scene.add_child(loot)
        loot.global_position = pos + Vector3(0, 0.2, 0)
        _loot_nodes[lid] = loot


@rpc("authority", "call_local", "reliable")
func rpc_loot_remove(lid: String) -> void:
        if _loot_nodes.has(lid):
                var n: Node = _loot_nodes[lid]
                if is_instance_valid(n):
                        n.queue_free()
                _loot_nodes.erase(lid)


@rpc("authority", "call_local", "reliable")
func rpc_loot_count(lid: String, new_count: int) -> void:
        if _loot_nodes.has(lid) and is_instance_valid(_loot_nodes[lid]):
                (_loot_nodes[lid] as Node).count = new_count


## Peticion de recogida (auto al pisar, o swap con E). El host valida con el
## inventario del picker que ya llego via rpc_state (20 Hz).
func request_loot_pickup(lid: String, swap: bool) -> void:
        if NetworkManager.is_host():
                server_loot_pickup(multiplayer.get_unique_id(), lid, swap)
        else:
                rpc_id(1, "rpc_request_loot_pickup", lid, swap)


@rpc("any_peer", "call_remote", "reliable")
func rpc_request_loot_pickup(lid: String, swap: bool) -> void:
        if not NetworkManager.is_host():
                return
        server_loot_pickup(multiplayer.get_remote_sender_id(), lid, swap)


func server_loot_pickup(picker_id: int, lid: String, swap: bool) -> void:
        if not NetworkManager.is_host():
                return
        var loot: Node = _loot_nodes.get(lid)
        var picker: Node = actors.get(picker_id)
        if loot == null or picker == null or not picker.alive or not is_instance_valid(loot):
                return
        var kind := str(loot.kind)
        var count := int(loot.count)
        var taken := false
        var result := {"kind": kind}
        if kind == "rifle" or kind == "pistol":
                var slot := 1 if kind == "rifle" else 2
                var has_slot := bool(picker.weapon_flags() & (1 if slot == 1 else 2))
                if has_slot and not swap:
                        return
                # Swap: suelta el arma actual en el mismo lugar y toma la nueva.
                if has_slot and swap:
                        var lost := "rifle" if slot == 1 else "pistol"
                        _spawn_loot(lost, loot.global_position, 1)
                taken = true
        elif kind.begins_with("grenade_"):
                var gi := {_grenade_kind_int(kind): count}
                var left: Dictionary = picker.add_grenades(gi)
                var added := count - int(left.get(_grenade_kind_int(kind), 0))
                if added <= 0:
                        return
                taken = true
                result["grenades"] = {_grenade_kind_int(kind): added}
                if added < count:
                        # Queda loot en el piso: actualizar cantidad y salir.
                        rpc("rpc_loot_count", lid, count - added)
                        taken = false
        if taken:
                rpc("rpc_loot_taken", lid, picker_id, result)


@rpc("authority", "call_local", "reliable")
func rpc_loot_taken(lid: String, picker_id: int, result: Dictionary) -> void:
        rpc_loot_remove(lid)
        var picker: Node = actors.get(picker_id)
        if picker != null and is_instance_valid(picker) and picker.has_method("apply_loot_result"):
                picker.apply_loot_result(result)
