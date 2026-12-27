## Zona de humo estilo CS:GO: nube Densa y volumetrica formada por varias
## capas/clusters de CPUParticles3D con billboards de textura de humo suave
## (smoke_puff.png, ruido organico tonos gris). Expande rapido al detonar,
## dura ~16 s y se disipa gradualmente. Tambien registra la zona en
## GameEvents (bots/flash la consultan) y el HUD la usa para el overlay gris
## cuando el jugador local entra dentro de la nube.
extends Node3D

const RADIUS := 3.4
const DURATION := 16.0
const GROW_TIME := 0.8
const FADE_TIME := 3.0

## Textura de bocanada suave (generada, ruido organico + borde difuso).
const PUFF_TEX := "res://assets/textures/fx/smoke_puff.png"

var age := 0.0
var _layers: Array = []
var _mats: Array = []


func _ready() -> void:
        GameEvents.add_smoke_zone(self, global_position, RADIUS)
        var tex: Texture2D = load(PUFF_TEX) if ResourceLoader.exists(PUFF_TEX) else null
        # 3 clusters/etapas: nucleo denso abajo, cuerpo medio, coronilla alta.
        # Cada cluster son billboards suaves que crecen y quedan casi quietos.
        var stages := [
                {"count": 18 if SettingsManager.low_graphics else 26, "y": 0.35, "r": 0.55,
                        "scale_min": 2.0, "scale_max": 3.2, "alpha": 0.85, "tone": 0.82},
                {"count": 14 if SettingsManager.low_graphics else 22, "y": 1.5, "r": 0.95,
                        "scale_min": 2.6, "scale_max": 4.0, "alpha": 0.7, "tone": 0.88},
                {"count": 10 if SettingsManager.low_graphics else 16, "y": 2.5, "r": 1.15,
                        "scale_min": 2.2, "scale_max": 3.4, "alpha": 0.5, "tone": 0.94},
        ]
        for st in stages:
                _layers.append(_build_layer(st, tex))
        # Nucleo central sutil que tapa la vision cerca del centro.
        var core_mat := StandardMaterial3D.new()
        core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        core_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
        core_mat.albedo_color = Color(0.80, 0.80, 0.83, 0.55)
        if tex != null:
                core_mat.albedo_texture = tex
                core_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
        _mats.append(core_mat)
        var core := MeshInstance3D.new()
        var quad := QuadMesh.new()
        quad.size = Vector2(RADIUS * 1.7, RADIUS * 1.7)
        core.mesh = quad
        core.material_override = core_mat
        core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        core.position.y = 1.1
        add_child(core)
        _layers.append(core)
        scale = Vector3.ONE * 0.12


## Crea un cluster de particulas de humo con material propio (para poder
## desvanecer cada capa al disiparse).
func _build_layer(st: Dictionary, tex: Texture2D) -> CPUParticles3D:
        var parts := CPUParticles3D.new()
        parts.amount = int(st["count"])
        parts.lifetime = DURATION
        parts.one_shot = false
        parts.emitting = true
        parts.position.y = float(st["y"])
        parts.mesh = _quad_mesh()
        parts.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
        parts.emission_sphere_radius = float(st["r"])
        parts.direction = Vector3(0, 1, 0)
        parts.spread = 25.0
        parts.gravity = Vector3(0, 0.06, 0)
        parts.initial_velocity_min = 0.12
        parts.initial_velocity_max = 0.5
        parts.angular_velocity_min = -8.0
        parts.angular_velocity_max = 8.0
        parts.damping_min = 0.4
        parts.damping_max = 0.9
        parts.scale_amount_min = float(st["scale_min"])
        parts.scale_amount_max = float(st["scale_max"])
        parts.scale_amount_curve = _grow_curve()
        var tone: float = float(st["tone"])
        var mat := StandardMaterial3D.new()
        mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        mat.cull_mode = BaseMaterial3D.CULL_DISABLED
        mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
        mat.vertex_color_use_as_albedo = true
        mat.albedo_color = Color(tone * 0.9, tone * 0.9, tone * 0.95, float(st["alpha"]))
        if tex != null:
                mat.albedo_texture = tex
        mat.noise_scale = 0.4
        parts.material_override = mat
        _mats.append(mat)
        add_child(parts)
        return parts


func _quad_mesh() -> QuadMesh:
        var q := QuadMesh.new()
        q.size = Vector2(1.0, 1.0)
        return q


## Curva de crecimiento del humo: puff chico al nacer, crece rapido y queda.
func _grow_curve() -> Curve:
        var c := Curve.new()
        c.add_point(Vector2(0.0, 0.35))
        c.add_point(Vector2(0.12, 0.95))
        c.add_point(Vector2(1.0, 1.0))
        return c


func _process(delta: float) -> void:
        age += delta
        # Expansion rapida al detonar.
        var grow := minf(1.0, age / GROW_TIME)
        scale = Vector3.ONE * lerpf(0.12, 1.0, grow)
        # Disipacion gradual en los ultimos FADE_TIME segundos.
        var fade := 1.0
        if age > DURATION - FADE_TIME:
                fade = clampf((DURATION - age) / FADE_TIME, 0.0, 1.0)
        for m in _mats:
                if is_instance_valid(m) and m is StandardMaterial3D:
                        var base: float = (m as StandardMaterial3D).albedo_color.a
                        # alpha guardada por capa; el factor se aplica con el
                        # tono actual multiplicado por fade.
                        (m as StandardMaterial3D).albedo_color.a = _base_alpha(m) * fade
        if age >= DURATION:
                GameEvents.remove_smoke_zone(self)
                queue_free()


var _alpha_cache := {}


func _base_alpha(m: StandardMaterial3D) -> float:
        var key := m.get_instance_id()
        if not _alpha_cache.has(key):
                _alpha_cache[key] = m.albedo_color.a
        return float(_alpha_cache[key])


func _exit_tree() -> void:
        GameEvents.remove_smoke_zone(self)
