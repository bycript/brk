## Menu principal Broke Strike - diseno editorial limpio inspirado en la UI
## moderna de Rockstar Games:
##  - Paleta: negro/carbón profundo (#0b0b0c / #141416), tipografia bold
##    blanca (Archivo Black), acentos dorados/ámbar (#fcaf17), bordes finos.
##  - Barra de navegación superior fija con logo + secciones (PLAY / SERVERS /
##    LOCKER / SETTINGS / QUIT).
##  - Area principal con tarjetas visuales grandes (Play Offline, Join by
##    Server Code, Create Server, Locker/Store) con hover sutil.
##  - Fondo dinamico sutil: diorama 3D low-poly con cámara lenta + viñeta.
##
## Funcionalidad completa preservada: idioma Auto/EN/ES/PT, codigo de servidor
## BRK-XXXX, dificultad de bots, panel de plugins, skins, sonidos MP3 (max
## 10 s) y el nuevo selector Display Mode (Fullscreen / Windowed).
extends Control

const NAV_BG := Color(0.043, 0.043, 0.047, 0.96)        # #0b0b0c
const CARD_BG := Color(0.078, 0.078, 0.086, 0.92)       # #141416
const CARD_BG_HOVER := Color(0.11, 0.11, 0.125, 0.98)
const ACCENT := Color(0.988, 0.686, 0.09)               # #fcaf17
const BORDER := Color(0.20, 0.20, 0.22)
const BORDER_HOVER := Color(0.988, 0.686, 0.09, 0.85)
const TEXT_DIM := Color(0.62, 0.64, 0.68)

var _heading_font: FontFile = null
var _nav_buttons := {}            # boton -> clave traduccion
var _nav_cards := {}              # boton -> clave traduccion
var _card_buttons: Array = []
var _page_panel: PanelContainer = null
var _page_content: VBoxContainer = null
var _page_title: Label = null
var _page_root: VBoxContainer = null
var _current_page := ""
var _status_label: Label = null
var _locker_coins: Label = null
var _lang_button: Button = null
var _display_button: Button = null
var _viewport: SubViewport = null
var _orbit_cam: Camera3D = null
var _orbit := 0.0
var _hover_tweens := {}

## ---------------------------------------------------- seleccion de operador
## Pantalla previa a la partida (Play Offline / Join / Create): el jugador
## elige bando (CT/T) y operador con visor 3D en tiempo real (SubViewport
## con mundo propio) y despliega con DEPLOY. El operador elegido viaja por
## red como character_id (string corto, sin modelos).
var _pending_action := ""          # offline | join_code | join_direct | create
var _pending_cfg := {}
var _op_team := Utils.TEAM_CT
var _op_selected := ""
var _op_vp: SubViewport = null
var _op_cam: Camera3D = null
var _op_model_root: Node3D = null
var _op_rotation := PI  # arranca mostrando el FRENTE del operador
var _op_grid: GridContainer = null
var _op_info_label: Label = null
var _home_grid: GridContainer = null


func _ready() -> void:
        # Tema compartido Rockstar (paleta global del proyecto).
        var theme_res: Theme = load("res://assets/ui/rockstar_theme.tres")
        if theme_res != null:
                theme = theme_res
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        _load_font()
        _build_layout()
        _show_page("")
        _refresh_texts()
        GameEvents.connection_state_changed.connect(_on_connection_state)
        SettingsManager.settings_changed.connect(_on_settings_changed)
        StoreManager.catalog_changed.connect(_refresh_texts)
        PluginManager.features_changed.connect(_refresh_texts)


func _load_font() -> void:
        var path := "res://assets/ui/fonts_archivo_black.ttf"
        if ResourceLoader.exists(path):
                _heading_font = load(path)


func _font(node: Control, size: int) -> void:
        if _heading_font != null:
                node.add_theme_font_override("font", _heading_font)
        node.add_theme_font_size_override("font_size", size)


## ------------------------------------------------------------------ layout
func _build_layout() -> void:
        _build_background()

        var root_margin := MarginContainer.new()
        root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
        root_margin.add_theme_constant_override("margin_left", 0)
        root_margin.add_theme_constant_override("margin_right", 0)
        root_margin.add_theme_constant_override("margin_top", 0)
        root_margin.add_theme_constant_override("margin_bottom", 0)
        add_child(root_margin)

        var column := VBoxContainer.new()
        column.add_theme_constant_override("separation", 0)
        root_margin.add_child(column)

        _build_navbar(column)

        var main := MarginContainer.new()
        main.size_flags_vertical = Control.SIZE_EXPAND_FILL
        main.add_theme_constant_override("margin_left", 64)
        main.add_theme_constant_override("margin_right", 64)
        main.add_theme_constant_override("margin_top", 40)
        main.add_theme_constant_override("margin_bottom", 46)
        column.add_child(main)

        var main_box := VBoxContainer.new()
        main_box.add_theme_constant_override("separation", 26)
        main.add_child(main_box)

        _build_home_cards(main_box)

        # Panel de pagina (overlay dentro del area principal).
        _page_panel = PanelContainer.new()
        _page_panel.visible = false
        _page_panel.custom_minimum_size = Vector2(0, 460)
        _page_panel.add_theme_stylebox_override("panel", _panel_style(CARD_BG))
        main_box.add_child(_page_panel)
        var pm := MarginContainer.new()
        pm.add_theme_constant_override("margin_left", 26)
        pm.add_theme_constant_override("margin_right", 26)
        pm.add_theme_constant_override("margin_top", 18)
        pm.add_theme_constant_override("margin_bottom", 20)
        _page_panel.add_child(pm)
        _page_content = VBoxContainer.new()
        _page_content.add_theme_constant_override("separation", 14)
        pm.add_child(_page_content)

        var header := HBoxContainer.new()
        header.add_theme_constant_override("separation", 16)
        _page_content.add_child(header)
        _page_title = Label.new()
        _page_title.add_theme_color_override("font_color", ACCENT)
        _font(_page_title, 30)
        header.add_child(_page_title)
        var spacer := Control.new()
        spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        header.add_child(spacer)
        var back := Button.new()
        back.text = "BACK"
        back.custom_minimum_size = Vector2(120, 40)
        back.pressed.connect(func() -> void: _show_page(""))
        _style_button(back)
        header.add_child(back)

        _page_root = VBoxContainer.new()
        _page_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
        _page_content.add_child(_page_root)

        # Estado inferior.
        _status_label = Label.new()
        _status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _status_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
        _status_label.position = Vector2(-260, -46)
        _status_label.custom_minimum_size = Vector2(520, 0)
        add_child(_status_label)

        var version := Label.new()
        version.text = "v1.1.0 - Godot 4.8 - GL Compatibility"
        version.add_theme_color_override("font_color", TEXT_DIM)
        version.add_theme_font_size_override("font_size", 12)
        version.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
        version.position = Vector2(-300, -40)
        add_child(version)


