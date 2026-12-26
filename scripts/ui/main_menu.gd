## Menu principal: Play Offline (vs bots), Join by Server Code, Create Server,
## Locker/Store (preview), Settings y Quit. La UI se construye por codigo para
## poder refrescar textos al cambiar de idioma (tr via TranslationServer).
extends Control

const PANEL_BG := Color(0.11, 0.13, 0.16, 0.97)
const ACCENT := Color(1.0, 0.72, 0.2)

var _buttons := {}          # boton -> clave de traduccion
var _page_root: PanelContainer = null
var _current_page := ""
var _status_label: Label = null
var _title_label: Label = null
var _subtitle_label: Label = null
var _locker_coins: Label = null
var _page_builder := {}


func _ready() -> void:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        _build_layout()
        _show_page("")
        _refresh_texts()
        GameEvents.connection_state_changed.connect(_on_connection_state)
        SettingsManager.settings_changed.connect(_on_settings_changed)
        StoreManager.catalog_changed.connect(_refresh_texts)
        PluginManager.features_changed.connect(_refresh_texts)


func _build_layout() -> void:
        # Fondo con degradado.
        var bg := TextureRect.new()
        var grad := Gradient.new()
        grad.colors = PackedColorArray([Color(0.05, 0.06, 0.09), Color(0.12, 0.09, 0.06)])
        var gt := GradientTexture2D.new()
        gt.gradient = grad
        gt.fill_from = Vector2(0, 0)
        gt.fill_to = Vector2(0, 1)
        bg.texture = gt
        bg.set_anchors_preset(Control.PRESET_FULL_RECT)
        bg.stretch_mode = TextureRect.STRETCH_SCALE
        add_child(bg)

        var center := CenterContainer.new()
        center.set_anchors_preset(Control.PRESET_FULL_RECT)
        add_child(center)

        var panel := PanelContainer.new()
        panel.custom_minimum_size = Vector2(900, 560)
        panel.add_theme_stylebox_override("panel", _panel_style())
        center.add_child(panel)

        var margin := MarginContainer.new()
        margin.add_theme_constant_override("margin_left", 28)
        margin.add_theme_constant_override("margin_right", 28)
        margin.add_theme_constant_override("margin_top", 22)
        margin.add_theme_constant_override("margin_bottom", 22)
        panel.add_child(margin)

        var vbox := VBoxContainer.new()
        vbox.add_theme_constant_override("separation", 10)
        margin.add_child(vbox)

        _title_label = Label.new()
        _title_label.text = "BROKE STRIKE"
        _title_label.add_theme_font_size_override("font_size", 52)
        _title_label.add_theme_color_override("font_color", ACCENT)
        _title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        vbox.add_child(_title_label)

        _subtitle_label = Label.new()
        _subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        vbox.add_child(_subtitle_label)

        var columns := HBoxContainer.new()
        columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
        columns.add_theme_constant_override("separation", 20)
        vbox.add_child(columns)

        var menu := VBoxContainer.new()
        menu.custom_minimum_size = Vector2(280, 0)
        menu.size_flags_vertical = Control.SIZE_EXPAND_FILL
        menu.add_theme_constant_override("separation", 8)
        columns.add_child(menu)

        _add_menu_button(menu, "MENU_PLAY_OFFLINE", func() -> void: _show_page("offline"))
        _add_menu_button(menu, "MENU_JOIN_CODE", func() -> void: _show_page("join"))
        _add_menu_button(menu, "MENU_CREATE_SERVER", func() -> void: _show_page("create"))
        _add_menu_button(menu, "MENU_LOCKER", func() -> void: _show_page("locker"))
        _add_menu_button(menu, "MENU_SETTINGS", func() -> void: _show_page("settings"))
        _add_menu_button(menu, "MENU_QUIT", func() -> void: get_tree().quit())

        _page_root = PanelContainer.new()
        _page_root.custom_minimum_size = Vector2(560, 0)
        _page_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
        _page_root.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.09, 0.12, 0.9)))
        columns.add_child(_page_root)

        _status_label = Label.new()
        _status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        vbox.add_child(_status_label)

        var version := Label.new()
        version.text = "v1.0.0 - Godot 4.8 - GL Compatibility"
        version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        version.add_theme_color_override("font_color", Color(0.55, 0.58, 0.62))
        version.add_theme_font_size_override("font_size", 12)
        vbox.add_child(version)


func _add_menu_button(parent: Node, key: String, action: Callable) -> void:
        var b := Button.new()
        b.custom_minimum_size = Vector2(280, 42)
        b.pressed.connect(action)
        parent.add_child(b)
        _buttons[b] = key


