shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Foliage cards. Normals come from the model and describe the round crown, not the card.
uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float gust = 1.0;
varying vec3 vn;
varying vec3 tone;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	vec2 m = texture(noise_tex, o.xz * 0.007).rg;
	tone = mix(vec3(0.86, 1.0, 0.82), vec3(1.16, 1.02, 0.74), clamp(m.r * 1.3 - 0.35 + (h - 0.5) * 0.5, 0.0, 1.0)) * (0.82 + 0.3 * h);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.1 + w.x * 0.12 + w.z * 0.09;
	float s = (sin(t) * 0.5 + sin(t * 2.7 + UV2.y * 6.0) * 0.3) * UV2.x * gust;
	VERTEX += vec3(s * 0.07, 0.0, s * 0.05);
	vn = normalize((MODELVIEW_NORMAL_MATRIX * NORMAL));
}

void fragment() {
	vec4 t = texture(leaves, UV);
	vec2 d = fwidth(UV * 1024.0);
	float a = t.a * (1.0 + max(0.0, log2(max(d.x, d.y))) * 0.45); // keeps far crowns dense
	if (a < 0.42) {
		discard;
	}
	float ao = pow(COLOR.r, 2.0);
	NORMAL = normalize(vn);
	vec3 c = t.rgb * tone * ao;
	ALBEDO = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.66) * vec3(0.6, 0.64, 0.62);
	BACKLIGHT = vec3(0.035, 0.05, 0.015) * ao;
	ROUGHNESS = 0.9;
}
