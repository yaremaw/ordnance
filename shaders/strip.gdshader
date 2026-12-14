shader_type spatial;
// Roads, ballast, kerbs and painted lines. Vertex colour tints a land texture (UV2.x = layer), UV.x 0..1 runs across the strip.
uniform sampler2DArray land_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray land_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 uv = vec3(wp.xz / 4.0, floor(UV2.x + 0.5));
	vec4 c = texture(land_c, uv);
	vec4 n = texture(land_n, uv);
	vec4 m = texture(noise_tex, wp.xz * vec2(0.031, 0.027));
	vec4 s = texture(noise_tex, wp.zx * 0.17);
	float cloud = texture(noise_tex, wp.xz * 0.0016 + TIME * vec2(0.0018, 0.0009)).r;
	float paint = UV2.y; // painted lines wear off along the aggregate
	vec3 road = c.rgb * COLOR.rgb * 2.0 * mix(0.6, 1.0, n.b);
	vec3 line = COLOR.rgb * (0.75 + 0.35 * s.r);
	float keep = paint * smoothstep(0.28, 0.5, s.g + 0.12 + n.a * 0.15);
	vec3 col = mix(road, line, keep);
	col *= (0.8 + 0.4 * m.r) * mix(0.72, 1.06, smoothstep(0.36, 0.6, cloud));
	ALBEDO = mix(vec3(dot(col, vec3(0.33))), col, 0.6) * vec3(0.6, 0.585, 0.56);
	vec2 nn = (n.rg * 2.0 - 1.0) * (1.0 - keep * 0.5);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(nn.x, 0.0, -nn.y, 0.0)).xyz);
	ROUGHNESS = clamp(c.a - 0.12 * smoothstep(0.5, 0.75, m.g), 0.2, 1.0);
	SPECULAR = 0.35;
}
