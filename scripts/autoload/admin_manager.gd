## AdminManager (autoload): panel y comandos de administracion para dueños de
## servidor. Solo el host o peers autenticados con el admin_token del servidor
## pueden ejecutar comandos. Los bans se persisten en el archivo local del
## servidor (user://bans.cfg).
##
## Comandos: kick, ban, slay, votemap, control de bots (add/remove/difficulty).
extends Node

const BANS_PATH := "user://bans.cfg"
const VOTE_DURATION := 20.0

## Lista de bans persistida: [{name, ip, reason, ts}]
var bans: Array = []

## Estado de votacion de mapa.
var votemap_active := false
var votemap_options: Array = []
var votemap_votes := {}
var votemap_end_ms := 0

var _last_broadcast_ms := 0


func _ready() -> void:
        _load_bans()


func _process(_delta: float) -> void:
        if not votemap_active:
                return
        if NetworkManager.is_host():
                var now := Time.get_ticks_msec()
                if now >= votemap_end_ms:
                        _end_vote()
                elif now - _last_broadcast_ms >= 500:
                        _last_broadcast_ms = now
                        _broadcast_counts()


## ------------------------------------------------------------------ identidad admin
## El host siempre es admin. Los clientes son admin si su token coincide
## con el admin_token configurado al crear el servidor.
func check_admin_token(peer_id: int, token: String) -> bool:
        if peer_id == 1:
                return true
        var want := str(NetworkManager.server_config.get("admin_token", ""))
        if want.is_empty():
                return false
        return token == want


func is_admin_peer(peer_id: int) -> bool:
        if peer_id == 1:
                return true
        var p: Dictionary = NetworkManager.players.get(peer_id, {})
        return bool(p.get("admin", false))


## ------------------------------------------------------------------ cliente: enviar comandos
func send_admin_command(cmd: String, args: Dictionary = {}) -> void:
        rpc_id(1, "rpc_admin_command", cmd, args)


func send_vote(map_id: String) -> void:
        rpc_id(1, "rpc_vote", map_id)


@rpc("any_peer", "call_remote", "reliable")
func rpc_admin_command(cmd: String, args: Dictionary) -> void:
        if not NetworkManager.is_host():
                return
        var sender := multiplayer.get_remote_sender_id()
        if not is_admin_peer(sender):
                rpc_id(sender, "rpc_admin_feedback", "ADMIN_NEED_TOKEN")
                return
        _execute_command(sender, cmd, args)


@rpc("authority", "call_remote", "reliable")
func rpc_admin_feedback(error_key: String) -> void:
        GameEvents.emit_toast(TranslationServer.translate(error_key), true)


func _execute_command(_sender: int, cmd: String, args: Dictionary) -> void:
        var target := int(args.get("target", 0))
        var mm: Node = GameEvents.match_manager
        match cmd:
                "kick":
                        if target != 1:
                                do_kick(target, "MSG_KICKED")
                        else:
                                rpc_admin_feedback_error_all("ADMIN_NO_SELF")
                "ban":
                        if target != 1:
                                do_ban(target)
                        else:
                                rpc_admin_feedback_error_all("ADMIN_NO_SELF")
                "slay":
                        if mm != null and NetworkManager.players.has(target):
                                mm.server_slay(target)
                "add_bot":
                        if mm != null:
                                var diff := str(args.get("difficulty", NetworkManager.server_config.get("difficulty", Utils.DIFF_MEDIUM)))
                                mm.server_add_bot(diff)
                "remove_bot":
                        if mm != null:
                                mm.server_remove_bot()
                "set_difficulty":
                        if mm != null and Utils.DIFFICULTIES.has(str(args.get("difficulty", ""))):
                                mm.server_set_bot_difficulty(str(args["difficulty"]))
                "votemap":
                        start_votemap(MapRegistry.map_ids())
                _:
                        pass


## Feedback broadcast (para errores genericos visibles en el server).
func rpc_admin_feedback_error_all(error_key: String) -> void:
        rpc("rpc_admin_feedback", error_key)


## ------------------------------------------------------------------ kick / ban / slay
func do_kick(peer_id: int, reason_key: String = "MSG_KICKED") -> void:
        if not NetworkManager.is_host() or not NetworkManager.players.has(peer_id) or peer_id == 1:
                return
        NetworkManager.rpc_id(peer_id, "rpc_notify_kicked", reason_key)
        await get_tree().create_timer(0.4).timeout
        if NetworkManager.multiplayer.multiplayer_peer != null:
                NetworkManager.multiplayer.multiplayer_peer.disconnect_peer(peer_id, true)


