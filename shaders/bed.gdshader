shader_type spatial;
// Ballast bed of the railway and the rails on it. UV.x = metres from the middle of the track, UV.y = metres along it,
// COLOR.r = 0 crushed stone, 0.5 rusty flank of a rail, 1 polished head. COLOR.g = how much grows between the stones.
uniform sampler2DArray surf_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable; // colour multiplier / 2, A roughness
uniform sampler2DArray surf_n : filter_linear_mipmap_anisotropic, repeat_enable;               // RG normal, B cavity, A height
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float cloud = texture(noise_tex, wp.xz * 0.0016 + TIME * vec2(0.0018, 0.0009)).r;
	vec4 big = texture(noise_tex, wp.xz * vec2(0.031, 0.027));
	vec3 c;
	if (COLOR.r < 0.25) {
		vec3 uv = vec3(wp.xz / 1.5, 20.0);
		vec4 c4 = texture(surf_c, uv);
		vec4 n4 = texture(surf_n, uv);
		vec4 s = texture(noise_tex, wp.zx * 0.17);
		float off = abs(UV.x);
		c = vec3(0.335, 0.33, 0.315) * c4.rgb * 2.0 * mix(0.45, 1.1, n4.b);   // grey crushed granite
		float rust = 1.0 - smoothstep(0.1, 0.5, abs(off - 0.76));
		float inner = 1.0 - smoothstep(0.55, 0.9, off);
		c = mix(c, c * vec3(0.92, 0.74, 0.58), clamp(rust * 0.6 + inner * 0.25, 0.0, 1.0));   // dust of rails and brake blocks, only near the rails
		c *= 1.0 - 0.5 * smoothstep(0.5, 0.72, big.g) * (1.0 - smoothstep(0.3, 0.75, off));   // dripping oil
		float green = COLOR.g * smoothstep(0.42, 0.66, s.r * 0.55 + big.r * 0.5 + 0.22 * smoothstep(1.2, 2.4, off));
		c = mix(c, vec3(0.075, 0.088, 0.038) * (0.5 + n4.a), green);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(n4.r * 2.0 - 1.0, 0.0, 1.0 - n4.g * 2.0, 0.0)).xyz * 0.9);
		ROUGHNESS = clamp(c4.a + 0.1, 0.5, 1.0);
		SPECULAR = 0.25;
	} else if (COLOR.r < 0.75) {
		vec4 c4 = texture(surf_c, vec3(UV.y * 0.5, wp.y * 0.5, 10.0));
		c = vec3(0.155, 0.088, 0.058) * c4.rgb * 2.0 * (0.7 + 0.5 * big.r);
		ROUGHNESS = 0.9;
		SPECULAR = 0.3;
	} else {
		float worn = smoothstep(0.3, 0.6, texture(noise_tex, vec2(UV.y * 0.11, UV.x * 0.2)).g);
		c = mix(vec3(0.36, 0.34, 0.32), vec3(0.52, 0.52, 0.52), worn);
		float gap = 1.0 - smoothstep(0.006, 0.03, abs(fract(UV.y / 25.0) * 25.0 - 12.5));   // joint between two rails
		c *= 1.0 - 0.8 * gap * step(0.0, 60.0 + VERTEX.z);
		METALLIC = 0.75;
		ROUGHNESS = mix(0.5, 0.28, worn);
		SPECULAR = 0.5;
	}
	ALBEDO = c * mix(0.72, 1.06, smoothstep(0.36, 0.6, cloud));
}
