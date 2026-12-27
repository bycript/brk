## Base de datos de armas (estatica). Cada arma define balistica con caida de
## bala (bullet_speed + bullet_drop), dispersion acumulativa, retroceso y
## dano base (multiplicado por zona: head 4x / torso 1x / limbs 0.75x).
class_name WeaponDB

const STATS := {
        "sniper": {
                "key": "WPN_SNIPER",
                "damage": 92.0,
                "fire_rate": 1.35,
                "mag": 10,
                "reserve": 30,
                "reload_time": 2.9,
                "spread_base": 0.12,
                "spread_per_shot": 1.4,
                "spread_max": 3.4,
                "spread_recovery": 2.2,
                "recoil": 2.4,
                "bullet_speed": 520.0,
                "bullet_drop": 0.16,
                "range": 240.0,
                "auto": false,
                "melee": false,
                # Zoom telescopico: niveles de FOV (0 = sin zoom). El click derecho
                # alterna sin zoom -> 1x -> 2x. Al apuntar baja la sensibilidad y el
                # disparo/recarga sacan el zoom (HUD dibuja la mira telescopica).
                "scope": true,
                "zoom_fovs": [65.0, 24.0],
                "zoom_sens": [0.55, 0.3],
        },
        "rifle": {
                "key": "WPN_RIFLE",
                "damage": 30.0,
                "fire_rate": 0.105,
                "mag": 30,
                "reserve": 90,
                "reload_time": 2.4,
                "spread_base": 0.7,
                "spread_per_shot": 0.45,
                "spread_max": 3.8,
                "spread_recovery": 3.2,
                "recoil": 0.75,
                "bullet_speed": 320.0,
                "bullet_drop": 0.45,
                "range": 160.0,
                "auto": true,
                "melee": false,
        },
        "pistol": {
                "key": "WPN_PISTOL",
                "damage": 24.0,
                "fire_rate": 0.17,
                "mag": 12,
                "reserve": 36,
                "reload_time": 1.9,
                "spread_base": 0.5,
                "spread_per_shot": 0.4,
                "spread_max": 2.6,
                "spread_recovery": 2.6,
                "recoil": 0.5,
                "bullet_speed": 280.0,
                "bullet_drop": 0.5,
                "range": 90.0,
                "auto": false,
                "melee": false,
        },
        "shotgun": {
                "key": "WPN_SHOTGUN",
                "damage": 18.0,
                "fire_rate": 0.9,
                "mag": 7,
                "reserve": 28,
                "reload_time": 2.8,
                "spread_base": 1.6,
                "spread_per_shot": 0.5,
                "spread_max": 4.2,
                "spread_recovery": 2.4,
                "recoil": 1.9,
                "bullet_speed": 220.0,
                "bullet_drop": 0.9,
                "range": 45.0,
                "auto": false,
                "melee": false,
                "pellets": 8,
        },
        "knife": {
                "key": "WPN_KNIFE",
                # Dano de referencia del cuchillo (clamp del servidor). Los
                # ataques reales envian override: tajo 35 / punalada 65 /
                # backstab 100 (ver weapon.gd KNIFE_*_DAMAGE).
                "damage": 100.0,
                "fire_rate": 0.5,
                "mag": 0,
                "reserve": 0,
                "reload_time": 0.0,
                "spread_base": 0.0,
                "spread_per_shot": 0.0,
                "spread_max": 0.0,
                "spread_recovery": 0.0,
                "recoil": 0.0,
                "bullet_speed": 0.0,
                "bullet_drop": 0.0,
                "range": 2.3,
                "auto": false,
                "melee": true,
        },
}


## Nombres para cosas que hacen dano pero no son armas del inventario.
const EXTRA_NAMES := {
        "he_grenade": "WPN_HE",
        "flashbang": "WPN_FLASH",
        "smoke_grenade": "WPN_SMOKE",
        "c4": "WPN_C4",
}


static func get_stats(weapon_id: String) -> Dictionary:
        return STATS.get(weapon_id, STATS["rifle"])


static func weapon_ids() -> Array:
        return ["rifle", "sniper", "shotgun", "pistol", "knife"]


static func display_name(weapon_id: String) -> String:
        if STATS.has(weapon_id):
                return TranslationServer.translate(str(STATS[weapon_id]["key"]))
        if EXTRA_NAMES.has(weapon_id):
                return TranslationServer.translate(str(EXTRA_NAMES[weapon_id]))
        return weapon_id
