## NetworkManager (autoload): capa de red del juego sobre ENetMultiplayerPeer.
## Responsabilidades:
##  - Hostear servidores (offline/LAN/dedicado) y conectarse por codigo o IP.
##  - Registro de jugadores (nombre, personaje, skins, equipo, admin).
##  - Sincronizar el registro de jugadores entre peers y el cambio de mapa.
##
## El matching por codigo corto lo hace ServerResolver (desacoplado): en el
## futuro se integra Steamworks/GodotSteam sin tocar esta capa.
extends Node

const DEFAULT_PORT := 7777
const BOT_ID_BASE := 9000
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const SCENE_LOADER := preload("res://scripts/ui/scene_loader.gd")

## Registro de jugadores: net_id -> {name, team, character_id, skin_*,
## is_bot, admin, kills, deaths, difficulty?}
var players := {}
## Config del servidor actual (solo relevante en el host / offline).
var server_config := {}
var is_offline := false
var local_registered := false

var _pending_password := ""
var _pending_admin_token := ""
var _kicked := false
var _bot_counter := 0


func _ready() -> void:
        multiplayer.peer_connected.connect(_on_peer_connected)
        multiplayer.peer_disconnected.connect(_on_peer_disconnected)
        multiplayer.connected_to_server.connect(_on_connected_ok)
        multiplayer.connection_failed.connect(_on_connected_fail)
        multiplayer.server_disconnected.connect(_on_server_disconnect)


## ------------------------------------------------------------------ estado
func net_active() -> bool:
        var peer := multiplayer.multiplayer_peer
        return peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func is_host() -> bool:
        return net_active() and multiplayer.is_server()


func local_id() -> int:
        if multiplayer.multiplayer_peer != null:
                return multiplayer.get_unique_id()
        return 1


func local_info() -> Dictionary:
        return players.get(local_id(), {})


func is_admin_local() -> bool:
        if not net_active():
                return false
        if is_host():
                return true
        return bool(local_info().get("admin", false))


func get_player_name(net_id: int) -> String:
        var p: Dictionary = players.get(net_id, {})
        return str(p.get("name", "???"))


## ------------------------------------------------------------------ crear servidor
## Offline = servidor local + bots (tambien acepta joins por LAN en el puerto).
func start_offline(map_id: String, difficulty: String, bots_per_team: int) -> String:
        var cfg := {
                "name": SettingsManager.player_name + " (offline)",
                "map": map_id,
                "mode": MapRegistry.mode_of(map_id),
                "difficulty": difficulty,
                "bots_per_team": bots_per_team,
                "password": "",
                "password_hash": "",
                "admin_token": "brk-admin" if SettingsManager.admin_token.is_empty() else SettingsManager.admin_token,
                "port": DEFAULT_PORT,
                "max_slots": 8,
                "offline": true,
                "dedicated": false,
        }
        return create_server(cfg)


func create_server(cfg: Dictionary) -> String:
        var c := cfg.duplicate(true)
        if not c.has("mode") or str(c["mode"]).is_empty():
                c["mode"] = MapRegistry.mode_of(str(c.get("map", "")))
        if not c.has("max_slots"):
                c["max_slots"] = PluginManager.max_slots()
        if not c.has("port"):
                c["port"] = DEFAULT_PORT
        var hash_pw := str(c.get("password", ""))
        c["password_hash"] = "" if hash_pw.is_empty() else hash_pw.sha256_text()
        c["offline"] = bool(c.get("offline", false))
        c["dedicated"] = bool(c.get("dedicated", false))
        return _start_server(c)


func _start_server(cfg: Dictionary) -> String:
        var peer := ENetMultiplayerPeer.new()
        var err := peer.create_server(int(cfg.get("port", DEFAULT_PORT)), int(cfg.get("max_slots", 16)))
        if err != OK:
                return "JOIN_ERR_PORT"
        multiplayer.multiplayer_peer = peer
        server_config = cfg
        players.clear()
        _kicked = false
        _bot_counter = 0
        local_registered = true
        is_offline = bool(cfg.get("offline", false))
        var info := _local_info()
        info["team"] = Utils.TEAM_CT
        info["admin"] = true
        players[1] = info
        GameEvents.connection_state_changed.emit("hosting")
        _do_change_scene(MapRegistry.scene_path(str(cfg.get("map", "de_warehouse"))))
        return ""


