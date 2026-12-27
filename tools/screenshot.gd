## Herramienta de captura de pantalla para verificacion visual local.
## Uso:
##   xvfb-run -a godot --path . --rendering-driver opengl3 -s tools/screenshot.gd -- <modo> <salida.png>
## Modos: soldier_ct | soldier_t | soldier_mp | soldier_tac | menu | map_warehouse | map_cargo_yard | map_crossfire
extends SceneTree

const GRENADE_SCENE := "res://scenes/weapons/grenade.tscn"

var mode := "soldier_ct"
var out_path := "/tmp/render/shot.png"
var _frames := 0


func _init() -> void:
        var args := OS.get_cmdline_user_args()
        if args.size() >= 1:
                mode = args[0]
        if args.size() >= 2:
                out_path = args[1]
        root.size = Vector2i(1280, 720)


func _initialize() -> void:
        # En modo -s los autoloads NO se registran solos: instanciarlos a mano
        # para que los scripts del juego (GameEvents, SettingsManager, ...)
        # compilen y el HUD/mapas funcionen igual que en el juego real.
        _register_autoloads()
        match mode:
                "soldier_ct":
                        _scene_character("res://assets/models/characters/char_soldier_ct.glb", "Run")
                "soldier_t":
                        _scene_character("res://assets/models/characters/char_soldier_t.glb", "Run_Gun")
                "soldier_mp":
                        _scene_character("res://assets/models/characters/char_soldier.glb", "aim_run")
                "soldier_tac":
                        _scene_character("res://assets/models/characters/char_soldier_tac.glb", "aim_walk")
                "soldier_ct_die":
                        _scene_character("res://assets/models/characters/char_soldier_ct.glb", "Death")
                "character_weapon":
                        _scene_character_weapon()
                "weapons":
                        _scene_weapons()
                "menu":
                        change_scene_to_file("res://scenes/ui/main_menu.tscn")
                "menu_crosshair":
                        change_scene_to_file("res://scenes/ui/main_menu.tscn")
                "loading":
                        change_scene_to_file("res://scenes/ui/loading_screen.tscn")
                "map_warehouse":
                        change_scene_to_file("res://scenes/maps/de_warehouse.tscn")
                "map_crossfire":
                        change_scene_to_file("res://scenes/maps/dm_crossfire.tscn")
                "map_warehouse_top":
                        change_scene_to_file("res://scenes/maps/de_warehouse.tscn")
                "map_crossfire_top":
                        change_scene_to_file("res://scenes/maps/dm_crossfire.tscn")
                "map_cargo_yard":
                        change_scene_to_file("res://scenes/maps/dm_cargo_yard.tscn")
                "map_jeheno_range":
                        change_scene_to_file("res://scenes/maps/dm_jeheno_range.tscn")
                "match_3p":
                        # Partida real offline: verifica visualmente bots de
                        # frente y el agarre 3P del arma (pose determinista).
                        # NOTA: en modo -s los autoloads no son identificadores
                        # de compilacion: obtenerlos por nodo.
                        var nm := root.get_node_or_null("NetworkManager")
                        if nm != null:
                                nm.call("start_offline", "de_warehouse", "easy", 1)
                "viewmodel_rifle":
                        _scene_viewmodel("rifle")
                "viewmodel_sniper":
                        _scene_viewmodel("sniper")
                "viewmodel_pistol":
                        _scene_viewmodel("pistol")
                "viewmodel_knife":
                        _scene_viewmodel("knife")
                "viewmodel_shotgun":
                        _scene_viewmodel("shotgun")
                "operator_ct":
                        _scene_operator("op_ct_sgt")
                "operator_t":
                        _scene_operator("op_t_bravo")
                "operator_mp":
                        _scene_operator("op_ct_recon")
                "operator_page":
                        change_scene_to_file("res://scenes/ui/main_menu.tscn")
                "map_dustyard":
                        change_scene_to_file("res://scenes/maps/de_dustyard.tscn")
                "map_dustyard_top":
                        change_scene_to_file("res://scenes/maps/de_dustyard.tscn")
                "map_aim_range":
                        change_scene_to_file("res://scenes/maps/aim_range.tscn")
                "map_aim_range_top":
                        change_scene_to_file("res://scenes/maps/aim_range.tscn")
                "viewmodel_grenade":
                        _scene_viewmodel("grenade")
                "weapon_only":
                        _scene_weapon_only()



