## SprayDecal (MeshInstance3D): marca de spray sobre una superficie.
##
## Nota tecnica: el nodo Decal de Godot 4 NO esta soportado por el renderizador
## GL Compatibility (el objetivo de este proyecto), por eso se implementa como
## un QuadMesh orientado a la normal de la superficie con textura PNG
## transparente y un minimo offset para evitar z-fighting.
##
## Los sprays viven en el grupo "sprays" (limpieza por ronda) y son creados /
## eliminados por MatchManager via RPC (1 activo por jugador).
extends MeshInstance3D

const SPRAY_SIZE := 0.72
const NORMAL_OFFSET := 0.02

var _time := 0.0
var _fade_after := 0.0   # 0 = no fade (se limpia por ronda)


func setup(tex_id: String, pos: Vector3, normal: Vector3) -> void:
	var path := "res://assets/sprays/%s.png" % tex_id
	var quad := QuadMesh.new()
	quad.size = Vector2(SPRAY_SIZE, SPRAY_SIZE)
	mesh = quad
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = load(path) if ResourceLoader.exists(path) else null
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	mat.no_depth_test = false
	mat.render_priority = 4
	if mat.albedo_texture == null:
		mat.albedo_color = Color(1.0, 0.72, 0.2, 0.8)
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	global_position = pos + normal.normalized() * NORMAL_OFFSET
	# El QuadMesh mira hacia +Z: se orienta con +Z igual a la normal.
	if absf(normal.normalized().dot(Vector3.UP)) > 0.999:
		global_transform.basis = Basis.IDENTITY  # piso/techo plano
		if normal.y < 0.0:
			global_transform.basis = Basis(Vector3.RIGHT, PI)
	else:
		look_at(global_position + normal.normalized(), Vector3.UP if absf(normal.y) < 0.99 else Vector3.RIGHT)
		global_transform.basis = global_transform.basis.rotated(
				global_transform.basis.y, PI)  # +Z hacia afuera


func _process(delta: float) -> void:
	# Fluidez visual: pop-in suave al aparecer.
	_time += delta
	if _time < 0.25:
		var s := 0.8 + 0.2 * (_time / 0.25)
		scale = Vector3.ONE * s
	if _fade_after > 0.0 and _time > _fade_after:
		queue_free()
