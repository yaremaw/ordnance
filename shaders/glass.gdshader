shader_type spatial;
// Windows: UV 0..1 over one opening, UV2.x = columns * 16 + rows (0 = lamp), UV2.y = random number.
// Every opening is one window: behind its glass lies a room drawn by tracing the view into a box (floor, walls,
// ceiling, a lamp), so the window has depth; a blind or curtains belong to the whole window. The glass mirrors the
// sky, the forest line and the yard, more at a slant than straight on, and the sun leaves a sharp glint.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float night = 0.0;
uniform vec3 sky_low : source_color = vec3(0.67, 0.75, 0.81);
uniform vec3 sky_high : source_color = vec3(0.16, 0.32, 0.56);
uniform float daylight = 1.0;
varying float pane;
varying flat vec3 obj;
varying vec3 wp;

void vertex() {
	pane = floor(UV2.x + 0.5) < 0.5 ? 0.0 : 1.0;
	obj = MODEL_MATRIX[3].xyz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

// what the glass mirrors in direction r
vec3 world_in(vec3 r) {
	float a = atan(r.z, r.x);
	float ridge = 0.03 + 0.11 * texture(noise_tex, vec2(a * 0.9, 0.37)).r + 0.04 * texture(noise_tex, vec2(a * 5.0, 0.71)).g;
	vec3 sky = mix(sky_low, sky_high, smoothstep(0.05, 0.7, r.y));
	vec3 woods = vec3(0.03, 0.045, 0.03) * (0.6 + 0.8 * texture(noise_tex, vec2(a * 12.0, r.y * 6.0)).b);
	vec3 ground = sky_low * vec3(0.5, 0.48, 0.4);
	vec3 w = mix(ground, woods, smoothstep(-0.25, -0.02, r.y));
	return mix(w, sky, smoothstep(ridge - 0.01, ridge + 0.01, r.y));
}

void fragment() {
	float code = floor(UV2.x + 0.5);
	if (code < 0.5) {
		ALBEDO = vec3(0.75, 0.72, 0.62);
		EMISSION = vec3(1.0, 0.74, 0.42) * night * 3.2;
		ROUGHNESS = 0.4;
	} else {
		// the frame of this opening in the world: metres per unit of UV across (t) and up (b)
		vec2 uv = vec2(UV.x, 1.0 - UV.y);
		vec3 dpx = dFdx(wp), dpy = dFdy(wp);
		vec2 dux = dFdx(uv), duy = dFdy(uv);
		float det = dux.x * duy.y - dux.y * duy.x;
		vec3 t = (dpx * duy.y - dpy * dux.y) / det;
		vec3 b = (dpy * dux.x - dpx * duy.x) / det;
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float w = clamp(length(t), 0.3, 30.0);
		float h = clamp(length(b), 0.3, 30.0);
		vec3 tn = t / max(length(t), 1e-4);
		vec3 bn = b / max(length(b), 1e-4);
		vec3 corner = wp - t * uv.x - b * uv.y;
		float one = hash(floor(corner * 2.0 + 0.5) * 0.37 + UV2.y * 5.0);   // one number for the whole window
		float two = fract(one * 13.7 + 0.31);
		bool hall = w > 2.6 || h > 3.2;

		// the glazing bars
		vec2 grid = vec2(floor(code / 16.0), mod(code, 16.0));
		vec2 q = uv * grid;
		vec2 f = fract(q);
		vec2 fw = fwidth(q) + 0.0001;
		vec2 e = min(f, 1.0 - f);
		float bw = hall ? 0.03 : 0.045;
		float far = smoothstep(0.35, 0.9, max(fw.x, fw.y));
		float bar = 1.0 - min(smoothstep(bw, bw + fw.x, e.x), smoothstep(bw, bw + fw.y, e.y));
		float rim = 1.0 - min(smoothstep(0.02, 0.02 + fwidth(uv.x), min(uv.x, 1.0 - uv.x)), smoothstep(0.02, 0.02 + fwidth(uv.y), min(uv.y, 1.0 - uv.y)));
		bar = mix(max(bar, rim), 0.12, far);

		// the room: the view ray from the glass into a box behind it
		vec3 vd = normalize(wp - CAMERA_POSITION_WORLD);
		vec3 rd = vec3(dot(vd, tn), dot(vd, bn), max(dot(vd, -wn), 0.05));
		vec3 ro = vec3(uv.x * w, uv.y * h, 0.0);
		float depth = hall ? 14.0 : 3.6;
		vec2 lo = hall ? vec2(-6.0, -1.0) : vec2(-0.9, -0.95);   // the room is wider than the window and its floor below the sill
		vec2 hi = hall ? vec2(w + 6.0, h + 4.0) : vec2(w + 0.9, h + 0.5);
		vec3 tx = vec3(((rd.x > 0.0 ? hi.x : lo.x) - ro.x) / rd.x, ((rd.y > 0.0 ? hi.y : lo.y) - ro.y) / rd.y, depth / rd.z);
		float hit = min(tx.x, min(tx.y, tx.z));
		vec3 p = ro + rd * hit;
		float k = p.z / depth;   // how far in
		vec3 wall = hall ? vec3(0.2, 0.2, 0.19) : mix(vec3(0.34, 0.31, 0.25), vec3(0.24, 0.28, 0.27), two);
		vec3 room;
		if (hit == tx.z) {   // the back wall, with a door or a cupboard in some rooms
			room = wall * 0.75;
			float thing = step(abs(p.x - w * (0.2 + 0.6 * two)), hall ? 2.5 : 0.45) * step(p.y, hall ? 4.0 : 1.6);
			room = mix(room, vec3(0.12, 0.09, 0.07), thing * 0.8);
		} else if (hit == tx.y) {
			room = rd.y > 0.0 ? vec3(0.42, 0.41, 0.38) * (1.0 - 0.3 * k) : vec3(0.075, 0.07, 0.065) * (0.94 + 0.06 * step(0.08, fract(p.x * 6.0)));
		} else {
			room = wall * (0.9 - 0.25 * k);
		}
		room *= mix(1.0, 0.5, smoothstep(0.0, 1.0, k));   // daylight fades deeper in
		float lamp = step(0.45, one);
		vec3 lampc = mix(vec3(1.0, 0.78, 0.5), vec3(0.9, 0.95, 1.0), step(0.75, one));
		vec3 day = room * (0.45 + 0.15 * one) * daylight;
		vec3 nite = room * lampc * lamp * 1.6 * (1.0 - 0.5 * k);
		// a blind pulled down part of the way, or curtains at the sides, for the whole window
		float down = step(0.55, two) * (0.15 + 0.7 * fract(one * 7.1));
		float blind = step(1.0 - down, uv.y);
		float slat = 0.8 + 0.2 * smoothstep(0.25, 0.75, abs(fract(uv.y * h * 18.0) - 0.5) * 2.0) * (1.0 - far);
		float cur = hall ? 0.0 : step(two, 0.3) * (1.0 - step(0.16, min(uv.x, 1.0 - uv.x)));
		vec3 cloth = mix(vec3(0.56, 0.54, 0.48), vec3(0.46, 0.4, 0.33), step(0.8, two));   // mostly pale blinds and curtains
		vec3 inner = mix(day, cloth * 0.4 * daylight * slat, blind * 0.92);
		inner = mix(inner, cloth * 0.35 * daylight * (0.8 + 0.2 * sin(uv.x * 90.0)), cur * 0.9);
		vec3 innern = mix(nite, cloth * lampc * lamp * 0.7, max(blind, cur) * 0.9);
		float dark = smoothstep(0.5, 0.95, night);

		// the glass: dust in the corners, a slightly wavy surface, and what it mirrors
		float dust = clamp(smoothstep(0.35, 0.0, f.y) * 0.4 + texture(noise_tex, wp.xz * 0.05 + wp.y * 0.07).g * 0.5 - 0.3, 0.0, 1.0) * (1.0 - far);
		vec2 id = floor(q);
		float tilt = hash(vec3(id, one * 9.0));
		vec3 n = normalize(wn + (tn * (tilt - 0.5) + bn * (fract(tilt * 5.3) - 0.5)) * 0.03);
		vec3 r = reflect(vd, n);
		float c = clamp(dot(n, -vd), 0.0, 1.0);
		float fr = 0.06 + 0.94 * pow(1.0 - c, 5.0);
		vec3 mirror = world_in(r) * daylight * 1.7;
		vec3 glass = mix(inner + innern * dark, mirror, fr) * (1.0 - dust * 0.25) + vec3(0.03, 0.03, 0.028) * dust * daylight;

		float frame_shadow = 1.0 - 0.35 * smoothstep(0.12, 0.0, 1.0 - f.y) * (1.0 - far);   // the bar above throws a little shade on the glass
		ALBEDO = mix(vec3(0.0), vec3(0.17, 0.175, 0.17), bar);
		EMISSION = glass * frame_shadow * (1.0 - bar);
		ROUGHNESS = mix(0.05, 0.6, bar);
		METALLIC = 0.0;
		SPECULAR = 0.0;
		NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(n, 0.0)).xyz, 1.0 - bar));
	}
}


void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	if (pane > 0.5) {   // the sun in the glass: small and sharp
		vec3 hv = normalize(LIGHT + VIEW);
		float fr = 0.04 + 0.96 * pow(1.0 - clamp(dot(hv, VIEW), 0.0, 1.0), 5.0);
		SPECULAR_LIGHT += pow(clamp(dot(NORMAL, hv), 0.0, 1.0), 900.0) * 60.0 * fr * ATTENUATION * LIGHT_COLOR;
	}
}