## Prepara la escena 3P: jugador local en tercera persona y un bot delante
## mirando hacia la camara (para verificar facing y agarre del arma).
func _setup_match_3p() -> void:
        var ge: Node = root.get_node_or_null("GameEvents")
        var nm: Node = root.get_node_or_null("NetworkManager")
        if ge == null or nm == null:
                return
        var mm: Node = ge.get("match_manager")
        if mm == null:
                print("[shot] sin match_manager")
                return
        var local: Node = mm.actors.get(nm.call("local_id"))
        if local == null:
                print("[shot] sin jugador local")
                return
        var bot: Node = null
        for pid in mm.actors:
                var a: Node = mm.actors[pid]
                if a.is_bot and a != local:
                        bot = a
                        break
        if bot == null:
                print("[shot] sin bots")
                return
        local.set_camera_mode("3p", false)
        # Bot 2.5 m al frente del jugador, mirando hacia el (para ver su cara
        # y su arma apuntando a la camara).
        bot.global_position = local.global_position + Vector3(0, 0, -2.6)
        bot.look_yaw = PI
        bot.rotation.y = PI
        bot.velocity = Vector3.ZERO
        print("[shot] match_3p preparado: local=%s bot=%s" % [local.name, bot.name])


## Registra los autoloads del proyecto (mismo orden que project.godot).
func _register_autoloads() -> void:
        var autoloads := {
                "SettingsManager": "res://scripts/autoload/settings_manager.gd",
                "GameEvents": "res://scripts/autoload/game_events.gd",
                "SoundPlayer": "res://scripts/autoload/sound_player.gd",
                "ServerResolver": "res://scripts/autoload/server_resolver.gd",
                "NetworkManager": "res://scripts/autoload/network_manager.gd",
                "AdminManager": "res://scripts/autoload/admin_manager.gd",
                "StoreManager": "res://scripts/autoload/store_manager.gd",
                "PluginManager": "res://scripts/autoload/plugin_manager.gd",
                "Bootstrap": "res://scripts/autoload/bootstrap.gd",
        }
        for k in autoloads:
                var path := str(autoloads[k])
                if not ResourceLoader.exists(path):
                        continue
                var script: GDScript = load(path)
                if script == null or not script.can_instantiate():
                        continue
                var node: Node = script.new()
                node.name = k
                root.add_child(node)

func _scene_character(path: String, anim: String) -> void:
        var scene_root := Node3D.new()
        root.add_child(scene_root)
        var world_env := WorldEnvironment.new()
        var env := Environment.new()
        env.background_mode = Environment.BG_COLOR
        env.background_color = Color(0.16, 0.18, 0.22)
        env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
        env.ambient_light_color = Color(0.8, 0.8, 0.85)
        env.ambient_light_energy = 0.7
        world_env.environment = env
        scene_root.add_child(world_env)
        var sun := DirectionalLight3D.new()
        sun.rotation_degrees = Vector3(-45, 30, 0)
        scene_root.add_child(sun)
        var model: Node3D = load(path).instantiate()
        scene_root.add_child(model)
        model.scale = Vector3.ONE * 1.75
        var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
        if ap != null:
                print("[shot] anims: ", ap.get_animation_list())
                if ap.has_animation(anim):
                        ap.play(anim)
                        var a := ap.get_animation(anim)
                        print("[shot] anim '%s' length=%.2f loop=%s" % [anim, a.length, str(a.loop_mode)])
                else:
                        print("[shot] SIN anim ", anim)
        # Piso de referencia
        var floor_mesh := MeshInstance3D.new()
        var pm := PlaneMesh.new()
        pm.size = Vector2(6, 6)
        floor_mesh.mesh = pm
        scene_root.add_child(floor_mesh)
        var cam := Camera3D.new()
        scene_root.add_child(cam)
        cam.position = Vector3(2.4, 1.7, 3.4)
        cam.look_at(Vector3(0, 0.9, 0))
        cam.current = true


func _find_meshes(n: Node) -> Array:
        var out := []
        if n is MeshInstance3D:
                out.append(n)
        for c in n.get_children():
                out.append_array(_find_meshes(c))
        return out