func _build_navbar(parent: Node) -> void:
        var bar := PanelContainer.new()
        bar.custom_minimum_size = Vector2(0, 74)
        bar.add_theme_stylebox_override("panel", _bar_style())
        parent.add_child(bar)
        var row := MarginContainer.new()
        row.add_theme_constant_override("margin_left", 34)
        row.add_theme_constant_override("margin_right", 34)
        row.add_theme_constant_override("margin_top", 10)
        row.add_theme_constant_override("margin_bottom", 10)
        bar.add_child(row)
        var h := HBoxContainer.new()
        h.add_theme_constant_override("separation", 18)
        row.add_child(h)

        # Logo.
        var logo := TextureRect.new()
        logo.texture = load("res://assets/ui/logo_broke_strike.png") if ResourceLoader.exists("res://assets/ui/logo_broke_strike.png") else null
        logo.custom_minimum_size = Vector2(64, 52)
        logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        h.add_child(logo)

        var title := Label.new()
        title.text = "BROKE STRIKE"
        title.add_theme_color_override("font_color", Color.WHITE)
        _font(title, 24)
        h.add_child(title)

        var sp1 := Control.new()
        sp1.custom_minimum_size = Vector2(28, 0)
        h.add_child(sp1)

        _add_nav_button(h, "MENU_NAV_PLAY", func() -> void: _show_page("offline"))
        _add_nav_button(h, "MENU_NAV_SERVERS", func() -> void: _show_page("join"))
        _add_nav_button(h, "MENU_LOCKER", func() -> void: _show_page("locker"))
        _add_nav_button(h, "MENU_SETTINGS", func() -> void: _show_page("settings"))
        _add_nav_button(h, "MENU_QUIT", func() -> void: get_tree().quit())

        var sp2 := Control.new()
        sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        h.add_child(sp2)

        # Accesos rapidos: idioma y modo de pantalla.
        _lang_button = Button.new()
        _lang_button.custom_minimum_size = Vector2(132, 38)
        _lang_button.pressed.connect(func() -> void:
                var modes := ["auto", "en", "es", "pt"]
                var idx := modes.find(SettingsManager.locale_mode)
                SettingsManager.set_locale_mode(modes[(idx + 1) % modes.size()]))
        _style_button(_lang_button, true)
        h.add_child(_lang_button)

        _display_button = Button.new()
        _display_button.custom_minimum_size = Vector2(96, 38)
        _display_button.pressed.connect(func() -> void:
                SettingsManager.set_display_mode(
                                "windowed" if SettingsManager.display_mode == "fullscreen" else "fullscreen"))
        _style_button(_display_button, true)
        h.add_child(_display_button)


func _build_background() -> void:
        # Diorama 3D con camara lenta (SubViewport liviano).
        var container := SubViewportContainer.new()
        container.set_anchors_preset(Control.PRESET_FULL_RECT)
        container.stretch = true
        add_child(container)
        _viewport = SubViewport.new()
        _viewport.size = Vector2i(1280, 720)
        _viewport.own_world_3d = true
        _viewport.handle_input_locally = false
        container.add_child(_viewport)

        var world := Node3D.new()
        _viewport.add_child(world)
        var we := WorldEnvironment.new()
        var env := Environment.new()
        env.background_mode = Environment.BG_COLOR
        env.background_color = Color(0.05, 0.055, 0.07)
        env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
        env.ambient_light_color = Color(0.35, 0.38, 0.45)
        env.ambient_light_energy = 0.55
        env.fog_enabled = true
        env.fog_light_color = Color(0.09, 0.095, 0.115)
        env.fog_density = 0.022
        we.environment = env
        world.add_child(we)

        var sun := DirectionalLight3D.new()
        sun.rotation_degrees = Vector3(-38, 32, 0)
        sun.light_color = Color(1.0, 0.86, 0.62)
        sun.light_energy = 1.0
        world.add_child(sun)
        var rim := OmniLight3D.new()
        rim.position = Vector3(-8, 6, 6)
        rim.light_color = Color(0.988, 0.686, 0.09)
        rim.omni_range = 26.0
        rim.light_energy = 2.2
        world.add_child(rim)

        # Piso.
        var floor_mi := MeshInstance3D.new()
        var pm := PlaneMesh.new()
        pm.size = Vector2(90, 90)
        floor_mi.mesh = pm
        var fmat := StandardMaterial3D.new()
        fmat.albedo_color = Color(0.10, 0.10, 0.12)
        fmat.roughness = 0.95
        floor_mi.material_override = fmat
        world.add_child(floor_mi)

        # Props low-poly (CC0) repartidos en el diorama.
        var props := {
                "res://assets/models/props/shipping-container-a.glb": Vector3(-9, 0, -4),
                "res://assets/models/props/shipping-container-b.glb": Vector3(10, 0, -7),
                "res://assets/models/props/crate-medium.glb": Vector3(-4, 0, 4),
                "res://assets/models/props/crate-wide.glb": Vector3(6, 0, 5),
                "res://assets/models/props/building-b.glb": Vector3(14, 0, 10),
                "res://assets/models/props/building-n.glb": Vector3(-14, 0, 9),
                "res://assets/models/props/structure-wall.glb": Vector3(0, 0, -12),
                "res://assets/models/props/water-tower.glb": Vector3(-12, 0, -14),
        }
        for path in props:
                if ResourceLoader.exists(path):
                        var m: Node3D = load(path).instantiate()
                        world.add_child(m)
                        m.position = props[path]

        _orbit_cam = Camera3D.new()
        world.add_child(_orbit_cam)
        _orbit_cam.position = Vector3(16, 9, 16)
        _orbit_cam.fov = 55.0
        _orbit_cam.current = true

        # Capas de contraste: oscurecer + viñeta para que el texto resalte.
        var shade := ColorRect.new()
        shade.color = Color(0.027, 0.027, 0.031, 0.62)
        shade.set_anchors_preset(Control.PRESET_FULL_RECT)
        shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(shade)

        var vignette := TextureRect.new()
        var gt := GradientTexture2D.new()
        var grad := Gradient.new()
        grad.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.86)])
        grad.offsets = PackedFloat32Array([0.42, 1.0])
        gt.gradient = grad
        gt.fill = GradientTexture2D.FILL_RADIAL
        gt.fill_from = Vector2(0.5, 0.5)
        gt.fill_to = Vector2(1.35, 0.5)
        gt.width = 512
        gt.height = 512
        vignette.texture = gt
        vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
        vignette.stretch_mode = TextureRect.STRETCH_SCALE
        vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(vignette)


func _build_home_cards(parent: Node) -> void:
        var grid := GridContainer.new()
        grid.columns = 2
        grid.add_theme_constant_override("h_separation", 26)
        grid.add_theme_constant_override("v_separation", 26)
        parent.add_child(grid)
        _home_grid = grid

        _card_buttons.clear()
        _add_card(grid, "MENU_PLAY_OFFLINE", "CARD_PLAY_OFFLINE_DESC", func() -> void: _show_page("offline"))
        _add_card(grid, "MENU_JOIN_CODE", "CARD_JOIN_CODE_DESC", func() -> void: _show_page("join"))
        _add_card(grid, "MENU_CREATE_SERVER", "CARD_CREATE_DESC", func() -> void: _show_page("create"))
        _add_card(grid, "MENU_LOCKER", "CARD_LOCKER_DESC", func() -> void: _show_page("locker"))


