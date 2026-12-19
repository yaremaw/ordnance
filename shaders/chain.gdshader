shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Guide lines of the flow of goods (ChainView). They keep their width on the screen, and light runs along them towards
// the receiver. NORMAL: to the side, UV: side -1..1 and metres along, UV2.x: which of several lines beside each other.

uniform float width = 0.0026;      // half of it, per metre of distance
uniform float gap = 28.0;          // metres from one light to the next

varying float far;

void vertex() {
	far = distance(CAMERA_POSITION_WORLD, VERTEX);
	float h = clamp(far * width, 0.16, 2.2);
	VERTEX += NORMAL * h * (UV.x * 2.2 + UV2.x * 2.6);
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	float a = abs(UV.x) * 2.2;
	float core = 1.0 - smoothstep(0.75, 1.05, a);
	float halo = pow(max(0.0, 1.0 - a / 2.2), 2.0) * 0.45;
	float g = gap * clamp(far / 130.0, 0.5, 3.0);
	float run = fract(UV.y / g - TIME * 0.42);
	float light = smoothstep(0.35, 0.97, run) * (1.0 - smoothstep(0.97, 1.0, run));
	ALBEDO = mix(COLOR.rgb, vec3(1.0, 0.97, 0.88), light * core * 0.55);
	ALPHA = COLOR.a * max(core * (0.62 + 0.38 * light), halo * (0.6 + 0.6 * light));
}
