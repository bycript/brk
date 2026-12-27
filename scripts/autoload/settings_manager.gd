## Ajustes del jugador (autoload). Persiste en user://settings.cfg y aplica:
## idioma (auto/EN/ES/PT con deteccion del SO), sensibilidad, volumenes,
## graficos bajos, ventana, nombre, personaje y skins equipadas.
extends Node

signal settings_changed

const SUPPORTED_LANGS := ["en", "es", "pt"]
const SETTINGS_PATH := "user://settings.cfg"

## "auto" detecta el idioma del SO; si no esta soportado cae a "en".
var locale_mode := "auto"
var sensitivity := 1.0
var master_volume := 0.8
var sfx_volume := 0.8
var low_graphics := true
## "fullscreen" (por defecto, pantalla completa) o "windowed" (1280x720).
var display_mode := "fullscreen"
## Camara por defecto: "1p" (primera persona) o "3p" (tercera persona).
## Se puede alternar en caliente con la tecla V dentro de la partida.
var camera_mode := "1p"
## Spray equipado (textura PNG en assets/sprays/, tecla T en partida).
var spray_id := "spray_logo"
var player_name := "Player"
var admin_token := ""

## ------------------------------------------------------------------ crosshair (estilo CS:GO)
## Presets: "dynamic" (clasica dinamica), "dot" (punto central),
## "cross" (cruz fina), "tshape" (T-shape sin tramo superior).
var cross_preset := "dynamic"
var cross_color := Color(0.32, 0.98, 0.4)
var cross_size := 7.0
var cross_thickness := 2.0
var cross_gap := 4.0
var cross_dot := false
var cross_outline := true
var cross_dynamic := true


## Aplica un preset modificando los campos individuales (el editor luego
## permite ajustarlos a gusto).
func apply_crosshair_preset(preset: String) -> void:
        cross_preset = preset
        match preset:
                "dynamic":
                        cross_size = 7.0
                        cross_thickness = 2.0
                        cross_gap = 4.0
                        cross_dot = false
                        cross_outline = true
                        cross_dynamic = true
                "dot":
                        cross_size = 0.0
                        cross_thickness = 2.0
                        cross_gap = 0.0
                        cross_dot = true
                        cross_outline = true
                        cross_dynamic = true
                "cross":
                        cross_size = 9.0
                        cross_thickness = 1.0
                        cross_gap = 3.0
                        cross_dot = false
                        cross_outline = true
                        cross_dynamic = false
                "tshape":
                        cross_size = 7.0
                        cross_thickness = 2.0
                        cross_gap = 4.0
                        cross_dot = false
                        cross_outline = true
                        cross_dynamic = true
        save_settings()
        settings_changed.emit()


func set_crosshair(prop: String, value) -> void:
        set("cross_" + prop, value)
        save_settings()
        settings_changed.emit()

## Elecciones visuales del jugador (Locker).
var character_id := "op_ct_recon"
var skin_character := "default"
var skin_rifle := "rifle_default"
var skin_pistol := "pistol_default"
var skin_knife := "knife_default"
var skin_grenade := "grenade_default"
var skin_backpack := "bp_none"


func _ready() -> void:
        _load_settings()
        _apply_locale()
        _apply_audio()
        _apply_window()
        settings_changed.emit()


## ------------------------------------------------------------------ idioma
func set_locale_mode(mode: String) -> void:
        locale_mode = mode
        _apply_locale()
        save_settings()
        settings_changed.emit()


func current_language() -> String:
        if locale_mode != "auto" and SUPPORTED_LANGS.has(locale_mode):
                return locale_mode
        var sys := OS.get_locale_language()
        return sys if SUPPORTED_LANGS.has(sys) else "en"


func _apply_locale() -> void:
        TranslationServer.set_locale(current_language())


## ------------------------------------------------------------------ audio
func set_master_volume(v: float) -> void:
        master_volume = clampf(v, 0.0, 1.0)
        _apply_audio()
        save_settings()
        settings_changed.emit()


func set_sfx_volume(v: float) -> void:
        sfx_volume = clampf(v, 0.0, 1.0)
        _apply_audio()
        save_settings()
        settings_changed.emit()


func _ensure_bus(bus_name: String) -> int:
        var idx := AudioServer.get_bus_index(bus_name)
        if idx == -1:
                AudioServer.add_bus()
                idx = AudioServer.bus_count - 1
                AudioServer.set_bus_name(idx, bus_name)
                AudioServer.set_bus_send(idx, "Master")
        return idx


func _apply_audio() -> void:
        var master := _ensure_bus("Master")
        AudioServer.set_bus_volume_db(master, linear_to_db(maxf(master_volume, 0.0001)))
        AudioServer.set_bus_mute(master, master_volume <= 0.001)
        var sfx := _ensure_bus("SFX")
        AudioServer.set_bus_volume_db(sfx, linear_to_db(maxf(sfx_volume, 0.0001)))
        AudioServer.set_bus_mute(sfx, sfx_volume <= 0.001)


## ------------------------------------------------------------------ graficos / ventana
func set_low_graphics(enabled: bool) -> void:
        low_graphics = enabled
        save_settings()
        settings_changed.emit()


## Selector Display Mode: "fullscreen" / "windowed". Aplicacion en caliente
## via DisplayServer y persistencia en user://settings.cfg.
func set_display_mode(mode: String) -> void:
        display_mode = "windowed" if mode == "windowed" else "fullscreen"
        _apply_window()
        save_settings()
        settings_changed.emit()


## Compatibilidad con codigo viejo (checkbox).
func set_fullscreen(enabled: bool) -> void:
        set_display_mode("fullscreen" if enabled else "windowed")