func _scene_weapons() -> void:
        var scene_root := Node3D.new()
        root.add_child(scene_root)
        var world_env := WorldEnvironment.new()
        var env := Environment.new()
        env.background_mode = Environment.BG_COLOR
        env.background_color = Color(0.12, 0.14, 0.17)
        env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
        env.ambient_light_color = Color(0.85, 0.85, 0.9)
        env.ambient_light_energy = 0.8
        world_env.environment = env
        scene_root.add_child(world_env)
        var sun := DirectionalLight3D.new()
        sun.rotation_degrees = Vector3(-40, 25, 0)
        scene_root.add_child(sun)
        var paths := {
                "rifle": "res://assets/models/weapons/weapon_rifle.glb",
                "pistol": "res://assets/models/weapons/weapon_pistol.glb",
                "knife": "res://assets/models/weapons/weapon_knife.glb",
                "he": "res://assets/models/weapons/grenade_he.glb",
                "flash": "res://assets/models/weapons/grenade_flash.glb",
                "c4": "res://assets/models/weapons/c4_pack.glb",
        }
        var i := 0
        for k in paths:
                var m: Node3D = load(paths[k]).instantiate()
                scene_root.add_child(m)
                m.position = Vector3(-2.5 + i * 1.0, 0.5, 0)
                var aabb := AABB(Vector3(-0.2, -0.2, -0.2), Vector3(0.4, 0.4, 0.4))
                var first := true
                for mi in _find_meshes(m):
                        if first:
                                aabb = mi.get_aabb()
                                first = false
                        else:
                                aabb = aabb.merge(mi.get_aabb())
                print("[shot] %s aabb=%s tam=%s" % [k, str(aabb), str(aabb.size)])
                i += 1
        var cam := Camera3D.new()
        scene_root.add_child(cam)
        cam.position = Vector3(0, 0.9, 4.2)
        cam.look_at(Vector3(0, 0.4, 0))
        cam.current = true


## Solo el arma GLB nueva (sin brazos) para verificar modelo/materiales.
func _scene_weapon_only() -> void:
        var scene_root := Node3D.new()
        root.add_child(scene_root)
        var we := WorldEnvironment.new()
        var env := Environment.new()
        env.background_mode = Environment.BG_COLOR
        env.background_color = Color(0.22, 0.24, 0.27)
        env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
        env.ambient_light_color = Color(0.8, 0.8, 0.85)
        env.ambient_light_energy = 0.9
        we.environment = env
        scene_root.add_child(we)
        var sun := DirectionalLight3D.new()
        sun.rotation_degrees = Vector3(-40, 30, 0)
        scene_root.add_child(sun)
        var paths := {
                "rifle": "res://assets/models/weapons/weapon_rifle_new.glb",
                "sniper": "res://assets/models/weapons/weapon_sniper_new.glb",
                "pistol": "res://assets/models/weapons/weapon_pistol_new.glb",
        }
        var i := 0
        for k in paths:
                var m: Node3D = load(paths[k]).instantiate()
                scene_root.add_child(m)
                m.position = Vector3(-1.6 + i * 1.6, 0.6, 0)
                var aabb := AABB(Vector3(-0.3, -0.3, -0.3), Vector3(0.6, 0.6, 0.6))
                var first := true
                for mi in _find_meshes(m):
                        if first:
                                aabb = mi.get_aabb()
                                first = false
                        else:
                                aabb = aabb.merge(mi.get_aabb())
                print("[shot] %s aabb=%s tam=%s" % [k, str(aabb), str(aabb.size)])
                i += 1
        var cam := Camera3D.new()
        scene_root.add_child(cam)
        cam.position = Vector3(0, 0.9, 3.6)
        cam.look_at(Vector3(0, 0.5, 0))
        cam.current = true


## Gizmo de ejes en el punto del viewmodel (X roja, Y verde, Z azul).
func _add_axes(parent: Node3D, pos: Vector3) -> void:
        var holder := Node3D.new()
        parent.add_child(holder)
        holder.position = pos
        var defs := [[Color(1, 0.2, 0.2), Vector3(0.12, 0.02, 0.02), Vector3(0.06, 0, 0)],
                [Color(0.2, 1, 0.2), Vector3(0.02, 0.12, 0.02), Vector3(0, 0.06, 0)],
                [Color(0.25, 0.4, 1.0), Vector3(0.02, 0.02, 0.12), Vector3(0, 0, 0.06)]]
        for d in defs:
                var mi := MeshInstance3D.new()
                var bm := BoxMesh.new()
                bm.size = d[1]
                mi.mesh = bm
                var m := StandardMaterial3D.new()
                m.albedo_color = d[0]
                m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
                mi.material_override = m
                mi.position = d[2]
                holder.add_child(mi)


## Granada en mano para el modo screenshot (espera a que el rig este ready).
func _attach_grenade_shot(arms: ViewModelArms) -> void:
        await create_timer(0.25).timeout
        var slot: Node3D = arms.gun_slot()
        if slot == null:
                print("[shot] grenade slot null")
                return
        var holder := Node3D.new()
        slot.add_child(holder)
        holder.position = Vector3(0.0, 0.12, 0.08)
        var inst: Node3D = load("res://assets/models/weapons/grenade_he.glb").instantiate()
        inst.scale = Vector3.ONE * 1.6
        holder.add_child(inst)


