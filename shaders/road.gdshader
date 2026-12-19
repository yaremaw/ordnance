shader_type spatial;
// Every road of the land in one mesh, painted from bottom to top: yards, surfaces, lines. It writes no depth, so the layers
// can lie in one plane without flicker, and all its edges are soft and ragged: the meadow begins where the picture ends.
// Cracks, joints and stones are in the pictures of tools/textures/make_roads.py.
render_mode blend_mix, depth_draw_never;
// UV: metres across (from the middle of the strip), metres along. UV2: kind, half width. COLOR.a: strength of paint.
uniform sampler2DArray road_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // A: how much of it is there
uniform sampler2DArray road_n : filter_linear_mipmap, repeat_enable;   // A normal across, G along, R cavity, B roughness
uniform sampler2DArray road_d : filter_linear_mipmap, repeat_enable;   // the finest grain: R light and dark, GB normal
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying flat vec2 kind;
varying float cloud;

const float ASPHALT = 0.0;
const float PAINT = 1.0;
const float EARTH = 2.0;     // over the cut edges of paved places, UV.x from -1 on them to 1 in the grass
const float CONCRETE = 3.0;
const float DASHES = 4.0;    // 3 m on, 6 m off
const float SHORT = 5.0;     // 1 m on, 1 m off
const float GRAVELLED = 7.0;
const float SLABS = 8.0;
const float LID = 9.0;       // UV.x within the picture, UV2.y its length in metres
const float SPILL = 10.0;    // gravel on a better road, UV.x from 0 where it comes from
const vec3 MEADOW = vec3(0.72, 0.68, 0.5);
const vec2 STRETCH = vec2(6.2, 12.4);   // metres in one picture

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = UV2;
	cloud = textureLod(noise_tex, wp.xz * 0.0016 + TIME * vec2(0.0018, 0.0009), 2.0).r;
}

// share of the pixel covered by a band of this half width
float band(float d, float half_w) {
	float f = max(fwidth(d), 0.0005);
	return clamp((half_w - abs(d)) / f + 0.5, 0.0, 1.0) * min(1.0, 2.0 * half_w / f);
}

float dice(float i) {
	return fract(sin(i * 12.9898) * 43758.5453);
}

// One stretch of a lane: from its own place of the picture, mirrored or turned round. uvl: picture and layer, sg: what the
// mirroring does to the normal (across, along).
void stretch(float id, float k, vec2 base, out vec3 uvl, out vec2 sg) {
	float d = dice(id);
	uvl = vec3(base.x, base.y + floor(dice(id * 1.37 + 7.1) * 40.0) / 40.0 * 3.0, k == ASPHALT ? 0.0 : 2.0);
	sg = vec2(1.0);
	if (d > 0.5) {
		uvl.x = 1.0 - uvl.x;
		sg.x = -1.0;
	}
	if (k == ASPHALT && fract(d * 7.0) > 0.5) {
		uvl.z = 1.0;
	} else if (fract(d * 11.0) > 0.5) {
		uvl.y = -uvl.y;
		sg.y = -1.0;
	}
}