## Camara 1P/3P: se aplica en el proximo spawn (o al alternar con V en vivo).
func set_camera_mode(mode: String) -> void:
        camera_mode = "3p" if mode == "3p" else "1p"
        save_settings()
        settings_changed.emit()


func set_spray_id(id: String) -> void:
        spray_id = id
        save_settings()
        settings_changed.emit()


func apply_graphics_to_viewport(vp: Viewport) -> void:
        if vp == null:
                return
        vp.scaling_3d_scale = 0.75 if low_graphics else 1.0
        vp.msaa_3d = Viewport.MSAA_DISABLED if low_graphics else Viewport.MSAA_2X


func _apply_window() -> void:
        var win := get_window()
        if win == null:
                return
        if display_mode == "fullscreen":
                DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
                win.mode = Window.MODE_FULLSCREEN
        else:
                DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
                win.mode = Window.MODE_WINDOWED
                var size := Vector2i(1280, 720)
                win.size = size
                if DisplayServer.get_screen_count() > 0:
                        var screen_center := DisplayServer.screen_get_position(0) + DisplayServer.screen_get_size(0) / 2
                        DisplayServer.window_set_position(screen_center - size / 2)


## ------------------------------------------------------------------ perfil
func set_player_name(name_text: String) -> void:
        player_name = Utils.sanitize_text(name_text, 16)
        if player_name.is_empty():
                player_name = "Player"
        save_settings()
        settings_changed.emit()


## ------------------------------------------------------------------ persistencia
func save_settings() -> void:
        var cfg := ConfigFile.new()
        cfg.set_value("video", "locale_mode", locale_mode)
        cfg.set_value("video", "low_graphics", low_graphics)
        cfg.set_value("video", "display_mode", display_mode)
        cfg.set_value("video", "camera_mode", camera_mode)
        cfg.set_value("locker", "spray_id", spray_id)
        cfg.set_value("crosshair", "preset", cross_preset)
        cfg.set_value("crosshair", "color", cross_color)
        cfg.set_value("crosshair", "size", cross_size)
        cfg.set_value("crosshair", "thickness", cross_thickness)
        cfg.set_value("crosshair", "gap", cross_gap)
        cfg.set_value("crosshair", "dot", cross_dot)
        cfg.set_value("crosshair", "outline", cross_outline)
        cfg.set_value("crosshair", "dynamic", cross_dynamic)
        cfg.set_value("input", "sensitivity", sensitivity)
        cfg.set_value("audio", "master_volume", master_volume)
        cfg.set_value("audio", "sfx_volume", sfx_volume)
        cfg.set_value("profile", "player_name", player_name)
        cfg.set_value("profile", "admin_token", admin_token)
        cfg.set_value("locker", "character_id", character_id)
        cfg.set_value("locker", "skin_character", skin_character)
        cfg.set_value("locker", "skin_rifle", skin_rifle)
        cfg.set_value("locker", "skin_pistol", skin_pistol)
        cfg.set_value("locker", "skin_knife", skin_knife)
        cfg.set_value("locker", "skin_grenade", skin_grenade)
        cfg.set_value("locker", "skin_backpack", skin_backpack)
        cfg.save(SETTINGS_PATH)


func _load_settings() -> void:
        var cfg := ConfigFile.new()
        if cfg.load(SETTINGS_PATH) != OK:
                return
        locale_mode = str(cfg.get_value("video", "locale_mode", "auto"))
        low_graphics = bool(cfg.get_value("video", "low_graphics", true))
        # Migracion desde el viejo booleano fullscreen.
        if cfg.has_section_key("video", "display_mode"):
                display_mode = "windowed" if str(cfg.get_value("video", "display_mode", "fullscreen")) == "windowed" else "fullscreen"
        elif cfg.has_section_key("video", "fullscreen"):
                display_mode = "fullscreen" if bool(cfg.get_value("video", "fullscreen", true)) else "windowed"
        else:
                display_mode = "fullscreen"
        sensitivity = float(cfg.get_value("input", "sensitivity", 1.0))
        camera_mode = "3p" if str(cfg.get_value("video", "camera_mode", "1p")) == "3p" else "1p"
        spray_id = str(cfg.get_value("locker", "spray_id", "spray_logo"))
        cross_preset = str(cfg.get_value("crosshair", "preset", "dynamic"))
        var cc: Color = cfg.get_value("crosshair", "color", Color(0.32, 0.98, 0.4))
        cross_color = cc
        cross_size = float(cfg.get_value("crosshair", "size", 7.0))
        cross_thickness = float(cfg.get_value("crosshair", "thickness", 2.0))
        cross_gap = float(cfg.get_value("crosshair", "gap", 4.0))
        cross_dot = bool(cfg.get_value("crosshair", "dot", false))
        cross_outline = bool(cfg.get_value("crosshair", "outline", true))
        cross_dynamic = bool(cfg.get_value("crosshair", "dynamic", true))
        master_volume = float(cfg.get_value("audio", "master_volume", 0.8))
        sfx_volume = float(cfg.get_value("audio", "sfx_volume", 0.8))
        player_name = str(cfg.get_value("profile", "player_name", "Player"))
        admin_token = str(cfg.get_value("profile", "admin_token", ""))
        character_id = str(cfg.get_value("locker", "character_id", "op_ct_recon"))
        skin_character = str(cfg.get_value("locker", "skin_character", "default"))
        skin_rifle = str(cfg.get_value("locker", "skin_rifle", "rifle_default"))
        skin_pistol = str(cfg.get_value("locker", "skin_pistol", "pistol_default"))
        skin_knife = str(cfg.get_value("locker", "skin_knife", "knife_default"))
        skin_grenade = str(cfg.get_value("locker", "skin_grenade", "grenade_default"))
        skin_backpack = str(cfg.get_value("locker", "skin_backpack", "bp_none"))
