## HUD (CanvasLayer) — estilo shooter competitivo, construido por codigo y
## reaccionando SOLO a GameEvents / estado sincronizado (desacoplado).
##
## Layout:
##   Arriba centro   : panel de ronda (vivos CT | score | reloj | score | vivos T),
##                     fase (freeze), estado de la bomba y banner de ronda.
##   Arriba derecha  : killfeed compacto (asesino [arma] HS victima, colores por equipo).
##   Arriba izquierda: radar (companeros de equipo + C4 plantada; sin enemigos).
##   Abajo izquierda : vida (barra + numero), chaleco, iconos de estado (vivo /
##                     agachado / C4).
##   Abajo derecha   : arma equipada, municion actual / reserva y tira de slots
##                     (1 rifle, 2 pistola, 3 cuchillo, 4-6 granadas, C4) con el
##                     activo resaltado.
##   Centro          : crosshair dinamico (se abre al moverse/disparar),
##                     hitmarker, barra de plantar/desactivar/recargar.
##   Extra           : indicador de camara (1P/3P), espectador, toasts,
##                     scoreboard (Tab), pausa (Esc), panel admin (F6), votemap.
extends CanvasLayer

const ACCENT := Color(1.0, 0.72, 0.2)
const PANEL_BG := Color(0.055, 0.055, 0.065, 0.82)
const PANEL_BORDER := Color(0.32, 0.32, 0.35, 0.9)
const TEXT_MAIN := Color(0.94, 0.94, 0.92)
const TEXT_DIM := Color(0.62, 0.65, 0.7)
const CT_COLOR := Color(0.45, 0.68, 1.0)
const T_COLOR := Color(1.0, 0.66, 0.3)
const NUM_FONT := "res://assets/ui/fonts_archivo_black.ttf"

var _num_font: Font = null

var _health_bar: ProgressBar = null
var _health_label: Label = null
var _armor_label: Label = null
var _status_label: Label = null
var _ammo_label: Label = null
var _weapon_label: Label = null
var _slots: Dictionary = {}          # key -> Label
var _timer_label: Label = null
var _score_ct_label: Label = null
var _score_t_label: Label = null
var _alive_ct_label: Label = null
var _alive_t_label: Label = null
var _phase_label: Label = null
var _bomb_label: Label = null
var _killfeed: VBoxContainer = null
var _toast_label: Label = null
var _flash_rect: ColorRect = null
var _damage_rect: ColorRect = null
var _smoke_rect: ColorRect = null
var _progress: ProgressBar = null
var _progress_label: Label = null
var _progress_kind := ""
var _reload_flash := 0.0
var _death_label: Label = null
var _banner: PanelContainer = null
var _banner_label: Label = null
var _banner_time := 0.0
var _cam_label: Label = null
var _scoreboard: PanelContainer = null
var _scoreboard_rows: VBoxContainer = null
var _pause_panel: PanelContainer = null
var _admin_panel: Control = null
var _vote_panel: PanelContainer = null
var _vote_rows: VBoxContainer = null
var _vote_buttons := {}
var _spectate_panel: PanelContainer = null
var _spectate_info: Label = null
var _spectate_hint: Label = null
var _loot_hint_label: Label = null
var _radar: Control = null

# Crosshair dinamico (configurable en Settings > Crosshair).
var _cross_lines: Array = []
var _cross_outlines: Array = []
var _cross_dot: ColorRect = null
var _cross_dot_outline: ColorRect = null
var _hit_marker: Control = null
var _cross_gap := 7.0
## Capa UI de alta prioridad: crosshair/scope por ENCIMA del juego y por DEBAJO
## del flash; los overlays (flash/humo/dano) en una capa aun mas alta.
var _fx_layer: CanvasLayer = null
var _overlay_layer: CanvasLayer = null
var _hs_icon: Texture2D = null

# Overlay de mira telescopica (sniper 1x / 2x).
var _scope_overlay: Control = null
var _scope_stage := 0
var _scope_zoom_label: Label = null

var _phase := 1
var _phase_time := 0.0
var _score_ct := 0
var _score_t := 0
var _bomb_state := Utils.BOMB_CARRIED
var _bomb_site := ""

var _toast_queue: Array = []
var _toast_time := 0.0
var _flash_strength := 0.0
var _flash_left := 0.0
var _flash_total := 2.0
var _damage_strength := 0.0
var _hit_time := 0.0
var _accum := 0.0


func _ready() -> void:
        if ResourceLoader.exists(NUM_FONT):
                _num_font = load(NUM_FONT)
        if ResourceLoader.exists("res://assets/ui/icon_headshot.png"):
                _hs_icon = load("res://assets/ui/icon_headshot.png")
        _build_hud()
        GameEvents.local_health_changed.connect(_on_health)
        GameEvents.local_weapon_changed.connect(_on_weapon)
        GameEvents.local_grenades_changed.connect(_on_grenades)
        GameEvents.local_c4_changed.connect(_on_c4)
        GameEvents.kill_happened.connect(_on_kill)
        GameEvents.match_state_changed.connect(_on_match_state)
        GameEvents.bomb_state_changed.connect(_on_bomb_state)
        GameEvents.flash_local.connect(_on_flash)
        GameEvents.damage_local.connect(_on_damage)
        GameEvents.hitmarker.connect(_on_hitmarker)
        GameEvents.use_progress.connect(_on_use_progress)
        GameEvents.toast.connect(_on_toast)
        GameEvents.votemap_started.connect(_on_vote_start)
        GameEvents.votemap_update.connect(_on_vote_update)
        GameEvents.votemap_ended.connect(_on_vote_end)
        GameEvents.player_list_changed.connect(func() -> void: _refresh_admin_visibility())
        GameEvents.spectate_state_changed.connect(_on_spectate_state)
        GameEvents.loot_hint.connect(_on_loot_hint)
        GameEvents.camera_mode_changed.connect(_on_camera_mode)
        GameEvents.local_respawned.connect(_on_local_respawned)
        GameEvents.round_banner.connect(_on_round_banner)
        GameEvents.scores_changed.connect(func() -> void:
                if _scoreboard != null and _scoreboard.visible:
                        _build_scoreboard_rows())
        # La mira se aplica EN VIVO al cambiar ajustes (volver de Settings).
        SettingsManager.settings_changed.connect(_apply_crosshair_style)
        _on_camera_mode(SettingsManager.camera_mode)


