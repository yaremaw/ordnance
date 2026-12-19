shader_type spatial;
render_mode specular_disabled;
// Terrain. Two of the land textures are blended per pixel, chosen by noise, wear, the trees above, the proving ground and
// the shore. It fills most of the picture, so every texture read counts: nine, and none of them anisotropic. More than two
// kinds of ground follow each other without a seam because each begins where the one before it covers everything:
// grass - earth - gravel or mud, from the meadow to the wall of a building.
uniform sampler2DArray land_c : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray land_n : filter_linear_mipmap, repeat_enable;               // RG normal, B cavity, A height
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D wear_tex : filter_linear, repeat_disable; // R: trampled ground, G: proving ground, one texel per 2 m
uniform sampler2D canopy_tex : filter_linear, repeat_disable; // how much is above the ground, from FloraField
uniform vec4 canopy_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 land = vec4(-560.0, -230.0, 1600.0, 880.0); // corner and size of the land
// the three greens of GrassRules; GrassField gives its blades the same ones, so that ground and grass are one
uniform vec3 lush = vec3(0.05, 0.1, 0.02);
uniform vec3 warm = vec3(0.1, 0.14, 0.03);
uniform vec3 straw = vec3(0.2, 0.17, 0.08);
uniform float grown = 1.0; // 1: blades stand on the ground and shade it
uniform vec3 bogs[8];      // middle and radius of the open bogs, as Geo.BOGS; radius 0 = none
varying vec3 wp;
varying float steep;
varying float cloud;
varying float shore; // metres to the water line
varying float wood;  // 1: far away, where the ground is the top of the forest

const float GRASS = 0.0;
const float SWARD = 1.0; // 16 m of meadow, for the view from high up
const float DIRT = 2.0;
const float GRAVEL = 3.0;
const float SAND = 5.0;
const float LITTER = 6.0;
const float MUD = 7.0;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shore = UV.x;
	wood = UV.y;
	steep = 1.0 - NORMAL.y;
	cloud = textureLod(noise_tex, wp.xz * 0.0016 + TIME * vec2(0.0018, 0.0009), 2.0).r;
}

