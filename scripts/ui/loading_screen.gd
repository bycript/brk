## Pantalla de carga inicial: logo de Broke Strike + barra de progreso
## animada + texto de estado en el idioma activo. Precarga en segundo plano
## (ResourceLoader.load_threaded_request) de menu, HUD, jugador, armas, mapas
## y modelos; al terminar hace fade suave al menu principal.
extends Control

const MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const PRELOAD_PATHS := [
        "res://scenes/ui/main_menu.tscn",
        "res://scenes/ui/hud.tscn",
        "res://scenes/player/player.tscn",
        "res://scenes/weapons/weapon_rifle.tscn",
        "res://scenes/weapons/weapon_pistol.tscn",
        "res://scenes/weapons/weapon_knife.tscn",
        "res://scenes/weapons/bullet.tscn",
        "res://scenes/weapons/grenade.tscn",
        "res://scenes/weapons/c4.tscn",
        "res://assets/models/characters/char_soldier_ct.glb",
        "res://assets/models/characters/char_soldier_t.glb",
        "res://assets/models/characters/char_soldier.glb",
        "res://assets/models/weapons/weapon_rifle.glb",
        "res://assets/models/weapons/weapon_pistol.glb",
        "res://assets/models/weapons/weapon_knife.glb",
        "res://scripts/gameplay/loot_pickup.gd",
        "res://scripts/gameplay/corpse.gd",
        "res://scripts/gameplay/character_model.gd",
]
## Los mapas YA NO se precargan al arrancar: cada uno pesa decenas de MB y
## mantener ambos en RAM (ademas del bloqueo de load_threaded_get al cerrar)
## llevaba a PCs de bajos recursos al limite (crasheos). Se cargan on-demand
## con la pantalla de carga de partida (SceneLoader).
const MAP_PATHS := []
const TIMEOUT := 12.0

var _status: Label = null
var _bar: ProgressBar = null
var _logo: TextureRect = null
var _bg: ColorRect = null
var _pending := 0
var _done := 0
var _elapsed := 0.0
var _switching := false
var _pulse := 0.0


func _ready() -> void:
        # Tema compartido Rockstar (paleta global del proyecto).
        var theme_res: Theme = load("res://assets/ui/rockstar_theme.tres")
        if theme_res != null:
                theme = theme_res
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        _bg = $Background
        _logo = $Logo
        _status = $BarBox/Status
        _bar = $BarBox/Bar
        _bar.value = 0.0
        _refresh_text()

        # Precarga thread-safe: menu + recursos de partida + mapas.
        var paths := PRELOAD_PATHS.duplicate()
        paths.append_array(MAP_PATHS)
        for p in paths:
                if ResourceLoader.exists(p):
                        var err := ResourceLoader.load_threaded_request(p, "", true)
                        if err == OK:
                                _pending += 1
        print("[Loading] precarga lanzada: %d recursos" % _pending)


func _refresh_text() -> void:
        _status.text = TranslationServer.translate("LOADING_ASSETS")
        _bar.modulate = Color(0.988, 0.686, 0.09, 1)


func _process(delta: float) -> void:
        _pulse += delta
        # Pulso suave del logo mientras carga.
        if _logo != null:
                _logo.modulate.a = 0.88 + 0.12 * absf(sin(_pulse * 2.0))
        _bar.value = _progress()
        if _switching:
                return
        _elapsed += delta
        if _pending == 0 or _all_ready() or _elapsed > TIMEOUT:
                _go_menu()


func _progress() -> float:
        if _pending == 0:
                return 1.0
        return clampf(float(_done) / float(_pending), 0.02, 1.0)


func _all_ready() -> bool:
        var ready_count := 0
        for p in _requested():
                var st := ResourceLoader.load_threaded_get_status(p)
                if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
                        ready_count += 1
        _done = ready_count
        return ready_count >= _pending


var _requested_cache: Array = []

func _requested() -> Array:
        if _requested_cache.is_empty():
                var paths := PRELOAD_PATHS.duplicate()
                paths.append_array(MAP_PATHS)
                for p in paths:
                        if ResourceLoader.exists(p):
                                _requested_cache.append(p)
        return _requested_cache


func _go_menu() -> void:
        if _switching:
                return
        # Si una pantalla de carga de mapa ya esta activa (arranque offline
        # desde el autotest o join automatico), no pisar el cambio de escena:
        # el SceneLoader hace el cambio con su propia barra de progreso.
        for c in get_tree().root.get_children():
                if c is SceneLoader:
                        return
        _switching = true
        _status.text = TranslationServer.translate("LOADING_READY")
        _bar.value = 1.0
        # Recoger SOLO los recursos cuya carga asincrona ya termino.
        # load_threaded_get sobre un recurso aun EN PROGRESO BLOQUEA el hilo
        # principal (pantalla de carga congelada en PCs lentos).
        for p in _requested():
                var st := ResourceLoader.load_threaded_get_status(p)
                if st != ResourceLoader.THREAD_LOAD_LOADED:
                        continue
                var res := ResourceLoader.load_threaded_get(p)
                if res == null:
                        print("[Loading] aviso: no se pudo precargar ", p)
        print("[Loading] listo -> menu principal")
        var tw := create_tween()
        tw.tween_property(self, "modulate", Color(1, 1, 1, 0), 0.55)
        tw.tween_callback(func() -> void:
                get_tree().change_scene_to_file(MAIN_MENU))
