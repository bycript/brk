## Sistema de skins (estatico). Los skins son SOLO datos (Dictionary de
## colores/materiales): por red se transmite el skin_id (un string corto),
## nunca modelos pesados.
##
## Personajes (v1.4): los operadores son soldados 3D reales descargados por
## terminal (TinyStrike ISC / Magdump MIT / Kenney CC0). Cada operador =
## modelo GLB + skin de uniforme (tinte por material). Minimo 3 operadores
## por bando (CT / T), con hombre y mujer disponibles en ambos equipos.
class_name Skins

## Operadores seleccionables en la pantalla pre-partida. "model" = id interno
## de CharacterModel.MODEL_PATHS; "skin" = clave de CHAR_SKINS (uniforme).
## REGLA v1.7 (pedido explicito del usuario): SOLO personajes HUMANOS 3D
## reales con esqueleto/rig (soldados con texturas tacticas + operadores
## estilizados humanoides KayKit). Cero maniquies cuadrados, cero primitivas,
## cero personajes tipo bloque/lego.
const OPERATORS := {
        # ---- Equipo CT: soldados HUMANOS reales (Magdump, proporciones y
        # texturas militares PBR) con uniforme propio por operador ----
        "op_ct_recon": {"model": "mp_soldier", "skin": "default",
                "team": Utils.TEAM_CT, "key": "OP_CT_RECON"},
        "op_ct_tac": {"model": "tac_soldier", "skin": "default",
                "team": Utils.TEAM_CT, "key": "OP_CT_TAC"},
        "op_ct_sgt": {"model": "tac_soldier", "skin": "navy",
                "team": Utils.TEAM_CT, "key": "OP_CT_SGT"},
        # Estilizados (Fortnite-like): KayKit + TinyStrike cartoon.
        "op_ct_knight": {"model": "kaykit_knight", "skin": "default",
                "team": Utils.TEAM_CT, "key": "OP_CT_KNIGHT"},
        "op_ct_rogue": {"model": "kaykit_rogue", "skin": "navy",
                "team": Utils.TEAM_CT, "key": "OP_CT_ROGUE"},
        "op_ct_hawk": {"model": "ct_soldier", "skin": "navy",
                "team": Utils.TEAM_CT, "key": "OP_CT_HAWK"},
        # ---- Equipo T ----
        "op_t_coyote": {"model": "mp_soldier", "skin": "desert",
                "team": Utils.TEAM_T, "key": "OP_T_COYOTE"},
        "op_t_raider": {"model": "tac_soldier", "skin": "desert",
                "team": Utils.TEAM_T, "key": "OP_T_RAIDER"},
        "op_t_ghost": {"model": "tac_soldier", "skin": "navy",
                "team": Utils.TEAM_T, "key": "OP_T_GHOST"},
        "op_t_bravo": {"model": "t_soldier", "skin": "desert",
                "team": Utils.TEAM_T, "key": "OP_T_BRAVO"},
        "op_t_barbarian": {"model": "kaykit_barbarian", "skin": "desert",
                "team": Utils.TEAM_T, "key": "OP_T_BARBARIAN"},
        "op_t_mage": {"model": "kaykit_mage", "skin": "default",
                "team": Utils.TEAM_T, "key": "OP_T_MAGE"},
}

## Skins de granadas (tinte sobre el modelo PBR real; "grenade_default" =
## acabado de fabrica sin tinte).
const GRENADE_SKINS := {
        "grenade_default": Color(1, 1, 1),
        "grenade_black": Color(0.22, 0.22, 0.24),
        "grenade_desert": Color(0.85, 0.72, 0.45),
        "grenade_urban": Color(0.55, 0.58, 0.62),
}

## Paletas por personaje y equipo: body / head / acc (accesorios).
const CHAR_SKINS := {
        "default": {
                "ct": {"body": Color(0.36, 0.45, 0.60), "head": Color(0.85, 0.68, 0.55), "acc": Color(0.20, 0.26, 0.36)},
                "t": {"body": Color(0.66, 0.52, 0.35), "head": Color(0.80, 0.62, 0.48), "acc": Color(0.35, 0.26, 0.18)},
        },
        "navy": {
                "ct": {"body": Color(0.16, 0.22, 0.34), "head": Color(0.85, 0.68, 0.55), "acc": Color(0.08, 0.11, 0.20)},
                "t": {"body": Color(0.30, 0.34, 0.42), "head": Color(0.80, 0.62, 0.48), "acc": Color(0.15, 0.17, 0.24)},
        },
        "desert": {
                "ct": {"body": Color(0.72, 0.66, 0.52), "head": Color(0.85, 0.68, 0.55), "acc": Color(0.48, 0.42, 0.30)},
                "t": {"body": Color(0.78, 0.60, 0.30), "head": Color(0.80, 0.62, 0.48), "acc": Color(0.45, 0.33, 0.14)},
        },
}