func _panel_style(bg: Color = PANEL_BG) -> StyleBoxFlat:
        var sb := StyleBoxFlat.new()
        sb.bg_color = bg
        sb.corner_radius_top_left = 10
        sb.corner_radius_top_right = 10
        sb.corner_radius_bottom_left = 10
        sb.corner_radius_bottom_right = 10
        sb.border_width_left = 2
        sb.border_width_right = 2
        sb.border_width_top = 2
        sb.border_width_bottom = 2
        sb.border_color = Color(0.25, 0.28, 0.34)
        sb.content_margin_left = 18.0
        sb.content_margin_right = 18.0
        sb.content_margin_top = 14.0
        sb.content_margin_bottom = 14.0
        return sb


## ------------------------------------------------------------------ paginas
func _show_page(page: String) -> void:
        _current_page = page
        for c in _page_root.get_children():
                c.queue_free()
        if page == "":
                return
        var scroll := ScrollContainer.new()
        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        _page_root.add_child(scroll)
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
        if inner != null:
                scroll.add_child(inner)


func _page_title(text_key: String) -> Label:
        var l := Label.new()
        l.text = TranslationServer.translate(text_key)
        l.add_theme_font_size_override("font_size", 24)
        l.add_theme_color_override("font_color", ACCENT)
        return l


func _field_row(label_key: String, control: Control) -> HBoxContainer:
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 12)
        var l := Label.new()
        l.text = TranslationServer.translate(label_key)
        l.custom_minimum_size = Vector2(190, 0)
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
func _page_offline() -> Control:
        var vbox := VBoxContainer.new()
        vbox.add_theme_constant_override("separation", 12)
        vbox.custom_minimum_size = Vector2(520, 0)
        vbox.add_child(_page_title("OFFLINE_TITLE"))

        var map_ob := _map_option()
        vbox.add_child(_field_row("COMMON_MAP", map_ob))
        var diff_ob := _difficulty_option()
        vbox.add_child(_field_row("COMMON_DIFFICULTY", diff_ob))
        var bots := SpinBox.new()
        bots.min_value = 0
        bots.max_value = 5
        bots.value = 3
        vbox.add_child(_field_row("COMMON_BOTS_PER_TEAM", bots))

        var start := Button.new()
        start.custom_minimum_size = Vector2(0, 44)
        start.text = TranslationServer.translate("OFFLINE_START")
        start.pressed.connect(func() -> void:
                var err := NetworkManager.start_offline(MapRegistry.map_ids()[map_ob.selected], Utils.DIFFICULTIES[diff_ob.selected], int(bots.value))
                if err != "":
                        GameEvents.emit_toast(TranslationServer.translate(err), true)
        )
        vbox.add_child(start)
        return vbox


## ------------------------------------------------------------- Join by Code
func _page_join() -> Control:
        var vbox := VBoxContainer.new()
        vbox.add_theme_constant_override("separation", 12)
        vbox.custom_minimum_size = Vector2(520, 0)
        vbox.add_child(_page_title("JOIN_TITLE"))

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

        var char_ob := OptionButton.new()
        char_ob.add_item(TranslationServer.translate("CHAR_MALE"))
        char_ob.add_item(TranslationServer.translate("CHAR_FEMALE"))
        char_ob.select(0 if SettingsManager.character_id == "male" else 1)
        char_ob.item_selected.connect(func(idx: int) -> void:
                SettingsManager.character_id = "male" if idx == 0 else "female"
                SettingsManager.save_settings()
        )
        vbox.add_child(_field_row("LOCKER_TAB_CHARACTERS", char_ob))

        var hint := Label.new()
        hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        hint.add_theme_font_size_override("font_size", 12)
        hint.add_theme_color_override("font_color", Color(0.6, 0.64, 0.7))
        hint.text = TranslationServer.translate("JOIN_HINT")
        vbox.add_child(hint)

        var connect_btn := Button.new()
        connect_btn.custom_minimum_size = Vector2(0, 44)
        connect_btn.text = TranslationServer.translate("COMMON_CONNECT")
        connect_btn.pressed.connect(func() -> void:
                connect_btn.disabled = true
                _status_label.text = TranslationServer.translate("JOIN_STATUS_CONNECTING")
                SettingsManager.character_id = "male" if char_ob.selected == 0 else "female"
                SettingsManager.save_settings()
                var res := await NetworkManager.join_code(code.text, pw.text)
                connect_btn.disabled = false
                if not bool(res.get("ok", false)):
                        var err_key := str(res.get("error", "JOIN_ERR_RESOLVE"))
                        _status_label.text = TranslationServer.translate(err_key)
        )
        vbox.add_child(connect_btn)

        var direct_btn := Button.new()
        direct_btn.text = TranslationServer.translate("JOIN_DIRECT_BTN")
        direct_btn.pressed.connect(func() -> void:
                var err := NetworkManager.join_direct(ip.text.strip_edges(), int(port.value), pw.text)
                if err != "":
                        GameEvents.emit_toast(TranslationServer.translate(err), true)
        )
        vbox.add_child(direct_btn)
        return vbox


