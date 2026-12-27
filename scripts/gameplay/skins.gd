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
const OPERATORS := {
	"op_ct_sgt": {"model": "ct_soldier", "skin": "navy",
		"team": Utils.TEAM_CT, "key": "OP_CT_SGT"},
	"op_ct_recon": {"model": "mp_soldier", "skin": "default",
		"team": Utils.TEAM_CT, "key": "OP_CT_RECON"},
	"op_ct_angel": {"model": "female", "skin": "navy",
		"team": Utils.TEAM_CT, "key": "OP_CT_ANGEL"},
	"op_t_bravo": {"model": "t_soldier", "skin": "desert",
		"team": Utils.TEAM_T, "key": "OP_T_BRAVO"},
	"op_t_coyote": {"model": "mp_soldier", "skin": "desert",
		"team": Utils.TEAM_T, "key": "OP_T_COYOTE"},
	"op_t_kilo": {"model": "female", "skin": "desert",
		"team": Utils.TEAM_T, "key": "OP_T_KILO"},
	# Operadores estilizados KayKit (CC0, rig propio con 76 animaciones):
	# look tipo "Fortnite" pedido por el usuario (colores planos, low poly).
	"op_ct_knight": {"model": "kaykit_knight", "skin": "default",
		"team": Utils.TEAM_CT, "key": "OP_CT_KNIGHT"},
	"op_ct_rogue": {"model": "kaykit_rogue", "skin": "navy",
		"team": Utils.TEAM_CT, "key": "OP_CT_ROGUE"},
	"op_t_barbarian": {"model": "kaykit_barbarian", "skin": "desert",
		"team": Utils.TEAM_T, "key": "OP_T_BARBARIAN"},
	"op_t_mage": {"model": "kaykit_mage", "skin": "default",
		"team": Utils.TEAM_T, "key": "OP_T_MAGE"},
	# Compatibilidad: ids clasicos del Locker siguen disponibles.
	"male": {"model": "male", "skin": "default",
		"team": 0, "key": "CHAR_MALE"},
	"female": {"model": "female", "skin": "default",
		"team": 0, "key": "CHAR_FEMALE"},
	"universal": {"model": "universal", "skin": "default",
		"team": 0, "key": "CHAR_UNIVERSAL"},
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
	# Operadores CT primero, luego T, luego los clasicos.
	var out: Array = []
	for op_id in OPERATORS:
		if int(OPERATORS[op_id].get("team", 0)) != 0:
			out.append(op_id)
	for legacy in ["male", "female", "universal"]:
		if not out.has(legacy):
			out.append(legacy)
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


## Construye el modelo low-poly del personaje bajo root (fallback de
## emergencia si faltara el GLB). Con los operadores v1.4 todos los ids
## tienen GLB real, por lo que esto nunca se ejecuta en el juego normal.
static func build_character_model(root: Node3D, character_id: String, skin_id: String,
		team: int, backpack_id: String = "bp_none") -> Dictionary:
	var female := character_id == "female"
	var scheme: Dictionary = CHAR_SKINS.get(skin_id, CHAR_SKINS["default"]).get(
			"ct" if team == Utils.TEAM_CT else "t", CHAR_SKINS["default"]["ct"])
	var out := {}

	var mat_body := _make_mat(scheme["body"])
	var mat_head := _make_mat(scheme["head"])
	var mat_acc := _make_mat(scheme["acc"])
	out["mats"] = [mat_body, mat_head, mat_acc]

	# Torso (capsula)
	var torso := _mesh(CapsuleMesh.new(), mat_body)
	var cm: CapsuleMesh = torso.mesh
	cm.radius = 0.24 if female else 0.27
	cm.height = 0.78
	torso.position = Vector3(0, 1.02, 0)
	if female:
		torso.scale = Vector3(0.85, 1.0, 0.85)
	root.add_child(torso)
	out["torso"] = torso

	# Cabeza
	var head := _mesh(SphereMesh.new(), mat_head)
	var hm: SphereMesh = head.mesh
	hm.radius = 0.155
	hm.height = 0.31
	head.position = Vector3(0, 1.56, 0)
	root.add_child(head)
	out["head"] = head

	# Coleta femenina
	if female:
		var tail := _mesh(BoxMesh.new(), mat_acc)
		(tail.mesh as BoxMesh).size = Vector3(0.08, 0.22, 0.08)
		tail.position = Vector3(0, 1.52, -0.16)
		root.add_child(tail)
		out["ponytail"] = tail

	# Brazos
	for side in [-1.0, 1.0]:
		var arm := _mesh(CapsuleMesh.new(), mat_body)
		(arm.mesh as CapsuleMesh).radius = 0.085
		(arm.mesh as CapsuleMesh).height = 0.5
		arm.position = Vector3(side * (0.30 if female else 0.35), 1.08, 0)
		root.add_child(arm)
		out["arm_l" if side < 0 else "arm_r"] = arm

	# Piernas
	for side in [-1.0, 1.0]:
		var leg := _mesh(CapsuleMesh.new(), mat_acc)
		(leg.mesh as CapsuleMesh).radius = 0.105
		(leg.mesh as CapsuleMesh).height = 0.55
		leg.position = Vector3(side * 0.13, 0.34, 0)
		root.add_child(leg)
		out["leg_l" if side < 0 else "leg_r"] = leg

	# Mochila cosmetica
	if backpack_id != "bp_none" and BACKPACKS.has(backpack_id) and BACKPACKS[backpack_id] != null:
		var bp := _mesh(BoxMesh.new(), _make_mat(BACKPACKS[backpack_id]))
		(bp.mesh as BoxMesh).size = Vector3(0.30, 0.34, 0.16)
		bp.position = Vector3(0, 1.08, -0.28)
		root.add_child(bp)
		out["backpack"] = bp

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


static func _mesh(mesh: Mesh, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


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
