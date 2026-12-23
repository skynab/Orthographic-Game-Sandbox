// Banded ("cel") lighting for world geometry and characters.
// Shadowed areas fall to the lowest band and are lit only by the
// WorldEnvironment's ambient colour, which sets the scene's shadow tint.
shader_type spatial;

uniform vec4 albedo : source_color = vec4(0.7, 0.7, 0.7, 1.0);
uniform sampler2D albedo_texture : source_color, filter_nearest, hint_default_white;
uniform vec2 uv_scale = vec2(1.0);
// Number of light levels, including fully shadowed.
uniform int bands : hint_range(2, 6) = 3;
// Lift for the darkest lit band, so terminator lines aren't pure ambient.
uniform float band_floor : hint_range(0.0, 1.0) = 0.0;
// Per-mesh override colour for hit flashes and attack telegraphs
// (GeometryInstance3D.set_instance_shader_parameter). Alpha = strength.
instance uniform vec4 tint : source_color = vec4(0.0);
// World-space detail for big surfaces (ground): a noise texture sampled by
// world XZ and stepped into a few levels, so patches read as pixel art.
uniform bool world_detail = false;
uniform sampler2D detail_texture : filter_nearest, repeat_enable, hint_default_white;
uniform float detail_scale = 0.08;
uniform float detail_strength = 0.12;
uniform int detail_levels : hint_range(2, 6) = 3;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = albedo.rgb * texture(albedo_texture, UV * uv_scale).rgb;
	if (world_detail) {
		float d = texture(detail_texture, world_position.xz * detail_scale).r;
		float steps = float(detail_levels - 1);
		d = floor(d * steps + 0.5) / steps;
		base *= 1.0 + detail_strength * (d * 2.0 - 1.0);
	}
	ALBEDO = mix(base, tint.rgb, tint.a);
	EMISSION = tint.rgb * tint.a;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	METALLIC = 0.0;
}

void light() {
	float lit = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float steps = float(bands - 1);
	float level = min(floor(lit * float(bands)) / steps, 1.0);
	level = level > 0.0 ? mix(band_floor, 1.0, level) : 0.0;
	// LIGHT_COLOR includes a factor of PI; ALBEDO is applied after this function.
	DIFFUSE_LIGHT += level * LIGHT_COLOR / PI;
}