func _process(delta: float) -> void:
        # Timer local (suaviza el broadcast de 1 Hz).
        if _phase == 1 or _phase == 2:
                _phase_time = maxf(0.0, _phase_time - delta)
        _timer_label.text = Utils.fmt_time(_phase_time)
        _timer_label.add_theme_color_override("font_color",
                        Color(1.0, 0.3, 0.2) if _phase == 2 else TEXT_MAIN)
        _phase_label.text = TranslationServer.translate("HUD_FREEZE") if _phase == 0 else ""
        _score_ct_label.text = str(_score_ct)
        _score_t_label.text = str(_score_t)
        _bomb_label.visible = _bomb_state == Utils.BOMB_PLANTED or _bomb_state == Utils.BOMB_DEFUSING
        if _bomb_label.visible:
                _bomb_label.text = TranslationServer.translate("HUD_BOMB_PLANTED") + " [" + _bomb_site + "]"
                _bomb_label.modulate.a = 0.6 + 0.4 * absf(sin(Time.get_ticks_msec() * 0.006))

        # Banner de ronda con fade.
        if _banner_time > 0.0:
                _banner_time -= delta
                _banner.modulate.a = clampf(_banner_time / 0.6, 0.0, 1.0)
                if _banner_time <= 0.0:
                        _banner.visible = false

        # Vivos por equipo, slots activos, crosshair dinamico (10 Hz basta).
        _accum += delta
        if _accum >= 0.1:
                _accum = 0.0
                _update_alive_counts()
                _update_slots()
                _update_reload_bar()

        # Flash overlay fade (1.5-4.0 s segun intensidad, decae suave).
        if _flash_left > 0.0:
                _flash_left -= delta
                var k := clampf(_flash_left / maxf(_flash_total, 0.2), 0.0, 1.0)
                _flash_rect.color.a = _flash_strength * (k * k)
                if _flash_left <= 0.0:
                        _flash_rect.color.a = 0.0
        # Overlay de humo: si la camara local esta dentro de una nube, se tapa
        # la vision con gris sutil (estilo CS:GO).
        _update_smoke_overlay()
        # Vignette de dano.
        if _damage_strength > 0.0:
                _damage_strength = maxf(0.0, _damage_strength - delta * 1.4)
                _damage_rect.color.a = _damage_strength * 0.45
        # Hitmarker.
        if _hit_time > 0.0:
                _hit_time -= delta
                if _hit_time <= 0.0:
                        _hit_marker.visible = false
        # Toasts.
        if _toast_time > 0.0:
                toast_time_decrement(delta)
        # Crosshair dinamico: se abre con velocidad y con la dispersion del arma.
        _update_crosshair(delta)
        # Scoreboard mantenido con Tab.
        _scoreboard.visible = Input.is_action_pressed("scoreboard") and NetworkManager.players.size() > 0
        if _scoreboard.visible:
                _build_scoreboard_rows()
        # Info de espectador en vivo.
        if GameEvents.spectate_active and GameEvents.spectate_info.has("name"):
                _spectate_info.text = "%s   |   HP %d   |   %s" % [
                                        str(GameEvents.spectate_info["name"]),
                                        int(GameEvents.spectate_info["hp"]),
                                        str(GameEvents.spectate_info["weapon"])]
                _spectate_hint.text = TranslationServer.translate("SPECTATE_HINT")
        elif GameEvents.spectate_active:
                _spectate_info.text = TranslationServer.translate("SPECTATE_NO_MATES")
                _spectate_hint.text = ""
        # Overlay de mira telescopica del sniper (etapa 1 o 2).
        _update_scope_overlay()


func toast_time_decrement(delta: float) -> void:
        _toast_time -= delta
        if _toast_time <= 0.0:
                _next_toast()


func _next_toast() -> void:
        if _toast_queue.is_empty():
                _toast_label.text = ""
                return
        var item: Array = _toast_queue.pop_front()
        _toast_label.text = str(item[0])
        _toast_label.add_theme_color_override("font_color", Color(1.0, 0.4, 0.35) if bool(item[1]) else Color(0.95, 0.95, 0.9))
        _toast_time = 3.5


func _unhandled_input(event: InputEvent) -> void:
        if event.is_action_pressed("pause"):
                _pause_panel.visible = not _pause_panel.visible
                Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _pause_panel.visible else Input.MOUSE_MODE_CAPTURED
        elif event.is_action_pressed("admin_menu"):
                if _admin_panel != null and _admin_panel.visible:
                        _admin_panel.visible = false
                elif _admin_panel != null and NetworkManager.is_admin_local():
                        _admin_panel.refresh()
                        _admin_panel.visible = true
                        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## ------------------------------------------------------------------ construccion
func _panel_style(border := PANEL_BORDER) -> StyleBoxFlat:
        var sb := StyleBoxFlat.new()
        sb.bg_color = PANEL_BG
        sb.border_color = border
        sb.set_border_width_all(1)
        sb.set_corner_radius_all(4)
        sb.content_margin_left = 10.0
        sb.content_margin_right = 10.0
        sb.content_margin_top = 5.0
        sb.content_margin_bottom = 5.0
        return sb


func _num_label(text: String, size: int, color: Color = TEXT_MAIN) -> Label:
        var l := Label.new()
        l.text = text
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        l.add_theme_font_size_override("font_size", size)
        l.add_theme_color_override("font_color", color)
        if _num_font != null:
                l.add_theme_font_override("font", _num_font)
        return l