func _add_card(grid: GridContainer, title_key: String, desc_key: String, action: Callable) -> void:
        var card := Button.new()
        card.custom_minimum_size = Vector2(420, 148)
        card.mouse_entered.connect(func() -> void: _on_card_hover(card, true))
        card.mouse_exited.connect(func() -> void: _on_card_hover(card, false))
        card.pressed.connect(action)
        card.add_theme_stylebox_override("panel", _card_style(false))
        grid.add_child(card)

        # Contenido de la tarjeta (texto encima del Button via hijo).
        var box := VBoxContainer.new()
        box.set_anchors_preset(Control.PRESET_FULL_RECT)
        box.offset_left = 24
        box.offset_top = 20
        box.offset_right = -24
        box.offset_bottom = -20
        box.add_theme_constant_override("separation", 8)
        box.mouse_filter = Control.MOUSE_FILTER_IGNORE
        card.add_child(box)

        var arrow := Label.new()
        arrow.text = ">>"
        arrow.add_theme_color_override("font_color", ACCENT)
        _font(arrow, 16)
        arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
        box.add_child(arrow)

        var title := Label.new()
        title.text = TranslationServer.translate(title_key)
        title.add_theme_color_override("font_color", Color.WHITE)
        _font(title, 24)
        title.mouse_filter = Control.MOUSE_FILTER_IGNORE
        box.add_child(title)

        var desc := Label.new()
        desc.text = TranslationServer.translate(desc_key)
        desc.add_theme_color_override("font_color", TEXT_DIM)
        desc.add_theme_font_size_override("font_size", 13)
        desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
        box.add_child(desc)
        _nav_cards[card] = [title_key, desc_key, arrow]
        _card_buttons.append(card)


func _on_card_hover(card: Button, hovered: bool) -> void:
        card.add_theme_stylebox_override("panel", _card_style(hovered))
        var tw := create_tween()
        tw.tween_property(card, "scale", Vector2(1.012, 1.012) if hovered else Vector2.ONE, 0.12)
        card.pivot_offset = card.size / 2.0


## ------------------------------------------------------------------ estilos
func _bar_style() -> StyleBoxFlat:
        var sb := StyleBoxFlat.new()
        sb.bg_color = NAV_BG
        sb.border_width_bottom = 1
        sb.border_color = BORDER
        sb.content_margin_left = 8.0
        sb.content_margin_right = 8.0
        return sb


func _panel_style(bg: Color = CARD_BG) -> StyleBoxFlat:
        var sb := StyleBoxFlat.new()
        sb.bg_color = bg
        sb.border_width_left = 1
        sb.border_width_right = 1
        sb.border_width_top = 1
        sb.border_width_bottom = 1
        sb.border_color = BORDER
        sb.corner_radius_top_left = 4
        sb.corner_radius_top_right = 4
        sb.corner_radius_bottom_left = 4
        sb.corner_radius_bottom_right = 4
        sb.content_margin_left = 10.0
        sb.content_margin_right = 10.0
        sb.content_margin_top = 10.0
        sb.content_margin_bottom = 10.0
        return sb


func _card_style(hovered: bool) -> StyleBoxFlat:
        var sb := _panel_style(CARD_BG_HOVER if hovered else CARD_BG)
        sb.border_color = BORDER_HOVER if hovered else BORDER
        sb.content_margin_left = 16.0
        sb.content_margin_right = 16.0
        sb.content_margin_top = 12.0
        sb.content_margin_bottom = 12.0
        return sb


func _style_button(b: Button, subtle: bool = false) -> void:
        var normal := StyleBoxFlat.new()
        normal.bg_color = Color(0.10, 0.10, 0.115) if subtle else Color(0, 0, 0, 0)
        normal.border_width_bottom = 2
        normal.border_color = ACCENT if subtle else Color(0, 0, 0, 0)
        normal.content_margin_left = 14.0
        normal.content_margin_right = 14.0
        normal.content_margin_top = 6.0
        normal.content_margin_bottom = 6.0
        var hover := normal.duplicate()
        hover.bg_color = Color(0.14, 0.14, 0.16)
        hover.border_color = ACCENT
        b.add_theme_stylebox_override("normal", normal)
        b.add_theme_stylebox_override("hover", hover)
        b.add_theme_stylebox_override("pressed", hover)
        b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
        b.add_theme_color_override("font_color", Color.WHITE)
        b.add_theme_color_override("font_hover_color", ACCENT)
        b.add_theme_color_override("font_pressed_color", ACCENT)
        if _heading_font != null:
                b.add_theme_font_override("font", _heading_font)
        b.add_theme_font_size_override("font_size", 14)


func _style_field_button(b: Button) -> void:
        b.custom_minimum_size = Vector2(0, 44)
        _style_button(b)


## ------------------------------------------------------------------ paginas
func _show_page(page: String) -> void:
        _current_page = page
        for c in _page_root.get_children():
                c.queue_free()
        if page == "":
                _page_panel.visible = false
                if _home_grid != null:
                        _home_grid.visible = true
                return
        _page_panel.visible = true
        # Con una pagina abierta las tarjetas de inicio se ocultan (el visor
        # 3D del operador necesita el alto completo de la ventana).
        if _home_grid != null:
                _home_grid.visible = false
        var titles := {
                "offline": "OFFLINE_TITLE", "join": "JOIN_TITLE", "create": "CREATE_TITLE",
                "locker": "LOCKER_TITLE", "settings": "SET_TITLE", "crosshair": "CROSS_TITLE",
                "operator": "OP_SELECT_TITLE",
        }
        _page_title.text = TranslationServer.translate(str(titles.get(page, "")))
        var inner: Control = null
        match page:
                "offline":
                        inner = _page_offline()
                "join":
                        inner = _page_join()
                "create":
                        inner = _page_create()
                "locker":
                        inner = _page_locker()
                "settings":
                        inner = _page_settings()
                "crosshair":
                        inner = _page_crosshair()
                "operator":
                        inner = _page_operator()
        if inner != null:
                _page_root.add_child(inner)
                if page != "operator":
                        var scroll := ScrollContainer.new()
                        scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
                        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
                        scroll.add_child(inner)
                        _page_root.add_child(scroll)


func _page_title_label(text_key: String) -> Label:
        var l := Label.new()
        l.text = TranslationServer.translate(text_key)
        l.add_theme_color_override("font_color", ACCENT)
        _font(l, 22)
        return l


func _field_row(label_key: String, control: Control) -> HBoxContainer:
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 12)
        var l := Label.new()
        l.text = TranslationServer.translate(label_key)
        l.custom_minimum_size = Vector2(190, 0)
        l.add_theme_color_override("font_color", Color.WHITE)
        l.add_theme_font_size_override("font_size", 14)
        row.add_child(l)
        control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(control)
        return row


func _map_option() -> OptionButton:
        var ob := OptionButton.new()
        for id in MapRegistry.map_ids():
                ob.add_item(MapRegistry.display_name(str(id)))
        ob.select(0)
        return ob


func _difficulty_option() -> OptionButton:
        var ob := OptionButton.new()
        for d in Utils.DIFFICULTIES:
                ob.add_item(TranslationServer.translate("DIFF_" + str(d).to_upper()))
        ob.select(1)
        return ob


