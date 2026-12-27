## SceneLoader: pantalla de carga con barra de progreso REAL al iniciar una
## partida (Play Offline / Join Server / Create Server) o cambiar de mapa.
## Misma estetica Rockstar Games: fondo #0b0b0c, logo de Broke Strike, nombre
## del mapa, barra dorada #fcaf17 y texto de estado.
##
## Carga la escena del mapa de forma ASINCRONA con
## ResourceLoader.load_threaded_request() / load_threaded_get_status(),
## actualizando el progreso real de la barra antes de cambiar de escena y
## haciendo un fade-in limpio a la partida.
class_name SceneLoader
extends CanvasLayer

const BG_COLOR := Color(0.043, 0.043, 0.047, 1.0)          # #0b0b0c
const GOLD := Color(0.988, 0.686, 0.09, 1.0)               # #fcaf17
const TEXT_DIM := Color(0.62, 0.63, 0.65)
const TIMEOUT := 20.0
const MIN_SHOWN_TIME := 0.6   # evita el parpadeo en mapas ya cacheados

var _bg: ColorRect = null
var _root_ui: Control = null
var _logo: TextureRect = null
var _map_label: Label = null
var _status: Label = null
var _bar: ProgressBar = null
var _target_path := ""
var _elapsed := 0.0
var _shown := 0.0
var _loaded_res: Resource = null
var _switching := false
var _fade_tween: Tween = null


func _ready() -> void:
        layer = 100
        # CanvasLayer no soporta Theme directo: todo el estilo es manual
        # (paleta Rockstar por codigo).
        _build_ui()
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _build_ui() -> void:
        # CanvasLayer no tiene modulate: todo el UI va en un Control raiz que
        # si soporta modulate (para el fade-in limpio a la partida).
        _root_ui = Control.new()
        _root_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
        _root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_root_ui)
        _bg = ColorRect.new()
        _bg.color = BG_COLOR
        _bg.set_anchors_preset(Control.PRESET_FULL_RECT)
        _root_ui.add_child(_bg)
        var box := VBoxContainer.new()
        box.set_anchors_preset(Control.PRESET_CENTER)
        box.position = Vector2(-220, -170)
        box.custom_minimum_size = Vector2(440, 340)
        box.alignment = BoxContainer.ALIGNMENT_CENTER
        box.add_theme_constant_override("separation", 18)
        _root_ui.add_child(box)
        # Logo.
        _logo = TextureRect.new()
        if ResourceLoader.exists("res://assets/ui/logo_broke_strike.png"):
                _logo.texture = load("res://assets/ui/logo_broke_strike.png")
        _logo.custom_minimum_size = Vector2(0, 170)
        _logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        _logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        box.add_child(_logo)
        # Nombre del mapa / destino.
        _map_label = Label.new()
        _map_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _map_label.add_theme_font_size_override("font_size", 26)
        _map_label.add_theme_color_override("font_color", Color.WHITE)
        box.add_child(_map_label)
        # Barra de progreso dorada.
        _bar = ProgressBar.new()
        _bar.custom_minimum_size = Vector2(380, 14)
        _bar.min_value = 0.0
        _bar.max_value = 1.0
        _bar.value = 0.0
        _bar.show_percentage = false
        var bar_sb := StyleBoxFlat.new()
        bar_sb.bg_color = Color(0.11, 0.11, 0.12)
        bar_sb.set_corner_radius_all(4)
        var fill_sb := StyleBoxFlat.new()
        fill_sb.bg_color = GOLD
        fill_sb.set_corner_radius_all(4)
        _bar.add_theme_stylebox_override("background", bar_sb)
        _bar.add_theme_stylebox_override("fill", fill_sb)
        _bar.modulate = GOLD
        var bar_wrap := CenterContainer.new()
        bar_wrap.add_child(_bar)
        box.add_child(bar_wrap)
        # Estado.
        _status = Label.new()
        _status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _status.add_theme_font_size_override("font_size", 14)
        _status.add_theme_color_override("font_color", TEXT_DIM)
        box.add_child(_status)


