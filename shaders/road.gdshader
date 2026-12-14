shader_type spatial;
// Every road of the land in one mesh, painted from bottom to top: shoulder, concrete, asphalt, kerbs, lines.
// It writes no depth, so the layers can lie in one plane without flicker, and its edges can be soft.
render_mode blend_mix, depth_draw_never;
// UV: metres across (from the middle of the strip), metres along. UV2: kind, half width. COLOR.a: strength of the wheel tracks.
uniform sampler2DArray land_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray land_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying flat vec2 kind;

const float ASPHALT = 0.0;
const float PAINT = 1.0;
const float SHOULDER = 2.0;
const float CONCRETE = 3.0;
const float DASHES = 4.0;    // 3 m on, 6 m off
const float SHORT = 5.0;     // 1 m on, 1 m off
const float KERB = 6.0;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = UV2;
}

// share of the pixel covered by a band of this half width
float band(float d, float half_w) {
	float f = max(fwidth(d), 0.0005);
	return clamp((half_w - abs(d)) / f + 0.5, 0.0, 1.0) * min(1.0, 2.0 * half_w / f);
}

void fragment() {
	float k = floor(kind.x + 0.5);
	float x = UV.x;
	float y = UV.y;
	vec2 p = wp.xz;
	float dist = length(VERTEX);
	float layer = (k == SHOULDER || k == CONCRETE || k == KERB) ? 3.0 : 4.0;
	// two turned copies of the texture, so that its tiles do not show along a straight road
	vec2 q = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) / 5.3;
	float turn = smoothstep(0.42, 0.58, texture(noise_tex, p * 0.057).b);
	vec4 c = mix(texture(land_c, vec3(p / 4.0, layer)), texture(land_c, vec3(q, layer)), turn);
	vec4 n = mix(texture(land_n, vec3(p / 4.0, layer)), texture(land_n, vec3(q, layer)), turn);
	vec4 m = texture(noise_tex, p * vec2(0.031, 0.027));
	vec4 s = texture(noise_tex, p.yx * 0.17);
	float cloud = texture(noise_tex, p * 0.0016 + TIME * vec2(0.0018, 0.0009)).r;
	float fine = 1.0 - smoothstep(60.0, 220.0, dist);
	float alpha = 1.0;
	float rough = c.a;
	vec3 col;
	if (k == ASPHALT) {
		col = c.rgb * COLOR.rgb * 2.0 * mix(0.6, 1.0, n.b);
		// wheels polish two bands in each lane, oil darkens the strip between them
		float lane = abs(abs(x) - kind.y * 0.5);
		float wheel = exp(-pow((lane - 0.82) / 0.3, 2.0));
		float oil = exp(-pow(lane / 0.34, 2.0));
		float wear = COLOR.a * (0.65 + 0.7 * m.b);
		col *= 1.0 + (0.1 * wheel - 0.17 * oil) * wear;
		rough -= 0.1 * wheel * wear;
		// repairs and sealed cracks, in large soft patches
		col *= 0.9 + 0.2 * smoothstep(0.4, 0.6, m.r);
		float crack = abs(texture(noise_tex, p * 0.043 + s.rg * 0.012).g - 0.5);
		col *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, 0.007, crack)) * fine * smoothstep(0.5, 0.62, m.a);
		// the edge breaks off a little and collects dust
		float edge = kind.y - abs(x);
		col = mix(col, c.rgb * vec3(0.8, 0.75, 0.66) * 1.5, 0.35 * (1.0 - smoothstep(0.1, 0.9, edge + (s.b - 0.5) * 0.8)));
		alpha = smoothstep(0.0, 0.16, edge - (s.r - 0.35) * 0.3);
	} else if (k == SHOULDER) {
		// gravel that gets thinner towards the grass; x runs from 0 at the road to 1 outside
		col = c.rgb * COLOR.rgb * 1.9 * mix(0.55, 1.05, n.b);
		float t = x + (s.g - 0.5) * 0.75 + (m.g - 0.5) * 0.5;
		alpha = (1.0 - smoothstep(0.42, 0.95, t)) * 0.94;
	} else if (k == CONCRETE || k == KERB) {
		float grit = mix(1.0, 0.72 + 0.5 * dot(c.rgb, vec3(0.6)), 0.55 * fine);
		col = COLOR.rgb * grit * (0.86 + 0.22 * s.r) * (0.88 + 0.24 * m.r);
		float gap = k == KERB ? 1.0 : 4.6;
		float joint = abs(fract(y / gap) - 0.5) * gap;
		col *= 1.0 - 0.42 * band(gap * 0.5 - joint, 0.03);
		if (k == KERB) { // bright upper edge, dark gutter beside the asphalt; x is 0 at the asphalt
			col *= mix(0.62, 1.12, smoothstep(0.02, 0.13, x));
			alpha = clamp((kind.y - x) / max(fwidth(x), 0.0005) + 0.5, 0.0, 1.0);
		} else {
			col *= 1.0 - 0.18 * smoothstep(0.45, 0.6, m.b);
			alpha = clamp((kind.y - abs(x)) / max(fwidth(x), 0.0005) + 0.5, 0.0, 1.0);
		}
		n = vec4(0.5, 0.5, 1.0, 0.5);
		rough = 0.82;
	} else {
		col = COLOR.rgb * (0.8 + 0.3 * s.r);
		alpha = band(x, kind.y);
		if (k == DASHES) {
			alpha *= band(abs(fract(y / 9.0) - 0.5) * 9.0, 1.5);
		} else if (k == SHORT) {
			alpha *= band(abs(fract(y / 2.0) - 0.5) * 2.0, 0.5);
		}
		// paint wears off along the aggregate
		alpha *= mix(0.8, smoothstep(0.22, 0.46, s.g + 0.12 + n.a * 0.18), 0.35 + 0.65 * fine) * COLOR.a;
		rough = 0.6;
	}
	col *= (0.84 + 0.32 * m.r) * mix(0.72, 1.06, smoothstep(0.36, 0.6, cloud));
	ALBEDO = mix(vec3(dot(col, vec3(0.33))), col, 0.6) * vec3(0.6, 0.585, 0.56);
	ALPHA = alpha;
	vec2 nn = n.rg * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(nn.x, 0.0, -nn.y, 0.0)).xyz);
	ROUGHNESS = clamp(rough - 0.12 * smoothstep(0.5, 0.75, m.g), 0.2, 1.0);
	SPECULAR = 0.35;
}