## Viewmodel realista: camara + weapon node con brazos fps_arms (igual que
## en partida) para verificar el agarre y la alineacion de cada arma.
class DummyPlayer:
        extends Node3D
        var is_local: bool = true
        var velocity: Vector3 = Vector3.ZERO


func _scene_viewmodel(wid: String) -> void:
        var scene_root := Node3D.new()
        root.add_child(scene_root)
        var we := WorldEnvironment.new()
        var env := Environment.new()
        env.background_mode = Environment.BG_COLOR
        env.background_color = Color(0.22, 0.24, 0.27)
        env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
        env.ambient_light_color = Color(0.75, 0.75, 0.8)
        env.ambient_light_energy = 0.85
        we.environment = env
        scene_root.add_child(we)
        var sun := DirectionalLight3D.new()
        sun.rotation_degrees = Vector3(-38, 24, 0)
        sun.light_energy = 1.1
        scene_root.add_child(sun)
        var cam := Camera3D.new()
        scene_root.add_child(cam)
        cam.position = Vector3.ZERO
        cam.fov = 90.0
        cam.near = 0.05
        cam.current = true
        # Vista lateral para verificar el angulo real del arma (VM_SIDE=1).
        if OS.get_environment("VM_SIDE") == "1":
                cam.position = Vector3(0.55, 0.15, 0.55)
                cam.look_at(Vector3(0.0, -0.12, -0.45))
        var dummy := DummyPlayer.new()
        scene_root.add_child(dummy)
        var scene_path: String = str({
                "rifle": "res://scenes/weapons/weapon_rifle.tscn",
                "sniper": "res://scenes/weapons/weapon_sniper.tscn",
                "pistol": "res://scenes/weapons/weapon_pistol.tscn",
                "knife": "res://scenes/weapons/weapon_knife.tscn",
        }.get(wid, "res://scenes/weapons/weapon_rifle.tscn"))
        if OS.get_environment("VM_AXES") == "1":
                _add_axes(cam, Vector3(0, -0.24, -0.34))
        var w: Node3D = load(scene_path).instantiate()
        if wid == "grenade":
                # granada en mano: rig + modelo en el holder (como player.gd)
                var arms: ViewModelArms = ViewModelArms.new()
                cam.add_child(arms)
                arms.position = Vector3(0, -0.26, 0.02)
                _attach_grenade_shot(arms)
        else:
                cam.add_child(w)
                w.position = Vector3(0, -0.26, 0.02)
                w.weapon_id = wid
                w.setup(dummy, wid + "_default")
                if w.get("has_arms") != null and bool(w.get("has_arms")):
                        print("[shot] viewmodel %s con brazos OK" % wid)


func _scene_aabb(root: Node) -> AABB:
        var total := AABB(Vector3(-6, -1, -6), Vector3(12, 6, 12))
        var first := true
        var stack := [root]
        while not stack.is_empty():
                var n: Node = stack.pop_back()
                if n is MeshInstance3D or n is CSGPrimitive3D:
                        var xf := (n as Node3D).global_transform
                        if n is MeshInstance3D:
                                var ab := xf * (n as MeshInstance3D).get_aabb()
                                total = ab if first else total.merge(ab)
                                first = false
                for c in n.get_children():
                        stack.append(c)
        return total


func _process(_delta: float) -> bool:
        _frames += 1
        if _frames == 12 and (mode == "menu_crosshair" or mode == "operator_page"):
                var menu := current_scene
                if menu != null and menu.has_method("_show_page"):
                        if mode == "operator_page":
                                menu._open_operator("offline", {"map": "de_warehouse", "difficulty": "medium", "bots": 2})
                        else:
                                menu._show_page("crosshair")
        if _frames == 5 and mode.ends_with("_top"):
                # Camara aerea sobre el mapa (los mapas nuevos no tienen nodo
                # HUD propio; usar get_node_or_null).
                var hud := current_scene.get_node_or_null("HUD")
                if hud != null:
                        hud.visible = false
                var cam := Camera3D.new()
                current_scene.add_child(cam)
                var aabb := _scene_aabb(current_scene)
                var c := aabb.get_center()
                cam.position = Vector3(c.x, maxf(30.0, aabb.size.z * 0.75), c.z + 14.0)
                cam.look_at(Vector3(c.x, 0, c.z))
                cam.fov = 60.0
                cam.current = true
        if _frames == 8 and mode.begins_with("map_") and not mode.ends_with("_top"):
                # Vista a pie de mapa desde el borde sur (los mapas no tienen
                # camara propia hasta que spawnea el jugador).
                var cam2 := Camera3D.new()
                current_scene.add_child(cam2)
                if mode.contains("dustyard"):
                        cam2.position = Vector3(0, 2.8, 23)
                        cam2.look_at(Vector3(0, 1.0, -8))
                else:
                        cam2.position = Vector3(0, 2.2, 20)
                        cam2.look_at(Vector3(0, 1.0, -18))
                cam2.fov = 70.0
                cam2.current = true
        var wait_frames := 8 if mode == "loading" else 40
        if mode == "operator_page":
                wait_frames = 220
        if mode.begins_with("map_") and not mode.ends_with("_top"):
                wait_frames = 170
        if mode == "match_3p":
                wait_frames = 130
                if _frames == 100:
                        _setup_match_3p()
        if _frames == wait_frames:
                var img := root.get_viewport().get_texture().get_image()
                DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
                img.save_png(out_path)
                print("[shot] guardado ", out_path, " ", img.get_size())
                quit(0)
        return false


