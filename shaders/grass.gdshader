shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Tufts around the camera focus. One fixed field of instances is wrapped around the focus, so nothing runs on the CPU.
uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D wear_tex : filter_linear, repeat_disable;
uniform vec2 focus;
uniform float span = 90.0;
uniform vec2 half_size = vec2(300.0, 220.0);
uniform sampler2D coast_tex : filter_linear, repeat_disable; // R: x of the water line over z
varying vec3 tone;
varying vec3 vn;

void vertex() {
	vec2 o = MODEL_MATRIX[3].xz;
	vec2 p = focus + mod(o - focus + span * 0.5, span) - span * 0.5;
	vec2 mask = texture(wear_tex, p / (half_size * 2.0) + 0.5).rg;
	float wear = mask.r;
	vec4 n = textureLod(noise_tex, p * 0.023, 0.0);
	float d = length(p - focus) / (span * 0.5);
	float k = (1.0 - smoothstep(0.65, 1.0, d)) * (1.0 - smoothstep(0.05, 0.3, wear)) * smoothstep(0.3, 0.62, n.g);
	vec2 e = half_size - abs(p);
	k *= step(1.0, min(e.x, e.y)) * step(p.x, texture(coast_tex, vec2(p.y / (half_size.y * 2.0) + 0.5, 0.5)).r - 16.0);
	k *= 1.0 - 0.6 * mask.g;
	vec3 v = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz * k * (0.45 + span * 0.0062);
	float t = TIME * 1.4 + p.x * 0.2 + p.y * 0.13;
	v.xz += vec2(sin(t), sin(t * 1.3 + 1.0)) * 0.05 * max(0.0, v.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(vec3(p.x, 0.0, p.y) + v, 1.0)).xyz;
	tone = mix(vec3(0.8, 0.92, 0.66), vec3(0.98, 0.96, 0.72), smoothstep(0.35, 0.7, n.r));
	vn = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	vec4 t = texture(leaves, UV);
	if (t.a < 0.35) {
		discard;
	}
	NORMAL = vn;
	vec3 c = mix(vec3(dot(t.rgb, vec3(0.3, 0.6, 0.1))), t.rgb, 0.62) * vec3(1.06, 0.98, 0.9);
	ALBEDO = c * tone * 1.12 * mix(0.75, 0.3, smoothstep(0.6, 1.0, UV.y));
	BACKLIGHT = vec3(0.05, 0.06, 0.02);
	ROUGHNESS = 1.0;
}