func _build_hud() -> void:
        var root := Control.new()
        root.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(root)

        # Capas de UI altas: crosshair (88) y overlays de pantalla (92).
        # El flash/humo tapa el juego pero el crosshair sigue visible bajo el
        # flash (como en CS). mouse_filter ignorado en todo.
        _fx_layer = CanvasLayer.new()
        _fx_layer.name = "FXLayer"
        _fx_layer.layer = 88
        add_child(_fx_layer)
        _overlay_layer = CanvasLayer.new()
        _overlay_layer.name = "OverlayLayer"
        _overlay_layer.layer = 92
        add_child(_overlay_layer)

        _build_crosshair(_fx_layer)

        # Overlays fullscreen: flash + humo + vignette (capa mas alta).
        _flash_rect = ColorRect.new()
        _flash_rect.color = Color(1, 1, 1, 0)
        _flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
        _flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _overlay_layer.add_child(_flash_rect)
        _smoke_rect = ColorRect.new()
        _smoke_rect.color = Color(0.72, 0.72, 0.74, 0)
        _smoke_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
        _smoke_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _overlay_layer.add_child(_smoke_rect)
        _damage_rect = ColorRect.new()
        _damage_rect.color = Color(0.8, 0.1, 0.05, 0)
        _damage_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
        _damage_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _overlay_layer.add_child(_damage_rect)

        _build_top_bar(root)
        _build_killfeed(root)
        _build_radar(root)
        _build_health(root)
        _build_ammo(root)
        _build_center_widgets(root)
        _build_banner(root)

        # Toasts (abajo centro).
        _toast_label = Label.new()
        _toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
        _toast_label.position = Vector2(-260, -140)
        _toast_label.custom_minimum_size = Vector2(520, 0)
        _toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        _toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        root.add_child(_toast_label)

        # Muerte (centro).
        _death_label = Label.new()
        _death_label.set_anchors_preset(Control.PRESET_CENTER)
        _death_label.position = Vector2(-150, -110)
        _death_label.custom_minimum_size = Vector2(300, 0)
        _death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _death_label.add_theme_font_size_override("font_size", 34)
        _death_label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.25))
        _death_label.visible = false
        root.add_child(_death_label)

        # Scoreboard.
        _scoreboard = PanelContainer.new()
        _scoreboard.add_theme_stylebox_override("panel", _panel_style())
        _scoreboard.set_anchors_preset(Control.PRESET_CENTER)
        _scoreboard.position = Vector2(-240, -160)
        _scoreboard.visible = false
        root.add_child(_scoreboard)
        var sb_scroll := ScrollContainer.new()
        sb_scroll.custom_minimum_size = Vector2(480, 320)
        _scoreboard.add_child(sb_scroll)
        _scoreboard_rows = VBoxContainer.new()
        _scoreboard_rows.add_theme_constant_override("separation", 4)
        sb_scroll.add_child(_scoreboard_rows)

        # Panel admin.
        _admin_panel = preload("res://scripts/ui/admin_panel.gd").new()
        _admin_panel.visible = false
        root.add_child(_admin_panel)

        # Votemap.
        _vote_panel = PanelContainer.new()
        _vote_panel.add_theme_stylebox_override("panel", _panel_style())
        _vote_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
        _vote_panel.position = Vector2(-300, -140)
        _vote_panel.visible = false
        root.add_child(_vote_panel)
        var vote_box := VBoxContainer.new()
        vote_box.add_theme_constant_override("separation", 8)
        _vote_panel.add_child(vote_box)
        var vote_title := Label.new()
        vote_title.name = "VoteTitle"
        vote_title.text = TranslationServer.translate("VOTE_TITLE")
        vote_title.add_theme_color_override("font_color", ACCENT)
        vote_box.add_child(vote_title)
        _vote_rows = VBoxContainer.new()
        _vote_rows.add_theme_constant_override("separation", 6)
        vote_box.add_child(_vote_rows)

        # Espectador (abajo centro).
        _spectate_panel = PanelContainer.new()
        _spectate_panel.add_theme_stylebox_override("panel", _panel_style())
        _spectate_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
        _spectate_panel.position = Vector2(-190, -195)
        _spectate_panel.visible = false
        root.add_child(_spectate_panel)
        var sp_box := VBoxContainer.new()
        sp_box.add_theme_constant_override("separation", 4)
        _spectate_panel.add_child(sp_box)
        var sp_title := Label.new()
        sp_title.text = TranslationServer.translate("SPECTATING")
        sp_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        sp_title.add_theme_color_override("font_color", ACCENT)
        sp_title.add_theme_font_size_override("font_size", 15)
        sp_box.add_child(sp_title)
        _spectate_info = Label.new()
        _spectate_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _spectate_info.add_theme_font_size_override("font_size", 18)
        sp_box.add_child(_spectate_info)
        _spectate_hint = Label.new()
        _spectate_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _spectate_hint.add_theme_font_size_override("font_size", 12)
        _spectate_hint.add_theme_color_override("font_color", TEXT_DIM)
        sp_box.add_child(_spectate_hint)

        # Hint de loot (bajo el crosshair).
        _loot_hint_label = Label.new()
        _loot_hint_label.set_anchors_preset(Control.PRESET_CENTER)
        _loot_hint_label.position = Vector2(-160, 130)
        _loot_hint_label.custom_minimum_size = Vector2(320, 0)
        _loot_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _loot_hint_label.add_theme_font_size_override("font_size", 14)
        _loot_hint_label.add_theme_color_override("font_color", ACCENT)
        _loot_hint_label.visible = false
        root.add_child(_loot_hint_label)

        _build_pause(root)


func _build_crosshair(root: Node) -> void:
        var cross := Control.new()
        cross.name = "Crosshair"
        cross.set_anchors_preset(Control.PRESET_FULL_RECT)
        cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
        root.add_child(cross)
        _cross_lines.clear()
        _cross_outlines.clear()
        # 4 lineas (arriba/abajo/izquierda/derecha) con contorno negro detras.
        for i in 4:
                var ol := _add_cross_line(cross, Vector2(4, 12), Color(0, 0, 0, 0.85))
                ol.visible = SettingsManager.cross_outline
                _cross_outlines.append(ol)
                _cross_lines.append(_add_cross_line(cross, Vector2(2, 9), SettingsManager.cross_color))
        _cross_dot_outline = _add_cross_line(cross, Vector2(4, 4), Color(0, 0, 0, 0.85))
        _cross_dot_outline.visible = false
        _cross_dot = _add_cross_line(cross, Vector2(2, 2), SettingsManager.cross_color)
        _cross_dot.visible = SettingsManager.cross_dot
        _hit_marker = Control.new()
        _hit_marker.set_anchors_preset(Control.PRESET_FULL_RECT)
        _hit_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _hit_marker.visible = false
        cross.add_child(_hit_marker)
        var hm1 := _add_cross_line(_hit_marker, Vector2(13, 2), Color(1, 1, 1, 0.95))
        var hm2 := _add_cross_line(_hit_marker, Vector2(2, 13), Color(1, 1, 1, 0.95))
        hm1.rotation = 0.785
        hm2.rotation = 0.785
        _add_cross_line(_hit_marker, Vector2(13, 2), Color(1, 1, 1, 0.95)).rotation = -0.785
        _add_cross_line(_hit_marker, Vector2(2, 13), Color(1, 1, 1, 0.95)).rotation = -0.785
        _build_scope_overlay(root)
        _apply_crosshair_style()


