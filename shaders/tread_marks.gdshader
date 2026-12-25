// The tracks the Crawler leaves on the ground (TreadMarks). Banded light as in
// toon.gdshader, so they dim with the ground at dusk and show in the
// headlights. Each mark is a MultiMesh instance with its birth time in
// INSTANCE_CUSTOM.r, its share of `lifetime` in .g and its strength (a share
// of the colour's alpha) in .b; it fades out over the last `fade_time` of its
// life (both scaled by .g).
shader_type spatial;
render_mode depth_draw_never;

uniform vec4 mark_color : source_color = vec4(0.78, 0.13, 0.11, 0.85);
// Seconds since the marks node started, set every frame by TreadMarks.
uniform float now = 0.0;
uniform float lifetime = 30.0;
uniform float fade_time = 8.0;
uniform int bands : hint_range(2, 6) = 3;

varying float life_alpha;

void vertex() {
	float age = now - INSTANCE_CUSTOM.r;
	float life = lifetime * INSTANCE_CUSTOM.g;
	life_alpha = clamp((life - age) / (fade_time * INSTANCE_CUSTOM.g), 0.0, 1.0) * INSTANCE_CUSTOM.b;
}

void fragment() {
	// Tread blocks: each segment is a solid stripe and a fainter one.
	float tread = UV.y < 0.5 ? 1.0 : 0.6;
	ALBEDO = mark_color.rgb;
	ALPHA = mark_color.a * tread * life_alpha;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	METALLIC = 0.0;
}

void light() {
	float lit = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float steps = float(bands - 1);
	float level = min(floor(lit * float(bands)) / steps, 1.0);
	DIFFUSE_LIGHT += level * LIGHT_COLOR / PI;
}
