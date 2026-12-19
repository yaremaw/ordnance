shader_type spatial;
render_mode cull_disabled, specular_disabled, skip_vertex_transform;
// Clumps of solid blades, see GrassMesh and GrassField. No texture in the fragment part and nothing see-through: a blade
// costs as little as the ground behind it, and hides it. COLOR: tone of the clump, and in A the kind of plant
// plus the rank. Clumps with a high rank shrink away first with the distance, so grass thins out without a jump and
// GrassField can leave them out. In the same way single blades shrink before a mesh with fewer of them takes over.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 reach = vec4(45.0, 80.0, 125.0, 185.0); // metres: all, half, a fifth, none
uniform float fine = 14.0;  // metres to which the bent blades reach, and
uniform float near = 50.0;  // the mesh with seven blades
uniform float wind = 0.75;
uniform float wind_end = 75.0;
varying vec3 tone;
varying vec3 vn;

// turf, tall grass, arching tuft, stalks with seed, stems of flowers, broad leaves: height from and to, width, lean
const vec4 SHAPE[6] = vec4[6](vec4(0.32, 0.6, 0.05, 0.5), vec4(0.42, 0.84, 0.05, 0.42), vec4(0.36, 0.66, 0.06, 0.75),
	vec4(0.38, 0.9, 0.042, 0.3), vec4(0.32, 0.66, 0.046, 0.42), vec4(0.22, 0.44, 0.09, 0.9));
// radius of the foot, brightness, straw
const vec3 LOOK[6] = vec3[6](vec3(0.4, 1.0, 0.0), vec3(0.38, 1.0, 0.0), vec3(0.32, 0.95, 0.0),
	vec3(0.36, 1.05, 0.6), vec3(0.4, 0.97, 0.0), vec3(0.34, 0.9, 0.0));

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float d = distance(o, CAMERA_POSITION_WORLD);
	float part = d < reach.x ? 1.0 : d < reach.y ? mix(1.0, 0.5, (d - reach.x) / (reach.y - reach.x))
		: d < reach.z ? mix(0.5, 0.2, (d - reach.y) / (reach.z - reach.y)) : 0.2 * max(0.0, 1.0 - (d - reach.z) / (reach.w - reach.z));
	int kind = clamp(int(COLOR.a), 0, 5);
	float clump = clamp((part * 1.2 - fract(COLOR.a)) * 5.0, 0.0, 1.0);
	vec4 s = SHAPE[kind];
	vec3 l = LOOK[kind];

	// 26 blades, then 14, then 6; ready a few metres before the mesh changes
	float a1 = clamp((d - fine * 0.35) / max(fine * 0.65 - 3.5, 0.01), 0.0, 1.0);
	float a2 = clamp((d - near * 0.4) / max(near * 0.6 - 3.5, 0.01), 0.0, 1.0);
	float blade = clamp(mix(mix(26.0, 14.0, a1), 6.0, a2) - UV2.x, 0.0, 1.0);
	float wide = s.z * mix(mix(1.0, 1.8, a1), 4.0, a2) / sqrt(max(part, 0.2)) * (0.75 + 0.5 * VERTEX.z) * 0.5;
	// never thinner than a pixel and a half, or a blade breaks up into single green dots
	wide = max(wide, 1.5 * d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y));

	float ang = CUSTOM0.r * 6.2832;
	float turn = ang + (CUSTOM0.g - 0.5) * 1.8;   // blades do not all show their flat side outwards
	vec3 out_ = vec3(cos(ang), 0.0, sin(ang));
	vec3 side = vec3(-sin(turn), 0.0, cos(turn));
	float h = mix(s.x, s.y, CUSTOM0.a);
	float lean = h * s.w * (0.5 + 0.8 * VERTEX.x);
	bool head = UV.y > 1.5;
	float t = head ? 1.0 : UV.y;
	// the bent middle of the blade comes straight on the way to the plain triangle
	float bow = mix(t > 0.1 && t < 0.9 ? 0.3 : t, t, a1);
	vec3 p = out_ * (l.x * sqrt(CUSTOM0.b) + lean * bow) + vec3(0.0, h * t, 0.0);
	if (head) {
		float k = 0.04 * (0.8 + 0.5 * VERTEX.z) * (1.0 - smoothstep(near * 1.4, near * 2.7, d)) * (1.0 + 1.3 * a2);
		float e = (UV.x * 0.25 + UV2.y) * 6.2832;
		p.y += 0.02;
		p += UV.x < 0.5 ? vec3(0.0) : vec3(cos(e), 0.35 * cos(e) + 0.12, sin(e)) * k;
	} else {
		p += side * UV.x * wide * (t > 0.1 ? mix(0.8, 0.42, a1) : 1.0);
		p *= blade;
	}
	p *= clump;
	p.xz *= mix(1.0, 1.35, smoothstep(reach.x, reach.z, d)); // fewer ones cover the same ground
	vec3 w = mat3(MODEL_MATRIX) * p;

	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vn = normalize((VIEW_MATRIX * vec4(up + vec3(w.x, 0.0, w.z) * mix(0.7, 0.0, smoothstep(15.0, 70.0, d)), 0.0)).xyz);
	if (wind > 0.0 && d < wind_end) {
		// slow gusts travel over the land, every clump and blade answers a little later and stronger or weaker
		float own = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
		float gust = 0.45 + 0.55 * sin(o.x * 0.047 + o.z * 0.031 - TIME * 0.55 + 2.0 * sin(o.z * 0.019 + TIME * 0.13));
		float x = TIME * (1.1 + 0.5 * own) + own * 6.28 + UV2.y * 2.2;
		float sway = (0.35 + 0.65 * gust) * (0.6 + 0.8 * own) * t * t * wind * (1.0 - smoothstep(wind_end * 0.4, wind_end, d));
		w.xz += vec2(0.055 + 0.04 * sin(x), 0.02 + 0.035 * sin(x * 0.73 + 1.7)) * sway;
	}
	VERTEX = (VIEW_MATRIX * vec4(o + w, 1.0)).xyz;

	// dark at the foot, light at the tip; from afar more even, or the feet would stand out as specks
	float lit = mix(mix(0.46, 1.45, t), mix(0.8, 1.22, t), smoothstep(22.0, 95.0, d)) * l.y * mix(0.72 + 0.42 * CUSTOM0.g, 0.93, smoothstep(15.0, 60.0, d) * 0.7);
	tone = COLOR.rgb * lit * mix(vec3(1.0), vec3(1.5, 1.12, 1.35), l.z * (0.4 + CUSTOM0.b));
	if (head) { // the same flowers stand together
		float f = textureLod(noise_tex, o.xz * 0.019, 1.0).g + (fract(o.x * 7.31 + o.z * 3.17) - 0.5) * 0.12;
		vec3 petal = f < 0.42 ? vec3(0.62, 0.62, 0.56) : f < 0.6 ? vec3(0.62, 0.42, 0.03) : vec3(0.27, 0.1, 0.46);
		tone = UV.x < 0.5 ? mix(petal, vec3(0.5, 0.28, 0.02), 0.7) : petal;
	}
	// the same shadows of clouds as on the ground
	float cloud = textureLod(noise_tex, o.xz * 0.0016 + TIME * vec2(0.0018, 0.0009), 2.0).r;
	tone *= mix(0.8, 1.05, smoothstep(0.36, 0.6, cloud));
}

void fragment() {
	NORMAL = normalize(vn); // the engine turns it round for the back of a blade, and half of them would be dark
	ALBEDO = tone;
	BACKLIGHT = tone * 0.25;
	ROUGHNESS = 1.0;
}
