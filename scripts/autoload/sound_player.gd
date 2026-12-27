## SoundPlayer (autoload): sonidos internos del juego + carga de MP3 externos
## con validacion ESTRICTA de duracion (max 10.0 segundos).
##
## Audios externos: colocar archivos .mp3 en la carpeta de datos del juego:
##   user://sounds/  (ver README para la ruta por sistema operativo).
## Si un archivo supera 10.0 s se rechaza con aviso claro en pantalla/log.
extends Node

signal external_sounds_changed

const INTERNAL_DIR := "res://assets/audio/"
const EXTERNAL_DIR := "user://sounds/"
const MAX_EXTERNAL_SECONDS := 10.0

const INTERNAL_SOUNDS := [
        "shot_rifle", "shot_pistol", "shot_sniper", "knife", "reload", "explosion",
        "beep", "beep_fast", "flash", "hit", "hurt", "footstep", "ui_click",
        "bounce", "planted", "defused", "denied", "throw",
        "jump", "land", "weapon_change",
        # Realismo v1.3: variantes de disparo con grabaciones reales CC0 + foley mecanico.
        "shot_rifle_1", "shot_rifle_2", "shot_rifle_3", "shot_rifle_ar",
        "shot_pistol_1", "shot_pistol_2", "shot_sniper_1", "shot_sniper_2",
        "mag_out", "mag_in", "bolt_pull", "bolt_release", "dry_fire",
        "pin_pull", "knife_swipe", "knife_stab", "draw",
        "bounce_metal", "bounce_concrete", "bounce_dirt",
        "step_concrete_1", "step_concrete_2", "step_metal_1", "step_metal_2",
        "shell_drop",
]
## Disparos por arma para variacion aleatoria (pitch + sonido por tiro).
const SHOT_VARIANTS := {
        "rifle": ["shot_rifle_1", "shot_rifle_2", "shot_rifle_3"],
        "sniper": ["shot_sniper_1", "shot_sniper_2"],
        "pistol": ["shot_pistol_1", "shot_pistol_2"],
}
const STEP_VARIANTS := ["step_concrete_1", "step_concrete_2", "step_metal_1", "step_metal_2"]
## Extensiones soportadas por sonido interno (orden de preferencia).
const SOUND_EXTS := [".wav", ".ogg"]

var streams := {}
var external_streams := {}


func _ready() -> void:
        for n in INTERNAL_SOUNDS:
                for ext in SOUND_EXTS:
                        var path: String = INTERNAL_DIR + str(n) + ext
                        if ResourceLoader.exists(path):
                                var s: AudioStream = load(path)
                                if s != null:
                                        streams[str(n)] = s
                                        break
        _index_external()


func has_sound(sound: String) -> bool:
        return streams.has(sound) or external_streams.has(sound)


## Reproduce un sonido no posicional (UI, avisos locales). Ruta Master.
func play_ui(sound: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
        var stream := _get_stream(sound)
        if stream == null:
                return
        var p := AudioStreamPlayer.new()
        p.stream = stream
        p.volume_db = volume_db
        p.pitch_scale = maxf(0.05, pitch)
        p.bus = "Master"
        add_child(p)
        p.play()
        p.finished.connect(p.queue_free)


## Disparo realista: variante aleatoria del arma + leve variacion de pitch
## por tiro (0.94 a 1.06) para que ningun disparo suene igual.
func play_shot(weapon_id: String, pos = null, volume_db: float = 0.0) -> void:
        var variants: Array = SHOT_VARIANTS.get(weapon_id, ["shot_" + weapon_id])
        var sound := str(variants[randi() % variants.size()])
        var pitch := randf_range(0.94, 1.06)
        if pos == null:
                play_ui(sound, volume_db, pitch)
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
        if streams.has(sound):
                return streams[sound]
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
