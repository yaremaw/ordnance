shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Puts the finished 3D picture on the screen: enlarges it if needed, smooths edges and adds a little sharpness.
// The interface is drawn later and is not touched.
uniform bool smooth_edges = true;
uniform float sharpen = 0.15;

float luma(vec3 c) {
	return dot(c, vec3(0.3, 0.59, 0.11));
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 m = texture(TEXTURE, UV).rgb;
	if (smooth_edges) {
		vec3 ca = texture(TEXTURE, UV + px * vec2(-0.75, -0.75)).rgb;
		vec3 cb = texture(TEXTURE, UV + px * vec2(0.75, -0.75)).rgb;
		vec3 cc = texture(TEXTURE, UV + px * vec2(-0.75, 0.75)).rgb;
		vec3 cd = texture(TEXTURE, UV + px * vec2(0.75, 0.75)).rgb;
		float a = luma(ca);
		float b = luma(cb);
		float c = luma(cc);
		float d = luma(cd);
		float e = luma(m);
		float lo = min(e, min(min(a, b), min(c, d)));
		float hi = max(e, max(max(a, b), max(c, d)));
		if (hi - lo > max(0.05, hi * 0.14)) {
			vec2 dir = vec2((c + d) - (a + b), (a + c) - (b + d));
			float k = 1.0 / (min(abs(dir.x), abs(dir.y)) + max((a + b + c + d) * 0.03, 0.008));
			dir = clamp(dir * k, vec2(-6.0), vec2(6.0)) * px;
			vec3 n1 = 0.5 * (texture(TEXTURE, UV - dir * 0.1667).rgb + texture(TEXTURE, UV + dir * 0.1667).rgb);
			vec3 n2 = n1 * 0.5 + 0.25 * (texture(TEXTURE, UV - dir * 0.5).rgb + texture(TEXTURE, UV + dir * 0.5).rgb);
			float l = luma(n2);
			m = (l < lo || l > hi) ? n1 : n2;
		} else {
			m = max(m + (m - (ca + cb + cc + cd) * 0.25) * sharpen * 4.0, vec3(0.0));
		}
	}
	// sober grading: less colour, softer blacks
	m = mix(vec3(luma(m)), m, 0.9);
	m = m * 0.97 + vec3(0.012, 0.014, 0.018);
	COLOR = vec4(m, 1.0);
}
