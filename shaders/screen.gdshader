shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Puts the finished 3D picture on the screen: enlarges it if needed, smooths edges, paints it and grades the colours.
// The interface is drawn later and is not touched.
// The illustrated look (user's references, 2026-12-18: between realistic and illustrated 3D, muted colours, thin dark
// contours, slightly painterly surfaces) is made here, on the finished picture, because a copy of the 3D picture or
// its depth costs 6-8 ms on Intel graphics:
// - paint: a soft Kuwahara filter. Each pixel takes the four small squares around it, and the calmer a square is, the
//   more it counts. Texture noise melts into brushed patches of colour, while edges stay crisp.
// - ink: a thin dark line on the dark side of every strong change of brightness, found from the same squares.
uniform bool plain = false;         // the tone curve is still missing, see Landscape.tone()
uniform sampler3D grade : filter_linear, repeat_disable;
uniform bool smooth_edges = true;
uniform bool gathered = false; // edges are smooth already, see gather.gdshader
uniform float sharpen = 0.15;
uniform float colour = -0.45;    // how much more colour the whole picture gets: muted (2026-12-18)
uniform float contrast = 0.1;
uniform float daylight = 2.0;    // brighter, airy daylight as in the references: m * daylight / (1 + m * shoulder)
uniform float shoulder = 0.95;
uniform float olive = 0.5;       // fresh greens turn to the olive and moss of the references
uniform float paint = 0.6;       // share of the painted colour
uniform float reach = 1.0;       // pixels of the picture per step of a brush square, Screen3D sets it
uniform float ink = 0.55;        // darkness of the outlines
uniform vec2 ink_edge = vec2(0.22, 0.6);   // brightness change, relative to the brightness, where a line starts and is full

float luma(vec3 c) {
	return dot(c, vec3(0.3, 0.59, 0.11));
}

// mean and calmness of a brush square: four filtered taps, each the mean of four pixels
vec4 square(sampler2D t, vec2 uv, vec2 r, out float w) {
	vec3 a = texture(t, uv + r * vec2(0.5, 0.5)).rgb;
	vec3 b = texture(t, uv + r * vec2(1.5, 0.5)).rgb;
	vec3 c = texture(t, uv + r * vec2(0.5, 1.5)).rgb;
	vec3 d = texture(t, uv + r * vec2(1.5, 1.5)).rgb;
	vec3 m = (a + b + c + d) * 0.25;
	vec3 v = abs((a * a + b * b + c * c + d * d) * 0.25 - m * m);
	float s = v.r + v.g + v.b + 0.0004;
	w = 1.0 / (s * s);
	return vec4(m, luma(m));
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 whole = texture(TEXTURE, UV);
	vec3 m = whole.rgb;
	vec2 r = px * reach;
	vec3 cl = texture(TEXTURE, UV - vec2(r.x, 0.0)).rgb;   // neighbours, for edges and outlines
	vec3 cr = texture(TEXTURE, UV + vec2(r.x, 0.0)).rgb;
	vec3 cu = texture(TEXTURE, UV - vec2(0.0, r.y)).rgb;
	vec3 cd = texture(TEXTURE, UV + vec2(0.0, r.y)).rgb;
	if (gathered) {
		vec3 a = cl;
		vec3 b = cr;
		vec3 c = cu;
		vec3 d = cd;
		vec3 lo = min(m, min(min(a, b), min(c, d)));
		vec3 hi = max(m, max(max(a, b), max(c, d)));
		m = clamp(m + (m - (a + b + c + d) * 0.25) * 0.7 * (1.0 - whole.a) * (1.0 - paint), // not where something moves,
			 lo - 0.02, hi + 0.02);
	} else if (smooth_edges) {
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
			m = max(m + (m - (ca + cb + cc + cd) * 0.25) * sharpen * 4.0 * (1.0 - paint), vec3(0.0));
		}
	}
	if (paint > 0.0 || ink > 0.0) {
		float wa; float wb; float wc; float wd;
		vec4 qa = square(TEXTURE, UV, r * vec2(-1.0, -1.0), wa);
		vec4 qb = square(TEXTURE, UV, r * vec2(1.0, -1.0), wb);
		vec4 qc = square(TEXTURE, UV, r * vec2(-1.0, 1.0), wc);
		vec4 qd = square(TEXTURE, UV, r * vec2(1.0, 1.0), wd);
		vec3 brushed = (qa.rgb * wa + qb.rgb * wb + qc.rgb * wc + qd.rgb * wd) / (wa + wb + wc + wd);
		m = mix(m, brushed, paint);
		// outline: where colour changes strongly from one pixel to the next and also across the brush squares
		// (so not in the grain of a texture), a thin line on the darker side
		vec3 ex = cr - cl;
		vec3 ey = cd - cu;
		float near_ = luma((cl + cr + cu + cd) * 0.25);
		float fine = sqrt(dot(ex, ex) + dot(ey, ey)) * 0.5 / (near_ + 0.05);
		vec3 sx = qb.rgb + qd.rgb - qa.rgb - qc.rgb;
		vec3 sy = qc.rgb + qd.rgb - qa.rgb - qb.rgb;
		float mid = (qa.a + qb.a + qc.a + qd.a) * 0.25;
		float broad = sqrt(dot(sx, sx) + dot(sy, sy)) * 0.25 / (mid + 0.05);
		float here = luma(whole.rgb);
		float line = smoothstep(ink_edge.x, ink_edge.y, fine) * smoothstep(ink_edge.x * 0.6, ink_edge.y * 0.6, broad)
			* smoothstep(-0.25, 0.25, (near_ - here) / (abs(near_ - here) + 0.01));
		m *= 1.0 - ink * line * vec3(0.92, 0.95, 1.0);
	}
	if (plain) {
		m = texture(grade, clamp(m, 0.0, 1.0) * (31.0 / 32.0) + 0.5 / 32.0).rgb;
	}
	// Grading. A little more contrast; pale colours gain the most, and what is strong already (yellow cranes, signs)
	// hardly any; sunlight is warm and shade a bit cooler.
	m = max(m, vec3(0.0));
	m = clamp(m * daylight / (1.0 + m * shoulder), 0.0, 1.0);
	m = mix(m, m * m * (3.0 - 2.0 * m), contrast);
	float l = luma(m);
	float has = max(m.r, max(m.g, m.b)) - min(m.r, min(m.g, m.b));
	m = mix(vec3(l), m, 1.0 + (colour > 0.0 ? colour * (1.0 - 0.75 * smoothstep(0.15, 0.6, has)) : colour));
	// olive: where green leads, it gives some of its lead to red and loses a little, like old foliage and faded paint
	float lead = max(m.g - max(m.r, m.b), 0.0);
	m += vec3(0.45, -0.35, -0.1) * lead * olive;
	m *= mix(vec3(0.985, 0.995, 1.03), vec3(1.015, 1.003, 0.97), smoothstep(0.1, 0.7, l));
	m = max(m, vec3(0.0)) * 0.985 + vec3(0.006, 0.007, 0.009);
	m += (vec3(0.07, 0.075, 0.085) - m * 0.25) * (1.0 - smoothstep(0.0, 0.28, luma(m)));   // shade keeps its colour, no black crush (user's references, 2026-12-18)
	COLOR = vec4(m, 1.0);
}