func do_ban(peer_id: int) -> void:
        if not NetworkManager.is_host() or not NetworkManager.players.has(peer_id) or peer_id == 1:
                return
        var p: Dictionary = NetworkManager.players[peer_id]
        bans.append({
                "name": str(p.get("name", "")),
                "ip": get_peer_ip(peer_id),
                "reason": "banned by admin",
                "ts": Time.get_datetime_string_from_system(),
        })
        _save_bans()
        do_kick(peer_id, "MSG_BANNED")


## Godot no expone la IP de un peer ENet (y en produccion el relay la oculta
## a proposito). El ban es por NOMBRE persistido; con el relay real el backend
## podra banear por IP/cuenta.
func get_peer_ip(_peer_id: int) -> String:
        return ""


## Called por NetworkManager al registrar un jugador: revisa la lista de bans.
func on_player_registered(peer_id: int) -> void:
        if not NetworkManager.is_host():
                return
        var p: Dictionary = NetworkManager.players.get(peer_id, {})
        var pname := str(p.get("name", ""))
        var ip := get_peer_ip(peer_id)
        for b in bans:
                if (str(b.get("name", "")) != "" and str(b["name"]) == pname) \
                                or (str(b.get("ip", "")) != "" and str(b["ip"]) == ip and ip != ""):
                        do_kick(peer_id, "MSG_BANNED")
                        return


func _save_bans() -> void:
        var cfg := ConfigFile.new()
        cfg.set_value("bans", "list", bans)
        cfg.save(BANS_PATH)


func _load_bans() -> void:
        var cfg := ConfigFile.new()
        if cfg.load(BANS_PATH) == OK:
                bans = cfg.get_value("bans", "list", [])


## ------------------------------------------------------------------ votemap
## Servidor inicia la votacion. Devuelve false si ya hay una activa.
func start_votemap(map_ids: Array, duration: float = VOTE_DURATION) -> bool:
        if not NetworkManager.is_host() or votemap_active:
                return false
        var options := map_ids
        if options.is_empty():
                options = MapRegistry.map_ids()
        votemap_active = true
        votemap_options = options
        votemap_votes.clear()
        votemap_end_ms = Time.get_ticks_msec() + int(duration * 1000.0)
        _last_broadcast_ms = 0
        rpc("rpc_votemap_start", options, duration)
        return true


func cancel_votemap() -> void:
        if not NetworkManager.is_host():
                return
        votemap_active = false
        rpc("rpc_votemap_end", "")


@rpc("authority", "call_local", "reliable")
func rpc_votemap_start(map_ids: Array, duration: float) -> void:
        votemap_active = true
        votemap_options = map_ids
        votemap_votes.clear()
        GameEvents.votemap_started.emit(map_ids, duration)


@rpc("authority", "call_local", "reliable")
func rpc_votemap_update(counts: Dictionary, time_left: float) -> void:
        GameEvents.votemap_update.emit(counts, time_left)


@rpc("authority", "call_local", "reliable")
func rpc_votemap_end(winner_id: String) -> void:
        votemap_active = false
        GameEvents.votemap_ended.emit(winner_id)


@rpc("any_peer", "call_remote", "reliable")
func rpc_vote(map_id: String) -> void:
        if not NetworkManager.is_host() or not votemap_active:
                return
        var sender := multiplayer.get_remote_sender_id()
        if votemap_options.has(map_id):
                votemap_votes[sender] = map_id
                _broadcast_counts()


func _broadcast_counts() -> void:
        var counts := {}
        for map_id in votemap_options:
                counts[map_id] = 0
        for voter in votemap_votes:
                var v := str(votemap_votes[voter])
                if counts.has(v):
                        counts[v] = int(counts[v]) + 1
        var remaining := maxf(0.0, float(votemap_end_ms - Time.get_ticks_msec()) / 1000.0)
        rpc("rpc_votemap_update", counts, remaining)


func _end_vote() -> void:
        var winner := ""
        var best := -1
        var tied: Array = []
        for map_id in votemap_options:
                var c := _count_votes(str(map_id))
                if c > best:
                        best = c
                        tied = [str(map_id)]
                elif c == best:
                        tied.append(str(map_id))
        if best > 0:
                winner = tied[randi() % tied.size()]
        votemap_active = false
        rpc("rpc_votemap_end", winner)
        if winner != "" and NetworkManager.is_host():
                NetworkManager.change_map(winner)


func _count_votes(map_id: String) -> int:
        var n := 0
        for voter in votemap_votes:
                if str(votemap_votes[voter]) == map_id:
                        n += 1
        return n