void fragment() {
	float k = floor(kind.x + 0.5);
	float x = UV.x;
	float y = UV.y;
	vec2 p = wp.xz;
	float dist = length(VERTEX);
	vec4 m = texture(noise_tex, p * vec2(0.031, 0.027));
	bool lane = kind.y < 50.0;                      // a stretch of road, not an open place
	vec2 turned = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8);
	vec2 uv = turned / STRETCH;
	float layer = 5.0;
	float hand = 1.0;                               // -1: the picture lies the other way round
	float part = 0.0;
	float back = 1.0;
	if (k == ASPHALT || k == GRAVELLED || k == SLABS) {
		if (lane) {
			uv = vec2(x / (kind.y * 2.0) + 0.5, y / STRETCH.y * (3.1 / kind.y));
			part = floor(uv.y);
		}
		layer = k == ASPHALT ? (lane ? 0.0 : 5.0) : (k == SLABS ? 3.0 : (lane ? 2.0 : 6.0));
	} else if (k == EARTH) {
		layer = 4.0;
	} else if (k == LID) {
		uv = vec2(x, y / kind.y * 0.25);
		layer = 7.0;
	} else if (k == SPILL) {
		uv = vec2(x, 0.505 + 0.49 * abs(fract(y / 12.4) * 2.0 - 1.0));
		layer = 7.0;
	}
	// the 3D picture has fewer pixels than the window and several of them are put together, so finer detail still shows
	vec2 gx = dFdx(uv) * 0.6;
	vec2 gy = dFdy(uv) * 0.6;
	vec2 fx = dFdx(turned) * 0.2;
	vec2 fy = dFdy(turned) * 0.2;
	vec4 c;
	vec4 n;
	vec2 lean;
	if (lane && (k == ASPHALT || k == GRAVELLED)) {
		// Stretches of the picture, each from another place of it and mirrored by chance. Where one ends the next one runs
		// out over it along a ragged line, the cracks and stones of either standing over the plain surface of the other.
		float tb = uv.y + (texture(noise_tex, p * 0.083).b - 0.5) * 0.32 + (texture(noise_tex, p * 0.29).g - 0.5) * 0.1;
		float own = floor(tb);
		float f = tb - own;
		float seam = f < 0.5 ? f : f - 1.0;             // pictures from the nearest seam, below 0 before it
		vec3 ua;
		vec2 sa;
		stretch(own, k, uv, ua, sa);
		c = textureGrad(road_c, ua, gx, gy);
		n = textureGrad(road_n, ua, gx, gy);
		lean = vec2(n.a * 2.0 - 1.0, 1.0 - n.g * 2.0) * sa;
		const float ZONE = 0.09;
		if (abs(seam) < ZONE) {
			vec3 ub;
			vec2 sb;
			stretch(own + (seam < 0.0 ? 1.0 : -1.0), k, uv, ub, sb);
			vec4 c2 = textureGrad(road_c, ub, gx, gy);
			vec4 n2 = textureGrad(road_n, ub, gx, gy);
			float s = smoothstep(0.0, ZONE, abs(seam));
			float keep = clamp(0.5 + 0.5 * s + (c.a - c2.a) * 0.6 * (1.0 - s) + (c2.r + c2.g - c.r - c.g) * 0.9 * (1.0 - s), 0.0, 1.0);
			keep = smoothstep(0.0, 1.0, keep);
			c = mix(c2, c, keep);
			n = mix(n2, n, keep);
			lean = mix(vec2(n2.a * 2.0 - 1.0, 1.0 - n2.g * 2.0) * sb, lean, keep);
		}
		layer = ua.z;
	} else {
		if (lane && k == SLABS) {   // slabs end in a straight joint anyway: whole ones, no stretch like the one before
			float d = dice(part);
			if (d > 0.5) {
				uv.x = 1.0 - uv.x;
				hand = -1.0;
			}
			if (fract(d * 11.0) > 0.5) {
				uv.y = -uv.y;
				back = -1.0;
			}
		}
		c = textureGrad(road_c, vec3(uv, layer), gx, gy);
		n = textureGrad(road_n, vec3(uv, layer), gx, gy);
		lean = vec2(n.a * 2.0 - 1.0, 1.0 - n.g * 2.0) * vec2(hand, back);   // across, along
	}
	float near = 1.0 - smoothstep(60.0, 220.0, dist);
	vec4 w = lane || k == EARTH ? texture(noise_tex, p * 0.21) : vec4(0.5);
	float out_ = abs(x) / kind.y + (w.g - 0.5) * 0.14 + (w.a - 0.5) * 0.1;   // across, with a ragged edge
	vec3 col = c.rgb;
	float alpha = 1.0;
	float grassy = smoothstep(0.015, 0.07, c.g - max(c.b, c.r * 0.9));   // blades in the pictures get the colour of the meadow
	float rough = n.b;
	float hollow = mix(1.0, 0.45 + 0.75 * n.r, 0.35 + 0.65 * near);
	float soft = 0.84 + 0.32 * m.r;                 // large light and dark places, so that no picture is seen twice
	if (dist < 45.0 && k != PAINT && k != DASHES && k != SHORT && k != LID) {
		float close = 1.0 - smoothstep(15.0, 45.0, dist);
		vec3 f = textureGrad(road_d, vec3(turned * 0.33, k == SLABS ? 2.0 : (k == ASPHALT || k == CONCRETE ? 0.0 : 1.0)), fx, fy).rgb - 0.5;
		col *= 1.0 + f.r * 1.5 * close;
		lean += f.gb * 0.9 * close;
	}
	if (k == ASPHALT || k == CONCRETE) {
		col *= 0.84;
	}
	if (k == ASPHALT) {
		col *= mix(vec3(1.0), vec3(1.07, 1.02, 0.93), smoothstep(0.42, 0.7, m.g));
		if (lane) {   // no dirty edge where another road or a yard begins
			alpha = c.a * (1.0 - (1.0 - smoothstep(0.8, 1.0, COLOR.a)) * smoothstep(0.8, 0.88, out_));
		}
	} else if (k == GRAVELLED) {
		col *= mix(vec3(0.86, 0.84, 0.79), vec3(0.8, 0.8, 0.77), smoothstep(0.35, 0.65, m.g)) * mix(vec3(1.0), MEADOW, grassy);
		if (lane) {   // no grass at its edge where another road comes in
			float open = 1.0 - smoothstep(0.8, 1.0, COLOR.a);
			alpha = c.a * (1.0 - open * smoothstep(0.72, 0.84, out_));
		}
	} else if (k == SLABS) {
		soft = 0.88 + 0.2 * m.r;
		if (lane) {
			alpha = c.a;   // where a road or a yard meets it, the slabs end in a straight line
			alpha = mix(step(abs(x), kind.y * 0.93), alpha, smoothstep(0.3, 0.9, COLOR.a));
			col = mix(col, vec3(0.09, 0.07, 0.045), 0.75 * smoothstep(0.05, 0.015, COLOR.r) * step(COLOR.r, 0.999));
		}
		col *= 0.86;
	} else if (k == EARTH) {
		col *= mix(vec3(1.0), MEADOW, grassy);
		alpha = smoothstep(0.1, 0.5, 1.0 - abs(x) + (w.g - 0.5) * 1.5 + (w.a - 0.5) * 0.8 + (m.g - 0.5) * 0.8 - 0.1) * smoothstep(1.0, 0.8, abs(x)) * COLOR.a;
	} else if (k == CONCRETE) {
		soft *= 0.97;
	} else if (k == LID || k == SPILL) {
		alpha = c.a;
		if (k == SPILL) {
			alpha *= smoothstep(0.0, 2.2, min(y, kind.y - y) + (m.b - 0.5) * 1.5);
		}
	} else {
		col = COLOR.rgb * 1.5;
		alpha = band(x, kind.y);
		if (k == DASHES) {
			alpha *= band(abs(fract(y / 9.0) - 0.5) * 9.0, 1.5);
		} else if (k == SHORT) {
			alpha *= band(abs(fract(y / 2.0) - 0.5) * 2.0, 0.5);
		}
		// thin paint: it is worn off the stones first, and where cracks are
		float grain = texture(noise_tex, p.yx * 0.17).g;
		alpha *= mix(0.72, smoothstep(0.1, 0.42, grain * 0.75 + n.r * 0.25 + (m.b - 0.5) * 0.4), 0.3 + 0.7 * near) * COLOR.a * 0.92;
		if (k == PAINT && kind.y < 0.06) {   // the lines along the edges are gone in many places
			alpha *= smoothstep(0.36, 0.56, texture(noise_tex, p * 0.083).g * 0.6 + grain * 0.4);
		}
		lean *= 0.5;
		rough = 0.6;
	}
	if (lane && (k == ASPHALT || k == GRAVELLED || k == SLABS)) {   // the meadow bites into the picture here and there
		float bite = smoothstep(0.0, 0.22, kind.y - abs(x) + (w.g - 0.5) * 0.9 + (w.a - 0.5) * 0.5 - 0.12);
		alpha *= mix(1.0, bite, smoothstep(0.8, 1.0, COLOR.a));
		if (k != SLABS) {   // one surface runs out over the other in patches
			alpha *= smoothstep(0.0, 0.3, COLOR.r * 1.5 - 0.1 + min(0.0, COLOR.r - 1.0) * ((w.g - 0.5) * 2.0 + (w.a - 0.5) * 1.4 + (n.r - 0.5) * 0.5));
		}
	}
	ALBEDO = col * hollow * soft * mix(0.72, 1.06, smoothstep(0.36, 0.6, cloud)) * 0.66;
	ALPHA = alpha * (1.0 - smoothstep(700.0, 900.0, abs(wp.z)));   // it does not climb the mountains
	vec3 up = NORMAL;
	if (near > 0.0) {
		vec3 across = vec3(0.0);
		vec3 along = vec3(0.0);
		if (lane && k != CONCRETE) {   // the directions across and along the road as they lie on the screen
			vec3 ex = dFdx(VERTEX);
			vec3 ey = dFdy(VERTEX);
			float side = sign(dot(cross(ex, ey), up));
			vec3 vx = cross(ey, up) * side;
			vec3 vy = cross(up, ex) * side;
			across = normalize(vx * dFdx(x) + vy * dFdy(x) + 1e-9);
			along = normalize(vx * dFdx(y) + vy * dFdy(y) + 1e-9);
		} else {
			across = (VIEW_MATRIX * vec4(0.8, 0.0, -0.6, 0.0)).xyz;
			along = (VIEW_MATRIX * vec4(0.6, 0.0, 0.8, 0.0)).xyz;
		}
		up += (across * lean.x + along * lean.y) * 1.25 * near;
	}
	NORMAL = normalize(up);
	ROUGHNESS = clamp(rough, 0.08, 1.0);
	SPECULAR = 0.35;
}
