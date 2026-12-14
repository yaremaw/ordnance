shader_type spatial;
// Light that runs along a road piece when it has been built. UV.y: 0 at the start, 1 at the end.
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled;
uniform float t = 0.0;

void fragment() {
	float front = t * 1.6 - UV.y;
	float a = smoothstep(0.0, 0.03, front) * (1.0 - smoothstep(0.05, 0.55, front));
	ALBEDO = vec3(0.62, 0.74, 0.9);
	ALPHA = a * (0.35 + 0.65 * smoothstep(0.75, 1.0, abs(UV.x)));
}