func _add_cross_line(parent: Node, size: Vector2, color: Color) -> ColorRect:
        var r := ColorRect.new()
        r.color = color
        r.mouse_filter = Control.MOUSE_FILTER_IGNORE
        parent.add_child(r)
        r.set_anchors_preset(Control.PRESET_CENTER)
        r.offset_left = -size.x * 0.5
        r.offset_top = -size.y * 0.5
        r.offset_right = r.offset_left + size.x
        r.offset_bottom = r.offset_top + size.y
        return r


## Aplica el estilo guardado en Settings (color, grosor, punto, contorno).
func _apply_crosshair_style() -> void:
        var dot_on := SettingsManager.cross_dot
        for r in _cross_lines:
                (r as ColorRect).color = SettingsManager.cross_color
        for ol in _cross_outlines:
                (ol as ColorRect).visible = SettingsManager.cross_outline
        _cross_dot.color = SettingsManager.cross_color
        _cross_dot.visible = dot_on
        _cross_dot_outline.visible = dot_on and SettingsManager.cross_outline


func _update_crosshair(_delta: float) -> void:
        var lp: Node = _local_player()
        var speed := 0.0
        var spread := 0.0
        var alive := false
        if lp != null and is_instance_valid(lp):
                alive = bool(lp.alive)
                speed = Vector2(lp.velocity.x, lp.velocity.z).length()
                if lp.current_weapon != null and is_instance_valid(lp.current_weapon):
                        spread = float(lp.current_weapon.spread)
        # La mira solo se ve jugando: oculta con sniper con zoom, en pausa,
        # en menus/paneles y muerto (ahi no hay con que apuntar).
        var cross_allowed: bool = alive and zoom_stage_hud() == 0 \
                        and not (_pause_panel != null and _pause_panel.visible)
        # T-shape: sin tramo superior (la primera linea se oculta).
        var hide_top := SettingsManager.cross_preset == "tshape"
        # Solo punto: sin brazos.
        var dot_only := SettingsManager.cross_preset == "dot"
        var size := SettingsManager.cross_size
        var thick := SettingsManager.cross_thickness
        var base_gap := SettingsManager.cross_gap
        # Modo dinamico: el hueco se abre con velocidad y dispersion.
        var target := base_gap
        if SettingsManager.cross_dynamic:
                target += speed * 1.4 + spread * 5.0
        _cross_gap = lerpf(_cross_gap, target, minf(1.0, _delta * 10.0))
        var gap := _cross_gap
        var th := maxf(thick, 1.0)
        # [arriba, abajo, izquierda, derecha] como offsets centro -> extremos.
        var offs := [
                [Vector2(-th * 0.5, -gap - size), Vector2(th * 0.5, -gap)],
                [Vector2(-th * 0.5, gap), Vector2(th * 0.5, gap + size)],
                [Vector2(-gap - size, -th * 0.5), Vector2(-gap, th * 0.5)],
                [Vector2(gap, -th * 0.5), Vector2(gap + size, th * 0.5)],
        ]
        var out_offs := [
                [Vector2(-th * 0.5 - 1, -gap - size - 1), Vector2(th * 0.5 + 1, -gap + 1)],
                [Vector2(-th * 0.5 - 1, gap - 1), Vector2(th * 0.5 + 1, gap + size + 1)],
                [Vector2(-gap - size - 1, -th * 0.5 - 1), Vector2(-gap + 1, th * 0.5 + 1)],
                [Vector2(gap - 1, -th * 0.5 - 1), Vector2(gap + size + 1, th * 0.5 + 1)],
        ]
        for i in 4:
                var r: ColorRect = _cross_lines[i]
                var show: bool = cross_allowed and not dot_only \
                                and not (hide_top and i == 0) and size > 0.5
                r.visible = show
                r.offset_left = offs[i][0].x
                r.offset_top = offs[i][0].y
                r.offset_right = offs[i][1].x
                r.offset_bottom = offs[i][1].y
                var ol: ColorRect = _cross_outlines[i]
                ol.visible = show and SettingsManager.cross_outline
                ol.offset_left = out_offs[i][0].x
                ol.offset_top = out_offs[i][0].y
                ol.offset_right = out_offs[i][1].x
                ol.offset_bottom = out_offs[i][1].y
        var dot_half := maxf(thick * 0.6, 1.0)
        _cross_dot.visible = cross_allowed and SettingsManager.cross_dot
        _cross_dot.offset_left = -dot_half
        _cross_dot.offset_top = -dot_half
        _cross_dot.offset_right = dot_half
        _cross_dot.offset_bottom = dot_half
        _cross_dot_outline.visible = _cross_dot.visible and SettingsManager.cross_outline
        _cross_dot_outline.offset_left = -dot_half - 1
        _cross_dot_outline.offset_top = -dot_half - 1
        _cross_dot_outline.offset_right = dot_half + 1
        _cross_dot_outline.offset_bottom = dot_half + 1


## Nivel de zoom activo del jugador local (0 = sin zoom: mira normal visible).
func zoom_stage_hud() -> int:
        var lp: Node = _local_player()
        if lp == null or not is_instance_valid(lp):
                return 0
        return int(lp.get("zoom_stage"))


## ------------------------------------------------------------------ mira sniper
## Overlay fullscreen estilo CS:GO: pantalla negra con recorte circular,
## reticula fina con marcas, viñeta y leyenda del nivel de zoom (1x / 2x).
func _build_scope_overlay(root: Node) -> void:
        _scope_overlay = Control.new()
        _scope_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
        _scope_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _scope_overlay.visible = false
        _scope_overlay.set_script(preload("res://scripts/ui/scope_overlay.gd"))
        root.add_child(_scope_overlay)
        _scope_zoom_label = Label.new()
        _scope_zoom_label.set_anchors_preset(Control.PRESET_CENTER)
        _scope_zoom_label.position = Vector2(30, -170)
        _scope_zoom_label.add_theme_font_size_override("font_size", 15)
        _scope_zoom_label.add_theme_color_override("font_color", Color(0.2, 1.0, 0.25))
        _scope_overlay.add_child(_scope_zoom_label)


