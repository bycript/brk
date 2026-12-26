## Bootstrap (autoload): arranques especiales por linea de comandos.
##
## 1) Servidor dedicado headless (Linux server export):
##    BrokeStrikeServer.x86_64 --headless -- +server map=de_warehouse bots=2 \
##        difficulty=medium port=7777 password=secreta admin_token=brk-admin
##
## 2) Autotest headless para CI (valida todo el pipeline de juego):
##    godot --headless --path . -- +autotest
extends Node


func _ready() -> void:
        var args := OS.get_cmdline_user_args()
        if args.has("+server"):
                _run_dedicated(_parse_kv(args))
        elif args.has("+autotest"):
                _run_autotest()
        elif args.has("+autotest_net"):
                _run_autotest_net(_parse_kv(args))


func _parse_kv(args: PackedStringArray) -> Dictionary:
        var kv := {}
        for a in args:
                if a.contains("=") and not a.begins_with("+"):
                        var p := a.split("=", true, 1)
                        kv[p[0]] = p[1]
        return kv


## ------------------------------------------------------------------ dedicado
func _run_dedicated(kv: Dictionary) -> void:
        await get_tree().create_timer(0.5).timeout
        var map := str(kv.get("map", "de_warehouse"))
        var err := NetworkManager.create_server({
                "name": "BrokeStrike Dedicated",
                "map": map,
                "difficulty": str(kv.get("difficulty", "medium")),
                "bots_per_team": int(kv.get("bots", "2")),
                "password": str(kv.get("password", "")),
                "admin_token": str(kv.get("admin_token", "brk-admin")),
                "port": int(kv.get("port", "7777")),
                "max_slots": int(kv.get("slots", str(PluginManager.max_slots()))),
                "offline": false,
                "dedicated": true,
        })
        if err != "":
                push_error("[Bootstrap] No se pudo iniciar el servidor dedicado: " + err)
                get_tree().quit(1)
                return
        print("[Bootstrap] Servidor dedicado activo | mapa=%s | puerto=%d | bots=%s/team" % [
                        map, int(kv.get("port", "7777")), str(kv.get("bots", "2"))])


