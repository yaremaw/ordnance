shader_type spatial;
// Windows: UV 0..1 over one opening, UV2.x = columns * 16 + rows (0 = lamp), UV2.y = random number.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float night = 0.0;
varying flat vec3 obj;
varying vec3 wp;

void vertex() {
	obj = MODEL_MATRIX[3].xyz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	float code = floor(UV2.x + 0.5);
	if (code < 0.5) {
		ALBEDO = vec3(0.75, 0.72, 0.62);
		EMISSION = vec3(1.0, 0.74, 0.42) * night * 3.2;
		ROUGHNESS = 0.4;
	} else {
		vec2 grid = vec2(floor(code / 16.0), mod(code, 16.0));
		vec2 q = vec2(UV.x, 1.0 - UV.y) * grid;
		vec2 id = floor(q);
		vec2 f = fract(q);
		vec2 fw = fwidth(q) + 0.0001;
		vec2 b = min(f, 1.0 - f);
		float far = smoothstep(0.35, 0.9, max(fw.x, fw.y));
		float bar = 1.0 - min(smoothstep(0.035, 0.035 + fw.x, b.x), smoothstep(0.035, 0.035 + fw.y, b.y));
		bar = mix(bar, 0.14, far);
		float room = hash(vec3(floor(id.x * 0.5), id.y * 0.3, UV2.y * 7.0) + obj * 0.013);
		float one = hash(vec3(id, UV2.y * 3.0) + obj * 0.017);
		// a hint of the room behind the pane: blinds, a dim ceiling, a dark floor
		float blind = step(0.62, one) * step(1.0 - (one - 0.55) * 1.6, f.y);
		float slat = 0.75 + 0.25 * smoothstep(0.3, 0.7, abs(fract(f.y * 22.0) - 0.5) * 2.0) * (1.0 - far);
		vec3 inside = mix(vec3(0.018, 0.024, 0.028), vec3(0.05, 0.058, 0.06), f.y * one);
		inside = mix(inside, vec3(0.34, 0.33, 0.29) * slat, blind * 0.8);
		float lit = step(0.52, room) * night;
		vec3 lamp = mix(vec3(1.0, 0.72, 0.4), vec3(0.95, 0.92, 0.8), step(0.8, room));
		vec3 glow = lamp * (0.35 + 0.65 * smoothstep(0.1, 1.0, f.y)) * mix(1.0, 0.55 * slat, blind) * (0.75 + 0.5 * one);
		ALBEDO = mix(inside, vec3(0.16, 0.17, 0.175), bar);
		EMISSION = glow * lit * (1.0 - bar) * 1.15;
		ROUGHNESS = mix(0.06, 0.55, bar);
		METALLIC = 0.0;
		SPECULAR = mix(0.95, 0.4, bar);
		// panes are never perfectly in line, so every one mirrors a slightly different piece of sky
		vec3 n = NORMAL + (vec3(one, room, fract(one * 7.3)) - 0.5) * 0.05 * (1.0 - bar);
		NORMAL = normalize(n);
		float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		EMISSION += mix(vec3(0.10, 0.14, 0.18), vec3(0.42, 0.52, 0.6), fr) * (1.0 - night) * (1.0 - bar) * (1.0 - blind * 0.7) * 0.75;
	}
}