void fragment() {
	vec2 p = wp.xz;
	float dist = length(VERTEX);
	vec4 n1 = texture(noise_tex, p * 0.0037);
	vec4 n2 = texture(noise_tex, p * 0.0231 + 0.37);
	vec2 a = abs(p - land.xy - land.zw * 0.5) - land.zw * 0.5;
	float beyond = max(a.x, a.y);
	float outside = smoothstep(-15.0, 60.0, beyond + (n1.b - 0.5) * 60.0);
	// warped, so the tiles never line up; the warp itself must be soft or it draws swirls up close
	vec2 uv = p / 3.4 + (textureLod(noise_tex, p.yx * 0.0033, 3.5).rg - 0.5) * 2.4;
	vec2 mask = step(beyond, 0.0) * texture(wear_tex, (p - land.xy) / land.zw).rg;

	float la = GRASS;
	float lb = DIRT;
	// rough meadow: olive grass, straw on the dry spots
	float dry = smoothstep(0.38, 0.72, n1.r * 0.5 + n2.g * 0.5);
	float w = dry * dry * 0.3;
	vec3 green = mix(mix(lush, warm, clamp(n1.g * 1.6 - 0.35 + dry * 0.4, 0.0, 1.0)), straw, w) * (0.78 + 0.44 * n2.r);
	vec3 tone = vec3(0.8, 0.78, 0.64) * (0.66 + 0.5 * n2.r);
	float above = texture(canopy_tex, (p - canopy_rect.xy) / canopy_rect.zw).r;
	green *= 1.0 - 0.42 * above;
	float rock = smoothstep(0.1, 0.24, steep + (n2.g - 0.5) * 0.2 + smoothstep(170.0, 330.0, wp.y + n1.r * 90.0) * 0.18) * max(outside, smoothstep(0.6, 2.0, wp.y));
	// bare earth: around buildings, along the roads, and where nothing wants to grow
	float bare = smoothstep(0.73, 0.87, n2.b * 0.55 + n1.b * 0.5) * 0.65 * (1.0 - outside);
	float worn = smoothstep(0.22, 0.8, mask.r + ((n2.b - 0.5) * 0.9 + (n2.a - 0.5) * 0.5) * smoothstep(0.0, 0.2, mask.r));
	float churned = smoothstep(0.35, 0.75, mask.g + (n2.a - 0.5) * 0.4) * mix(0.36, 1.0, smoothstep(0.66, 0.36, n2.g * 0.55 + n2.b * 0.25 + n1.g * 0.2));   // tufts of grass are left
	float bog = 0.0; // the same edge as Geo.bog(), with the noise of the pictures
	for (int i = 0; i < 8; i++) {
		if (bogs[i].z > 0.0) {
			bog = max(bog, 1.0 - smoothstep(0.62, 1.0, length(p - bogs[i].xy) / bogs[i].z + (n1.a - 0.5) * 0.56));
		}
	}
	float beach = smoothstep(6.0, 1.6, shore + (n2.a - 0.5) * 5.0 + (n2.g - 0.5) * 9.0) * (1.0 - bog);
	float soil = max(max(bare, worn), churned);
	float litter = smoothstep(0.2, 0.75, above + (n2.b - 0.5) * 0.8 + (n2.a - 0.5) * 0.3) * smoothstep(0.02, 0.2, above) * 0.64;
	float full = smoothstep(0.86, 1.0, soil);
	float stony = smoothstep(0.5, 0.86, mask.r + (n2.b - 0.5) * 0.6 + (n2.a - 0.5) * 0.35) * full;
	float muddy = smoothstep(0.5, 0.6, n2.g * 0.6 + n1.g * 0.45) * full;
	if (beach > max(0.02, soil)) {
		lb = GRAVEL;
		w = beach;
		tone = mix(tone, vec3(0.72, 0.65, 0.54) * (0.65 + 0.5 * n2.r), beach);
	} else if (rock > 0.02) {
		lb = GRAVEL;
		w = rock;
		tone = mix(tone, mix(vec3(0.5, 0.5, 0.5), vec3(0.78, 0.76, 0.73), n2.r), rock);
	} else if (soil > max(0.02, litter)) {
		w = soil;
		tone = mix(tone, mix(vec3(0.9, 0.93, 0.88), vec3(1.12, 1.15, 1.08), n2.r), soil);
		if (max(stony, muddy) > 0.0) {
			la = DIRT;
			lb = stony > muddy ? GRAVEL : MUD;
			w = max(stony, muddy);
			tone = mix(tone, (stony > muddy ? vec3(1.0, 0.98, 0.94) : vec3(1.15, 1.12, 1.05)) * (0.8 + 0.4 * n1.b), w);
		}
	} else if (litter > 0.02) {
		lb = LITTER;
		w = litter;
		tone = mix(tone, mix(vec3(0.95, 0.92, 0.8), vec3(0.62, 1.0, 0.42), smoothstep(0.35, 0.65, n2.g * 0.6 + n1.g * 0.4)) * (0.7 + 0.5 * n2.r), smoothstep(0.0, 0.4, litter)); // needles and moss
	}
	float blur = smoothstep(90.0, 320.0, dist) * 2.0; // hides the tiling from high up
	vec4 ca = texture(land_c, vec3(uv, la), -0.6);
	vec3 cs = texture(land_c, vec3(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 13.0, SWARD)).rgb;
	vec4 cb = texture(land_c, vec3(uv, lb), blur - 0.6);
	vec4 n = texture(land_n, vec3(uv, w > 0.5 ? lb : la), -0.6);
	// where the two meet the relief fades, so one reading is enough
	float relief = abs(w * 2.0 - 1.0) * (1.0 - smoothstep(90.0, 260.0, dist));
	w = smoothstep(0.3, 0.7, w + (dot(cb.rgb - ca.rgb, vec3(1.2))) * (1.0 - abs(w * 2.0 - 1.0)));
	// the grass takes only light and dark from its picture, the colour is ours
	vec3 far_leaf = cs * cs * vec3(7.97, 5.58, 30.2);
	vec3 leaf = mix(vec3(dot(ca.rgb * ca.rgb, vec3(1.71, 3.42, 0.57))), mix(vec3(dot(far_leaf, vec3(0.3, 0.6, 0.1))), far_leaf, 0.4), max(smoothstep(18.0, 60.0, dist), 0.6 * grown));
	float under = mix(1.0, mix(0.8, 1.0, smoothstep(20.0, 110.0, dist)), grown);
	vec3 other = cb.rgb * tone;
	other = mix(vec3(dot(other, vec3(0.3, 0.6, 0.1))), other, 0.9) * 0.66;
	vec3 base = green * leaf * under;
	if (la == DIRT) {
		base = ca.rgb * mix(vec3(0.9, 0.93, 0.88), vec3(1.12, 1.15, 1.08), n2.r);
		base = mix(vec3(dot(base, vec3(0.3, 0.6, 0.1))), base, 0.9) * 0.66;
	}
	vec3 col = (soil + beach + rock + litter < 0.02 ? base : mix(base, other, w)) * mix(0.95, mix(mix(0.6, 0.82, soil), 1.06, n.b), relief);
	col *= mix(0.8, 1.05, smoothstep(0.36, 0.6, cloud));
	float wet = smoothstep(-0.55, -1.0, wp.y + (n2.r - 0.5) * 0.25);
	col *= 1.0 - wet * 0.5;
	if (shore < 5.0) { // reeds from afar, see Landscape._reeds()
		col = mix(col, mix(vec3(0.05, 0.065, 0.02), vec3(0.2, 0.185, 0.075), texture(noise_tex, p * vec2(0.21, 0.23)).g), smoothstep(0.5, 0.58, textureLod(noise_tex, p * 0.0083 + vec2(0.2, 0.6), 0.0).g) * smoothstep(34.0, 120.0, dist) * smoothstep(4.5, 2.0, shore + (n2.a - 0.5) * 3.0));
	}
	// between the trees it is dark, on the land and outside alike. Where the stands begin the canopy has no picture of them
	float woods = mix(smoothstep(0.12, 0.5, above) * smoothstep(50.0, 260.0, dist), smoothstep(0.75, 0.35, n1.g), smoothstep(45.0, 85.0, beyond));
	col = mix(col, vec3(0.026, 0.038, 0.016), 0.72 * woods * (1.0 - bog));
	if (bog > 0.01) { // peat moss, olive and rust, dark tussocks of sedge and small open pools between them
		vec4 m = texture(noise_tex, p * 0.071 + 0.13);
		float hump = smoothstep(0.38, 0.66, n2.r * 0.55 + m.g * 0.45);
		vec3 moss = mix(vec3(0.15, 0.13, 0.045), vec3(0.19, 0.115, 0.045), smoothstep(0.45, 0.75, n2.b * 0.7 + m.r * 0.3));
		moss = mix(moss, vec3(0.075, 0.08, 0.03), hump * 0.65) * (0.8 + 0.4 * m.a);
		col = mix(col, moss, bog * 0.92);
		float pool = smoothstep(0.6, 0.67, m.b * 0.55 + n2.a * 0.45) * (1.0 - hump) * smoothstep(0.35, 0.8, bog);
		col = mix(col, mix(vec3(0.025, 0.03, 0.025), vec3(0.3, 0.36, 0.42), 0.1 + 0.55 * pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0)), pool);
		relief *= 1.0 - pool;
	}
	if (beyond > 40.0) { // the forest itself with open bogs in it
		vec3 tops = mix(vec3(0.02, 0.038, 0.016), vec3(0.052, 0.078, 0.028), smoothstep(0.3, 0.7, n2.r * 0.5 + n2.b * 0.5)) * (0.75 + 0.5 * n1.a);
		tops = mix(tops, vec3(0.115, 0.115, 0.045) * (0.8 + 0.4 * n2.g), smoothstep(0.64, 0.7, n1.g));
		col = mix(col, tops, smoothstep(0.1, 0.8, wood));
	}
	if (lb == MUD) { // water stands in the low places and shows the sky
		float pool = w * smoothstep(0.66, 0.52, cb.a) * (1.0 - smoothstep(60.0, 160.0, dist));
		col = mix(col, vec3(0.3, 0.36, 0.42), pool * (0.06 + 0.5 * pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0)));
		relief *= 1.0 - 0.8 * pool;
	}
	ALBEDO = col;
	vec2 nn = (n.rg * 2.0 - 1.0) * relief * mix(1.0, 0.45, soil); // trodden earth is flat
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(nn.x, 0.0, -nn.y, 0.0)).xyz);
	ROUGHNESS = 0.95;
}
