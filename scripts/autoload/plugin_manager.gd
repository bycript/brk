## Gestor de plugins/modos de servidor (autoload). En lugar de cargar scripts
## externos inseguros, los modos son modulos internos activados por
## configuracion / licencia (mock). En el futuro el backend de la store
## reemplazara set_mock_license() por licencias reales compradas.
##
## Features:
##  - deathmatch        (gratis)
##  - mix               (competitivo 5v5, requiere licencia)
##  - capture_the_flag  (bandera, requiere licencia)
##  - extra_slots       (mas slots en el servidor, requiere licencia)
extends Node

signal features_changed

const FEATURES := {
	"deathmatch": {"free": true, "key": "MODE_DEATHMATCH"},
	"mix": {"free": false, "key": "MODE_MIX"},
	"capture_the_flag": {"free": false, "key": "MODE_CTF"},
	"extra_slots": {"free": false, "key": "PLUGIN_EXTRA_SLOTS"},
}

const PLUGINS_PATH := "user://plugins.cfg"

var licenses := {
	"deathmatch": true,
	"mix": false,
	"capture_the_flag": false,
	"extra_slots": false,
}


func _ready() -> void:
	_load_licenses()


func is_enabled(feature: String) -> bool:
	return bool(licenses.get(feature, false))


## Toggle mock para pruebas (Locker > Plugins). En produccion esto vendria
## de una licencia comprada en la store del juego.
func set_mock_license(feature: String, enabled: bool) -> void:
	if not FEATURES.has(feature):
		return
	licenses[feature] = enabled
	_save_licenses()
	features_changed.emit()


## Slots del servidor segun el plugin extra_slots.
func max_slots() -> int:
	return 32 if is_enabled("extra_slots") else 16


## Lista de modos de juego con su disponibilidad, para menus.
func get_modes() -> Array:
	var out: Array = []
	out.append({"id": Utils.MODE_BOMB, "key": "MODE_BOMB", "enabled": true})
	for f in FEATURES.keys():
		if f == "extra_slots":
			continue
		out.append({
			"id": f,
			"key": str(FEATURES[f]["key"]),
			"enabled": is_enabled(f),
		})
	return out


func _save_licenses() -> void:
	var cfg := ConfigFile.new()
	for f in licenses.keys():
		cfg.set_value("licenses", str(f), licenses[f])
	cfg.save(PLUGINS_PATH)


func _load_licenses() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PLUGINS_PATH) != OK:
		return
	for f in FEATURES.keys():
		licenses[f] = bool(cfg.get_value("licenses", str(f), bool(FEATURES[f]["free"])))