## Skins de armas: color base + acento (detalle).
const WEAPON_SKINS := {
        "rifle_default": {"base": Color(0.24, 0.24, 0.28), "accent": Color(0.42, 0.42, 0.46)},
        "rifle_arctic": {"base": Color(0.86, 0.88, 0.92), "accent": Color(0.52, 0.58, 0.66)},
        "rifle_gold": {"base": Color(0.82, 0.62, 0.18), "accent": Color(1.0, 0.86, 0.35)},
        "rifle_desert": {"base": Color(0.72, 0.60, 0.38), "accent": Color(0.55, 0.45, 0.28)},
        "rifle_carbon": {"base": Color(0.08, 0.08, 0.09), "accent": Color(0.30, 0.30, 0.33)},
        "pistol_default": {"base": Color(0.28, 0.28, 0.30), "accent": Color(0.5, 0.5, 0.54)},
        "pistol_carbon": {"base": Color(0.10, 0.10, 0.12), "accent": Color(0.55, 0.55, 0.60)},
        "knife_default": {"base": Color(0.75, 0.76, 0.80), "accent": Color(0.22, 0.20, 0.18)},
        "knife_rose": {"base": Color(0.92, 0.62, 0.68), "accent": Color(0.35, 0.12, 0.16)},
}

## Mochilas cosmeticas: null = sin mochila.
const BACKPACKS := {
        "bp_none": null,
        "bp_scout": Color(0.30, 0.40, 0.28),
        "bp_cargo": Color(0.45, 0.35, 0.22),
}


static func character_ids() -> Array:
        # Todos los operadores son humanos reales (v1.7): soldados por bando
        # primero y luego los estilizados KayKit.
        var out: Array = []
        for op_id in OPERATORS:
                if int(OPERATORS[op_id].get("team", 0)) != 0:
                        out.append(op_id)
        return out


## Operadores disponibles para un bando (pantalla pre-partida).
static func operators_for_team(team: int) -> Array:
        var out: Array = []
        for op_id in OPERATORS:
                var op: Dictionary = OPERATORS[op_id]
                if int(op.get("team", 0)) == team or int(op.get("team", 0)) == 0:
                        out.append(op_id)
        return out


static func grenade_skin_ids() -> Array:
        return GRENADE_SKINS.keys()


static func char_skin_ids() -> Array:
        return CHAR_SKINS.keys()


static func weapon_skin_ids() -> Array:
        return WEAPON_SKINS.keys()


## Fallback de emergencia si faltara el GLB del operador elegido: NUNCA se
## construyen primitivas (CapsuleMesh/BoxMesh/SphereMesh quedaron prohibidos
## en v1.7: eran los "personajes cuadrados"). Se monta directamente el
## soldado real Magdump (char_soldier.glb), que siempre viaja en el repo.
static func build_character_model(root: Node3D, _character_id: String, skin_id: String,
                team: int, backpack_id: String = "bp_none") -> Dictionary:
        var fallback_path := "res://assets/models/characters/char_soldier.glb"
        if not ResourceLoader.exists(fallback_path):
                push_error("[Skins] FATAL: falta el GLB del soldado de respaldo: " + fallback_path)
                return {"mats": []}
        var packed: PackedScene = load(fallback_path)
        if packed == null:
                return {"mats": []}
        var inst: Node3D = packed.instantiate()
        root.add_child(inst)
        # El soldado Magdump mira a +Z en su GLB: giro 180 para mirar al frente.
        inst.rotation.y = PI
        # Normalizar altura a 1.75 m y apoyar los pies en y=0 (AABB real).
        var total := AABB(Vector3.ZERO, Vector3.ZERO)
        var first := true
        var stack: Array = [[inst, Transform3D.IDENTITY]]
        while not stack.is_empty():
                var e: Array = stack.pop_back()
                var n: Node = e[0]
                var xf: Transform3D = e[1]
                if n is Node3D and n != inst:
                        xf = xf * (n as Node3D).transform
                if n is MeshInstance3D:
                        var ab: AABB = xf * (n as MeshInstance3D).get_aabb()
                        total = ab if first else total.merge(ab)
                        first = false
                for c in n.get_children():
                        stack.append([c, xf])
        if not first:
                var s := 1.75 / maxf(total.size.y, 0.01)
                inst.scale = Vector3.ONE * s
                inst.position = Vector3(0, -total.position.y * s, 0)
        var out := {"mats": [], "glb": inst}
        # Uniforme por equipo/skin: tinte del albedo (mismo material PBR).
        var scheme: Dictionary = CHAR_SKINS.get(skin_id, CHAR_SKINS["default"]).get(
                        "ct" if team == Utils.TEAM_CT else "t", CHAR_SKINS["default"]["ct"])
        var stack2: Array = [inst]
        while not stack2.is_empty():
                var n2: Node = stack2.pop_back()
                if n2 is MeshInstance3D:
                        var m: Material = (n2 as MeshInstance3D).get_active_material(0)
                        if m == null and (n2 as MeshInstance3D).mesh != null:
                                m = (n2 as MeshInstance3D).mesh.surface_get_material(0)
                        if m is BaseMaterial3D:
                                var bm := m as BaseMaterial3D
                                var tint: Color = scheme["body"]
                                bm.albedo_color = Color(tint.r * 0.75 + 0.25, tint.g * 0.75 + 0.25,
                                                tint.b * 0.75 + 0.25, 1.0)
                                out["mats"].append(bm)
                for c in n2.get_children():
                        stack2.append(c)
        # Mochila cosmetica (modelo real, sin primitivas).
        if backpack_id != "bp_none" and BACKPACKS.has(backpack_id) and BACKPACKS[backpack_id] != null \
                        and ResourceLoader.exists("res://assets/models/props/item-luggage.glb"):
                var bp_root: Node3D = (load("res://assets/models/props/item-luggage.glb") as PackedScene).instantiate()
                bp_root.scale = Vector3.ONE * 0.55
                bp_root.position = Vector3(0, 0.78, -0.16)
                bp_root.rotation_degrees = Vector3(0, 180, 0)
                root.add_child(bp_root)
                out["backpack"] = bp_root
        return out