func _update_scope_overlay() -> void:
        if _scope_overlay == null:
                return
        var lp: Node = _local_player()
        var stage := 0
        if lp != null and is_instance_valid(lp) and lp.alive:
                stage = int(lp.zoom_stage)
        if stage != _scope_stage:
                _scope_stage = stage
                _scope_overlay.set("zoom_stage", stage)
                _scope_overlay.visible = stage > 0
                _cross_dot.visible = stage == 0 and SettingsManager.cross_dot
                for r in _cross_lines:
                        (r as ColorRect).visible = stage == 0
                for ol in _cross_outlines:
                        (ol as ColorRect).visible = stage == 0
                if _scope_zoom_label != null:
                        _scope_zoom_label.text = TranslationServer.translate("SCOPE_ZOOM_1X") if stage == 1 \
                                        else TranslationServer.translate("SCOPE_ZOOM_2X")
        if stage > 0:
                _scope_overlay.queue_redraw()


func _build_top_bar(root: Control) -> void:
        # Panel superior central: vivos CT | score CT | reloj | score T | vivos T.
        var panel := PanelContainer.new()
        panel.add_theme_stylebox_override("panel", _panel_style())
        panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
        panel.position = Vector2(-150, 8)
        panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
        root.add_child(panel)
        var h := HBoxContainer.new()
        h.add_theme_constant_override("separation", 12)
        h.alignment = BoxContainer.ALIGNMENT_CENTER
        panel.add_child(h)
        _alive_ct_label = _num_label("4", 15, CT_COLOR)
        _alive_ct_label.custom_minimum_size = Vector2(22, 0)
        h.add_child(_alive_ct_label)
        _score_ct_label = _num_label("0", 22, CT_COLOR)
        h.add_child(_score_ct_label)
        var sep1 := Label.new()
        sep1.text = "|"
        sep1.add_theme_color_override("font_color", TEXT_DIM)
        h.add_child(sep1)
        _timer_label = _num_label("1:55", 22)
        _timer_label.custom_minimum_size = Vector2(64, 0)
        h.add_child(_timer_label)
        var sep2 := Label.new()
        sep2.text = "|"
        sep2.add_theme_color_override("font_color", TEXT_DIM)
        h.add_child(sep2)
        _score_t_label = _num_label("0", 22, T_COLOR)
        h.add_child(_score_t_label)
        _alive_t_label = _num_label("4", 15, T_COLOR)
        _alive_t_label.custom_minimum_size = Vector2(22, 0)
        _alive_t_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        h.add_child(_alive_t_label)

        _phase_label = Label.new()
        _phase_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
        _phase_label.position = Vector2(-100, 56)
        _phase_label.custom_minimum_size = Vector2(200, 0)
        _phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _phase_label.add_theme_color_override("font_color", ACCENT)
        _phase_label.add_theme_font_size_override("font_size", 14)
        root.add_child(_phase_label)

        _bomb_label = Label.new()
        _bomb_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
        _bomb_label.position = Vector2(-140, 78)
        _bomb_label.custom_minimum_size = Vector2(280, 0)
        _bomb_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _bomb_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.25))
        _bomb_label.add_theme_font_size_override("font_size", 14)
        _bomb_label.visible = false
        root.add_child(_bomb_label)


func _build_killfeed(root: Control) -> void:
        # Arriba derecha: killfeed compacto.
        _killfeed = VBoxContainer.new()
        _killfeed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
        _killfeed.position = Vector2(-320, 10)
        _killfeed.custom_minimum_size = Vector2(300, 0)
        _killfeed.grow_horizontal = Control.GROW_DIRECTION_BEGIN
        _killfeed.add_theme_constant_override("separation", 2)
        root.add_child(_killfeed)


func _build_radar(root: Control) -> void:
        # Arriba izquierda: radar de equipo.
        var wrap := PanelContainer.new()
        wrap.add_theme_stylebox_override("panel", _panel_style(Color(0.3, 0.3, 0.33, 0.7)))
        wrap.set_anchors_preset(Control.PRESET_TOP_LEFT)
        wrap.position = Vector2(14, 14)
        wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
        root.add_child(wrap)
        _radar = preload("res://scripts/ui/radar.gd").new()
        _radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
        wrap.add_child(_radar)


func _build_health(root: Control) -> void:
        # Abajo izquierda: HP, chaleco, estado.
        var panel := PanelContainer.new()
        panel.add_theme_stylebox_override("panel", _panel_style())
        panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
        panel.position = Vector2(14, -76)
        panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
        panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
        root.add_child(panel)
        var h := HBoxContainer.new()
        h.add_theme_constant_override("separation", 10)
        panel.add_child(h)
        _health_label = _num_label("100", 26, Color(0.4, 1.0, 0.45))
        _health_label.custom_minimum_size = Vector2(58, 0)
        h.add_child(_health_label)
        var v := VBoxContainer.new()
        v.add_theme_constant_override("separation", 4)
        v.custom_minimum_size = Vector2(190, 0)
        h.add_child(v)
        _health_bar = ProgressBar.new()
        _health_bar.custom_minimum_size = Vector2(190, 12)
        _health_bar.max_value = 100.0
        _health_bar.value = 100.0
        _health_bar.show_percentage = false
        _health_bar.modulate = Color(0.4, 1.0, 0.45)
        v.add_child(_health_bar)
        _armor_label = Label.new()
        _armor_label.add_theme_font_size_override("font_size", 13)
        _armor_label.add_theme_color_override("font_color", CT_COLOR)
        v.add_child(_armor_label)
        _status_label = Label.new()
        _status_label.add_theme_font_size_override("font_size", 13)
        _status_label.add_theme_color_override("font_color", ACCENT)
        h.add_child(_status_label)