## ------------------------------------------------------------------ conectarse
func join_code(code: String, password: String = "") -> Dictionary:
        GameEvents.connection_state_changed.emit("resolving")
        var r := await ServerResolver.resolve(code)
        if not bool(r.get("ok", false)):
                GameEvents.connection_state_changed.emit("failed")
                return r
        GameEvents.connection_state_changed.emit("connecting")
        var err_key := _start_client(str(r.get("address", "")), int(r.get("port", DEFAULT_PORT)))
        if err_key != "":
                GameEvents.connection_state_changed.emit("failed")
                return {"ok": false, "error": err_key, "address": str(r.get("address")), "port": int(r.get("port"))}
        return {"ok": true, "error": "", "address": str(r.get("address")), "port": int(r.get("port"))}


func join_direct(address: String, port: int, password: String = "") -> String:
        GameEvents.connection_state_changed.emit("connecting")
        return _start_client(address, port, password)


func _start_client(address: String, port: int, password: String = "") -> String:
        var peer := ENetMultiplayerPeer.new()
        var err := peer.create_client(address, port)
        if err != OK:
                return "JOIN_ERR_CONNECT"
        multiplayer.multiplayer_peer = peer
        players.clear()
        local_registered = false
        is_offline = false
        _kicked = false
        _pending_password = password
        _pending_admin_token = SettingsManager.admin_token
        return ""


func _on_connected_ok() -> void:
        # Cliente conectado al servidor: envia su registro (nombre, personaje,
        # skins, password y token admin).
        GameEvents.connection_state_changed.emit("registering")
        var info := _local_info()
        rpc_id(1, "rpc_register", info,
                        ("" if _pending_password.is_empty() else _pending_password.sha256_text()),
                        _pending_admin_token)


func _on_connected_fail() -> void:
        GameEvents.emit_toast(TranslationServer.translate("JOIN_ERR_CONNECT"), true)
        GameEvents.connection_state_changed.emit("failed")
        _cleanup(true)


func _on_server_disconnect() -> void:
        if not _kicked:
                GameEvents.emit_toast(TranslationServer.translate("MSG_DISCONNECTED"), true)
        _cleanup(false)
        _do_change_scene(MENU_SCENE)


## ------------------------------------------------------------------ registro (server)
@rpc("any_peer", "call_remote", "reliable")
func rpc_register(info: Dictionary, password_hash: String, admin_token: String) -> void:
        if not is_host():
                return
        var sender := multiplayer.get_remote_sender_id()
        # Server lleno?
        var humans := 0
        for pid in players:
                if not bool(players[pid].get("is_bot", false)):
                        humans += 1
        if humans >= int(server_config.get("max_slots", 16)):
                rpc_id(sender, "rpc_register_result", false, "MSG_SERVER_FULL", "", 0)
                _delayed_disconnect(sender)
                return
        # Password
        var need_pw := str(server_config.get("password_hash", ""))
        if need_pw != "" and password_hash != need_pw:
                rpc_id(sender, "rpc_register_result", false, "MSG_WRONG_PASSWORD", "", 0)
                _delayed_disconnect(sender)
                return
        var clean := _sanitize_info(info)
        clean["team"] = _balance_team()
        clean["admin"] = AdminManager.check_admin_token(sender, admin_token)
        players[sender] = clean
        # Enviar al nuevo el registro completo (incluye bots y demas humanos).
        for pid in players:
                if pid != sender:
                        rpc_id(sender, "rpc_player_joined", pid, players[pid])
        # Resultado al nuevo (mapa + equipo).
        rpc_id(sender, "rpc_register_result", true, "", str(server_config.get("map", "")), int(clean["team"]))
        # Avisar al resto de humanos.
        for pid in players:
                if pid != sender and not bool(players[pid].get("is_bot", false)):
                        rpc_id(pid, "rpc_player_joined", sender, players[sender])
        GameEvents.player_list_changed.emit()
        AdminManager.on_player_registered(sender)


