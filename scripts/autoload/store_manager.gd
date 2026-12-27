## StoreManager (autoload): catalogo MOCK de la store (skins de personajes,
## skins de armas, mochilas y licencias de plugins) con moneda ficticia.
## La estructura de datos esta pensada para conectarse a la store real
## (pagos integrados) sin reescribir el nucleo: solo cambia buy().
extends Node

signal catalog_changed

const STORE_PATH := "user://store.cfg"

## Moneda mock del jugador.
var coins := 5000
var owned := {}

## Catalogo: categoria -> [{id, key, price, data}]
## Los ids de skins/apariencias coinciden con scripts/gameplay/skins.gd.
var catalog := {
	"characters": [
		{"id": "male_default", "key": "SKIN_MALE_DEFAULT", "price": 0, "data": {"character": "male", "skin": "default"}},
		{"id": "female_default", "key": "SKIN_FEMALE_DEFAULT", "price": 0, "data": {"character": "female", "skin": "default"}},
		{"id": "male_navy", "key": "SKIN_MALE_NAVY", "price": 800, "data": {"character": "male", "skin": "navy"}},
		{"id": "female_navy", "key": "SKIN_FEMALE_NAVY", "price": 800, "data": {"character": "female", "skin": "navy"}},
		{"id": "male_desert", "key": "SKIN_MALE_DESERT", "price": 800, "data": {"character": "male", "skin": "desert"}},
		{"id": "female_desert", "key": "SKIN_FEMALE_DESERT", "price": 800, "data": {"character": "female", "skin": "desert"}},
	],
	"weapons": [
		{"id": "rifle_default", "key": "SKIN_RIFLE_DEFAULT", "price": 0, "data": {"weapon": "rifle", "skin": "rifle_default"}},
		{"id": "rifle_desert", "key": "SKIN_RIFLE_DESERT", "price": 1000, "data": {"weapon": "rifle", "skin": "rifle_desert"}},
		{"id": "rifle_carbon", "key": "SKIN_RIFLE_CARBON", "price": 1000, "data": {"weapon": "rifle", "skin": "rifle_carbon"}},
		{"id": "rifle_arctic", "key": "SKIN_RIFLE_ARCTIC", "price": 1200, "data": {"weapon": "rifle", "skin": "rifle_arctic"}},
		{"id": "rifle_gold", "key": "SKIN_RIFLE_GOLD", "price": 2400, "data": {"weapon": "rifle", "skin": "rifle_gold"}},
		{"id": "pistol_default", "key": "SKIN_PISTOL_DEFAULT", "price": 0, "data": {"weapon": "pistol", "skin": "pistol_default"}},
		{"id": "pistol_carbon", "key": "SKIN_PISTOL_CARBON", "price": 900, "data": {"weapon": "pistol", "skin": "pistol_carbon"}},
		{"id": "knife_default", "key": "SKIN_KNIFE_DEFAULT", "price": 0, "data": {"weapon": "knife", "skin": "knife_default"}},
		{"id": "knife_rose", "key": "SKIN_KNIFE_ROSE", "price": 900, "data": {"weapon": "knife", "skin": "knife_rose"}},
	],
	"grenades": [
		{"id": "grenade_default", "key": "SKIN_GRENADE_DEFAULT", "price": 0, "data": {"skin": "grenade_default"}},
		{"id": "grenade_black", "key": "SKIN_GRENADE_BLACK", "price": 700, "data": {"skin": "grenade_black"}},
		{"id": "grenade_desert", "key": "SKIN_GRENADE_DESERT", "price": 700, "data": {"skin": "grenade_desert"}},
		{"id": "grenade_urban", "key": "SKIN_GRENADE_URBAN", "price": 700, "data": {"skin": "grenade_urban"}},
	],
	"backpacks": [
		{"id": "bp_none", "key": "SKIN_BP_NONE", "price": 0, "data": {"skin": "bp_none"}},
		{"id": "bp_scout", "key": "SKIN_BP_SCOUT", "price": 600, "data": {"skin": "bp_scout"}},
		{"id": "bp_cargo", "key": "SKIN_BP_CARGO", "price": 900, "data": {"skin": "bp_cargo"}},
	],
	"plugins": [
		{"id": "deathmatch", "key": "MODE_DEATHMATCH", "price": 0, "data": {"plugin": "deathmatch"}},
		{"id": "mix", "key": "MODE_MIX", "price": 3000, "data": {"plugin": "mix"}},
		{"id": "capture_the_flag", "key": "MODE_CTF", "price": 3000, "data": {"plugin": "capture_the_flag"}},
		{"id": "extra_slots", "key": "PLUGIN_EXTRA_SLOTS", "price": 2000, "data": {"plugin": "extra_slots"}},
	],
}


