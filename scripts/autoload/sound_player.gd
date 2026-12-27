## SoundPlayer (autoload): sonidos internos del juego + carga de MP3 externos
## con validacion ESTRICTA de duracion (max 10.0 segundos).
##
## Los sonidos internos se indexan RECURSIVAMENTE desde res://assets/audio/
## por nombre de archivo (sin extension), asi los sets por carpeta
## (guns/ foley/ impacts/ steps/ explosion/ ui/ real/) estan disponibles con
## claves tipo "foley/ak_magin". Grabaciones reales CC0:
##  - real/   -> buddingmonkey FreeFirearmsSFXLibrary (CC0, recortadas)
##  - guns/   -> Magdump (MIT) variantes near/world/distant por arma
##  - foley/  -> Magdump (MIT) mecanica real (cargadores, cerrojos, bomba)
##  - impacts/, steps/, explosion/, ui/ -> Magdump (MIT)
## Audios externos: colocar archivos .mp3 en la carpeta de datos del juego:
##   user://sounds/  (ver README para la ruta por sistema operativo).
## Si un archivo supera 10.0 s se rechaza con aviso claro en pantalla/log.
extends Node

signal external_sounds_changed

const INTERNAL_DIR := "res://assets/audio/"
const EXTERNAL_DIR := "user://sounds/"
const MAX_EXTERNAL_SECONDS := 10.0
## Extensiones soportadas por sonido interno (orden de preferencia).
const SOUND_EXTS := [".wav", ".ogg", ".mp3"]

## Disparos reales por arma. "local": grabacion cercana CC0 (el propio tiro
## del jugador); "world": variante de mundo de Magdump para disparos ajenos
## (posicional 3D con atenuacion).
const SHOT_SETS := {
        "rifle": {
                "local": ["real/ak47_near", "real/ak47_mid", "real/ar15_near"],
                "world": ["guns/ak74_world", "guns/m4a1_world"],
        },
        "sniper": {
                "local": ["real/mosin_near", "real/mosin_mid"],
                "world": ["guns/m24_world", "guns/awm_world"],
        },
        "shotgun": {
                "local": ["real/mossberg_near"],
                "world": ["guns/shotgun_world"],
        },
        "pistol": {
                "local": ["real/1911_near", "real/1911_mid", "real/ppq_near"],
                "world": ["guns/p226_world", "guns/m1911_world"],
        },
}
## Pasos reales por superficie (Magdump). El peso recae en concreto.
const STEP_VARIANTS := [
        "steps/footstep_concrete_000", "steps/footstep_concrete_001",
        "steps/footstep_concrete_002", "steps/footstep_concrete_003",
        "steps/footstep_concrete_004", "steps/footstep_concrete_004",
        "steps/footstep_wood_000", "steps/footstep_wood_001",
        "steps/footstep_grass_000",
]

var streams := {}
var external_streams := {}
## Mapa clave -> ruta (sin cargar el stream). Se llena en _ready con un
## recorrido de directorios barato; cada stream se carga LAZY al primer uso
## (arranque rapido y sin bloqueos en headless).
var _paths := {}

## Compatibilidad: claves antiguas de sonidos sintetizados -> grabaciones
## reales CC0 (Magdump / buddingmonkey). Se consultan cuando la clave directa
## no existe, asi cualquier call-site viejo suena con foley real.
const ALIASES := {
        "mag_in": "foley/ak_magin", "mag_out": "foley/ak_magout",
        "bolt_pull": "foley/bolt_back", "bolt_release": "foley/ak_rack",
        "dry_fire": "real/ak47_dryfire", "reload": "foley/rifle_magin",
        "draw": "foley/switch", "throw": "foley/switch",
        "pin_pull": "impacts/impact_metal_light_000",
        "shell_drop": "impacts/impact_metal_light_001",
        "bounce": "impacts/impact_generic_light_000",
        "bounce_metal": "impacts/impact_metal_light_002",
        "bounce_concrete": "impacts/impact_generic_light_001",
        "bounce_dirt": "impacts/impact_generic_light_002",
        "step_concrete_1": "steps/footstep_concrete_000",
        "step_concrete_2": "steps/footstep_concrete_001",
        "step_metal_1": "steps/footstep_concrete_002",
        "step_metal_2": "steps/footstep_concrete_003",
        "footstep": "steps/footstep_concrete_002",
        "shot_rifle": "real/ak47_near", "shot_rifle_ar": "real/ar15_near",
        "shot_rifle_1": "real/ak47_near", "shot_rifle_2": "real/ak47_mid",
        "shot_rifle_3": "real/ar15_near",
        "shot_pistol": "real/1911_near", "shot_pistol_1": "real/1911_near",
        "shot_pistol_2": "real/ppq_near",
        "shot_sniper": "real/mosin_near", "shot_sniper_1": "real/mosin_near",
        "shot_sniper_2": "real/mosin_mid",
        "explosion": "explosion/explosionCrunch_000",
        "explosion_low": "explosion/lowFrequency_explosion_000",
        "flash": "explosion/explosionCrunch_002",
        # La detonacion del humo no tiene grabacion propia: whoomp grave real.
        "smoke": "explosion/lowFrequency_explosion_000",
        "hit": "ui/tick_001", "hurt": "impacts/impact_punch_medium_000",
        "beep": "ui/tick_001", "beep_fast": "ui/tick_002",
        "planted": "ui/confirmation_001", "defused": "ui/confirmation_003",
        "denied": "ui/select_002", "ui_click": "ui/click_001",
        "knife_swipe": "foley/switch", "knife_stab": "impacts/impact_punch_heavy_000",
}