func _build_ammo(root: Control) -> void:
        # Abajo derecha: arma, municion y tira de slots.
        var ammo_box := VBoxContainer.new()
        ammo_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
        ammo_box.position = Vector2(-256, -110)
        ammo_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
        ammo_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
        ammo_box.add_theme_constant_override("separation", 4)
        root.add_child(ammo_box)

        _slots.clear()
        var strip := HBoxContainer.new()
        strip.alignment = BoxContainer.ALIGNMENT_END
        strip.add_theme_constant_override("separation", 5)
        ammo_box.add_child(strip)
        var slot_defs := [
                ["1", "SLOT_RIFLE"], ["2", "SLOT_PISTOL"], ["3", "SLOT_KNIFE"],
                ["4", "SLOT_HE"], ["5", "SLOT_FLASH"], ["6", "SLOT_SMOKE"], ["C4", "SLOT_C4"],
        ]
        for d in slot_defs:
                var l := _num_label(d[0] + " " + TranslationServer.translate(d[1]), 11, TEXT_DIM)
                l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
                var sb := StyleBoxFlat.new()
                sb.bg_color = Color(0.07, 0.07, 0.08, 0.75)
                sb.border_color = Color(0.25, 0.25, 0.28)
                sb.set_border_width_all(1)
                sb.set_corner_radius_all(3)
                sb.content_margin_left = 6.0
                sb.content_margin_right = 6.0
                sb.content_margin_top = 3.0
                sb.content_margin_bottom = 3.0
                l.add_theme_stylebox_override("normal", sb)
                strip.add_child(l)
                _slots[str(d[0])] = l

        _weapon_label = Label.new()
        _weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        _weapon_label.add_theme_color_override("font_color", TEXT_DIM)
        _weapon_label.add_theme_font_size_override("font_size", 14)
        ammo_box.add_child(_weapon_label)
        _ammo_label = _num_label("30 / 90", 30)
        _ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        ammo_box.add_child(_ammo_label)


func _build_center_widgets(root: Control) -> void:
        # Indicador de camara (1P/3P).
        _cam_label = Label.new()
        _cam_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
        _cam_label.position = Vector2(-240, -34)
        _cam_label.add_theme_font_size_override("font_size", 12)
        _cam_label.add_theme_color_override("font_color", TEXT_DIM)
        root.add_child(_cam_label)

        # Barra de plantar/desactivar/recargar (centro).
        var prog_box := VBoxContainer.new()
        prog_box.set_anchors_preset(Control.PRESET_CENTER)
        prog_box.position = Vector2(-110, 70)
        root.add_child(prog_box)
        _progress_label = Label.new()
        _progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _progress_label.add_theme_color_override("font_color", ACCENT)
        _progress_label.add_theme_font_size_override("font_size", 13)
        prog_box.add_child(_progress_label)
        _progress = ProgressBar.new()
        _progress.custom_minimum_size = Vector2(220, 12)
        _progress.max_value = 1.0
        _progress.show_percentage = false
        _progress.visible = false
        prog_box.add_child(_progress)

        # Pausa (se construye aparte).
        # (placeholder para mantener el orden de hijos estable)


func _build_banner(root: Control) -> void:
        # Banner de cambio de ronda / fin de ronda (centro superior).
        _banner = PanelContainer.new()
        _banner.add_theme_stylebox_override("panel", _panel_style(ACCENT))
        _banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
        _banner.position = Vector2(-220, 120)
        _banner.visible = false
        _banner.modulate.a = 0.0
        root.add_child(_banner)
        _banner_label = Label.new()
        _banner_label.custom_minimum_size = Vector2(440, 0)
        _banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _banner_label.add_theme_font_size_override("font_size", 22)
        _banner_label.add_theme_color_override("font_color", ACCENT)
        _banner.add_child(_banner_label)


func _build_pause(root: Control) -> void:
        _pause_panel = PanelContainer.new()
        _pause_panel.add_theme_stylebox_override("panel", _panel_style())
        _pause_panel.set_anchors_preset(Control.PRESET_CENTER)
        _pause_panel.position = Vector2(-140, -140)
        _pause_panel.visible = false
        root.add_child(_pause_panel)
        var pause_box := VBoxContainer.new()
        pause_box.custom_minimum_size = Vector2(280, 0)
        pause_box.add_theme_constant_override("separation", 10)
        _pause_panel.add_child(pause_box)
        var pause_title := Label.new()
        pause_title.text = TranslationServer.translate("HUD_PAUSE")
        pause_title.add_theme_font_size_override("font_size", 22)
        pause_box.add_child(pause_title)
        var resume := Button.new()
        resume.text = TranslationServer.translate("COMMON_RESUME")
        resume.pressed.connect(func() -> void:
                _pause_panel.visible = false
                Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
        )
        pause_box.add_child(resume)
        var leave := Button.new()
        leave.text = TranslationServer.translate("COMMON_DISCONNECT")
        leave.pressed.connect(func() -> void:
                _pause_panel.visible = false
                NetworkManager.leave_to_menu()
        )
        pause_box.add_child(leave)
        var quit := Button.new()
        quit.text = TranslationServer.translate("MENU_QUIT")
        quit.pressed.connect(func() -> void: get_tree().quit())
        pause_box.add_child(quit)


## ------------------------------------------------------------------ helpers estado
func _local_player() -> Node:
        var mm: Node = GameEvents.match_manager
        if mm == null:
                return null
        var lp: Node = mm.actors.get(NetworkManager.local_id())
        if lp == null or not is_instance_valid(lp):
                return null
        return lp


func _update_alive_counts() -> void:
        var mm: Node = GameEvents.match_manager
        if mm == null:
                _alive_ct_label.text = "-"
                _alive_t_label.text = "-"
                return
        var ct := 0
        var t := 0
        for pid in mm.actors:
                var a: Node = mm.actors[pid]
                if a != null and is_instance_valid(a) and a.alive:
                        if a.team == Utils.TEAM_CT:
                                ct += 1
                        else:
                                t += 1
        _alive_ct_label.text = str(ct)
        _alive_t_label.text = str(t)


func _set_slot_style(key: String, active: bool, available: bool) -> void:
        if not _slots.has(key):
                return
        var l: Label = _slots[key]
        var color := ACCENT if active else (TEXT_MAIN if available else TEXT_DIM)
        l.add_theme_color_override("font_color", color)
        var sb: StyleBoxFlat = l.get_theme_stylebox("normal").duplicate()
        sb.border_color = ACCENT if active else Color(0.25, 0.25, 0.28)
        sb.set_border_width_all(2 if active else 1)
        l.add_theme_stylebox_override("normal", sb)