## ------------------------------------------------------------- Play Offline
## Selector visible de Modo de Camara (1ra / 3ra persona). Pedido v1.7:
## aparte de Settings, se muestra en Play Offline / Create Server y en la
## pantalla DEPLOY, y dentro de la partida se alterna en caliente con V.
func _camera_option() -> OptionButton:
        var ob := OptionButton.new()
        ob.add_item(TranslationServer.translate("CAMERA_1P"))
        ob.add_item(TranslationServer.translate("CAMERA_3P"))
        ob.select(0 if SettingsManager.camera_mode != "3p" else 1)
        ob.item_selected.connect(func(idx: int) -> void:
                SettingsManager.set_camera_mode("1p" if idx == 0 else "3p")
        )
        return ob


func _page_offline() -> Control:
        var vbox := VBoxContainer.new()
        vbox.add_theme_constant_override("separation", 12)
        vbox.custom_minimum_size = Vector2(620, 0)

        var map_ob := _map_option()
        vbox.add_child(_field_row("COMMON_MAP", map_ob))
        var diff_ob := _difficulty_option()
        vbox.add_child(_field_row("COMMON_DIFFICULTY", diff_ob))
        var bots := SpinBox.new()
        bots.min_value = 0
        bots.max_value = 5
        bots.value = 3
        vbox.add_child(_field_row("COMMON_BOTS_PER_TEAM", bots))
        var cam_ob := _camera_option()
        vbox.add_child(_field_row("SET_CAMERA_MODE", cam_ob))

        var start := Button.new()
        start.text = TranslationServer.translate("OFFLINE_START")
        _style_field_button(start)
        start.pressed.connect(func() -> void:
                # Pantalla previa de seleccion de operador antes de aparecer.
                _open_operator("offline", {
                        "map": MapRegistry.map_ids()[map_ob.selected],
                        "difficulty": Utils.DIFFICULTIES[diff_ob.selected],
                        "bots": int(bots.value),
                }))
        vbox.add_child(start)
        return vbox


## ------------------------------------------------------------- Join by Code
func _page_join() -> Control:
        var vbox := VBoxContainer.new()
        vbox.add_theme_constant_override("separation", 12)
        vbox.custom_minimum_size = Vector2(620, 0)

        var code := LineEdit.new()
        code.placeholder_text = "BRK-4821"
        vbox.add_child(_field_row("JOIN_CODE_FIELD", code))

        var ip := LineEdit.new()
        ip.placeholder_text = "192.168.1.50"
        var port := SpinBox.new()
        port.min_value = 1
        port.max_value = 65535
        port.value = NetworkManager.DEFAULT_PORT
        var direct_row := HBoxContainer.new()
        direct_row.add_theme_constant_override("separation", 8)
        ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        direct_row.add_child(ip)
        direct_row.add_child(port)
        vbox.add_child(_field_row("JOIN_DIRECT", direct_row))

        var pw := LineEdit.new()
        pw.secret = true
        pw.placeholder_text = "-"
        vbox.add_child(_field_row("COMMON_PASSWORD", pw))

        var hint := Label.new()
        hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        hint.add_theme_font_size_override("font_size", 12)
        hint.add_theme_color_override("font_color", TEXT_DIM)
        hint.text = TranslationServer.translate("JOIN_HINT")
        vbox.add_child(hint)

        var char_note := Label.new()
        char_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        char_note.add_theme_font_size_override("font_size", 12)
        char_note.add_theme_color_override("font_color", TEXT_DIM)
        char_note.text = TranslationServer.translate("OP_JOIN_NOTE")
        vbox.add_child(char_note)

        var connect_btn := Button.new()
        connect_btn.text = TranslationServer.translate("COMMON_CONNECT")
        _style_field_button(connect_btn)
        connect_btn.pressed.connect(func() -> void:
                # La seleccion de operador ocurre en la pantalla previa (DEPLOY).
                _open_operator("join_code", {"code": code.text, "password": pw.text})
        )
        vbox.add_child(connect_btn)

        var direct_btn := Button.new()
        direct_btn.text = TranslationServer.translate("JOIN_DIRECT_BTN")
        _style_field_button(direct_btn)
        direct_btn.pressed.connect(func() -> void:
                _open_operator("join_direct", {
                        "ip": ip.text.strip_edges(), "port": int(port.value),
                        "password": pw.text,
                })
        )
        vbox.add_child(direct_btn)
        return vbox


## ------------------------------------------------------------- Create Server
func _page_create() -> Control:
        var vbox := VBoxContainer.new()
        vbox.add_theme_constant_override("separation", 12)
        vbox.custom_minimum_size = Vector2(620, 0)

        var name_edit := LineEdit.new()
        name_edit.text = TranslationServer.translate("CREATE_DEFAULT_NAME")
        vbox.add_child(_field_row("COMMON_NAME", name_edit))

        var map_ob := _map_option()
        vbox.add_child(_field_row("COMMON_MAP", map_ob))

        var mode_ob := OptionButton.new()
        var mode_ids: Array = []
        for m in PluginManager.get_modes():
                mode_ob.add_item(TranslationServer.translate(str(m["key"])) + ("" if bool(m["enabled"]) else "  (" + TranslationServer.translate("LOCKED") + ")"))
                mode_ob.set_item_disabled(mode_ob.item_count - 1, not bool(m["enabled"]))
                mode_ids.append(str(m["id"]))
        mode_ob.select(0)
        vbox.add_child(_field_row("COMMON_MODE", mode_ob))

        var diff_ob := _difficulty_option()
        vbox.add_child(_field_row("COMMON_DIFFICULTY", diff_ob))

        var bots := SpinBox.new()
        bots.min_value = 0
        bots.max_value = 5
        bots.value = 2
        vbox.add_child(_field_row("COMMON_BOTS_PER_TEAM", bots))

        var cam_ob2 := _camera_option()
        vbox.add_child(_field_row("SET_CAMERA_MODE", cam_ob2))

        var pw := LineEdit.new()
        pw.secret = true
        pw.placeholder_text = "-"
        vbox.add_child(_field_row("COMMON_PASSWORD", pw))

        var token := LineEdit.new()
        token.placeholder_text = "brk-admin"
        vbox.add_child(_field_row("COMMON_ADMIN_TOKEN", token))

        var port := SpinBox.new()
        port.min_value = 1
        port.max_value = 65535
        port.value = NetworkManager.DEFAULT_PORT
        vbox.add_child(_field_row("COMMON_PORT", port))

        var start := Button.new()
        start.text = TranslationServer.translate("CREATE_START")
        _style_field_button(start)
        start.pressed.connect(func() -> void:
                var sel := maxi(mode_ob.selected, 0)
                _open_operator("create", {
                        "name": name_edit.text,
                        "map": MapRegistry.map_ids()[map_ob.selected],
                        "mode": mode_ids[sel] if sel < mode_ids.size() else Utils.MODE_BOMB,
                        "difficulty": Utils.DIFFICULTIES[diff_ob.selected],
                        "bots_per_team": int(bots.value),
                        "password": pw.text,
                        "admin_token": token.text if not token.text.is_empty() else "brk-admin",
                        "port": int(port.value),
                        "offline": false,
                        "dedicated": false,
                }))
        vbox.add_child(start)
        return vbox


