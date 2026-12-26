## HUD (CanvasLayer): salud/armor, ammo, arma, granadas, C4, timer de ronda,
## score, killfeed, toasts, crosshair, hitmarker, flash overlay, vignette de
## dano, barra de plantar/desactivar, scoreboard (Tab), menu de pausa (Esc),
## panel admin (F6) y votemap. Todo se construye por codigo y reacciona a
## GameEvents (totalmente desacoplado de la logica).
extends CanvasLayer

const ACCENT := Color(1.0, 0.72, 0.2)

var _health_bar: ProgressBar = null
var _health_label: Label = null
var _armor_label: Label = null
var _ammo_label: Label = null
var _weapon_label: Label = null
var _grenade_label: Label = null
var _c4_label: Label = null
var _timer_label: Label = null
var _score_label: Label = null
var _phase_label: Label = null
var _bomb_label: Label = null
var _killfeed: VBoxContainer = null
var _toast_label: Label = null
var _flash_rect: ColorRect = null
var _damage_rect: ColorRect = null
var _progress: ProgressBar = null
var _progress_label: Label = null
var _death_label: Label = null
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
var _damage_strength := 0.0
var _hit_time := 0.0
var _hit_marker: Control = null


func _ready() -> void:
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
	GameEvents.scores_changed.connect(func() -> void:
		if _scoreboard != null and _scoreboard.visible:
			_build_scoreboard_rows())