func _update_slots() -> void:
        var lp: Node = _local_player()
        if lp == null:
                return
        var holding_sniper: bool = lp.current_weapon != null \
                        and is_instance_valid(lp.current_weapon) \
                        and str(lp.current_weapon.weapon_id) == "sniper"
        var primary_active: bool = lp.current_slot == 1 or lp.current_slot == 5
        _slots["1"].text = "1 " + (TranslationServer.translate("SLOT_SNIPER") if holding_sniper \
                        else TranslationServer.translate("SLOT_RIFLE"))
        _set_slot_style("1", primary_active, lp.has_rifle or lp.has_sniper)
        _set_slot_style("2", lp.current_slot == 2, lp.has_pistol)
        _set_slot_style("3", lp.current_slot == 3, true)
        var he := int(lp.grenades.get(Utils.GRENADE_HE, 0))
        var fl := int(lp.grenades.get(Utils.GRENADE_FLASH, 0))
        var sm := int(lp.grenades.get(Utils.GRENADE_SMOKE, 0))
        _set_slot_style("4", lp.grenade_equipped == Utils.GRENADE_HE, he > 0)
        _set_slot_style("5", lp.grenade_equipped == Utils.GRENADE_FLASH, fl > 0)
        _set_slot_style("6", lp.grenade_equipped == Utils.GRENADE_SMOKE, sm > 0)
        _set_slot_style("C4", false, lp.has_c4)
        _slots["4"].text = "4 HE x%d" % he
        _slots["5"].text = "5 FLASH x%d" % fl
        _slots["6"].text = "6 SMOKE x%d" % sm
        # Estado (vivo/agachado/C4/granada en mano).
        var st := ""
        if lp.grenade_equipped != 0:
                st = TranslationServer.translate("HUD_GRENADE_EQUIPPED")
        elif lp.has_c4:
                st = TranslationServer.translate("HUD_BOMB_CARRIED")
        elif lp.in_crouch and lp.alive:
                st = TranslationServer.translate("HUD_CROUCHED")
        _status_label.text = st


func _update_reload_bar() -> void:
        if _progress_kind != "":
                return  # plantar/desactivar tiene prioridad
        var lp: Node = _local_player()
        if lp == null or lp.current_weapon == null or not is_instance_valid(lp.current_weapon):
                return
        var w: Node = lp.current_weapon
        if bool(w.get("reloading")):
                var total := maxf(float(w.stats.get("reload_time", 2.0)), 0.1)
                var left := float(w.get("reload_left"))
                _progress.visible = true
                _progress.value = 1.0 - left / total
                _progress_label.text = TranslationServer.translate("HUD_RELOADING")
        elif _progress_label.text == TranslationServer.translate("HUD_RELOADING"):
                _progress.visible = false
                _progress_label.text = ""


## ------------------------------------------------------------------ eventos
func _on_health(hp: float, armor: float) -> void:
        _health_bar.value = hp
        _health_label.text = str(int(hp))
        _armor_label.text = TranslationServer.translate("HUD_ARMOR") + ": %d" % int(armor)
        _death_label.visible = hp <= 0.0
        if hp <= 0.0:
                _death_label.text = TranslationServer.translate("HUD_YOU_DIED") + "\n" + TranslationServer.translate("HUD_WAIT_ROUND")


func _on_weapon(weapon_id: String, mag: int, reserve: int) -> void:
        _weapon_label.text = WeaponDB.display_name(weapon_id)
        _ammo_label.text = "%d / %d" % [mag, reserve]


func _on_grenades(grenades: Dictionary) -> void:
        _update_slots()


func _on_c4(has_c4: bool) -> void:
        _update_slots()


func _name_color(pname: String) -> Color:
        for pid in NetworkManager.players:
                var p: Dictionary = NetworkManager.players[pid]
                if str(p.get("name", "")) == pname:
                        return CT_COLOR if int(p.get("team", 0)) == Utils.TEAM_CT else T_COLOR
        return TEXT_MAIN


func _on_kill(killer: String, victim: String, weapon: String, headshot: bool) -> void:
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 5)
        var kill := Label.new()
        kill.text = killer
        kill.add_theme_font_size_override("font_size", 13)
        kill.add_theme_color_override("font_color", _name_color(killer))
        row.add_child(kill)
        var wtag := Label.new()
        wtag.text = "[" + weapon + "]"
        wtag.add_theme_font_size_override("font_size", 11)
        wtag.add_theme_color_override("font_color", TEXT_DIM)
        row.add_child(wtag)
        if headshot:
                # Icono de headshot (silueta de cabeza con mira) + texto HS.
                if _hs_icon != null:
                        var hs_ic := TextureRect.new()
                        hs_ic.texture = _hs_icon
                        hs_ic.custom_minimum_size = Vector2(20, 20)
                        hs_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
                        hs_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
                        hs_ic.modulate = Color(1.0, 0.35, 0.28)
                        row.add_child(hs_ic)
                var hs := Label.new()
                hs.text = TranslationServer.translate("HUD_HEADSHOT_SHORT")
                hs.add_theme_font_size_override("font_size", 11)
                hs.add_theme_color_override("font_color", Color(1.0, 0.3, 0.2))
                row.add_child(hs)
        var vic := Label.new()
        vic.text = victim
        vic.add_theme_font_size_override("font_size", 13)
        vic.add_theme_color_override("font_color", _name_color(victim))
        row.add_child(vic)
        row.alignment = BoxContainer.ALIGNMENT_END  # pegado al borde derecho
        _killfeed.add_child(row)
        # Limitar el killfeed a 6 filas.
        while _killfeed.get_child_count() > 6:
                (_killfeed.get_child(0) as Node).queue_free()
        var t := get_tree().create_timer(6.0)
        t.timeout.connect(func() -> void:
                if is_instance_valid(row):
                        row.queue_free())
        if victim == NetworkManager.get_player_name(NetworkManager.local_id()):
                _death_label.visible = true
                _death_label.text = TranslationServer.translate("HUD_YOU_DIED") + "\n" + TranslationServer.translate("HUD_WAIT_ROUND")
        if killer == NetworkManager.get_player_name(NetworkManager.local_id()) and killer != victim:
                GameEvents.hitmarker.emit(headshot)


func _on_match_state(phase: int, time_left: float, ct: int, t: int) -> void:
        _phase = phase
        _phase_time = time_left
        _score_ct = ct
        _score_t = t


func _on_bomb_state(state: int, site: String) -> void:
        _bomb_state = state
        _bomb_site = site
        if state == Utils.BOMB_PLANTED:
                GameEvents.emit_toast(TranslationServer.translate("HUD_BOMB_PLANTED"), false)