## ------------------------------------------------- Seleccion de operador
## Abre la pantalla previa de operador con la accion pendiente. El DEPLOY
## ejecuta la accion (offline / join / create) con el operador elegido.
func _open_operator(action: String, cfg: Dictionary) -> void:
        _pending_action = action
        _pending_cfg = cfg
        _op_selected = SettingsManager.character_id
        if not Skins.OPERATORS.has(_op_selected):
                _op_selected = "op_ct_recon"
        var op: Dictionary = Skins.OPERATORS[_op_selected]
        _op_team = int(op.get("team", Utils.TEAM_CT))
        if _op_team == 0:
                _op_team = Utils.TEAM_CT
        _show_page("operator")


func _page_operator() -> Control:
        var root := HBoxContainer.new()
        root.custom_minimum_size = Vector2(880, 470)
        root.add_theme_constant_override("separation", 20)

        # ---------- Columna izquierda: bando + lista de operadores ----------
        var left := VBoxContainer.new()
        left.custom_minimum_size = Vector2(330, 0)
        left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        left.add_theme_constant_override("separation", 10)
        root.add_child(left)

        var team_row := HBoxContainer.new()
        team_row.add_theme_constant_override("separation", 8)
        for team in [Utils.TEAM_CT, Utils.TEAM_T]:
                var tb := Button.new()
                tb.text = "CT" if team == Utils.TEAM_CT else "T"
                _style_button(tb, true)
                tb.pressed.connect(func() -> void:
                        _op_team = team
                        _fill_operator_grid()
                )
                tb.name = "OP_TEAM_%d" % team
                team_row.add_child(tb)
        left.add_child(team_row)

        var scroll := ScrollContainer.new()
        scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        _op_grid = GridContainer.new()
        _op_grid.columns = 1
        _op_grid.add_theme_constant_override("h_separation", 10)
        _op_grid.add_theme_constant_override("v_separation", 10)
        scroll.add_child(_op_grid)
        left.add_child(scroll)

        var note := Label.new()
        note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        note.add_theme_font_size_override("font_size", 12)
        note.add_theme_color_override("font_color", TEXT_DIM)
        note.text = TranslationServer.translate("OP_TEAM_NOTE")
        left.add_child(note)

        # ---------- Centro: visor 3D del operador (SubViewport propio) ----------
        var svc := SubViewportContainer.new()
        svc.stretch = true
        svc.custom_minimum_size = Vector2(360, 470)
        svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
        root.add_child(svc)
        _op_vp = SubViewport.new()
        _op_vp.own_world_3d = true
        _op_vp.handle_input_locally = false
        svc.add_child(_op_vp)
        var we := WorldEnvironment.new()
        var env := Environment.new()
        env.background_mode = Environment.BG_COLOR
        env.background_color = Color(0.10, 0.10, 0.115)
        env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
        env.ambient_light_color = Color(0.62, 0.63, 0.68)
        env.ambient_light_energy = 0.9
        env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
        we.environment = env
        _op_vp.add_child(we)
        var key := DirectionalLight3D.new()
        key.rotation_degrees = Vector3(-38, 32, 0)
        key.light_energy = 1.25
        _op_vp.add_child(key)
        var rim := DirectionalLight3D.new()
        rim.rotation_degrees = Vector3(-18, 148, 0)
        rim.light_energy = 0.5
        rim.light_color = Color(1.0, 0.8, 0.55)
        _op_vp.add_child(rim)
        _op_cam = Camera3D.new()
        _op_cam.position = Vector3(0, 1.32, 3.1)
        _op_cam.fov = 38.0
        _op_vp.size = Vector2i(360, 470)
        _op_vp.add_child(_op_cam)
        _op_cam.look_at_from_position(_op_cam.position, Vector3(0, 0.86, 0), Vector3.UP)
        _op_cam.current = true
        _op_model_root = Node3D.new()
        _op_vp.add_child(_op_model_root)

        # ---------- Derecha: info del operador + DEPLOY ----------
        var right := VBoxContainer.new()
        right.custom_minimum_size = Vector2(220, 0)
        right.add_theme_constant_override("separation", 14)
        root.add_child(right)
        _op_info_label = Label.new()
        _op_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        _op_info_label.add_theme_font_size_override("font_size", 13)
        _op_info_label.add_theme_color_override("font_color", Color.WHITE)
        right.add_child(_op_info_label)

        # Modo de camara para la partida que va a arrancar (1P / 3P).
        var cam_ob3 := _camera_option()
        right.add_child(_field_row("SET_CAMERA_MODE", cam_ob3))

        var deploy := Button.new()
        deploy.text = TranslationServer.translate("OP_DEPLOY")
        deploy.custom_minimum_size = Vector2(0, 56)
        var ds := StyleBoxFlat.new()
        ds.bg_color = ACCENT
        ds.corner_radius_top_left = 3
        ds.corner_radius_top_right = 3
        ds.corner_radius_bottom_left = 3
        ds.corner_radius_bottom_right = 3
        ds.content_margin_top = 12
        ds.content_margin_bottom = 12
        var ds_hover := ds.duplicate()
        ds_hover.bg_color = Color(1.0, 0.75, 0.2)
        deploy.add_theme_stylebox_override("normal", ds)
        deploy.add_theme_stylebox_override("hover", ds_hover)
        deploy.add_theme_stylebox_override("pressed", ds_hover)
        deploy.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
        deploy.add_theme_color_override("font_color", Color(0.05, 0.05, 0.06))
        deploy.add_theme_color_override("font_hover_color", Color(0.05, 0.05, 0.06))
        if _heading_font != null:
                deploy.add_theme_font_override("font", _heading_font)
        deploy.add_theme_font_size_override("font_size", 20)
        deploy.pressed.connect(_deploy_operator)
        right.add_child(deploy)

        var back := Button.new()
        back.text = TranslationServer.translate("COMMON_BACK")
        _style_button(back, true)
        back.pressed.connect(func() -> void: _show_page("offline"))
        right.add_child(back)

        _fill_operator_grid()
        return root


func _fill_operator_grid() -> void:
        if _op_grid == null:
                return
        for c in _op_grid.get_children():
                c.queue_free()
        var ids: Array = Skins.OPERATORS.keys().filter(func(id: String) -> bool:
                return int(Skins.OPERATORS[id].get("team", 0)) == _op_team)
        if not ids.has(_op_selected):
                _op_selected = str(ids[0])
        for op_id in ids:
                var op: Dictionary = Skins.OPERATORS[op_id]
                var card := Button.new()
                card.custom_minimum_size = Vector2(300, 58)
                var selected: bool = op_id == _op_selected
                var sb := _panel_style(CARD_BG_HOVER if selected else CARD_BG)
                sb.border_color = ACCENT if selected else BORDER
                card.add_theme_stylebox_override("panel", sb)
                var hb := HBoxContainer.new()
                hb.set_anchors_preset(Control.PRESET_FULL_RECT)
                hb.offset_left = 12
                hb.offset_right = -12
                hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
                card.add_child(hb)
                var nm := Label.new()
                nm.text = TranslationServer.translate(str(op.get("key", op_id)))
                nm.add_theme_color_override("font_color", Color.WHITE if selected else TEXT_DIM)
                nm.add_theme_font_size_override("font_size", 15)
                nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
                hb.add_child(nm)
                var tag := Label.new()
                tag.text = "CT" if _op_team == Utils.TEAM_CT else "T"
                tag.add_theme_color_override("font_color", ACCENT)
                tag.add_theme_font_size_override("font_size", 12)
                tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
                hb.add_child(tag)
                card.pressed.connect(func() -> void:
                        _op_selected = op_id
                        _fill_operator_grid()
                        _build_operator_preview()
                )
                _op_grid.add_child(card)
        _build_operator_preview()