func _ready() -> void:
	_load_store()


func get_catalog(category: String) -> Array:
	return catalog.get(category, [])


func get_categories() -> Array:
	return catalog.keys()


func is_owned(item_id: String) -> bool:
	if owned.has(item_id):
		return true
	# Los items con precio 0 se consideran de base.
	for cat in catalog.values():
		for item in cat:
			if str(item["id"]) == item_id and int(item["price"]) <= 0:
				return true
	return false


func is_equipped(item: Dictionary) -> bool:
	var d: Dictionary = item.get("data", {})
	if d.has("plugin"):
		return PluginManager.is_enabled(str(d["plugin"]))
	var s := _equipped_skin_for(item)
	if s == "":
		return false
	if d.has("character"):
		return str(d["skin"]) == s and SettingsManager.character_id == str(d["character"])
	return str(d["skin"]) == s


func _equipped_skin_for(item: Dictionary) -> String:
	var d: Dictionary = item.get("data", {})
	if d.has("weapon"):
		match str(d["weapon"]):
			"rifle":
				return SettingsManager.skin_rifle
			"pistol":
				return SettingsManager.skin_pistol
			"knife":
				return SettingsManager.skin_knife
	if d.has("character"):
		return SettingsManager.skin_character
	if d.has("skin") and not d.has("plugin") and not d.has("weapon") and not d.has("character"):
		return SettingsManager.skin_backpack
	return ""


## Compra mock: descuenta monedas y otorga el item. Con la store real,
## esta funcion se reemplaza por la validacion del recibo del pago.
func buy(item_id: String) -> bool:
	if is_owned(item_id):
		return true
	var item := _find_item(item_id)
	if item.is_empty():
		return false
	var price := int(item["price"])
	if coins < price:
		GameEvents.emit_toast(TranslationServer.translate("MSG_NO_COINS"), true)
		return false
	coins -= price
	owned[item_id] = true
	if item["data"].has("plugin"):
		PluginManager.set_mock_license(str(item["data"]["plugin"]), true)
	_save_store()
	catalog_changed.emit()
	GameEvents.emit_toast(TranslationServer.translate("MSG_BOUGHT"), false)
	return true


func equip_item(item_id: String) -> bool:
	var item := _find_item(item_id)
	if item.is_empty() or not is_owned(item_id):
		return false
	var d: Dictionary = item["data"]
	if d.has("plugin"):
		PluginManager.set_mock_license(str(d["plugin"]), true)
	elif d.has("character"):
		SettingsManager.character_id = str(d["character"])
		SettingsManager.skin_character = str(d["skin"])
	elif d.has("weapon"):
		match str(d["weapon"]):
			"rifle":
				SettingsManager.skin_rifle = str(d["skin"])
			"pistol":
				SettingsManager.skin_pistol = str(d["skin"])
			"knife":
				SettingsManager.skin_knife = str(d["skin"])
	elif d.has("skin") and str(d["skin"]).begins_with("grenade_"):
		SettingsManager.skin_grenade = str(d["skin"])
	elif d.has("skin"):
		SettingsManager.skin_backpack = str(d["skin"])
	SettingsManager.save_settings()
	catalog_changed.emit()
	return true


func _find_item(item_id: String) -> Dictionary:
	for cat in catalog.values():
		for item in cat:
			if str(item["id"]) == item_id:
				return item
	return {}


func _save_store() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("wallet", "coins", coins)
	var owned_list: Array = owned.keys()
	cfg.set_value("wallet", "owned", owned_list)
	cfg.save(STORE_PATH)


func _load_store() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(STORE_PATH) != OK:
		return
	coins = int(cfg.get_value("wallet", "coins", 5000))
	owned.clear()
	var list: Array = cfg.get_value("wallet", "owned", [])
	for id in list:
		owned[str(id)] = true