## Operador v1.4: CharacterModel con el id de operador elegido.
func _scene_operator(op_id: String) -> void:
        var scene_root := Node3D.new()
        root.add_child(scene_root)
        var we := WorldEnvironment.new()
        var env := Environment.new()
        env.background_mode = Environment.BG_COLOR
        env.background_color = Color(0.10, 0.10, 0.12)
        env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
        env.ambient_light_color = Color(0.75, 0.75, 0.8)
        env.ambient_light_energy = 0.75
        env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
        we.environment = env
        scene_root.add_child(we)
        var sun := DirectionalLight3D.new()
        sun.rotation_degrees = Vector3(-40, 28, 0)
        sun.light_energy = 1.15
        scene_root.add_child(sun)
        var rim := DirectionalLight3D.new()
        rim.rotation_degrees = Vector3(-16, 155, 0)
        rim.light_energy = 0.45
        rim.light_color = Color(1.0, 0.8, 0.55)
        scene_root.add_child(rim)
        var fm := MeshInstance3D.new()
        var pm := PlaneMesh.new()
        pm.size = Vector2(8, 8)
        fm.mesh = pm
        scene_root.add_child(fm)
        var char_model: Node3D = load("res://scripts/gameplay/character_model.gd").new()
        scene_root.add_child(char_model)
        var op: Dictionary = Skins.OPERATORS.get(op_id, {})
        char_model.build(op_id, str(op.get("skin", "default")), int(op.get("team", 1)), "bp_scout")
        if char_model.anim_player != null:
                var anim := "Idle" if char_model.anim_player.has_animation("Idle") else "aim_idle"
                char_model.anim_player.play(anim)
        var cam := Camera3D.new()
        scene_root.add_child(cam)
        cam.position = Vector3(1.7, 1.6, 2.9)
        cam.look_at(Vector3(0, 1.05, 0))
        cam.current = true


func _scene_character_weapon() -> void:
        var scene_root := Node3D.new()
        root.add_child(scene_root)
        var we := WorldEnvironment.new()
        var env := Environment.new()
        env.background_mode = Environment.BG_COLOR
        env.background_color = Color(0.16, 0.18, 0.22)
        env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
        env.ambient_light_color = Color(0.8, 0.8, 0.85)
        env.ambient_light_energy = 0.7
        we.environment = env
        scene_root.add_child(we)
        var sun := DirectionalLight3D.new()
        sun.rotation_degrees = Vector3(-45, 30, 0)
        scene_root.add_child(sun)
        var fm := MeshInstance3D.new()
        var pm := PlaneMesh.new()
        pm.size = Vector2(8, 8)
        fm.mesh = pm
        scene_root.add_child(fm)
        var char_model: Node3D = load("res://scripts/gameplay/character_model.gd").new()
        scene_root.add_child(char_model)
        char_model.build("male", "default", 0, "bp_none")
        var w: Node3D = load("res://scenes/weapons/weapon_rifle.tscn").instantiate()
        w.weapon_id = "rifle"
        scene_root.add_child(w)
        w.setup(char_model, "rifle_default")
        var attached: bool = char_model.attach_to_right_hand(w)
        print("[shot] attach=", attached)
        if char_model.anim_player != null:
                char_model.anim_player.play("holding-both-shoot")
        var cam := Camera3D.new()
        scene_root.add_child(cam)
        cam.position = Vector3(1.8, 1.6, 2.8)
        cam.look_at(Vector3(0, 1.1, 0))
        cam.current = true