## Construye el operador seleccionado dentro del visor 3D (modelo real GLB).
func _build_operator_preview() -> void:
        if _op_model_root == null:
                return
        for c in _op_model_root.get_children():
                c.queue_free()
        var op: Dictionary = Skins.OPERATORS.get(_op_selected, {})
        var model: Node = load("res://scripts/gameplay/character_model.gd").new()
        _op_model_root.add_child(model)
        model.build(str(_op_selected), str(op.get("skin", "default")),
                        int(op.get("team", _op_team)))
        model.rotation_degrees.y = _op_rotation
        if _op_info_label != null:
                var desc := TranslationServer.translate(str(op.get("key", _op_selected)))
                _op_info_label.text = desc + "\n\n" + TranslationServer.translate("OP_INFO_HINT")


func _deploy_operator() -> void:
        SettingsManager.character_id = _op_selected
        SettingsManager.save_settings()
        var action := _pending_action
        var cfg := _pending_cfg
        _pending_action = ""
        _pending_cfg = {}
        match action:
                "offline":
                        var err := NetworkManager.start_offline(
                                        str(cfg.get("map", "de_warehouse")),
                                        str(cfg.get("difficulty", "medium")),
                                        int(cfg.get("bots", 2)))
                        if err != "":
                                GameEvents.emit_toast(TranslationServer.translate(err), true)
                "join_code":
                        _status_label.text = TranslationServer.translate("JOIN_STATUS_CONNECTING")
                        var res: Dictionary = await NetworkManager.join_code(
                                        str(cfg.get("code", "")), str(cfg.get("password", "")))
                        if not bool(res.get("ok", false)):
                                _status_label.text = TranslationServer.translate(
                                                str(res.get("error", "JOIN_ERR_RESOLVE")))
                "join_direct":
                        var err2 := NetworkManager.join_direct(
                                        str(cfg.get("ip", "")), int(cfg.get("port", NetworkManager.DEFAULT_PORT)),
                                        str(cfg.get("password", "")))
                        if err2 != "":
                                GameEvents.emit_toast(TranslationServer.translate(err2), true)
                "create":
                        var err3 := NetworkManager.create_server(cfg)
                        if err3 != "":
                                GameEvents.emit_toast(TranslationServer.translate(err3), true)


## ------------------------------------------------------------- Locker / Store
func _page_locker() -> Control:
        var vbox := VBoxContainer.new()
        vbox.custom_minimum_size = Vector2(620, 380)
        vbox.add_theme_constant_override("separation", 10)

        _locker_coins = Label.new()
        _locker_coins.add_theme_color_override("font_color", ACCENT)
        vbox.add_child(_locker_coins)

        var tabs := TabContainer.new()
        tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
        vbox.add_child(tabs)

        var tab_keys := {"characters": "LOCKER_TAB_CHARACTERS", "weapons": "LOCKER_TAB_WEAPONS", "grenades": "LOCKER_TAB_GRENADES", "backpacks": "LOCKER_TAB_BACKPACKS", "plugins": "LOCKER_TAB_PLUGINS"}
        for cat in ["characters", "weapons", "grenades", "backpacks", "plugins"]:
                var scroll := ScrollContainer.new()
                scroll.name = "TAB_" + cat.to_upper()
                scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
                var grid := GridContainer.new()
                grid.columns = 2
                grid.add_theme_constant_override("h_separation", 12)
                grid.add_theme_constant_override("v_separation", 12)
                scroll.add_child(grid)
                tabs.add_child(scroll)
                tabs.set_tab_title(tabs.get_tab_count() - 1, TranslationServer.translate(str(tab_keys[cat])))
                _fill_locker_tab(grid, cat)
        return vbox


func _fill_locker_tab(grid: GridContainer, category: String) -> void:
        for item in StoreManager.get_catalog(category):
                var card := PanelContainer.new()
                card.custom_minimum_size = Vector2(240, 92)
                card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.06, 0.07, 0.95)))
                var row := HBoxContainer.new()
                row.add_theme_constant_override("separation", 10)
                card.add_child(row)
                var swatch := _locker_swatch(item)
                row.add_child(swatch)
                var info := VBoxContainer.new()
                info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
                row.add_child(info)
                var name_l := Label.new()
                name_l.text = TranslationServer.translate(str(item["key"]))
                name_l.add_theme_font_size_override("font_size", 14)
                name_l.add_theme_color_override("font_color", Color.WHITE)
                info.add_child(name_l)
                var price_l := Label.new()
                var owned := StoreManager.is_owned(str(item["id"]))
                price_l.add_theme_font_size_override("font_size", 12)
                price_l.text = TranslationServer.translate("LOCKER_FREE") if int(item["price"]) <= 0 else "%d CC" % int(item["price"])
                price_l.add_theme_color_override("font_color", ACCENT if int(item["price"]) > 0 else TEXT_DIM)
                info.add_child(price_l)
                var btn := Button.new()
                if bool(item.get("data", {}).get("plugin", "")) and PluginManager.is_enabled(str(item["data"]["plugin"])):
                        btn.text = TranslationServer.translate("LOCKER_LICENSED")
                        btn.disabled = true
                elif StoreManager.is_equipped(item):
                        btn.text = TranslationServer.translate("LOCKER_EQUIPPED")
                        btn.disabled = true
                elif owned:
                        btn.text = TranslationServer.translate("LOCKER_EQUIP")
                        btn.pressed.connect(func() -> void:
                                StoreManager.equip_item(str(item["id"]))
                                _show_page("locker")
                                _refresh_texts()
                        )
                else:
                        btn.text = TranslationServer.translate("LOCKER_BUY")
                        btn.pressed.connect(func() -> void:
                                StoreManager.buy(str(item["id"]))
                                _show_page("locker")
                                _refresh_texts()
                        )
                _style_button(btn, true)
                info.add_child(btn)
                grid.add_child(card)


func _locker_swatch(item: Dictionary) -> ColorRect:
        var color := Color(0.3, 0.3, 0.35)
        var d: Dictionary = item.get("data", {})
        if d.has("skin") and Skins.GRENADE_SKINS.has(str(d["skin"])):
                color = Skins.GRENADE_SKINS[str(d["skin"])]
        elif d.has("skin") and Skins.WEAPON_SKINS.has(str(d["skin"])):
                color = Skins.WEAPON_SKINS[str(d["skin"])]["base"]
        elif d.has("skin") and Skins.BACKPACKS.has(str(d["skin"])) and Skins.BACKPACKS[str(d["skin"])] != null:
                color = Skins.BACKPACKS[str(d["skin"])]
        elif d.has("character"):
                var sk := str(d["skin"])
                color = Skins.CHAR_SKINS[sk]["ct"]["body"] if Skins.CHAR_SKINS.has(sk) else color
        elif d.has("plugin"):
                color = Color(0.5, 0.35, 0.1)
        var cr := ColorRect.new()
        cr.custom_minimum_size = Vector2(46, 46)
        cr.color = color
        return cr