func _process(delta: float) -> void:
	# Timer local (suaviza el broadcast de 1 Hz).
	if _phase == 1 or _phase == 2:
		_phase_time = maxf(0.0, _phase_time - delta)
	_timer_label.text = Utils.fmt_time(_phase_time)
	if _phase == 2:
		_timer_label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.2))
	else:
		_timer_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	_phase_label.text = TranslationServer.translate("HUD_FREEZE") if _phase == 0 else ""
	_score_label.text = "CT %d - %d T" % [_score_ct, _score_t]
	_bomb_label.visible = _bomb_state == Utils.BOMB_PLANTED or _bomb_state == Utils.BOMB_DEFUSING
	if _bomb_label.visible:
		_bomb_label.text = TranslationServer.translate("HUD_BOMB_PLANTED") + " [" + _bomb_site + "]"
		_bomb_label.modulate.a = 0.6 + 0.4 * absf(sin(Time.get_ticks_msec() * 0.006))

	# Flash overlay fade.
	if _flash_left > 0.0:
		_flash_left -= delta
		_flash_rect.color.a = clampf(_flash_strength * (_flash_left / maxf(_flash_strength * 2.5, 0.2)), 0.0, 1.0)
		if _flash_left <= 0.0:
			_flash_rect.color.a = 0.0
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
func _build_hud() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Crosshair.
	var cross := Control.new()
	cross.set_anchors_preset(Control.PRESET_FULL_RECT)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cross)
	_add_cross_line(cross, Vector2(2, 9), Vector2(0, -14))
	_add_cross_line(cross, Vector2(2, 9), Vector2(0, 14))
	_add_cross_line(cross, Vector2(9, 2), Vector2(-14, 0))
	_add_cross_line(cross, Vector2(9, 2), Vector2(14, 0))
	_add_cross_line(cross, Vector2(2, 2), Vector2(0, 0))
	_hit_marker = Control.new()
	_hit_marker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hit_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hit_marker.visible = false
	cross.add_child(_hit_marker)
	_add_cross_line(_hit_marker, Vector2(14, 2), Vector2(0, 0))
	_add_cross_line(_hit_marker, Vector2(2, 14), Vector2(0, 0))

	# Overlay flash + vignette.
	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(1, 1, 1, 0)
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash_rect)
	_damage_rect = ColorRect.new()
	_damage_rect.color = Color(0.8, 0.1, 0.05, 0)
	_damage_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_damage_rect)

	# Vida / armor (abajo izquierda).
	var hp_box := VBoxContainer.new()
	hp_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hp_box.position = Vector2(24, -96)
	hp_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(hp_box)
	_health_bar = ProgressBar.new()
	_health_bar.custom_minimum_size = Vector2(220, 16)
	_health_bar.max_value = 100.0
	_health_bar.value = 100.0
	_health_bar.show_percentage = false
	_health_bar.modulate = Color(0.4, 1.0, 0.45)
	hp_box.add_child(_health_bar)
	_health_label = Label.new()
	hp_box.add_child(_health_label)
	_armor_label = Label.new()
	hp_box.add_child(_armor_label)

	# Munición / arma (abajo derecha).
	var ammo_box := VBoxContainer.new()
	ammo_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ammo_box.position = Vector2(-240, -96)
	ammo_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ammo_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(ammo_box)
	_weapon_label = Label.new()
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ammo_box.add_child(_weapon_label)
	_ammo_label = Label.new()
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ammo_label.add_theme_font_size_override("font_size", 30)
	ammo_box.add_child(_ammo_label)
	_grenade_label = Label.new()
	_grenade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_grenade_label.add_theme_font_size_override("font_size", 13)
	_grenade_label.add_theme_color_override("font_color", Color(0.8, 0.85, 0.9))
	ammo_box.add_child(_grenade_label)

	# Timer / score / fase (arriba centro).
	var top_box := VBoxContainer.new()
	top_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_box.position = Vector2(-60, 10)
	root.add_child(top_box)
	_timer_label = Label.new()
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.add_theme_font_size_override("font_size", 26)
	top_box.add_child(_timer_label)
	_score_label = Label.new()
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_box.add_child(_score_label)
	_phase_label = Label.new()
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_label.add_theme_color_override("font_color", ACCENT)
	top_box.add_child(_phase_label)
	_bomb_label = Label.new()
	_bomb_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bomb_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.25))
	top_box.add_child(_bomb_label)

	# C4 propio (arriba derecha).
	_c4_label = Label.new()
	_c4_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_c4_label.position = Vector2(260, 12)
	_c4_label.add_theme_color_override("font_color", ACCENT)
	_c4_label.visible = false
	root.add_child(_c4_label)

	# Killfeed (arriba izquierda).
	_killfeed = VBoxContainer.new()
	_killfeed.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_killfeed.position = Vector2(-260, 10)
	root.add_child(_killfeed)

	# Toasts (abajo centro).
	_toast_label = Label.new()
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_label.position = Vector2(-260, -140)
	_toast_label.custom_minimum_size = Vector2(520, 0)
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_toast_label)

	# Barra de plantar/desactivar (centro).
	var prog_box := VBoxContainer.new()
	prog_box.set_anchors_preset(Control.PRESET_CENTER)
	prog_box.position = Vector2(-110, 60)
	root.add_child(prog_box)
	_progress_label = Label.new()
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prog_box.add_child(_progress_label)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size = Vector2(220, 14)
	_progress.max_value = 1.0
	_progress.show_percentage = false
	_progress.visible = false
	prog_box.add_child(_progress)

	# Muerte (centro).
	_death_label = Label.new()
	_death_label.set_anchors_preset(Control.PRESET_CENTER)
	_death_label.position = Vector2(-150, -80)
	_death_label.custom_minimum_size = Vector2(300, 0)
	_death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_label.add_theme_font_size_override("font_size", 36)
	_death_label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.25))
	_death_label.visible = false
	root.add_child(_death_label)

	# Scoreboard.
	_scoreboard = PanelContainer.new()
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
	_spectate_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_spectate_panel.position = Vector2(-190, -190)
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
	_spectate_hint.add_theme_color_override("font_color", Color(0.65, 0.68, 0.74))
	sp_box.add_child(_spectate_hint)

	# Hint de loot (bajo el crosshair).
	_loot_hint_label = Label.new()
	_loot_hint_label.set_anchors_preset(Control.PRESET_CENTER)
	_loot_hint_label.position = Vector2(-160, 110)
	_loot_hint_label.custom_minimum_size = Vector2(320, 0)
	_loot_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loot_hint_label.add_theme_font_size_override("font_size", 14)
	_loot_hint_label.add_theme_color_override("font_color", ACCENT)
	_loot_hint_label.visible = false
	root.add_child(_loot_hint_label)

	# Pausa.
	_pause_panel = PanelContainer.new()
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


