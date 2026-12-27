// Shader MIT (GDQuest "godot-4-FPS-arms", arms_color.gdshader) adaptado para
// Broke Strike: guantes tacticos oscuros + piel realista, rim/fresnel muy
// reducido para un acabado realista (sin glow cartoon).
shader_type spatial;

uniform vec3 skin_color : source_color;
uniform vec3 extremity_color : source_color;
uniform vec3 nails_color : source_color;
uniform vec3 gloves_color : source_color;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.85;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.18;

float fresnel_glow(float amount, float intensity, float normal_dot_view)
{
	return pow(1.0 - clamp(normal_dot_view, 0.0, 1.0), amount) * intensity;
}


void fragment() {
	vec3 base_color = mix(skin_color, skin_color * extremity_color, COLOR.z);
	ALBEDO.rgb = mix(mix(base_color, nails_color, COLOR.y), gloves_color, COLOR.x);
	float rim = fresnel_glow(4.0, rim_strength, dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO.rgb += ALBEDO.rgb * rim;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.35;
}
