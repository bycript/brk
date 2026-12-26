## Zona de humo: esfera que crece, bloquea la vision (bots y flashes la
## consultan via GameEvents.smoke_zones) y se disuelve a los ~14 s.
## Cada peer genera su copia visual; el registro de zonas se hace por peer.
extends Node3D

const RADIUS := 3.2
const DURATION := 14.0

var age := 0.0
var _sphere: MeshInstance3D
var _mat: StandardMaterial3D


func _ready() -> void:
	GameEvents.add_smoke_zone(self, global_position, RADIUS)

	_mat = StandardMaterial3D.new()
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = Color(0.72, 0.72, 0.76, 0.92)
	_mat.roughness = 1.0
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_sphere = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = RADIUS
	sm.height = RADIUS * 2.0
	_sphere.mesh = sm
	_sphere.material_override = _mat
	_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sphere)
	scale = Vector3.ONE * 0.15

	var parts := CPUParticles3D.new()
	parts.amount = 12 if SettingsManager.low_graphics else 24
	parts.lifetime = 4.0
	parts.mesh = sm
	parts.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	parts.emission_sphere_radius = RADIUS * 0.9
	parts.gravity = Vector3(0, 0.15, 0)
	parts.initial_velocity_min = 0.1
	parts.initial_velocity_max = 0.4
	parts.scale_amount_min = 0.6
	parts.scale_amount_max = 1.0
	var pmat := StandardMaterial3D.new()
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.albedo_color = Color(0.78, 0.78, 0.82, 0.55)
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	parts.material_override = pmat
	add_child(parts)


func _process(delta: float) -> void:
	age += delta
	var grow := minf(1.0, age / 0.6)
	scale = Vector3.ONE * lerpf(0.15, 1.0, grow)
	if age > DURATION - 2.0:
		var fade := clampf((DURATION - age) / 2.0, 0.0, 1.0)
		_mat.albedo_color.a = 0.92 * fade
	if age >= DURATION:
		GameEvents.remove_smoke_zone(self)
		queue_free()


func _exit_tree() -> void:
	GameEvents.remove_smoke_zone(self)