func _add_cross_line(parent: Control, size: Vector2, offset: Vector2) -> void:
	var r := ColorRect.new()
	r.color = Color(1, 1, 1, 0.85)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	r.set_anchors_preset(Control.PRESET_CENTER)
	r.offset_left = offset.x - size.x * 0.5
	r.offset_top = offset.y - size.y * 0.5
	r.offset_right = r.offset_left + size.x
	r.offset_bottom = r.offset_top + size.y


## ------------------------------------------------------------------ eventos
func _on_health(hp: float, armor: float) -> void:
	_health_bar.value = hp
	_health_label.text = TranslationServer.translate("HUD_HEALTH") + ": %d" % int(hp)
	_armor_label.text = TranslationServer.translate("HUD_ARMOR") + ": %d" % int(armor)
	_death_label.visible = hp <= 0.0
	if hp <= 0.0:
		_death_label.text = TranslationServer.translate("HUD_YOU_DIED") + "\n" + TranslationServer.translate("HUD_WAIT_ROUND")


func _on_weapon(weapon_id: String, mag: int, reserve: int) -> void:
	_weapon_label.text = WeaponDB.display_name(weapon_id)
	_ammo_label.text = "%d / %d" % [mag, reserve]


func _on_grenades(grenades: Dictionary) -> void:
	_grenade_label.text = "%s:%d  %s:%d  %s:%d" % [
		TranslationServer.translate("WPN_HE"), int(grenades.get(Utils.GRENADE_HE, 0)),
		TranslationServer.translate("WPN_FLASH"), int(grenades.get(Utils.GRENADE_FLASH, 0)),
		TranslationServer.translate("WPN_SMOKE"), int(grenades.get(Utils.GRENADE_SMOKE, 0)),
	]


func _on_c4(has_c4: bool) -> void:
	_c4_label.visible = has_c4
	_c4_label.text = TranslationServer.translate("HUD_BOMB_CARRIED")


func _on_kill(killer: String, victim: String, weapon: String, headshot: bool) -> void:
	var row := Label.new()
	var icon := " [HEAD] " if headshot else " "
	row.text = killer + icon + "[" + weapon + "] " + victim
	row.add_theme_font_size_override("font_size", 13)
	row.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3) if headshot else Color(0.9, 0.9, 0.9))
	_killfeed.add_child(row)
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
	_flash_strength = clampf(intensity, 0.05, 1.0)
	_flash_left = 2.5 * _flash_strength
	_flash_rect.color.a = _flash_strength


func _on_damage(amount: float, _dir: Vector3) -> void:
	_damage_strength = clampf(0.4 + amount * 0.01, 0.3, 1.0)
	_damage_rect.color.a = _damage_strength * 0.45


func _on_hitmarker(_headshot: bool) -> void:
	_hit_time = 0.15
	_hit_marker.visible = true


func _on_use_progress(kind: String, pct: float) -> void:
	if pct < 0.0:
		_progress.visible = false
		return
	_progress.visible = true
	_progress.value = pct
	_progress_label.text = TranslationServer.translate("HUD_PLANTING" if kind == "plant" else "HUD_DEFUSING")


func _on_toast(msg: String, is_error: bool) -> void:
	_toast_queue.append([msg, is_error])
	if _toast_time <= 0.0:
		_next_toast()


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
				Color(0.5, 0.7, 1.0) if int(p.get("team", 0)) == Utils.TEAM_CT else Color(1.0, 0.7, 0.4))
		_scoreboard_rows.add_child(row)