## Pool de AudioStreamPlayer reutilizables para sonidos no posicionales
## (UI, disparos locales, avisos). Reusar nodos evita el churn de crear/liberar
## un nodo por sonido y garantiza que rafagas rapidas de disparos automaticos
## no se corten entre si: si todos los del pool estan ocupados se crea un nodo
## temporal extra (nunca se pierde un tiro).
const UI_POOL_SIZE := 24
var _ui_pool: Array = []
var _pool_idx := 0


func _ready() -> void:
        _index_internal()
        _index_external()
        for i in UI_POOL_SIZE:
                var p := AudioStreamPlayer.new()
                p.bus = "Master"
                add_child(p)
                _ui_pool.append(p)


## Indexa TODO assets/audio recursivamente (solo rutas, sin cargar streams).
## La clave es la ruta relativa sin extension ("foley/ak_magin",
## "explosion/explosionCrunch_000", ...). Los archivos en la raiz ademas
## responden a su nombre simple ("knife", "ui_click", ...) por compatibilidad.
func _index_internal() -> void:
        _paths.clear()
        _scan_audio_dir(INTERNAL_DIR, "")


func _scan_audio_dir(dir_path: String, prefix: String) -> void:
        var dir := DirAccess.open(dir_path)
        if dir == null:
                return
        dir.list_dir_begin()
        var f := dir.get_next()
        var guard := 0
        while f != "" and guard < 5000:
                guard += 1
                if dir.current_is_dir():
                        _scan_audio_dir(dir_path + f + "/", prefix + f + "/")
                else:
                        var ext := f.get_extension().to_lower()
                        if SOUND_EXTS.has("." + ext):
                                var key := prefix + f.get_basename()
                                if not _paths.has(key):
                                        _paths[key] = dir_path + f
                f = dir.get_next()
        dir.list_dir_end()


func has_sound(sound: String) -> bool:
        if streams.has(sound) or _paths.has(sound) or external_streams.has(sound):
                return true
        # Los alias de compatibilidad tambien cuentan como sonido disponible.
        if ALIASES.has(sound) and _paths.has(str(ALIASES[sound])):
                return true
        return false


