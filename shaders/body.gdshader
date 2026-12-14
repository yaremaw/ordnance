shader_type spatial;
// Static models. Vertex colour = sRGB albedo with baked occlusion, UV = metres on the surface,
// UV2.x = layer of the surface arrays, UV2.y = random number per part.
uniform sampler2DArray surf_c : source_color, filter_linear_mipmap, repeat_enable; // colour multiplier / 2, A roughness
uniform sampler2DArray surf_n : filter_linear_mipmap, repeat_enable;               // RG normal, B cavity, A height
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
varying float cloud;

const float SIZE[16] = { 2.0, 2.0, 2.0, 4.0, 4.0, 2.0, 4.0, 2.0, 2.0, 2.0, 2.0, 4.0, 2.0, 1.0, 2.0, 2.0 };
const float METAL[16] = { 0.0, 0.1, 0.0, 0.0, 0.25, 0.75, 0.0, 0.0, 0.0, 0.5, 0.2, 0.0, 0.2, 0.3, 0.0, 0.0 };

void vertex() {
	lp = VERTEX;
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
	vec4 g = texture(noise_tex, vec2(lp.x + lp.z, lp.y * 0.6 - lp.z * 0.35) * 0.06);
	float low = 1.0 - smoothstep(0.0, 1.7, lp.y);
	float soil = clamp(low * 0.75 + (g.r - 0.55) * 0.9, 0.0, 1.0) * dirt;
	c = mix(c, vec3(0.15, 0.125, 0.09) * (0.35 + c * 1.6), soil * 0.42);
	c *= 0.9 + 0.3 * g.g;
	c *= mix(0.6, 1.05, n4.b);
	c *= mix(0.8, 1.06, smoothstep(0.36, 0.6, cloud));
	c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.8) * 0.84; // used, dusty paint
	ALBEDO = c;
	NORMAL_MAP = vec3(n4.rg, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = clamp(c4.a + soil * 0.25 + (g.b - 0.5) * 0.2, 0.08, 1.0);
	METALLIC = METAL[k] * (1.0 - soil * 0.7);
	SPECULAR = 0.4;
}
