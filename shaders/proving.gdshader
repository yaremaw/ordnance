shader_type spatial;
render_mode specular_disabled;
// Plain grey with thin lines every metre and stronger ones every ten, as in a 3D editor.
uniform vec3 tint : source_color = vec3(0.5);
uniform float lines = 1.0;
varying vec3 w;
varying vec3 wn;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = mat3(MODEL_MATRIX) * NORMAL;
}

float grid(vec2 p, float wide) {
	vec2 f = fwidth(p);
	vec2 d = abs(fract(p - 0.5) - 0.5);
	vec2 l = 1.0 - smoothstep(vec2(wide), vec2(wide) + f * 1.5, d);
	float far = 1.0 - smoothstep(0.12, 0.4, max(f.x, f.y)); // lines closer than a few pixels turn into plain grey
	return max(l.x, l.y) * far;
}

void fragment() {
	vec3 n = abs(wn);
	vec2 p = n.y > 0.6 ? w.xz : n.x > n.z ? w.zy : w.xy;
	float g = max(grid(p, 0.008) * 0.16, grid(p * 0.1, 0.002) * 0.34) * lines;
	ALBEDO = tint * (1.0 - g);
	ROUGHNESS = 1.0;
}