## ------------------------------------------------------------------ autotest
func _run_autotest() -> void:
        print("[Bootstrap] AUTOTEST inicio")
        var failures: Array = []
        await get_tree().create_timer(0.4).timeout

        _check(failures, "traducciones", TranslationServer.translate("MENU_PLAY_OFFLINE") != "MENU_PLAY_OFFLINE")
        _check(failures, "weapon_db", WeaponDB.STATS.has("rifle") and WeaponDB.STATS.has("pistol") and WeaponDB.STATS.has("knife"))
        _check(failures, "skins", not Skins.CHAR_SKINS.is_empty() and not Skins.WEAPON_SKINS.is_empty())
        _check(failures, "mapas", MapRegistry.map_ids().size() >= 2)
        _check(failures, "plugins", PluginManager.is_enabled("deathmatch"))
        _check(failures, "store", StoreManager.get_catalog("weapons").size() >= 5)
        _check(failures, "sonidos", SoundPlayer.streams.size() >= 10)

        var r := await ServerResolver.resolve("BRK-4821")
        _check(failures, "resolver_mock", bool(r.get("ok", false)))

        # --- sistemas v1.1 (assets, carga, loot, espectador, display) ---
        _check(failures, "pantalla_carga", load("res://scenes/ui/loading_screen.tscn") != null)
        _check(failures, "logo", ResourceLoader.exists("res://assets/ui/logo_broke_strike.png"))
        _check(failures, "display_mode_default", SettingsManager.display_mode == "fullscreen")
        _check(failures, "modelos_personaje", ResourceLoader.exists("res://assets/models/characters/character_male.glb") and ResourceLoader.exists("res://assets/models/characters/character_female.glb"))
        _check(failures, "modelos_armas", ResourceLoader.exists("res://assets/models/weapons/weapon_rifle.glb") and ResourceLoader.exists("res://assets/models/weapons/c4_pack.glb"))

        # --- sistemas v1.2 (camara 1P/3P, sprays, respawn, universal, HUD) ---
        _check(failures, "input_camara_toggle", InputMap.has_action("toggle_camera"))
        _check(failures, "input_spray", InputMap.has_action("spray"))
        _check(failures, "camera_mode_setting", SettingsManager.camera_mode == "1p" or SettingsManager.camera_mode == "3p")
        _check(failures, "sprays_assets", ResourceLoader.exists("res://assets/sprays/spray_logo.png") and ResourceLoader.exists("res://assets/sprays/spray_skull.png") and ResourceLoader.exists("res://assets/sprays/spray_target.png") and ResourceLoader.exists("res://assets/sprays/spray_tag.png"))
        _check(failures, "spray_decal_script", load("res://scripts/gameplay/spray_decal.gd") != null)
        _check(failures, "radar_script", load("res://scripts/ui/radar.gd") != null)
        _check(failures, "sonidos_nuevos", SoundPlayer.streams.has("jump") and SoundPlayer.streams.has("land") and SoundPlayer.streams.has("weapon_change"))
        _check(failures, "texturas_mapas", ResourceLoader.exists("res://assets/textures/tex_dark.png") and ResourceLoader.exists("res://assets/textures/tex_light.png"))
        _check(failures, "personaje_universal", ResourceLoader.exists("res://assets/models/characters/character_universal.glb"))
        var um: Node = load("res://scripts/gameplay/character_model.gd").new()
        um.build("universal", "default", Utils.TEAM_T)
        var uap: AnimationPlayer = um.anim_player
        _check(failures, "universal_animaciones", uap != null and uap.has_animation("Pistol_Reload") and uap.has_animation("Death01") and uap.has_animation("Crouch_Idle") and uap.has_animation("Jump"))
        _check(failures, "model_reset_anim", um.has_method("reset_animation"))
        um.free()
        _check(failures, "loot_script", load("res://scripts/gameplay/loot_pickup.gd") != null)
        _check(failures, "corpse_script", load("res://scripts/gameplay/corpse.gd") != null)
        var mm_script: Script = load("res://scripts/match/match_manager.gd")
        var mm_probe: Node = mm_script.new()
        _check(failures, "loot_y_corpses_en_match", FileAccess.file_exists("res://scripts/match/match_manager.gd") and mm_probe.has_method("rpc_loot_taken") and mm_probe.has_method("_spawn_corpse"))
        mm_probe.free()
        var mm_script2: Script = load("res://scripts/match/match_manager.gd")
        var mm_probe2: Node = mm_script2.new()
        _check(failures, "sprays_en_match", mm_probe2.has_method("rpc_spray_spawn") and mm_probe2.has_method("rpc_sprays_clear") and mm_probe2.has_method("server_spray"))
        mm_probe2.free()
        var bscene: PackedScene = load("res://scenes/weapons/bullet.tscn")
        var binst: Node = bscene.instantiate()
        _check(failures, "bala_trazadora", binst.get_node_or_null("Streak") != null and binst.get_node_or_null("Trail") != null)
        binst.free()
        _check(failures, "props_mapa", ResourceLoader.exists("res://assets/models/props/shipping-container-a.glb"))
        _check(failures, "font_menu", ResourceLoader.exists("res://assets/ui/fonts_archivo_black.ttf"))
        var cm2: Node = load("res://scripts/gameplay/character_model.gd").new()
        cm2.build("male", "default", Utils.TEAM_CT)
        var ap: AnimationPlayer = cm2.anim_player
        _check(failures, "personaje_animado", ap != null and ap.has_animation("walk") and ap.has_animation("die") and ap.has_animation("holding-both-shoot"))
        if ap != null:
                var die_anim := ap.get_animation("die")
                _check(failures, "anim_muerte_valida", die_anim != null and die_anim.length >= 0.3)
        cm2.free()
        var hud_probe: Node = load("res://scripts/ui/hud.gd").new()
        _check(failures, "hud_metodos", hud_probe.has_method("_update_crosshair") and hud_probe.has_method("_update_slots") and hud_probe.has_method("_build_radar"))
        hud_probe.free()
        _check(failures, "traducciones_nuevas", TranslationServer.translate("SET_DISPLAY_MODE") != "SET_DISPLAY_MODE" and TranslationServer.translate("LOADING_ASSETS") != "LOADING_ASSETS" and TranslationServer.translate("SET_CAMERA_MODE") != "SET_CAMERA_MODE")

        var err := NetworkManager.start_offline("de_warehouse", "medium", 2)
        _check(failures, "offline_start", err == "")
        await get_tree().create_timer(5.0).timeout

        var mm: Node = GameEvents.match_manager
        _check(failures, "match_manager", mm != null)
        if mm != null:
                _check(failures, "actores_spawned", mm.actors.size() >= 5)
                _check(failures, "registros_jugadores", NetworkManager.players.size() >= 5)
                # Spawns seguros: nunca eligen un punto ocupado por un actor vivo
                # (distancia >= 2.0 m) y con puntos libres no repiten consecutivos.
                var mp: Node = GameEvents.current_map
                if mp != null and mp.has_method("pick_spawn"):
                        mp.reset_spawn_tracking()
                        var picks: Array = [mp.pick_spawn(Utils.TEAM_CT), mp.pick_spawn(Utils.TEAM_CT), mp.pick_spawn(Utils.TEAM_CT)]
                        var clear_of_actors := true
                        for a0 in mm.actors:
                                var act: Node = mm.actors[a0]
                                if act != null and is_instance_valid(act) and act.alive:
                                        for p in picks:
                                                if act.global_position.distance_to(p) < 2.0:
                                                        clear_of_actors = false
                        _check(failures, "spawn_libre_de_actores", clear_of_actors)
                        # Rotacion: con puntos libres (a >2 m de actores) el picker
                        # no repite; con pocos libres la repeticion es aceptable.
                        var free_pts := 0
                        if mp.has_method("spawn_points_ct"):
                                for sp in mp.spawn_points_ct:
                                        var occupied := false
                                        for a0 in mm.actors:
                                                var act2: Node = mm.actors[a0]
                                                if act2 != null and is_instance_valid(act2) and act2.alive \
                                                                and act2.global_position.distance_to(sp) < 2.0:
                                                        occupied = true
                                        if not occupied:
                                                free_pts += 1
                        var distinct := 0
                        for i in picks.size():
                                var dup := false
                                for j in i:
                                        if picks[j] == picks[i]:
                                                dup = true
                                if not dup:
                                        distinct += 1
                        _check(failures, "spawns_rotativos", distinct >= 2 or free_pts < 2)
                        _check(failures, "spawn_lift", picks[0].y > 0.0)
                var bot_id := 0
                for pid in mm.actors:
                        if mm.actors[pid].is_bot:
                                bot_id = pid
                                break
                if bot_id != 0:
                        mm.server_apply_damage(bot_id, 999.0, Utils.ZONE_HEAD, "rifle", 1)
                        await get_tree().create_timer(0.6).timeout
                        _check(failures, "kill_registrado",
                                        int(NetworkManager.players.get(bot_id, {}).get("deaths", 0)) >= 1)
                else:
                        failures.append("sin_bots_para_test")

        if failures.is_empty():
                print("[Bootstrap] AUTOTEST PASS")
                get_tree().quit(0)
        else:
                print("[Bootstrap] AUTOTEST FAIL: ", failures)
                get_tree().quit(1)