func _on_flash(intensity: float) -> void:
        var f := clampf(intensity, 0.05, 1.0)
        _flash_strength = f
        # Duracion proporcional: de frente y cerca ~4 s; de costado/lejos 1.5 s.
        _flash_total = lerpf(1.5, 4.0, f)
        _flash_left = _flash_total
        _flash_rect.color.a = f


## Overlay gris de humo cuando la camara local esta dentro de la nube.
func _update_smoke_overlay() -> void:
        if _smoke_rect == null:
                return
        var level := 0.0
        var cam := get_viewport().get_camera_3d()
        if cam != null:
                var eye := cam.global_position
                for z in GameEvents.smoke_zones:
                        var node: Node = z.get("node")
                        if node == null or not is_instance_valid(node):
                                continue
                        var pos: Vector3 = z.get("pos")
                        var radius: float = float(z.get("radius", 3.4))
                        var d := eye.distance_to(pos)
                        if d < radius:
                                # Densidad: 1.0 en el centro -> 0.0 en el borde.
                                var k := 1.0 - d / radius
                                level = maxf(level, k)
        var target := clampf(level * 0.82, 0.0, 0.82)
        _smoke_rect.color.a = lerpf(_smoke_rect.color.a, target, 0.15)


func _on_damage(amount: float, _dir: Vector3) -> void:
        _damage_strength = clampf(0.4 + amount * 0.01, 0.3, 1.0)
        _damage_rect.color.a = _damage_strength * 0.45


func _on_hitmarker(headshot: bool) -> void:
        _hit_time = 0.15
        _hit_marker.visible = true
        for c in _hit_marker.get_children():
                (c as ColorRect).color = Color(1.0, 0.3, 0.2, 0.95) if headshot else Color(1, 1, 1, 0.9)


func _on_use_progress(kind: String, pct: float) -> void:
        if pct < 0.0:
                if _progress_kind == kind:
                        _progress_kind = ""
                        _progress.visible = false
                        _progress_label.text = ""
                return
        _progress_kind = kind
        _progress.visible = true
        _progress.value = pct
        _progress_label.text = TranslationServer.translate("HUD_PLANTING" if kind == "plant" else "HUD_DEFUSING")


func _on_toast(msg: String, is_error: bool) -> void:
        _toast_queue.append([msg, is_error])
        if _toast_time <= 0.0:
                _next_toast()


func _on_round_banner(text: String) -> void:
        _banner_label.text = text
        _banner.visible = true
        _banner.modulate.a = 1.0
        _banner_time = 3.2


func _on_camera_mode(mode: String) -> void:
        _cam_label.text = TranslationServer.translate("HUD_CAMERA") + ": " + (
                TranslationServer.translate("CAMERA_1P") if mode == "1p" else TranslationServer.translate("CAMERA_3P"))


func _on_local_respawned() -> void:
        # Respawn: limpiar overlays (flash, dano, barras, banner de muerte).
        _flash_left = 0.0
        _flash_rect.color.a = 0.0
        _damage_strength = 0.0
        _damage_rect.color.a = 0.0
        if _smoke_rect != null:
                _smoke_rect.color.a = 0.0
        _death_label.visible = false
        _progress_kind = ""
        _progress.visible = false
        _progress_label.text = ""
        _loot_hint_label.visible = false


func _on_vote_start(map_ids: Array, _duration: float) -> void:
        for c in _vote_rows.get_children():
                c.queue_free()
        _vote_buttons.clear()
        for map_id in map_ids:
                var b := Button.new()
                b.text = MapRegistry.display_name(str(map_id))
                b.pressed.connect(func() -> void:
                        AdminManager.send_vote(str(map_id))
                )
                _vote_rows.add_child(b)
                _vote_buttons[str(map_id)] = b
        _vote_panel.visible = true


func _on_vote_update(counts: Dictionary, time_left: float) -> void:
        var title := _vote_panel.get_node("VoteTitle") as Label
        if title != null:
                title.text = TranslationServer.translate("VOTE_TITLE") + " - " + TranslationServer.translate("VOTE_TIMELEFT") % int(time_left)
        for map_id in _vote_buttons:
                var b: Button = _vote_buttons[map_id]
                var n := int(counts.get(map_id, 0))
                b.text = MapRegistry.display_name(str(map_id)) + " (%d)" % n


func _on_vote_end(winner_id: String) -> void:
        _vote_panel.visible = false
        if winner_id != "":
                GameEvents.emit_toast(TranslationServer.translate("VOTE_YOUR_VOTE") + ": " + MapRegistry.display_name(winner_id), false)


## ------------------------------------------------------------------ espectador / loot
func _on_spectate_state(active: bool) -> void:
        _spectate_panel.visible = active
        if not active:
                _spectate_info.text = ""


func _on_loot_hint(text_key: String) -> void:
        _loot_hint_label.visible = text_key != ""
        if text_key != "":
                _loot_hint_label.text = TranslationServer.translate(text_key)


func _refresh_admin_visibility() -> void:
        if _admin_panel == null:
                return
        if not NetworkManager.is_admin_local():
                _admin_panel.visible = false


func _build_scoreboard_rows() -> void:
        for c in _scoreboard_rows.get_children():
                c.queue_free()
        var header := Label.new()
        header.text = TranslationServer.translate("ADMIN_PLAYER") + "   K / D"
        header.add_theme_color_override("font_color", ACCENT)
        _scoreboard_rows.add_child(header)
        var sorted: Array = NetworkManager.players.keys()
        sorted.sort_custom(func(a: int, b: int) -> bool:
                return int(NetworkManager.players[a].get("kills", 0)) > int(NetworkManager.players[b].get("kills", 0)))
        for pid in sorted:
                var p: Dictionary = NetworkManager.players[pid]
                var row := Label.new()
                var tags := ""
                if bool(p.get("is_bot", false)):
                        tags += " [BOT]"
                if bool(p.get("admin", false)):
                        tags += " [ADMIN]"
                var team_key := "TEAM_CT" if int(p.get("team", 0)) == Utils.TEAM_CT else "TEAM_T"
                row.text = "%s%s  [%s]  %d / %d" % [str(p.get("name", "?")), tags,
                                TranslationServer.translate(team_key),
                                int(p.get("kills", 0)), int(p.get("deaths", 0))]
                row.add_theme_font_size_override("font_size", 13)
                row.add_theme_color_override("font_color",
                                CT_COLOR if int(p.get("team", 0)) == Utils.TEAM_CT else T_COLOR)
                _scoreboard_rows.add_child(row)
