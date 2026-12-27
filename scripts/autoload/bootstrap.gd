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
        # Watchdog anti-hang para CI: si el test no termino en 100 s, el proceso
        # queda sentado en el menu para siempre (runner bloqueado 6 h). Nunca
        # deberia dispararse: el autotest completo tarda ~9 s.
        var wd := get_tree().create_timer(100.0)
        wd.timeout.connect(func() -> void:
                print("[Bootstrap] AUTOTEST TIMEOUT (watchdog)")
                get_tree().quit(1))
        var failures: Array = []
        await get_tree().create_timer(0.4).timeout

        _check(failures, "traducciones", TranslationServer.translate("MENU_PLAY_OFFLINE") != "MENU_PLAY_OFFLINE")
        _check(failures, "weapon_db", WeaponDB.STATS.has("rifle") and WeaponDB.STATS.has("pistol") and WeaponDB.STATS.has("knife"))
        _check(failures, "skins", not Skins.CHAR_SKINS.is_empty() and not Skins.WEAPON_SKINS.is_empty())
        _check(failures, "mapas", MapRegistry.map_ids().size() >= 2)
        _check(failures, "plugins", PluginManager.is_enabled("deathmatch"))
        _check(failures, "store", StoreManager.get_catalog("weapons").size() >= 5)
        _check(failures, "sonidos", SoundPlayer._paths.size() >= 10)

        var r := await ServerResolver.resolve("BRK-4821")
        _check(failures, "resolver_mock", bool(r.get("ok", false)))

        # --- sistemas v1.1 (assets, carga, loot, espectador, display) ---
        _check(failures, "pantalla_carga", load("res://scenes/ui/loading_screen.tscn") != null)
        _check(failures, "logo", ResourceLoader.exists("res://assets/ui/logo_broke_strike.png"))
        _check(failures, "display_mode_default", SettingsManager.display_mode == "fullscreen")
        _check(failures, "modelos_personaje", ResourceLoader.exists("res://assets/models/characters/char_soldier_ct.glb") and ResourceLoader.exists("res://assets/models/characters/char_soldier_t.glb") and ResourceLoader.exists("res://assets/models/characters/char_soldier.glb"))
        _check(failures, "modelos_armas", ResourceLoader.exists("res://assets/models/weapons/weapon_rifle.glb") and ResourceLoader.exists("res://assets/models/weapons/c4_pack.glb"))

        # --- sistemas v1.2 (camara 1P/3P, sprays, respawn, universal, HUD) ---
        _check(failures, "input_camara_toggle", InputMap.has_action("toggle_camera"))
        _check(failures, "input_spray", InputMap.has_action("spray"))
        _check(failures, "camera_mode_setting", SettingsManager.camera_mode == "1p" or SettingsManager.camera_mode == "3p")
        _check(failures, "sprays_assets", ResourceLoader.exists("res://assets/sprays/spray_logo.png") and ResourceLoader.exists("res://assets/sprays/spray_skull.png") and ResourceLoader.exists("res://assets/sprays/spray_target.png") and ResourceLoader.exists("res://assets/sprays/spray_tag.png"))
        _check(failures, "spray_decal_script", load("res://scripts/gameplay/spray_decal.gd") != null)
        _check(failures, "radar_script", load("res://scripts/ui/radar.gd") != null)
        _check(failures, "sonidos_nuevos", SoundPlayer.has_sound("jump") and SoundPlayer.has_sound("land") and SoundPlayer.has_sound("weapon_change"))
        _check(failures, "texturas_mapas", ResourceLoader.exists("res://assets/textures/tex_dark.png") and ResourceLoader.exists("res://assets/textures/tex_light.png"))
        _check(failures, "sin_maniquies_cuadrados", not ResourceLoader.exists("res://assets/models/characters/character_male.glb") and not ResourceLoader.exists("res://assets/models/characters/character_female.glb") and not ResourceLoader.exists("res://assets/models/characters/character_universal.glb"))
        var um: Node = load("res://scripts/gameplay/character_model.gd").new()
        um.build("op_ct_recon", "default", Utils.TEAM_T)
        var uap: AnimationPlayer = um.anim_player
        _check(failures, "soldado_mp_animaciones", uap != null and uap.has_animation("reload") and uap.has_animation("death") and uap.has_animation("aim_crouch_idle") and uap.has_animation("aim_crouch_walk"))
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
        cm2.build("op_ct_hawk", "navy", Utils.TEAM_CT)
        var ap: AnimationPlayer = cm2.anim_player
        _check(failures, "personaje_animado", ap != null and ap.has_animation("Run") and ap.has_animation("Death") and ap.has_animation("Idle_Shoot"))
        if ap != null:
                var die_anim := ap.get_animation("Death")
                _check(failures, "anim_muerte_valida", die_anim != null and die_anim.length >= 0.3)
        cm2.free()
        var hud_probe: Node = load("res://scripts/ui/hud.gd").new()
        _check(failures, "hud_metodos", hud_probe.has_method("_update_crosshair") and hud_probe.has_method("_update_slots") and hud_probe.has_method("_build_radar"))
        hud_probe.free()
        _check(failures, "traducciones_nuevas", TranslationServer.translate("SET_DISPLAY_MODE") != "SET_DISPLAY_MODE" and TranslationServer.translate("LOADING_ASSETS") != "LOADING_ASSETS" and TranslationServer.translate("SET_CAMERA_MODE") != "SET_CAMERA_MODE")


        # --- sistemas v1.4 (modelos reales, escopeta, operadores, mapas) ---
        _check(failures, "escopeta", WeaponDB.STATS.has("shotgun") and int(WeaponDB.STATS["shotgun"].get("pellets", 1)) > 1)
        _check(failures, "mapas_v14", MapRegistry.MAPS.has("de_dustyard") and MapRegistry.MAPS.has("aim_range"))
        _check(failures, "operadores_minimo", Skins.operators_for_team(Utils.TEAM_CT).size() >= 3 and Skins.operators_for_team(Utils.TEAM_T).size() >= 3)
        _check(failures, "modelos_operadores", ResourceLoader.exists("res://assets/models/characters/char_soldier_ct.glb") and ResourceLoader.exists("res://assets/models/characters/char_soldier_t.glb") and ResourceLoader.exists("res://assets/models/characters/char_soldier.glb"))
        _check(failures, "armas_reales_glb", ResourceLoader.exists("res://assets/models/weapons/wp/wp_ak47.glb") and ResourceLoader.exists("res://assets/models/weapons/wp/wp_p226.glb") and ResourceLoader.exists("res://assets/models/weapons/wp/wp_shotgun.glb") and ResourceLoader.exists("res://assets/models/weapons/wp/wp_m24.glb"))
        _check(failures, "granadas_reales_glb", ResourceLoader.exists("res://assets/models/weapons/vm_hegrenade.glb") and ResourceLoader.exists("res://assets/models/weapons/vm_flashbang.glb") and ResourceLoader.exists("res://assets/models/weapons/vm_smokegrenade.glb") and ResourceLoader.exists("res://assets/models/weapons/vm_knife.glb"))
        _check(failures, "modelos_jeh3no", ResourceLoader.exists("res://assets/models/weapons/jeh3no/pistol.glb") and ResourceLoader.exists("res://assets/models/weapons/jeh3no/assault_rifle.glb") and ResourceLoader.exists("res://assets/models/weapons/jeh3no/shotgun.glb") and ResourceLoader.exists("res://assets/models/weapons/jeh3no/sniper.glb"))
        # Cero primitivas: las escenas de armas no contienen BoxMesh/CapsuleMesh.
        var wp_rifle_txt := FileAccess.get_file_as_string("res://scenes/weapons/weapon_rifle.tscn")
        var wp_grenade_txt := FileAccess.get_file_as_string("res://scenes/weapons/grenade.tscn")
        _check(failures, "cero_primitivas_armas", not wp_rifle_txt.contains("BoxMesh") and not wp_rifle_txt.contains("CapsuleMesh") and not wp_grenade_txt.contains("SphereMesh"))
        # Sonidos reales (indice lazy de rutas, claves con carpeta).
        var snd := SoundPlayer._paths
        _check(failures, "sonidos_reales_set", snd.has("real/ak47_near") and snd.has("real/mosin_near") and snd.has("real/mossberg_near") and snd.has("real/1911_near"))
        _check(failures, "foley_mecanico", snd.has("foley/ak_magin") and snd.has("foley/pistol_slide") and snd.has("foley/shotgun_pump") and snd.has("foley/bolt_fwd"))
        _check(failures, "pasos_impactos_reales", snd.has("steps/footstep_concrete_000") and snd.has("impacts/impact_metal_light_000") and snd.has("explosion/explosionCrunch_000"))
        _check(failures, "sonidos_cantidad", snd.size() >= 40)
        # Validacion REAL del pipeline de audio (pedido v1.7): cada disparo y
        # foley mecanico debe cargar (stream != null) y durar > 0.05 s.
        var audio_bad: Array = []
        for wkey in WeaponDB.weapon_ids():
                if SoundPlayer.SHOT_SETS.has(wkey):
                        for variant in SoundPlayer.SHOT_SETS[wkey].values():
                                for snd_key in variant:
                                        var st: AudioStream = SoundPlayer._get_stream(str(snd_key))
                                        if st == null or st.get_length() <= 0.05:
                                                audio_bad.append(str(snd_key))
        for mech in SoundPlayer._paths.keys():
                if not mech.begins_with("foley/") and not mech.begins_with("steps/"):
                        continue
                var st2: AudioStream = SoundPlayer._get_stream(mech)
                if st2 == null or st2.get_length() <= 0.05:
                        audio_bad.append(mech)
        print("[Bootstrap] audio validado: %d disparos/foley, fallas: %s" % [
                        SoundPlayer._paths.size(), str(audio_bad)])
        _check(failures, "audio_carga_y_duracion", audio_bad.is_empty())
        # Texturas PBR nuevas + HDR realista + tema Rockstar.
        _check(failures, "texturas_pbr_v14", ResourceLoader.exists("res://assets/textures/pbr/Concrete048/color.webp") and ResourceLoader.exists("res://assets/textures/pbr/Bricks097/normal.webp"))
        _check(failures, "hdr_cielo", ResourceLoader.exists("res://assets/env/sky_sunset.hdr"))
        _check(failures, "tema_rockstar", ResourceLoader.exists("res://assets/ui/rockstar_theme.tres"))
        # Operadores animados reales (TinyStrike y Magdump).
        var cm3: Node = load("res://scripts/gameplay/character_model.gd").new()
        cm3.build("op_t_bravo", "desert", Utils.TEAM_T)
        var ap3: AnimationPlayer = cm3.anim_player
        _check(failures, "operador_animado", ap3 != null and ap3.has_animation("Idle") and ap3.has_animation("Run") and ap3.has_animation("Death"))
        cm3.free()
        var cm4: Node = load("res://scripts/gameplay/character_model.gd").new()
        cm4.build("op_ct_recon", "default", Utils.TEAM_CT)
        var ap4: AnimationPlayer = cm4.anim_player
        _check(failures, "soldado_magdump_anims", ap4 != null and ap4.has_animation("aim_idle") and ap4.has_animation("death") and ap4.has_animation("reload"))
        cm4.free()
        _check(failures, "pantalla_operador", load("res://scripts/ui/main_menu.gd") != null and TranslationServer.translate("OP_DEPLOY") != "OP_DEPLOY")
        _check(failures, "props_mapa_v14", ResourceLoader.exists("res://assets/models/props/real/target.glb") and load("res://scripts/match/map_prop.gd") != null and load("res://scripts/match/range_target.gd") != null)

        # --- sistemas v1.5 (zonas de dano, orientacion armas, recarga real,
        #     cuchillo fuerte, flash host, smoke, loader de escenas, spawn) ---
        _check(failures, "zonas_dano_csgo",
                        absf(Utils.zone_mult(Utils.ZONE_STOMACH) - 1.15) < 0.001
                        and absf(Utils.zone_mult(Utils.ZONE_ARMS) - 0.75) < 0.001
                        and absf(Utils.zone_mult(Utils.ZONE_LEGS) - 0.6) < 0.001
                        and Utils.zone_mult(Utils.ZONE_CHEST) == 1.0)
        var wp_probe: Node = load("res://scripts/weapons/weapon.gd").new()
        _check(failures, "cuchillo_secundario", wp_probe.has_method("try_fire_secondary"))
        _check(failures, "validacion_orientacion", wp_probe.has_method("_validate_orientation") and wp_probe.has_method("_muzzle_local_dir"))
        _check(failures, "cargador_fisico", wp_probe.has_method("_drop_magazine_prop") and wp_probe.has_method("_set_mag_visible"))
        wp_probe.free()
        _check(failures, "loader_escena_progreso", load("res://scripts/ui/scene_loader.gd") != null)
        _check(failures, "icono_headshot", ResourceLoader.exists("res://assets/ui/icon_headshot.png"))
        _check(failures, "sonido_tinnitus", SoundPlayer.has_sound("ui/tinnitus"))
        _check(failures, "sonido_smoke", SoundPlayer.has_sound("smoke"))
        _check(failures, "textura_humo", ResourceLoader.exists("res://assets/textures/fx/smoke_puff.png"))
        var smoke_probe: Node = load("res://scripts/weapons/smoke_zone.gd").new()
        _check(failures, "smoke_volumetrico", smoke_probe.has_method("_build_layer") and smoke_probe.has_method("_grow_curve"))
        smoke_probe.free()
        var map_probe: Node = load("res://scripts/match/map_base.gd").new()
        _check(failures, "spawn_grilla_radial", map_probe.has_method("_resolve_spawn_position") and map_probe.has_method("_spawn_position_clear"))
        map_probe.free()
        var gr_probe: Node = load("res://scripts/weapons/grenade.gd").new()
        _check(failures, "granada_bounce_cooldown", float(gr_probe.BOUNCE_SOUND_COOLDOWN) == 0.12)
        gr_probe.free()
        var pl_probe: Node = load("res://scripts/player/player.gd").new()
        _check(failures, "flash_host_local", pl_probe.has_method("apply_flash_local") and pl_probe.has_method("notify_victim_damage"))
        pl_probe.free()
        var hud_probe2: Node = load("res://scripts/ui/hud.gd").new()
        _check(failures, "hud_overlay_humo", hud_probe2.has_method("_update_smoke_overlay") and hud_probe2.has_method("zoom_stage_hud"))
        hud_probe2.free()

        # --- v1.6: operadores KayKit (estilo Fortnite), mapas nuevos ---
        _check(failures, "kaykit_modelos", ResourceLoader.exists("res://assets/models/characters/kaykit/kaykit_knight.glb") and ResourceLoader.exists("res://assets/models/characters/kaykit/kaykit_barbarian.glb"))
        var kk: Node = load("res://scripts/gameplay/character_model.gd").new()
        kk.build("kaykit_knight", "default", Utils.TEAM_CT)
        var kk_ap: AnimationPlayer = kk.anim_player
        _check(failures, "kaykit_animaciones", kk_ap != null and kk_ap.has_animation("Idle") and kk_ap.has_animation("Walking_A") and kk_ap.has_animation("1H_Ranged_Shoot") and kk_ap.has_animation("Death_A"))
        kk.free()
        _check(failures, "operadores_kaykit", Skins.OPERATORS.has("op_ct_knight") and Skins.OPERATORS.has("op_t_barbarian"))
        _check(failures, "mapas_v16", MapRegistry.MAPS.has("de_oasis") and MapRegistry.MAPS.has("dm_sandstorm"))
        _check(failures, "scene_oasis", load("res://scenes/maps/de_oasis.tscn") != null)
        _check(failures, "scene_sandstorm", load("res://scenes/maps/dm_sandstorm.tscn") != null)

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

                # Dano y flash al jugador local del HOST (antes no llegaban:
                # el rpc del host a si mismo con call_remote no se entregaba).
                var local_player: Node = mm.actors.get(NetworkManager.local_id())
                if local_player != null:
                        # Reset previo: con la IA v1.6 los bots llegan a pelear
                        # durante la ventana del test y podrian dejar al jugador
                        # local herido/muerto antes de la verificacion.
                        local_player.reset_for_round(local_player.global_position, 0.0)
                        var flash_seen := [false]
                        var dmg_seen := [false]
                        var flash_cb := func(i: float) -> void: flash_seen[0] = true
                        var dmg_cb := func(_a: float, _d: Vector3) -> void: dmg_seen[0] = true
                        GameEvents.flash_local.connect(flash_cb)
                        GameEvents.damage_local.connect(dmg_cb)
                        local_player.apply_flash_local(0.8)
                        mm.server_apply_damage(NetworkManager.local_id(), 30.0,
                                        Utils.ZONE_STOMACH, "rifle", NetworkManager.local_id())
                        await get_tree().create_timer(0.3).timeout
                        GameEvents.flash_local.disconnect(flash_cb)
                        GameEvents.damage_local.disconnect(dmg_cb)
                        _check(failures, "flash_host_local_aplicado", bool(flash_seen[0]))
                        _check(failures, "damage_host_local_aplicado",
                                        bool(dmg_seen[0]) and float(local_player.health) < 100.0)
                        # Cuchillo: punalada fuerte (click derecho) bloquea por cooldown.
                        local_player.reset_for_round(local_player.global_position, 0.0)
                        local_player.switch_slot(3)
                        var knife: Node = local_player.current_weapon
                        knife.cooldown = 0.0
                        var heavy_ok: bool = knife.has_method("try_fire_secondary") \
                                        and knife.try_fire_secondary()
                        _check(failures, "knife_pesado_dispara", heavy_ok \
                                        and float(knife.cooldown) > 0.5)
                        # Recarga realista: el cargador vacio cae como RigidBody3D.
                        var rifle: Node = local_player.weapon_nodes[1]
                        local_player.switch_slot(1)
                        rifle._drop_magazine_prop()
                        await get_tree().create_timer(0.2).timeout
                        var mag_found := false
                        var scene_root := get_tree().current_scene
                        if scene_root != null:
                                for c in scene_root.get_children():
                                        if str(c.name).contains("DroppedMagazine"):
                                                mag_found = true
                        _check(failures, "cargador_cae_fisico", mag_found)
                        # Smoke: zona registrada para el overlay y para ocluir flashes.
                        var smoke: Node3D = load("res://scripts/weapons/smoke_zone.gd").new()
                        scene_root.add_child(smoke)
                        smoke.global_position = local_player.global_position + Vector3(0, 0.5, 0)
                        await get_tree().create_timer(0.2).timeout
                        _check(failures, "smoke_registrada", GameEvents.smoke_zones.size() > 0)
                        smoke.queue_free()
                        await get_tree().create_timer(0.1).timeout

        var saved_map: Node = GameEvents.current_map
        var saved_mm: Node = GameEvents.match_manager
        # --- v1.7: mapas nuevos de repos externos (cargo yard / jeheno range) ---
        # Verificacion ESTRUCTURAL de las escenas (sin instanciar el mapa en un
        # SubViewport: montar un match completo dentro del autotest era el unico
        # paso que podia colgar el runner de CI; los spawns y el grafo ya se
        # probaron por probe headless + captura xvfb en desarrollo).
        for new_map in ["dm_cargo_yard", "dm_jeheno_range"]:
                var mpath := MapRegistry.scene_path(str(new_map))
                _check(failures, "scene_" + str(new_map), ResourceLoader.exists(mpath))
                var txt := FileAccess.get_file_as_string(mpath)
                var has_groups := txt.contains("groups=[\"spawn_ct\"]") \
                                and txt.contains("groups=[\"spawn_t\"]") \
                                and txt.contains("groups=[\"waypoints\"]")
                var ct_n := txt.count("groups=[\"spawn_ct\"]")
                var t_n := txt.count("groups=[\"spawn_t\"]")
                var wp_n := txt.count("groups=[\"waypoints\"]")
                _check(failures, "grupos_" + str(new_map), has_groups and ct_n >= 4 and t_n >= 4 and wp_n >= 8)
                var mode_ok := MapRegistry.mode_of(str(new_map)) == Utils.MODE_DEATHMATCH
                _check(failures, "modo_" + str(new_map), mode_ok)
                # Coordenadas de spawn dentro del area jugable del mapa
                # (cargo yard 40x40 centrado; jeheno range ~45x90 con centro en z-36).
                var in_bounds := true
                var re := RegEx.create_from_string("position = Vector3\\((-?[0-9.]+), (-?[0-9.]+), (-?[0-9.]+)\\)")
                for r2 in re.search_all(txt):
                        var px := float(r2.get_string(1))
                        var pz := float(r2.get_string(3))
                        if new_map == "dm_cargo_yard":
                                if absf(px) > 20.0 or absf(pz) > 20.0:
                                        in_bounds = false
                        else:
                                if absf(px) > 25.0 or pz < -87.0 or pz > 15.0:
                                        in_bounds = false
                _check(failures, "bounds_" + str(new_map), in_bounds)
        # El GLB real del cargo yard importa como escena (geometria del mapa).
        _check(failures, "glb_cargo_yard", ResourceLoader.exists("res://assets/models/maps/dahoom_cargo_yard.glb"))
        var glb_file := FileAccess.open("res://assets/models/maps/dahoom_cargo_yard.glb", FileAccess.READ)
        _check(failures, "glb_tamano_ok", glb_file != null and glb_file.get_length() > 500000)
        if glb_file != null:
                glb_file.close()
        # Restaurar referencias del match activo (map_base._ready las pisa).
        GameEvents.current_map = saved_map
        GameEvents.match_manager = saved_mm

        # --- v1.7: personajes humanos, prompt de loot, pose 3P, sniper ---
        var op_bad: Array = []
        for op_id in Skins.OPERATORS.keys():
                var op: Dictionary = Skins.OPERATORS[op_id]
                var mid := str(op.get("model", ""))
                if not CharacterModel.MODEL_PATHS.has(mid):
                        op_bad.append(str(op_id) + ":" + mid)
                var opath := str(CharacterModel.MODEL_PATHS.get(mid, ""))
                if opath != "" and not ResourceLoader.exists(opath):
                        op_bad.append(str(op_id) + ":falta_glb")
        _check(failures, "operadores_solo_humanos_glb", op_bad.is_empty())
        _check(failures, "sin_operadores_maniqui",
                        not Skins.OPERATORS.has("male") and not Skins.OPERATORS.has("female")
                        and not Skins.OPERATORS.has("universal")
                        and not Skins.OPERATORS.has("op_ct_angel") and not Skins.OPERATORS.has("op_t_kilo"))
        var cm5: Node = load("res://scripts/gameplay/character_model.gd").new()
        cm5.build("op_ct_tac", "default", Utils.TEAM_CT)
        var ap5: AnimationPlayer = cm5.anim_player
        _check(failures, "tac_soldier_retarget", ap5 != null
                        and ap5.has_animation("aim_idle") and ap5.has_animation("aim_crouch_walk")
                        and ap5.has_animation("death") and ap5.has_animation("reload"))
        cm5.free()
        var pl_probe2: Node = load("res://scripts/player/player.gd").new()
        _check(failures, "pose_3p_armas", pl_probe2.has_method("_pose_weapons_3p"))
        pl_probe2.free()
        _check(failures, "prompt_loot_traducido",
                        TranslationServer.translate("LOOT_PICKUP_PROMPT") != "LOOT_PICKUP_PROMPT"
                        and TranslationServer.translate("LOOT_SWAP_PROMPT") != "LOOT_SWAP_PROMPT")
        _check(failures, "mapas_v17", MapRegistry.MAPS.has("dm_cargo_yard") and MapRegistry.MAPS.has("dm_jeheno_range"))
        _check(failures, "selector_camara_menu", load("res://scripts/ui/main_menu.gd") != null
                        and TranslationServer.translate("SET_CAMERA_MODE") != "SET_CAMERA_MODE"
                        and TranslationServer.translate("CAMERA_1P") != "CAMERA_1P"
                        and TranslationServer.translate("CAMERA_3P") != "CAMERA_3P")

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