## ------------------------------------------------------------- Create Server
func _page_create() -> Control:
        var vbox := VBoxContainer.new()
        vbox.add_theme_constant_override("separation", 12)
        vbox.custom_minimum_size = Vector2(520, 0)
        vbox.add_child(_page_title("CREATE_TITLE"))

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
        start.custom_minimum_size = Vector2(0, 44)
        start.text = TranslationServer.translate("CREATE_START")
        start.pressed.connect(func() -> void:
                var sel := maxi(mode_ob.selected, 0)
                var cfg := {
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
                }
                var err := NetworkManager.create_server(cfg)
                if err != "":
                        GameEvents.emit_toast(TranslationServer.translate(err), true)
        )
        vbox.add_child(start)
        return vbox


## ------------------------------------------------------------- Locker / Store
func _page_locker() -> Control:
        var vbox := VBoxContainer.new()
        vbox.custom_minimum_size = Vector2(520, 400)
        vbox.add_theme_constant_override("separation", 10)
        vbox.add_child(_page_title("LOCKER_TITLE"))

        _locker_coins = Label.new()
        vbox.add_child(_locker_coins)

        var tabs := TabContainer.new()
        tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
        vbox.add_child(tabs)

        var tab_keys := {"characters": "LOCKER_TAB_CHARACTERS", "weapons": "LOCKER_TAB_WEAPONS", "backpacks": "LOCKER_TAB_BACKPACKS", "plugins": "LOCKER_TAB_PLUGINS"}
        for cat in ["characters", "weapons", "backpacks", "plugins"]:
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
                card.add_theme_stylebox_override("panel", _panel_style(Color(0.09, 0.1, 0.13, 0.95)))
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
                info.add_child(name_l)
                var price_l := Label.new()
                var owned := StoreManager.is_owned(str(item["id"]))
                price_l.add_theme_font_size_override("font_size", 12)
                price_l.text = TranslationServer.translate("LOCKER_FREE") if int(item["price"]) <= 0 else "%d CC" % int(item["price"])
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
                info.add_child(btn)
                grid.add_child(card)


func _locker_swatch(item: Dictionary) -> ColorRect:
        var color := Color(0.3, 0.3, 0.35)
        var d: Dictionary = item.get("data", {})
        if d.has("skin") and Skins.WEAPON_SKINS.has(str(d["skin"])):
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
        vbox.custom_minimum_size = Vector2(520, 0)
        vbox.add_child(_page_title("SET_TITLE"))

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

        var fs := CheckButton.new()
        fs.button_pressed = SettingsManager.fullscreen
        fs.toggled.connect(func(v: bool) -> void: SettingsManager.set_fullscreen(v))
        vbox.add_child(_field_row("SET_FULLSCREEN", fs))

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
        sounds_hint.add_theme_color_override("font_color", Color(0.6, 0.64, 0.7))
        sounds_hint.text = TranslationServer.translate("SET_SOUNDS_HINT")
        vbox.add_child(sounds_hint)

        var save := Button.new()
        save.text = TranslationServer.translate("COMMON_SAVE")
        save.pressed.connect(func() -> void:
                SettingsManager.player_name = name_edit.text
                SettingsManager.admin_token = token.text
                SettingsManager.sensitivity = sens.value
                SettingsManager.save_settings()
                GameEvents.emit_toast(TranslationServer.translate("SET_SAVED"), false)
        )
        vbox.add_child(save)
        return vbox


## ------------------------------------------------------------------ textos
func _refresh_texts() -> void:
        for b in _buttons.keys():
                b.text = TranslationServer.translate(str(_buttons[b]))
        _title_label.text = "BROKE STRIKE"
        _subtitle_label.text = TranslationServer.translate("MENU_TAGLINE")
        if _locker_coins != null and _current_page == "locker":
                _locker_coins.text = TranslationServer.translate("LOCKER_COINS") + ": %d" % StoreManager.coins
        if _current_page != "":
                _show_page(_current_page)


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