@rpc("authority", "call_remote", "reliable")
func rpc_register_result(ok: bool, error_key: String, map_id: String, team: int) -> void:
        if ok:
                local_registered = true
                if not players.has(local_id()):
                        players[local_id()] = _local_info()
                players[local_id()]["team"] = team
                GameEvents.player_list_changed.emit()
                GameEvents.connection_state_changed.emit("connected")
                _do_change_scene(MapRegistry.scene_path(map_id))
        else:
                GameEvents.emit_toast(TranslationServer.translate(error_key), true)
                GameEvents.connection_state_changed.emit("failed")
                _cleanup(true)
                _do_change_scene(MENU_SCENE)


@rpc("authority", "call_remote", "reliable")
func rpc_player_joined(peer_id: int, info: Dictionary) -> void:
        players[peer_id] = info
        GameEvents.player_list_changed.emit()


@rpc("authority", "call_remote", "reliable")
func rpc_player_left(peer_id: int, _reason: String) -> void:
        players.erase(peer_id)
        GameEvents.player_list_changed.emit()


@rpc("authority", "call_remote", "reliable")
func rpc_notify_kicked(reason_key: String) -> void:
        _kicked = true
        GameEvents.emit_toast(TranslationServer.translate(reason_key), true)


@rpc("authority", "call_remote", "reliable")
func rpc_scores(scores: Dictionary) -> void:
        for pid in scores:
                if players.has(pid) and typeof(scores[pid]) == TYPE_ARRAY and scores[pid].size() >= 2:
                        players[pid]["kills"] = int(scores[pid][0])
                        players[pid]["deaths"] = int(scores[pid][1])
        GameEvents.scores_changed.emit()


## Servidor: propaga scores (array [kills, deaths] por net_id).
func server_broadcast_scores() -> void:
        if not is_host():
                return
        var d := {}
        for pid in players:
                d[pid] = [int(players[pid].get("kills", 0)), int(players[pid].get("deaths", 0))]
        rpc("rpc_scores", d)


## ------------------------------------------------------------------ bots (server)
func server_register_bot(bot_name: String, team: int, difficulty: String) -> int:
        if not is_host():
                return 0
        _bot_counter += 1
        var bot_id := BOT_ID_BASE + _bot_counter
        var info := _sanitize_info({
                "name": bot_name,
                "character_id": _random_bot_operator(team),
        })
        info["team"] = team
        info["is_bot"] = true
        info["difficulty"] = difficulty
        players[bot_id] = info
        rpc("rpc_player_joined", bot_id, info)
        GameEvents.player_list_changed.emit()
        return bot_id


## Operador REAL para bots. Por pedido del usuario (v1.6) los bots usan SOLO
## los operadores estilo RCON (mp_soldier, soldado Magdump): op_ct_recon /
## op_t_coyote. Los demas siguen en el Locker para el jugador humano.
func _random_bot_operator(team: int) -> String:
        var rcon_ct := ["op_ct_recon", "op_ct_sgt", "op_ct_tac"]
        var rcon_t := ["op_t_coyote", "op_t_bravo", "op_t_raider", "op_t_ghost"]
        var pool: Array = rcon_ct if team == Utils.TEAM_CT else rcon_t
        if pool.is_empty():
                pool = ["op_ct_recon", "op_t_coyote"]
        return str(pool[randi() % pool.size()])


func server_unregister_bot(bot_id: int) -> void:
        if not is_host():
                return
        if players.has(bot_id):
                players.erase(bot_id)
                rpc("rpc_player_left", bot_id, "MSG_DISCONNECTED")
                GameEvents.player_list_changed.emit()


## ------------------------------------------------------------------ mapa
@rpc("authority", "call_local", "reliable")
func rpc_change_map(map_id: String) -> void:
        GameEvents.match_manager = null
        AdminManager.cancel_votemap()
        _do_change_scene(MapRegistry.scene_path(map_id))


func change_map(map_id: String) -> void:
        if is_host():
                rpc("rpc_change_map", map_id)


