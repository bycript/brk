## LootPickup (Area3D): arma/granada/C4 soltada al morir o al intercambiar.
## El servidor (MatchManager) decide spawn/despawn y valida la recogida; el
## nodo es puramente visual+deteccion. Se recoge automaticamente al pasar por
## encima si el slot esta libre, o con E para intercambiar arma.
extends Area3D

## Modelos GLB por tipo de loot (fallback: primitiva segun forma).
const MODELS := {
	"rifle": {"path": "res://assets/models/weapons/weapon_rifle.glb", "scale": 0.34, "yaw": 90.0, "pitch": 0.0},
	"pistol": {"path": "res://assets/models/weapons/weapon_pistol.glb", "scale": 0.32, "yaw": 90.0, "pitch": 0.0},
	"grenade_he": {"path": "res://assets/models/weapons/grenade_he.glb", "scale": 0.6, "yaw": 0.0, "pitch": 0.0},
	"grenade_flash": {"path": "res://assets/models/weapons/grenade_flash.glb", "scale": 0.6, "yaw": 0.0, "pitch": 0.0},
	"grenade_smoke": {"path": "res://assets/models/weapons/grenade_smoke.glb", "scale": 0.6, "yaw": 0.0, "pitch": 0.0},
}

const COLORS := {
	"rifle": Color(0.3, 0.3, 0.33),
	"pistol": Color(0.35, 0.35, 0.38),
	"grenade_he": Color(0.55, 0.16, 0.12),
	"grenade_flash": Color(0.75, 0.75, 0.78),
	"grenade_smoke": Color(0.25, 0.38, 0.22),
}

var loot_id := ""
var kind := "rifle"
var count := 1
var ammo := 0
var _model_root: Node3D = null
var _time := 0.0


func setup(id: String, k: String, c: int, am: int = 0) -> void:
	loot_id = id
	kind = k
	count = c
	ammo = am


func _ready() -> void:
	add_to_group("loot")
	collision_layer = 16
	collision_mask = 0
	monitoring = false
	monitorable = true
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.55
	cs.shape = s
	add_child(cs)
	_build_visual()
	_time = randf() * TAU


func _build_visual() -> void:
	_model_root = Node3D.new()
	add_child(_model_root)
	var tune: Dictionary = MODELS.get(kind, {})
	var path := str(tune.get("path", ""))
	var built := false
	if path != "" and ResourceLoader.exists(path):
		var packed: PackedScene = load(path)
		if packed != null:
			var inst: Node3D = packed.instantiate()
			_model_root.add_child(inst)
			inst.rotation_degrees = Vector3(float(tune.get("pitch", 0.0)), float(tune.get("yaw", 0.0)), 0.0)
			inst.scale = Vector3.ONE * float(tune.get("scale", 1.0))
			built = true
	if not built:
		# Fallback primitivo por forma.
		var mi := MeshInstance3D.new()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = COLORS.get(kind, Color(0.4, 0.4, 0.45))
		mat.roughness = 0.7
		if kind.begins_with("grenade"):
			var sm := SphereMesh.new()
			sm.radius = 0.09
			sm.height = 0.18
			mi.mesh = sm
		else:
			var bm := BoxMesh.new()
			bm.size = Vector3(0.08, 0.12, 0.5 if kind == "rifle" else 0.26)
			mi.mesh = bm
		mi.material_override = mat
		_model_root.add_child(mi)
		built = true
	# Halo sutil para verlo desde lejos (sin sombras para mantener FPS).
	var glow := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.34, 0.015, 0.34)
	glow.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(1.0, 0.72, 0.2, 0.35)
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.72, 0.2)
	gmat.emission_energy_multiplier = 0.5
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.material_override = gmat
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position.y = -0.35
	add_child(glow)


func _process(delta: float) -> void:
	_time += delta
	# Rotacion lenta y flotacion leve para que sea legible en el suelo.
	_model_root.rotation.y += delta * 1.6
	_model_root.position.y = 0.35 + sin(_time * 2.2) * 0.04


func loot_info() -> Dictionary:
	return {"id": loot_id, "kind": kind, "count": count, "ammo": ammo}