## ------------------------------------------------------------- Settings
func _page_settings() -> Control:
        var vbox := VBoxContainer.new()
        vbox.add_theme_constant_override("separation", 10)
        vbox.custom_minimum_size = Vector2(620, 0)

        var lang_ob := OptionButton.new()
        lang_ob.add_item(TranslationServer.translate("LANG_AUTO"))
        lang_ob.add_item("English (EN)")
        lang_ob.add_item("Espanol (ES)")
        lang_ob.add_item("Portugues (PT)")
        var lang_modes := ["auto", "en", "es", "pt"]
        lang_ob.select(lang_modes.find(SettingsManager.locale_mode) if lang_modes.has(SettingsManager.locale_mode) else 0)
        lang_ob.item_selected.connect(func(idx: int) -> void:
                SettingsManager.set_locale_mode(lang_modes[idx])
                _show_page("settings")
                _refresh_texts()
        )
        vbox.add_child(_field_row("SET_LANGUAGE", lang_ob))

        # Display Mode: Fullscreen / Windowed (1280x720), aplicado en caliente.
        var dm_ob := OptionButton.new()
        dm_ob.add_item(TranslationServer.translate("DISPLAY_FULLSCREEN"))
        dm_ob.add_item(TranslationServer.translate("DISPLAY_WINDOWED"))
        dm_ob.select(0 if SettingsManager.display_mode == "fullscreen" else 1)
        dm_ob.item_selected.connect(func(idx: int) -> void:
                SettingsManager.set_display_mode("fullscreen" if idx == 0 else "windowed")
        )
        vbox.add_child(_field_row("SET_DISPLAY_MODE", dm_ob))

        # Camara por defecto: 1P / 3P (en partida se alterna con V).
        var cam_ob := OptionButton.new()
        cam_ob.add_item(TranslationServer.translate("CAMERA_1P"))
        cam_ob.add_item(TranslationServer.translate("CAMERA_3P"))
        cam_ob.select(0 if SettingsManager.camera_mode == "1p" else 1)
        cam_ob.item_selected.connect(func(idx: int) -> void:
                SettingsManager.set_camera_mode("1p" if idx == 0 else "3p")
        )
        vbox.add_child(_field_row("SET_CAMERA_MODE", cam_ob))

        # Spray equipado (tecla T en partida).
        var spray_ob := OptionButton.new()
        var spray_ids := ["spray_logo", "spray_skull", "spray_target", "spray_tag"]
        for sid in spray_ids:
                var nm := str(sid).replace("spray_", "").capitalize()
                spray_ob.add_item(nm)
        spray_ob.select(spray_ids.find(SettingsManager.spray_id) if spray_ids.has(SettingsManager.spray_id) else 0)
        spray_ob.item_selected.connect(func(idx: int) -> void:
                SettingsManager.set_spray_id(str(spray_ids[idx]))
        )
        vbox.add_child(_field_row("SET_SPRAY", spray_ob))

        var sens := HSlider.new()
        sens.min_value = 0.1
        sens.max_value = 6.0
        sens.step = 0.05
        sens.value = SettingsManager.sensitivity
        sens.custom_minimum_size = Vector2(0, 24)
        sens.value_changed.connect(func(v: float) -> void: SettingsManager.sensitivity = v)
        sens.drag_ended.connect(func(_c: bool) -> void: SettingsManager.save_settings())
        vbox.add_child(_field_row("SET_SENSITIVITY", sens))

        var master := HSlider.new()
        master.min_value = 0.0
        master.max_value = 1.0
        master.step = 0.05
        master.value = SettingsManager.master_volume
        master.value_changed.connect(func(v: float) -> void: SettingsManager.set_master_volume(v))
        vbox.add_child(_field_row("SET_VOL_MASTER", master))

        var sfx := HSlider.new()
        sfx.min_value = 0.0
        sfx.max_value = 1.0
        sfx.step = 0.05
        sfx.value = SettingsManager.sfx_volume
        sfx.value_changed.connect(func(v: float) -> void: SettingsManager.set_sfx_volume(v))
        vbox.add_child(_field_row("SET_VOL_SFX", sfx))

        var low_g := CheckButton.new()
        low_g.button_pressed = SettingsManager.low_graphics
        low_g.toggled.connect(func(v: bool) -> void: SettingsManager.set_low_graphics(v))
        vbox.add_child(_field_row("SET_LOW_GRAPHICS", low_g))

        # Editor de mirilla (Settings > Crosshair) con vista previa en vivo.
        var cross_btn := Button.new()
        cross_btn.text = TranslationServer.translate("SET_CROSSHAIR_EDITOR")
        _style_field_button(cross_btn)
        cross_btn.pressed.connect(func() -> void: _show_page("crosshair"))
        vbox.add_child(_field_row("SET_CROSSHAIR_SECTION", cross_btn))

        var name_edit := LineEdit.new()
        name_edit.text = SettingsManager.player_name
        name_edit.max_length = 16
        vbox.add_child(_field_row("SET_PLAYER_NAME", name_edit))

        var token := LineEdit.new()
        token.secret = true
        token.text = SettingsManager.admin_token
        token.placeholder_text = "-"
        vbox.add_child(_field_row("COMMON_ADMIN_TOKEN", token))

        var sounds_hint := Label.new()
        sounds_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        sounds_hint.add_theme_font_size_override("font_size", 12)
        sounds_hint.add_theme_color_override("font_color", TEXT_DIM)
        sounds_hint.text = TranslationServer.translate("SET_SOUNDS_HINT")
        vbox.add_child(sounds_hint)

        var save := Button.new()
        save.text = TranslationServer.translate("COMMON_SAVE")
        _style_field_button(save)
        save.pressed.connect(func() -> void:
                SettingsManager.player_name = name_edit.text
                SettingsManager.admin_token = token.text
                SettingsManager.sensitivity = sens.value
                SettingsManager.save_settings()
                GameEvents.emit_toast(TranslationServer.translate("SET_SAVED"), false)
        )
        vbox.add_child(save)
        return vbox