## Arranca la carga asincrona de `path`. El overlay se muestra al instante y
## la escena cambia sola cuando el progreso llega al 100%.
func load_scene(path: String, title: String = "") -> void:
        _target_path = path
        var display := title
        if display == "":
                display = _map_title(path)
        _map_label.text = "%s:  %s" % [TranslationServer.translate("LOADING_MAP"), display]
        _status.text = TranslationServer.translate("LOADING_STATUS")
        _bar.value = 0.02
        set_process(true)
        if ResourceLoader.exists(path):
                var err := ResourceLoader.load_threaded_request(path, "", true)
                if err != OK:
                        # Fallback directo si el threaded no se pudo pedir.
                        _finish_direct()
        else:
                _finish_direct()


func _map_title(path: String) -> String:
        for map_id in MapRegistry.MAPS.keys():
                if str(MapRegistry.MAPS[map_id].get("scene", "")) == path:
                        return MapRegistry.display_name(str(map_id))
        if path.contains("main_menu"):
                return "BROKE STRIKE"
        return path.get_file().get_basename()


func _process(delta: float) -> void:
        if _target_path == "":
                return
        _elapsed += delta
        _shown += delta
        # Pulso suave del logo mientras carga (estetica de la pantalla inicial).
        if _logo != null:
                _logo.modulate.a = 0.88 + 0.12 * absf(sin(_elapsed * 2.0))
        if _switching:
                return
        if _loaded_res == null:
                var st := ResourceLoader.load_threaded_get_status(_target_path)
                match st:
                        ResourceLoader.THREAD_LOAD_IN_PROGRESS:
                                # El ESTADO que devuelve load_threaded_get_status es
                                # un enum (0 = in progress): la barra debe leer el
                                # ARRAY de progreso que llena por referencia. Antes
                                # se mostraba el enum y la barra quedaba clavada en
                                # 2% toda la carga (bug "pantalla de carga bugueada").
                                var arr := []
                                ResourceLoader.load_threaded_get_status(
                                                _target_path, arr)
                                if arr.size() > 0:
                                        var p := float(arr[0])
                                        if arr.size() > 1:
                                                var acc := 0.0
                                                for q in arr:
                                                        acc += float(q)
                                                        p = acc / float(arr.size())
                                        _bar.value = clampf(p, 0.02, 0.98)
                        ResourceLoader.THREAD_LOAD_LOADED:
                                _loaded_res = ResourceLoader.load_threaded_get(_target_path)
                                _bar.value = 1.0
                                _status.text = TranslationServer.translate("LOADING_READY")
                        _:
                                # ERROR / INVALID: cambiar directo y avisar en log.
                                print("[SceneLoader] carga asincrona fallida (%d) para %s" % [st, _target_path])
                                _finish_direct()
                                return
        if _loaded_res != null and _shown >= MIN_SHOWN_TIME:
                _switch()
        elif _elapsed > TIMEOUT:
                _finish_direct()


## Cambio de escena con fade-in limpio.
func _switch() -> void:
        if _switching:
                return
        _switching = true
        if _fade_tween != null and _fade_tween.is_valid():
                _fade_tween.kill()
        _fade_tween = create_tween()
        if _root_ui != null:
                _fade_tween.tween_property(_root_ui, "modulate", Color(1, 1, 1, 0), 0.45)
        else:
                _fade_tween.tween_interval(0.45)
        _fade_tween.tween_callback(func() -> void:
                if _loaded_res is PackedScene:
                        get_tree().change_scene_to_packed(_loaded_res)
                else:
                        get_tree().change_scene_to_file(_target_path)
                queue_free())


## Cambio directo sin packed (fallback de errores/timeout).
func _finish_direct() -> void:
        _loaded_res = null
        _switch()


func _exit_tree() -> void:
        if _fade_tween != null and _fade_tween.is_valid():
                _fade_tween.kill()
