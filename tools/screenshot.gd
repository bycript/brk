## Herramienta de captura de pantalla para verificacion visual local.
## Uso:
##   xvfb-run -a godot --path . --rendering-driver opengl3 -s tools/screenshot.gd -- <modo> <salida.png>
## Modos: character_male | character_female | menu | map_warehouse | map_crossfire
extends SceneTree

const GRENADE_SCENE := "res://scenes/weapons/grenade.tscn"

var mode := "character_male"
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
        match mode:
                "character_male":
                        _scene_character("res://assets/models/characters/character_male.glb", "walk")
                "character_male_die":
                        _scene_character("res://assets/models/characters/character_male.glb", "die")
                "character_female":
                        _scene_character("res://assets/models/characters/character_female.glb", "sprint")
                "character_hold":
                        _scene_character("res://assets/models/characters/character_male.glb", "holding-both-shoot")
                "character_weapon":
                        _scene_character_weapon()
                "weapons":
                        _scene_weapons()
                "menu":
                        change_scene_to_file("res://scenes/ui/main_menu.tscn")
                "loading":
                        change_scene_to_file("res://scenes/ui/loading_screen.tscn")
                "map_warehouse":
                        change_scene_to_file("res://scenes/maps/de_warehouse.tscn")
                "map_crossfire":
                        change_scene_to_file("res://scenes/maps/dm_crossfire.tscn")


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


func _process(_delta: float) -> bool:
        _frames += 1
        var wait_frames := 8 if mode == "loading" else 40
        if _frames == wait_frames:
                var img := root.get_viewport().get_texture().get_image()
                DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
                img.save_png(out_path)
                print("[shot] guardado ", out_path, " ", img.get_size())
                quit(0)
        return false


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
