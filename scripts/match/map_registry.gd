## Registro central de mapas del juego. Para agregar un mapa:
##  1. Crear la escena en scenes/maps/ con los grupos requeridos (ver README):
##     spawn_ct, spawn_t, bombsite_a/b (solo modo bomba) y waypoints.
##  2. Agregarlo aca con su escena, clave de traduccion y modo.
class_name MapRegistry

const MAPS := {
        "de_warehouse": {
                "scene": "res://scenes/maps/de_warehouse.tscn",
                "key": "MAP_DE_WAREHOUSE",
                "mode": Utils.MODE_BOMB,
        },
        "de_dustyard": {
                "scene": "res://scenes/maps/de_dustyard.tscn",
                "key": "MAP_DE_DUSTYARD",
                "mode": Utils.MODE_BOMB,
        },
        "dm_crossfire": {
                "scene": "res://scenes/maps/dm_crossfire.tscn",
                "key": "MAP_DM_CROSSFIRE",
                "mode": Utils.MODE_DEATHMATCH,
        },
        "aim_range": {
                "scene": "res://scenes/maps/aim_range.tscn",
                "key": "MAP_AIM_RANGE",
                "mode": Utils.MODE_DEATHMATCH,
        },
        "de_oasis": {
                "scene": "res://scenes/maps/de_oasis.tscn",
                "key": "MAP_DE_OASIS",
                "mode": Utils.MODE_BOMB,
        },
        "dm_sandstorm": {
                "scene": "res://scenes/maps/dm_sandstorm.tscn",
                "key": "MAP_DM_SANDSTORM",
                "mode": Utils.MODE_DEATHMATCH,
        },
        # Mapas v1.7 (repositorios externos, licencia MIT):
        #  - dm_cargo_yard: patio de containers real de TheDahoom
        #    FPS-Multiplayer-Template (MIT) con GLB del mapa (40x40 m).
        #  - dm_jeheno_range: campo de tiro de Jeh3no
        #    Godot-simple-FPS-weapon-system (MIT) reconstruido en CSG.
        "dm_cargo_yard": {
                "scene": "res://scenes/maps/dm_cargo_yard.tscn",
                "key": "MAP_DM_CARGO_YARD",
                "mode": Utils.MODE_DEATHMATCH,
        },
        "dm_jeheno_range": {
                "scene": "res://scenes/maps/dm_jeheno_range.tscn",
                "key": "MAP_DM_JEHENO_RANGE",
                "mode": Utils.MODE_DEATHMATCH,
        },
}

const DEFAULT_MAP := "de_warehouse"


static func map_ids() -> Array:
        return MAPS.keys()


static func is_valid(map_id: String) -> bool:
        return MAPS.has(map_id)


static func scene_path(map_id: String) -> String:
        var id := map_id if MAPS.has(map_id) else DEFAULT_MAP
        return str(MAPS[id]["scene"])


static func mode_of(map_id: String) -> String:
        var id := map_id if MAPS.has(map_id) else DEFAULT_MAP
        return str(MAPS[id]["mode"])


static func display_name(map_id: String) -> String:
        var id := map_id if MAPS.has(map_id) else DEFAULT_MAP
        return TranslationServer.translate(str(MAPS[id]["key"]))
