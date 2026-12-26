## Panel de administracion (solo host o peers con admin_token valido).
## Accesible con F6 o desde el menu de pausa. Comandos: kick, ban, slay,
## votemap y control de bots (agregar/quitar/dificultad).
## Las acciones se envian al servidor via AdminManager.send_admin_command();
## el servidor valida el rol antes de ejecutar nada.
extends Control

var _list: ItemList = null
var _ids: Array = []
var _diff_ob: OptionButton = null


func _ready() -> void:
        _build()
        visible = false
        set_anchors_preset(Control.PRESET_FULL_RECT)
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        GameEvents.player_list_changed.connect(refresh)


func _build() -> void:
        var panel := PanelContainer.new()
        panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
        panel.position = Vector2(-360, -240)
        add_child(panel)

        var vbox := VBoxContainer.new()
        vbox.custom_minimum_size = Vector2(340, 0)
        vbox.add_theme_constant_override("separation", 8)
        panel.add_child(vbox)

        var title := Label.new()
        title.text = TranslationServer.translate("ADMIN_TITLE")
        title.add_theme_font_size_override("font_size", 20)
        title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.2))
        vbox.add_child(title)

        _list = ItemList.new()
        _list.custom_minimum_size = Vector2(340, 200)
        vbox.add_child(_list)

        var actions := HBoxContainer.new()
        actions.add_theme_constant_override("separation", 8)
        vbox.add_child(actions)

        for cmd in [["ADMIN_KICK", "kick"], ["ADMIN_BAN", "ban"], ["ADMIN_SLAY", "slay"]]:
                var b := Button.new()
                b.text = TranslationServer.translate(str(cmd[0]))
                var c := str(cmd[1])
                b.pressed.connect(func() -> void: _send_target(c))
                actions.add_child(b)

        var vote := Button.new()
        vote.text = TranslationServer.translate("ADMIN_VOTEMAP")
        vote.pressed.connect(func() -> void:
                AdminManager.send_admin_command("votemap")
        )
        vbox.add_child(vote)

        var bots_title := Label.new()
        bots_title.text = TranslationServer.translate("ADMIN_BOTS")
        vbox.add_child(bots_title)

        var bots := HBoxContainer.new()
        bots.add_theme_constant_override("separation", 8)
        vbox.add_child(bots)
        var add_b := Button.new()
        add_b.text = "+ " + TranslationServer.translate("ADMIN_ADD_BOT")
        add_b.pressed.connect(func() -> void:
                AdminManager.send_admin_command("add_bot", {"difficulty": Utils.DIFFICULTIES[_diff_ob.selected]})
        )
        bots.add_child(add_b)
        var rem_b := Button.new()
        rem_b.text = "- " + TranslationServer.translate("ADMIN_REMOVE_BOT")
        rem_b.pressed.connect(func() -> void:
                AdminManager.send_admin_command("remove_bot")
        )
        bots.add_child(rem_b)

        _diff_ob = OptionButton.new()
        for d in Utils.DIFFICULTIES:
                _diff_ob.add_item(TranslationServer.translate("DIFF_" + str(d).to_upper()))
        _diff_ob.select(1)
        bots.add_child(_diff_ob)

        var hint := Label.new()
        hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        hint.add_theme_font_size_override("font_size", 11)
        hint.add_theme_color_override("font_color", Color(0.6, 0.64, 0.7))
        hint.text = TranslationServer.translate("ADMIN_HINT")
        vbox.add_child(hint)


func refresh() -> void:
        _list.clear()
        _ids.clear()
        var sorted: Array = NetworkManager.players.keys()
        sorted.sort()
        for pid in sorted:
                var p: Dictionary = NetworkManager.players[pid]
                var tags := ""
                if int(pid) == 1:
                        tags += " [HOST]"
                if bool(p.get("is_bot", false)):
                        tags += " [BOT]"
                if bool(p.get("admin", false)):
                        tags += " [ADMIN]"
                _ids.append(int(pid))
                _list.add_item("#%d  %s%s" % [pid, str(p.get("name", "?")), tags], null, true)


func _send_target(cmd: String) -> void:
        var sel := _list.get_selected_items()
        if sel.is_empty():
                GameEvents.emit_toast(TranslationServer.translate("ADMIN_SELECT_PLAYER"), true)
                return
        var target: int = _ids[sel[0]]
        if target == 1:
                GameEvents.emit_toast(TranslationServer.translate("ADMIN_NO_SELF"), true)
                return
        AdminManager.send_admin_command(cmd, {"target": target})
