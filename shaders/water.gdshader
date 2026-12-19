shader_type spatial;
uniform sampler2D water_tex : filter_linear_mipmap_anisotropic, repeat_enable; // RG normal, B foam, A height
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 sky_low : source_color = vec3(0.6, 0.7, 0.8);
uniform vec3 sky_high : source_color = vec3(0.2, 0.4, 0.65);
uniform float light = 1.0;
uniform sampler2D shore_tex : filter_linear, repeat_disable; // 0 at the shore, 1 at 255 m from it, for the mirrored woods
uniform vec4 shore_rect = vec4(0.0, 0.0, 1.0, 1.0);
varying vec3 wp;
varying float to_land;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	to_land = UV.x;
}

void fragment() {
	vec2 p = wp.xz;
	float dist = length(VERTEX);
	vec4 a = texture(water_tex, p / 17.0 + TIME * vec2(0.021, 0.013));
	vec4 b = texture(water_tex, p.yx / 43.0 - TIME * vec2(0.009, 0.014));
	vec4 c = texture(water_tex, p / 151.0 + TIME * vec2(0.003, -0.004));
	float calm = texture(noise_tex, p * 0.0034 + TIME * 0.0006).r;
	float real = textureLod(shore_tex, (p - shore_rect.xy) / shore_rect.zw, 0.0).r * 255.0;
	float shore = mix(-to_land, real, smoothstep(6.0, 13.0, -to_land)); // the net of the open water is too wide for small islands
	float amp = mix(0.05, 0.34, smoothstep(0.35, 0.65, calm)) * mix(0.5, 1.0, smoothstep(0.0, 60.0, shore));
	vec2 n = ((a.rg - 0.5) * 0.75 * (1.0 - smoothstep(120.0, 500.0, dist)) + (b.rg - 0.5) * 1.1 + (c.rg - 0.5) * 0.9) * amp;
	vec3 wn = normalize(vec3(n.x, 1.0, n.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 deep = vec3(0.02, 0.058, 0.074);   // a lake of the woods: clear, brown where one sees the ground
	vec3 shallow = vec3(0.1, 0.1, 0.055);
	vec3 body = mix(shallow, deep, smoothstep(2.0, 26.0, shore + (b.a - 0.5) * 8.0));
	// the sky is mirrored by hand: cheap and it stays in step with the time of day
	vec3 r = reflect(-v, wn);
	float up = clamp(r.y, 0.0, 1.0);
	float fr = 0.07 + 0.93 * pow(1.0 - clamp(dot(wn, v), 0.0, 1.0), 5.0);
	vec3 sky = mix(sky_low, sky_high, pow(up, 0.55));
	// how high above the far shore the mirrored ray passes: below the tops it meets the forest
	vec2 along = normalize(r.xz + vec2(1e-5, 0.0));
	vec2 at = p;
	float way = 0.0;
	for (int i = 0; i < 3; i++) { // so far is no shore in any direction
		float free = textureLod(shore_tex, (at - shore_rect.xy) / shore_rect.zw, 0.0).r * 255.0 + 4.0;
		way += free;
		at += along * free;
	}
	float t = way / max(length(r.xz), 0.05);
	float tops = 13.0 + 11.0 * texture(noise_tex, at * 0.011).g + 5.0 * textureLod(noise_tex, at * 0.07, 1.0).r;
	float woods = smoothstep(tops + 2.0, tops - 3.0, r.y * t);
	sky = mix(sky, mix(vec3(0.014, 0.024, 0.012), sky_low, smoothstep(100.0, 2600.0, t + dist)), woods);
	// thin mist lies on the far water and drifts
	float mist = smoothstep(0.38, 0.7, texture(noise_tex, p * vec2(0.0011, 0.0023) + TIME * vec2(0.0011, 0.0004)).g * 0.7 + calm * 0.3) * smoothstep(120.0, 900.0, dist) * smoothstep(0.5, 0.06, v.y);
	sky = mix(sky, sky_low * 0.95, mist * 0.45);
	fr = mix(fr, 1.0, mist * 0.3);
	ALBEDO = body;
	EMISSION = sky * fr * 0.9 + body * 0.5 * light;
	ROUGHNESS = 0.2 + smoothstep(100.0, 900.0, dist) * 0.1;
	SPECULAR = 0.07;
	float reed = 0.0;
	if (to_land > -9.0) { // the reeds stand in it, see Landscape._reeds()
		vec4 m = texture(noise_tex, p * vec2(0.21, 0.23));
		reed = smoothstep(0.5, 0.58, textureLod(noise_tex, p * 0.0083 + vec2(0.2, 0.6), 0.0).g) * smoothstep(34.0, 120.0, dist) * smoothstep(-7.5, -5.0, to_land + (m.b - 0.5) * 4.0);
		ALBEDO = mix(ALBEDO, mix(vec3(0.05, 0.065, 0.02), vec3(0.2, 0.185, 0.075), m.g), reed);
		EMISSION *= 1.0 - reed;
	}
	//EDGE
}