## ------------------------------------------------------------------ salir
func leave_to_menu() -> void:
        _cleanup(true)
        _do_change_scene(MENU_SCENE)


func _cleanup(close_peer: bool) -> void:
        local_registered = false
        players.clear()
        server_config = {}
        is_offline = false
        _kicked = false
        _pending_password = ""
        GameEvents.match_manager = null
        if close_peer and multiplayer.multiplayer_peer != null:
                multiplayer.multiplayer_peer.close()
        multiplayer.multiplayer_peer = null
        GameEvents.connection_state_changed.emit("idle")


## ------------------------------------------------------------------ internos
func _on_peer_connected(_peer_id: int) -> void:
        pass  # Se espera al rpc_register del cliente.


func _on_peer_disconnected(peer_id: int) -> void:
        if not is_host():
                return
        if players.has(peer_id):
                players.erase(peer_id)
                rpc("rpc_player_left", peer_id, "MSG_DISCONNECTED")
        GameEvents.player_list_changed.emit()
        if GameEvents.match_manager != null:
                GameEvents.match_manager.on_peer_gone(peer_id)


func _delayed_disconnect(peer_id: int) -> void:
        await get_tree().create_timer(0.6).timeout
        if multiplayer.multiplayer_peer != null:
                multiplayer.multiplayer_peer.disconnect_peer(peer_id, true)


func _balance_team() -> int:
        var ct := 0
        var t := 0
        for pid in players:
                match int(players[pid].get("team", Utils.TEAM_CT)):
                        Utils.TEAM_CT:
                                ct += 1
                        Utils.TEAM_T:
                                t += 1
        return Utils.TEAM_CT if ct <= t else Utils.TEAM_T


func _local_info() -> Dictionary:
        return {
                "name": SettingsManager.player_name,
                "character_id": SettingsManager.character_id,
                "skin_character": SettingsManager.skin_character,
                "skin_rifle": SettingsManager.skin_rifle,
                "skin_pistol": SettingsManager.skin_pistol,
                "skin_knife": SettingsManager.skin_knife,
                "skin_grenade": SettingsManager.skin_grenade,
                "skin_backpack": SettingsManager.skin_backpack,
                "is_bot": false,
                "admin": false,
                "kills": 0,
                "deaths": 0,
        }


func _sanitize_info(info: Dictionary) -> Dictionary:
        return {
                "name": Utils.sanitize_text(str(info.get("name", "Player")), 16),
                "character_id": str(info.get("character_id", "op_ct_recon")),
                "skin_character": str(info.get("skin_character", "default")),
                "skin_rifle": str(info.get("skin_rifle", "rifle_default")),
                "skin_pistol": str(info.get("skin_pistol", "pistol_default")),
                "skin_knife": str(info.get("skin_knife", "knife_default")),
                "skin_grenade": str(info.get("skin_grenade", "grenade_default")),
                "skin_backpack": str(info.get("skin_backpack", "bp_none")),
                "is_bot": bool(info.get("is_bot", false)),
                "admin": bool(info.get("admin", false)),
                "kills": int(info.get("kills", 0)),
                "deaths": int(info.get("deaths", 0)),
                "difficulty": str(info.get("difficulty", "")),
        }


## Cambio de escena CON pantalla de carga: overlay Rockstar (fondo oscuro,
## logo, nombre del mapa, barra dorada) con progreso REAL via
## ResourceLoader.load_threaded_request/get_status. Al terminar hace un
## fade-in limpio a la partida. Aplica a Play Offline, Join, Create y a los
## cambios de mapa votados.
func _do_change_scene(path: String) -> void:
        call_deferred("_do_change_scene_deferred", path)


func _do_change_scene_deferred(path: String) -> void:
        var tree := get_tree()
        if tree == null or tree.root == null:
                return
        # Si ya hay un loader activo, reemplazarlo (evita overlays apilados).
        for c in tree.root.get_children():
                if c is SceneLoader:
                        c.queue_free()
        var loader: SceneLoader = SCENE_LOADER.new()
        loader.name = "SceneLoader"
        tree.root.add_child(loader)
        loader.load_scene(path)
