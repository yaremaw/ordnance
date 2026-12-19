shader_type spatial;
// Static models. Vertex colour = sRGB albedo with baked occlusion, UV = metres on the surface,
// UV2.x = layer of the surface arrays, UV2.y = random number per part.
uniform sampler2DArray surf_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable; // colour multiplier / 2, A roughness
uniform sampler2DArray surf_n : filter_linear_mipmap_anisotropic, repeat_enable;               // RG normal, B cavity, A height
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tint_amount = 0.0;
uniform vec3 camo_a : source_color = vec3(0.2);
uniform vec3 camo_b : source_color = vec3(0.1);
uniform float camo = 0.0;
uniform float dirt = 1.0;
uniform vec4 clip = vec4(0.0, 0.0, 0.0, 1000.0); // plane that hides unfinished parts
const float roll = 0.0; // Models.rolling() makes it an instance uniform: metres a vehicle has driven: turns its wheels and tracks
varying vec3 lp;
varying vec3 ln;
varying float cloud;

const float SIZE[22] = { 2.0, 2.0, 2.4, 4.0, 4.0, 2.0, 6.0, 2.0, 3.0, 2.0, 2.0, 4.0, 2.0, 1.0, 2.0, 1.0, 1.5, 4.0, 6.0, 1.0, 1.5, 4.0 };
// how rough a surface is at least, and whether it is stone, brick, wood or cloth that hardly mirrors anything
const float ROUGH[22] = { 0.62, 0.5, 0.92, 0.9, 0.55, 0.46, 0.86, 0.82, 0.55, 0.62, 0.86, 0.88, 0.5, 0.5, 0.72, 0.92, 0.92, 0.92, 0.9, 0.38, 0.95, 0.92 };
const float METAL[22] = { 0.0, 0.04, 0.0, 0.0, 0.05, 0.15, 0.0, 0.0, 0.0, 0.3, 0.05, 0.0, 0.08, 0.15, 0.0, 0.0, 0.0, 0.0, 0.0, 0.3, 0.0, 0.0 };

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cloud = textureLod(noise_tex, w.xz * 0.0016 + TIME * vec2(0.0018, 0.0009), 2.0).r;
	float part = 1.0 - UV2.y; // glTF turns V upside down
	//LIMBS
	if (part > 200.0) { // wheel: its hub is packed into the number
		float code = floor(part + 0.5);
		vec2 hub = vec2(mod(code, 256.0) * 0.01, 10.0 - floor(code / 256.0) * 0.02); // y, z
		float a = -roll / max(hub.x, 0.2);
		mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		VERTEX.yz = hub + r * (VERTEX.yz - hub);
		NORMAL.yz = r * NORMAL.yz;
		TANGENT.yz = r * TANGENT.yz;
	} else if (part > 0.9 && part < 1.1) { // track
		UV.y += roll;
	}
}

void fragment() {
	//CLIPCODE
	int k = int(UV2.x + 0.5);
	vec3 uv = vec3(UV / SIZE[k], float(k));
	vec4 c4 = texture(surf_c, uv);
	vec4 n4 = texture(surf_n, uv);
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * c4.rgb * 2.0;
	if (tint_amount > 0.0) {
		vec3 t = tint;
		if (camo > 0.0) {
			vec2 q = vec2(lp.x * 0.9 + lp.y * 0.55, lp.z * 0.62 - lp.y * 0.4) * 0.085;
			vec2 a = texture(noise_tex, q).rg;
			t = mix(t, camo_a, smoothstep(0.515, 0.535, a.r));
			t = mix(t, camo_b, smoothstep(0.585, 0.605, a.g));
		}
		c *= t * 1.25;
	}
	vec3 an = abs(ln);   // seen straight from the side that a surface faces, or the stains would be smeared
	vec2 gq = an.y > max(an.x, an.z) ? lp.xz : (an.x > an.z ? lp.zy : lp.xy);
	float flat_ = smoothstep(0.7, 0.95, normalize(ln).y);
	vec4 g = texture(noise_tex, gq * 0.083);
	if (k == 4 || k == 1 || k == 12) { // sheets of metal: each has its own age, some are rusty through
		vec2 q = floor(UV / vec2(1.0, 2.5) + vec2(0.0, 0.37 * floor(UV.x)));
		float one = fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453);
		float old = smoothstep(0.5, 0.8, g.g * 0.72 + one * 0.3) * (k == 4 ? 0.3 : 0.22);   // weathered: rust in patches (user, 2026-12-17)
		c *= 0.95 + 0.1 * one;
		c = mix(c, vec3(0.23, 0.105, 0.055) * (0.55 + 0.9 * c4.g), old);
	}
	// weathered, not new (user, 2026-12-17): every part aged a little differently, timber goes grey, rain runs down the walls
	float pr = fract((1.0 - UV2.y) * 17.13 + 0.31);
	c *= 0.92 + 0.16 * pr;
	if (k == 7) {
		float l = dot(c, vec3(0.3, 0.6, 0.1));
		c = mix(c, vec3(l) * vec3(1.0, 0.96, 0.9), 0.12 + 0.12 * g.g);   // only a little: the reference timber is brown (user, 2026-12-18)
	}
	float streak = texture(noise_tex, vec2(gq.x * 0.7, lp.y * 0.02)).r;
	c *= 1.0 - (1.0 - flat_) * smoothstep(0.42, 0.78, streak) * 0.3;
	float low = 1.0 - smoothstep(0.0, 2.4, lp.y);
	float soil = clamp(low * mix(0.6, 0.25, flat_) + (g.r - 0.6) * 0.5, 0.0, 1.0) * dirt;   // walls are splashed, floors are swept
	c = mix(c, vec3(0.15, 0.125, 0.09) * (0.35 + c * 1.6), soil * (k == 11 ? 0.22 : 0.42));   // splashed with mud low down
	c *= mix(0.95 + 0.1 * g.r, k == 11 ? 0.94 + 0.12 * g.g : 0.88 + 0.24 * g.g, flat_); // soot and rain on walls, old puddles on floors, poured floors more even
	c *= mix(0.6, 1.05, n4.b);
	c *= mix(0.8, 1.06, smoothstep(0.36, 0.6, cloud));
	c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.92) * 0.98;   // the palette itself is muted now, from the user's material references (2026-12-18)
	ALBEDO = c;
	NORMAL_MAP = vec3(n4.rg, 1.0);
	bool dull = ROUGH[k] > 0.8;
	ROUGHNESS = clamp(max(c4.a + soil * 0.25 + (g.b - 0.5) * mix(0.2, 0.08, flat_), ROUGH[k]), 0.08, 1.0);
	METALLIC = METAL[k] * (1.0 - soil * 0.7);
	SPECULAR = (dull ? 0.28 : 0.5) * mix(0.35, 1.0, n4.b);   // pits and joints do not mirror the sky
	NORMAL_MAP_DEPTH = dull ? 1.5 : 1.0;
	// the sky reaches less into joints, under eaves and down by the ground: shape without screen space shading
	float under = 0.5 + 0.5 * normalize(ln).y;
	AO = clamp(mix(0.62, 1.0, n4.b) * mix(0.78, 1.0, under) * mix(0.8, 1.0, smoothstep(0.0, 2.2, lp.y)), 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.0;
}
