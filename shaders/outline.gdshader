// Full-screen post-process: 1-pixel outlines from the depth and normal buffers.
// Lives on a 2x2 QuadMesh parented to the camera. Needs the Forward+ renderer
// (the normal-roughness buffer isn't available in Mobile/Compatibility).
//
// Depth edges (silhouettes) darken the pixel nearest the camera.
// Normal edges (creases on one surface) brighten, like a rim highlight.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_texture : hint_normal_roughness_texture, filter_nearest, repeat_disable;

uniform bool enabled = true;
// Minimum depth jump in world units that counts as a silhouette.
uniform float depth_threshold = 0.3;
// Minimum summed normal difference that counts as a crease.
uniform float normal_threshold = 0.5;
uniform float outline_darken : hint_range(0.0, 1.0) = 0.55;
uniform float highlight_brighten : hint_range(0.0, 1.0) = 0.3;

void vertex() {
	// Cover the whole screen at the near plane, whatever the camera does.
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float linear_depth(vec2 uv, mat4 inv_projection) {
	float raw = texture(depth_texture, uv).r;
	vec4 view = inv_projection * vec4(uv * 2.0 - 1.0, raw, 1.0);
	return -view.z / view.w;
}

vec3 view_normal(vec2 uv) {
	return normalize(texture(normal_texture, uv).xyz * 2.0 - 1.0);
}

void sample_neighbor(vec2 uv, float depth, vec3 normal, mat4 inv_projection,
		inout float depth_edge, inout float normal_edge) {
	float neighbor_depth = linear_depth(uv, inv_projection);
	float depth_diff = neighbor_depth - depth;
	// Positive only when the neighbour is farther away, so the line lands
	// on the near side and stays one pixel wide.
	depth_edge = max(depth_edge, step(depth_threshold, depth_diff));

	vec3 neighbor_normal = view_normal(uv);
	// Bias toward one side of the crease, again to keep lines one pixel wide.
	float side = smoothstep(-0.01, 0.01, dot(normal - neighbor_normal, vec3(1.0)));
	float same_surface = 1.0 - step(depth_threshold, abs(depth_diff));
	normal_edge += distance(normal, neighbor_normal) * side * same_surface;
}

void fragment() {
	vec3 color = texture(screen_texture, SCREEN_UV).rgb;
	if (enabled) {
		vec2 px = 1.0 / VIEWPORT_SIZE;
		float depth = linear_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
		vec3 normal = view_normal(SCREEN_UV);
		float depth_edge = 0.0;
		float normal_edge = 0.0;
		sample_neighbor(SCREEN_UV + vec2(px.x, 0.0), depth, normal, INV_PROJECTION_MATRIX, depth_edge, normal_edge);
		sample_neighbor(SCREEN_UV - vec2(px.x, 0.0), depth, normal, INV_PROJECTION_MATRIX, depth_edge, normal_edge);
		sample_neighbor(SCREEN_UV + vec2(0.0, px.y), depth, normal, INV_PROJECTION_MATRIX, depth_edge, normal_edge);
		sample_neighbor(SCREEN_UV - vec2(0.0, px.y), depth, normal, INV_PROJECTION_MATRIX, depth_edge, normal_edge);

		if (depth_edge > 0.0) {
			color *= 1.0 - outline_darken;
		} else if (normal_edge > normal_threshold) {
			color *= 1.0 + highlight_brighten;
		}
	}
	ALBEDO = color;
}