## Aplica el skin de un arma a los MeshInstance3D "Body" y "Accent" del arbol.
static func apply_weapon_skin(weapon_root: Node3D, weapon_id: String, skin_id: String) -> void:
        var scheme: Dictionary = WEAPON_SKINS.get(skin_id, WEAPON_SKINS.get(weapon_id + "_default", WEAPON_SKINS["rifle_default"]))
        var body := weapon_root.get_node_or_null("Body") as MeshInstance3D
        var accent := weapon_root.get_node_or_null("Accent") as MeshInstance3D
        if body != null:
                body.material_override = _make_mat(scheme["base"])
        if accent != null:
                accent.material_override = _make_mat(scheme["accent"])


static func _make_mat(color: Color) -> StandardMaterial3D:
        return make_mat(color)


## Material estandar compartido (tambien usado por CharacterModel).
static func make_mat(color: Color) -> StandardMaterial3D:
        var m := StandardMaterial3D.new()
        m.albedo_color = color
        m.roughness = 0.9
        m.metallic = 0.0
        return m


## Tine las mallas del modelo GLB con el color del skin equipado (los skins
## "default" no tinen: mantienen el material PBR realista de fabrica).
## Para tiner se mezcla el albedo actual hacia el color del skin.
static func tint_weapon_meshes(weapon_root: Node3D, weapon_id: String, skin_id: String) -> void:
        var scheme: Dictionary = WEAPON_SKINS.get(skin_id, {})
        if scheme.is_empty() or skin_id.ends_with("_default"):
                return
        var base: Color = scheme["base"]
        var accent: Color = scheme["accent"]
        var stack: Array = [weapon_root.get_node_or_null("ModelGLB")]
        while not stack.is_empty():
                var n: Node = stack.pop_back()
                if n == null:
                        continue
                if n is MeshInstance3D:
                        var mi := n as MeshInstance3D
                        var m := mi.material_override as StandardMaterial3D
                        if m == null:
                                m = mi.get_surface_override_material(0) as StandardMaterial3D
                        if m != null:
                                var target := base if mi.get_index() == 0 else accent
                                m.albedo_color = m.albedo_color.lerp(target, 0.6)
                for c in n.get_children():
                        stack.append(c)


## Tinta las granadas equipadas/lanzadas con el skin de granada elegido.
static func tint_grenade_meshes(root: Node3D, skin_id: String) -> void:
        var tint: Color = GRENADE_SKINS.get(skin_id, GRENADE_SKINS["grenade_default"])
        if tint == GRENADE_SKINS["grenade_default"]:
                return
        var stack: Array = [root]
        while not stack.is_empty():
                var n: Node = stack.pop_back()
                if n is MeshInstance3D:
                        var mi := n as MeshInstance3D
                        if mi.mesh != null:
                                for s in mi.mesh.get_surface_count():
                                        var m := mi.get_active_material(int(s))
                                        if m is BaseMaterial3D:
                                                var bm := m as BaseMaterial3D
                                                bm.albedo_color = bm.albedo_color.lerp(tint, 0.65)
                for c in n.get_children():
                        stack.append(c)