func _check(failures: Array, check_name: String, cond: bool) -> void:
        print("  [%s] %s" % ["OK" if cond else "FAIL", check_name])
        if not cond:
                failures.append(check_name)


## ------------------------------------------------------------------ nettest
## Cliente real que se conecta a un servidor dedicado por codigo mock:
##   servidor: godot --headless --path . -- +server port=7777
##   cliente:  godot --headless --path . -- +autotest_net code=BRK-4821
func _run_autotest_net(kv: Dictionary) -> void:
        print("[Bootstrap] NETTEST inicio (cliente)")
        await get_tree().create_timer(0.8).timeout
        var res := await NetworkManager.join_code(str(kv.get("code", "BRK-4821")))
        if not bool(res.get("ok", false)):
                print("[Bootstrap] NETTEST FAIL: resolve/join -> ", res)
                get_tree().quit(1)
                return
        await get_tree().create_timer(4.0).timeout
        var mm: Node = GameEvents.match_manager
        var ok: bool = NetworkManager.local_registered \
                        and NetworkManager.players.size() >= 2 \
                        and mm != null \
                        and mm.actors.size() >= 2
        print("[Bootstrap] NETTEST %s | players=%d | actores=%d" % [
                        "PASS" if ok else "FAIL",
                        NetworkManager.players.size(),
                        mm.actors.size() if mm != null else 0])
        get_tree().quit(0 if ok else 1)