## ------------------------------------------------------------------ editor de mirilla
## Settings > Crosshair: presets estilo CS:GO con vista previa en vivo y
## controles de color, tamano, grosor, hueco, punto, contorno y modo dinamico.
func _page_crosshair() -> Control:
        var vbox := VBoxContainer.new()
        vbox.add_theme_constant_override("separation", 10)
        vbox.custom_minimum_size = Vector2(620, 0)

        # Vista previa en vivo (fondo oscuro con la mira centrada).
        var preview_wrap := PanelContainer.new()
        var pstyle := StyleBoxFlat.new()
        pstyle.bg_color = Color(0.1, 0.1, 0.12)
        pstyle.set_corner_radius_all(6)
        pstyle.content_margin_left = 8.0
        pstyle.content_margin_right = 8.0
        pstyle.content_margin_top = 8.0
        pstyle.content_margin_bottom = 8.0
        preview_wrap.add_theme_stylebox_override("panel", pstyle)
        var preview := preload("res://scripts/ui/crosshair_preview.gd").new()
        preview.custom_minimum_size = Vector2(0, 240)
        preview_wrap.add_child(preview)
        vbox.add_child(preview_wrap)

        # Presets.
        var preset_ob := OptionButton.new()
        var presets := ["dynamic", "dot", "cross", "tshape"]
        for p in presets:
                preset_ob.add_item(TranslationServer.translate("CROSS_PRESET_" + str(p).to_upper()))
        preset_ob.select(presets.find(SettingsManager.cross_preset) if presets.has(SettingsManager.cross_preset) else 0)
        preset_ob.item_selected.connect(func(idx: int) -> void:
                SettingsManager.apply_crosshair_preset(str(presets[idx]))
                _show_page("crosshair")
        )
        vbox.add_child(_field_row("CROSS_PRESET", preset_ob))

        # Color (con swatches rapidos + picker completo).
        var color_row := HBoxContainer.new()
        color_row.add_theme_constant_override("separation", 8)
        var colors := [Color(0.32, 0.98, 0.4), Color(0.2, 0.9, 1.0), Color(1.0, 0.3, 0.25),
                        Color(1.0, 0.95, 0.3), Color(1.0, 1.0, 1.0), Color(1.0, 0.5, 0.95)]
        for ccol in colors:
                var sw := Button.new()
                sw.custom_minimum_size = Vector2(34, 30)
                var sb := StyleBoxFlat.new()
                sb.bg_color = ccol
                sb.set_corner_radius_all(4)
                sb.border_color = Color(1, 1, 1, 0.25)
                sb.set_border_width_all(1)
                sw.add_theme_stylebox_override("normal", sb)
                sw.pressed.connect(func() -> void:
                        SettingsManager.set_crosshair("color", ccol)
                )
                color_row.add_child(sw)
        var picker := ColorPickerButton.new()
        picker.color = SettingsManager.cross_color
        picker.custom_minimum_size = Vector2(56, 30)
        picker.color_changed.connect(func(cc: Color) -> void:
                SettingsManager.set_crosshair("color", cc)
        )
        color_row.add_child(picker)
        vbox.add_child(_field_row("CROSS_COLOR", color_row))

        # Tamano / grosor / hueco.
        var size_s := _cross_slider(0.0, 16.0, SettingsManager.cross_size, "size")
        vbox.add_child(_field_row("CROSS_SIZE", size_s))
        var thick_s := _cross_slider(1.0, 4.0, SettingsManager.cross_thickness, "thickness")
        vbox.add_child(_field_row("CROSS_THICKNESS", thick_s))
        var gap_s := _cross_slider(0.0, 14.0, SettingsManager.cross_gap, "gap")
        vbox.add_child(_field_row("CROSS_GAP", gap_s))

        # Punto central / contorno / dinamica.
        var dot_c := CheckButton.new()
        dot_c.button_pressed = SettingsManager.cross_dot
        dot_c.toggled.connect(func(v: bool) -> void: SettingsManager.set_crosshair("dot", v))
        vbox.add_child(_field_row("CROSS_DOT", dot_c))
        var out_c := CheckButton.new()
        out_c.button_pressed = SettingsManager.cross_outline
        out_c.toggled.connect(func(v: bool) -> void: SettingsManager.set_crosshair("outline", v))
        vbox.add_child(_field_row("CROSS_OUTLINE", out_c))
        var dyn_c := CheckButton.new()
        dyn_c.button_pressed = SettingsManager.cross_dynamic
        dyn_c.toggled.connect(func(v: bool) -> void: SettingsManager.set_crosshair("dynamic", v))
        vbox.add_child(_field_row("CROSS_DYNAMIC", dyn_c))

        # Volver a Settings.
        var back := Button.new()
        back.text = TranslationServer.translate("COMMON_BACK")
        _style_field_button(back)
        back.pressed.connect(func() -> void: _show_page("settings"))
        vbox.add_child(back)
        return vbox


func _cross_slider(min_v: float, max_v: float, value: float, prop: String) -> HSlider:
        var s := HSlider.new()
        s.min_value = min_v
        s.max_value = max_v
        s.step = 0.5
        s.value = value
        s.custom_minimum_size = Vector2(0, 24)
        s.value_changed.connect(func(v: float) -> void:
                SettingsManager.set_crosshair(prop, v)
        )
        return s


## ------------------------------------------------------------------ textos
func _refresh_texts() -> void:
        for b in _nav_buttons.keys():
                b.text = TranslationServer.translate(str(_nav_buttons[b]))
        for card in _nav_cards.keys():
                var parts: Array = _nav_cards[card]
                for child in card.get_children():
                        pass  # los labels se refrescan abajo via hijos guardados
                if card.get_child_count() > 0:
                        var box: Control = card.get_child(0)
                        if box.get_child_count() >= 2:
                                var title: Label = box.get_child(1)
                                title.text = TranslationServer.translate(str(parts[0]))
                                var desc: Label = box.get_child(2)
                                desc.text = TranslationServer.translate(str(parts[1]))
        if _lang_button != null:
                _lang_button.text = TranslationServer.translate("LANG_AUTO") + " / " + SettingsManager.current_language().to_upper()
        if _display_button != null:
                _display_button.text = "FS" if SettingsManager.display_mode == "fullscreen" else "WIN"
        if _page_title != null and _current_page != "":
                var titles := {"offline": "OFFLINE_TITLE", "join": "JOIN_TITLE", "create": "CREATE_TITLE", "locker": "LOCKER_TITLE", "settings": "SET_TITLE"}
                if titles.has(_current_page):
                        _page_title.text = TranslationServer.translate(str(titles[_current_page]))
                _show_page(_current_page)
        if _locker_coins != null and _current_page == "locker":
                _locker_coins.text = TranslationServer.translate("LOCKER_COINS") + ": %d" % StoreManager.coins


func _add_nav_button(parent: Node, key: String, action: Callable) -> void:
        var b := Button.new()
        b.custom_minimum_size = Vector2(0, 38)
        b.pressed.connect(action)
        _style_button(b)
        parent.add_child(b)
        _nav_buttons[b] = key


func _on_settings_changed() -> void:
        _refresh_texts()


func _on_connection_state(state: String) -> void:
        var keys := {
                "idle": "JOIN_STATUS_IDLE",
                "resolving": "JOIN_STATUS_RESOLVING",
                "connecting": "JOIN_STATUS_CONNECTING",
                "registering": "JOIN_STATUS_CONNECTING",
                "connected": "MSG_CONNECTED",
                "hosting": "CREATE_HOSTING",
                "failed": "JOIN_ERR_CONNECT",
        }
        if keys.has(state):
                _status_label.text = TranslationServer.translate(str(keys[state]))
                if state == "connected" or state == "hosting":
                        _status_label.add_theme_color_override("font_color", Color(0.4, 0.9, 0.5))


func _process(delta: float) -> void:
        # Órbita lenta del diorama de fondo.
        if _orbit_cam != null:
                _orbit += delta * 0.045
                var r := 19.0
                _orbit_cam.position = Vector3(sin(_orbit) * r, 8.5, cos(_orbit) * r)
                _orbit_cam.look_at(Vector3(0, 1.6, 0))
        # Visor 3D del operador: rotacion continua mientras la pagina esta abierta.
        if _current_page == "operator" and _op_model_root != null and _op_vp != null:
                _op_rotation += delta * 0.7
                _op_model_root.rotation.y = _op_rotation
                if _op_vp.get_visible_rect().size != Vector2(360, 470):
                        _op_vp.size = Vector2i(360, 470)