## Reproduce un sonido no posicional (UI, avisos, disparo local). Reusa el
## pool; si no hay nodo libre (rafaga muy larga) crea uno temporal extra.
func play_ui(sound: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
        var stream := _get_stream(sound)
        if stream == null:
                return
        # Elegir el siguiente nodo del pool que no este reproduciendo.
        var player: AudioStreamPlayer = null
        var tries := 0
        while tries < UI_POOL_SIZE:
                _pool_idx = (_pool_idx + 1) % UI_POOL_SIZE
                var cand := _ui_pool[_pool_idx] as AudioStreamPlayer
                if cand != null and not cand.playing:
                        player = cand
                        break
                tries += 1
        if player == null:
                player = AudioStreamPlayer.new()
                player.bus = "Master"
                add_child(player)
                player.finished.connect(player.queue_free)
        player.stream = stream
        player.volume_db = volume_db
        player.pitch_scale = maxf(0.05, pitch)
        player.play()


## Disparo realista: el tiro LOCAL del jugador usa grabaciones cercanas CC0
## (AudioStreamPlayer 2D, sin atenuacion rota); los disparos ajenos
## (posicional) usan la variante "world" de Magdump con atenuacion 3D.
## Pitch aleatorio 0.94-1.06: ningun disparo suena igual.
func play_shot(weapon_id: String, pos = null, volume_db: float = 0.0) -> void:
        var gunset: Dictionary = SHOT_SETS.get(weapon_id, {})
        var kind := "world" if pos != null else "local"
        var variants: Array = gunset.get(kind, gunset.get("local", ["shot_" + weapon_id]))
        if variants.is_empty():
                variants = ["shot_" + weapon_id]
        var sound := str(variants[randi() % variants.size()])
        var pitch := randf_range(0.94, 1.06)
        if pos == null:
                # Tiro propio: mas presente (+2 dB sobre el valor pedido) y sin
                # atenuacion (AudioStreamPlayer 2D).
                play_ui(sound, minf(volume_db + 2.0, 0.0), pitch)
        else:
                play_at_3d(sound, pos, volume_db, 90.0, pitch)


## Reproduce un sonido posicional en el mapa (disparos ajenos, C4, etc.). Ruta SFX.
func play_at_3d(sound: String, pos: Vector3, volume_db: float = 0.0, max_distance: float = 45.0, pitch: float = 1.0) -> void:
        var scene := get_tree().current_scene
        if scene == null:
                return
        var stream := _get_stream(sound)
        if stream == null:
                return
        var p := AudioStreamPlayer3D.new()
        p.stream = stream
        p.volume_db = volume_db
        p.pitch_scale = maxf(0.05, pitch)
        p.max_distance = max_distance
        p.bus = "SFX"
        p.unit_size = 12.0
        scene.add_child(p)
        p.global_position = pos
        p.play()
        p.finished.connect(p.queue_free)


func _get_stream(sound: String) -> AudioStream:
        if not streams.has(sound) and _paths.has(sound):
                var s: AudioStream = load(str(_paths[sound]))
                if s != null:
                        streams[sound] = s
        if streams.has(sound):
                return streams[sound]
        # Alias de compatibilidad: clave vieja -> grabacion real.
        if ALIASES.has(sound):
                var target := str(ALIASES[sound])
                if not streams.has(target) and _paths.has(target):
                        var s2: AudioStream = load(str(_paths[target]))
                        if s2 != null:
                                streams[target] = s2
                if streams.has(target):
                        return streams[target]
        if external_streams.has(sound):
                return external_streams[sound]
        return null


## ------------------------------------------------------------------
## MP3 externos con validacion estricta (max MAX_EXTERNAL_SECONDS)
## ------------------------------------------------------------------

## Carga y valida un MP3 externo. Devuelve:
##   {ok: bool, error: String (clave de traduccion), duration: float, name: String}
## Si supera 10.0 s se rechaza y emite un toast de aviso.
func load_external_mp3(path: String) -> Dictionary:
        if not FileAccess.file_exists(path):
                var msg := "MSG_MP3_NOT_FOUND"
                GameEvents.emit_toast(TranslationServer.translate(msg), true)
                return {"ok": false, "error": msg, "duration": 0.0, "name": ""}
        var file_name := path.get_file()
        if not file_name.to_lower().ends_with(".mp3"):
                GameEvents.emit_toast(TranslationServer.translate("MSG_MP3_NOT_MP3"), true)
                return {"ok": false, "error": "MSG_MP3_NOT_MP3", "duration": 0.0, "name": ""}
        var stream: AudioStreamMP3 = AudioStreamMP3.load_from_file(path)
        if stream == null:
                GameEvents.emit_toast(TranslationServer.translate("MSG_MP3_INVALID"), true)
                return {"ok": false, "error": "MSG_MP3_INVALID", "duration": 0.0, "name": ""}
        var duration: float = stream.get_length()
        if duration > MAX_EXTERNAL_SECONDS:
                var msg2 := "MSG_MP3_TOO_LONG"
                print("[SoundPlayer] RECHAZADO %s: %.1fs > %.1fs maximo" % [file_name, duration, MAX_EXTERNAL_SECONDS])
                GameEvents.emit_toast(TranslationServer.translate(msg2) + " (" + file_name + ")", true)
                return {"ok": false, "error": msg2, "duration": duration, "name": file_name}
        # Copiar a user://sounds para que persista entre sesiones.
        DirAccess.make_dir_recursive_absolute(EXTERNAL_DIR)
        var dest := EXTERNAL_DIR + file_name
        if path != dest:
                var bytes := FileAccess.get_file_as_bytes(path)
                var f := FileAccess.open(dest, FileAccess.WRITE)
                if f != null:
                        f.store_buffer(bytes)
                        f.close()
        external_streams[file_name.get_basename()] = stream
        external_sounds_changed.emit()
        GameEvents.emit_toast(TranslationServer.translate("MSG_MP3_OK") + " (" + file_name + ")", false)
        print("[SoundPlayer] MP3 aceptado: %s (%.1fs)" % [file_name, duration])
        return {"ok": true, "error": "", "duration": duration, "name": file_name}


func play_external(sound: String) -> void:
        play_ui(sound)


func get_external_list() -> Array:
        return external_streams.keys()


## Indexa MP3 ya presentes en user://sounds (los invalidos se omiten con log).
func _index_external() -> void:
        DirAccess.make_dir_recursive_absolute(EXTERNAL_DIR)
        var dir := DirAccess.open(EXTERNAL_DIR)
        if dir == null:
                return
        dir.list_dir_begin()
        var f := dir.get_next()
        while f != "":
                if not dir.current_is_dir() and f.to_lower().ends_with(".mp3"):
                        var stream := AudioStreamMP3.load_from_file(EXTERNAL_DIR + f)
                        if stream != null and stream.get_length() <= MAX_EXTERNAL_SECONDS:
                                external_streams[f.get_basename()] = stream
                        else:
                                print("[SoundPlayer] Omitido %s (no valido o supera %.1fs)" % [f, MAX_EXTERNAL_SECONDS])
                f = dir.get_next()
        dir.list_dir_end()
