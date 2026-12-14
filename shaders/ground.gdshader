shader_type spatial;
// Terrain. Two of the land textures are blended per pixel, chosen by noise, wear, the proving ground and the shore.
uniform sampler2DArray land_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable; // A roughness
uniform sampler2DArray land_n : filter_linear_mipmap, repeat_enable;               // RG normal, B cavity, A height
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D wear_tex : filter_linear, repeat_disable; // R: trampled ground, G: proving ground, one texel per 2 m
uniform vec2 half_size = vec2(300.0, 220.0);
varying vec3 wp;
varying float steep;
varying float cloud;
varying float shore; // metres to the water line

const float GRASS = 0.0;
const float DRY = 1.0;
const float DIRT = 2.0;
const float GRAVEL = 3.0;
const float SAND = 5.0;
const float CROP = 6.0;
const float SOIL = 7.0;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shore = UV.x;
	steep = 1.0 - NORMAL.y;
	cloud = textureLod(noise_tex, wp.xz * 0.0016 + TIME * vec2(0.0018, 0.0009), 2.0).r;
}

void fragment() {
	vec2 p = wp.xz;
	float dist = length(VERTEX);
	vec4 n1 = texture(noise_tex, p * 0.0037);
	vec4 n2 = texture(noise_tex, p * 0.0231 + 0.37);
	// the finest noise repeats every 7 m, which shows as a grid from high up: it fades into its average there
	vec4 n3 = texture(noise_tex, p.yx * 0.143 + 0.11, smoothstep(70.0, 260.0, dist) * 5.0);
	vec2 a = abs(p) - half_size;
	float outside = smoothstep(-25.0, 70.0, max(a.x, a.y) + (n1.b - 0.5) * 90.0);
	// warped, so the tiles never line up; the warp itself must be soft or it draws swirls up close
	vec2 soft = (textureLod(noise_tex, p * 0.0231 + 0.37, 5.5).rg - 0.5) * 0.9 + (textureLod(noise_tex, p.yx * 0.0071, 4.5).rg - 0.5) * 1.8;
	vec2 uv = p / 3.4 + mix(soft, (n2.rg - 0.5) * 1.3, smoothstep(30.0, 85.0, dist));
	float la = GRASS;
	float lb = DRY;
	float w = smoothstep(0.42, 0.68, n1.r * 0.6 + n2.g * 0.45);
	vec3 tone = mix(vec3(0.82, 0.9, 0.74), vec3(1.06, 1.0, 0.86), n1.g) * (0.78 + 0.46 * n2.r);
	// open country: meadows, heath and dark forest floor in large soft patches
	if (outside > 0.0) {
		vec4 n0 = texture(noise_tex, p * 0.00097 + 0.19);
		float heath = smoothstep(0.5, 0.62, n0.g * 0.7 + n1.b * 0.35);
		float wood = smoothstep(0.46, 0.6, n0.r * 0.55 + n1.a * 0.3 + n2.g * 0.18);
		vec3 wild = mix(vec3(0.86, 0.9, 0.72), vec3(1.02, 0.9, 0.66), heath);
		wild = mix(wild, vec3(0.4, 0.48, 0.32), wood * (0.75 + 0.25 * n2.b));
		tone = mix(tone, wild * (0.8 + 0.4 * n2.r), outside);
		// bare rock and scree where it is steep or high
		float rock = smoothstep(0.1, 0.24, steep + (n2.g - 0.5) * 0.2 + smoothstep(170.0, 330.0, wp.y + n1.r * 90.0) * 0.18);
		if (rock > 0.01) {
			lb = GRAVEL;
			w = max(w * (1.0 - rock), rock);
			tone = mix(tone, mix(vec3(0.5, 0.5, 0.5), vec3(0.78, 0.76, 0.73), n2.r), rock);
		}
	}
	// trampled ground around buildings
	vec2 mask = (1.0 - step(0.0, max(a.x, a.y))) * texture(wear_tex, p / (half_size * 2.0) + 0.5).rg;
	float wear = mask.r + ((n3.r - 0.5) * 0.45 + (n2.b - 0.5) * 0.75) * smoothstep(0.0, 0.2, mask.r);
	float worn = smoothstep(0.3, 0.85, wear) * 0.9;
	// proving ground: churned soil with grass left in places
	float z = smoothstep(0.35, 0.75, mask.g + (n3.g - 0.5) * 0.4) * smoothstep(0.72, 0.36, n2.g);
	float beach = smoothstep(17.0, 7.0, shore + (n3.b - 0.5) * 7.0 + (n2.g - 0.5) * 22.0);
	if (beach > 0.02) {
		la = w > 0.5 ? lb : la;
		lb = SAND;
		w = beach;
		tone = mix(tone, vec3(0.92, 0.88, 0.8) * (0.86 + 0.3 * n2.r), beach);
	} else if (worn > 0.02) {
		la = w > 0.5 ? lb : la;
		lb = DIRT;
		w = worn;
		tone = mix(tone, vec3(0.98, 0.97, 0.95), worn);
	} else if (z > 0.02) {
		la = w > 0.5 ? lb : la;
		lb = DIRT;
		w = z;
		tone = mix(tone, vec3(1.06, 1.0, 0.9), z);
	}
	float blur = smoothstep(90.0, 320.0, dist) * 2.5; // hides the tiling from high up
	vec4 ca = texture(land_c, vec3(uv, la), blur);
	vec4 cb = texture(land_c, vec3(uv, lb), blur);
	// from high up the relief is smaller than a pixel: it fades into its own average, so there is no visible edge
	float relief = 1.0 - smoothstep(110.0, 300.0, dist);
	vec4 na = vec4(0.5, 0.5, 0.78, 0.5);
	vec4 nb = na;
	if (relief > 0.0) {
		na = mix(na, texture(land_n, vec3(uv, la)), relief);
		nb = mix(nb, texture(land_n, vec3(uv, lb)), relief);
	}
	// height blend: grass keeps growing in the gaps between stones
	w = smoothstep(0.35, 0.65, w + (nb.a - na.a) * 0.45 * (1.0 - abs(w * 2.0 - 1.0)));
	vec4 c = mix(ca, cb, w);
	vec4 n = mix(na, nb, w);
	vec3 col = c.rgb * tone * mix(0.6, 1.08, n.b) * (0.86 + 0.28 * n3.r);
	col *= mix(0.72, 1.06, smoothstep(0.36, 0.6, cloud));
	float wet = smoothstep(-0.7, -1.05, wp.y + (n2.r - 0.5) * 0.25);
	col *= 1.0 - wet * 0.45;
	col = mix(vec3(dot(col, vec3(0.3, 0.6, 0.1))), col, 0.74);
	ALBEDO = col * 0.62;
	vec2 nn = (n.rg * 2.0 - 1.0) * 1.2;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(nn.x, 0.0, -nn.y, 0.0)).xyz);
	ROUGHNESS = mix(c.a, 0.25, wet);
	SPECULAR = 0.3;
}
