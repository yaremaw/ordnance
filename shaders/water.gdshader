shader_type spatial;
uniform sampler2D water_tex : filter_linear_mipmap_anisotropic, repeat_enable; // RG normal, B foam, A height
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 sky_low : source_color = vec3(0.6, 0.7, 0.8);
uniform vec3 sky_high : source_color = vec3(0.2, 0.4, 0.65);
uniform float light = 1.0;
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
	float shore = -to_land;
	float amp = mix(0.25, 0.75, smoothstep(0.35, 0.65, calm)) * mix(0.5, 1.0, smoothstep(0.0, 60.0, shore));
	vec2 n = ((a.rg - 0.5) * 0.75 * (1.0 - smoothstep(120.0, 500.0, dist)) + (b.rg - 0.5) * 1.1 + (c.rg - 0.5) * 0.9) * amp;
	vec3 wn = normalize(vec3(n.x, 1.0, n.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 deep = vec3(0.008, 0.032, 0.042);
	vec3 shallow = vec3(0.055, 0.13, 0.115);
	vec3 body = mix(shallow, deep, smoothstep(0.0, 42.0, shore + (b.a - 0.5) * 14.0));
	float swell = sin(TIME * 0.55 + p.y * 0.06 + c.a * 5.0);
	float edge = 1.0 - smoothstep(0.0, 4.5 + swell * 1.6, shore - 2.5);
	float line = smoothstep(0.0, 0.5, edge) * smoothstep(0.36, 0.62, a.b * 0.6 + b.b * 0.6);
	line *= mix(0.45, 1.0, smoothstep(0.4, 0.7, texture(noise_tex, p * 0.05 + TIME * 0.004).g));
	float foam = clamp(line * 0.6 + smoothstep(0.8, 0.95, a.a * 0.5 + b.a * 0.5) * smoothstep(0.55, 0.75, calm) * 0.3, 0.0, 1.0);
	// the sky is mirrored by hand: cheap and it stays in step with the time of day
	vec3 r = reflect(-v, wn);
	float up = clamp(r.y, 0.0, 1.0);
	float fr = 0.025 + 0.975 * pow(1.0 - clamp(dot(wn, v), 0.0, 1.0), 5.0);
	vec3 sky = mix(sky_low, sky_high, pow(up, 0.55));
	ALBEDO = mix(body, vec3(0.75, 0.78, 0.78), foam);
	EMISSION = sky * fr * (1.0 - foam) * 0.85 + body * 0.25 * light;
	ROUGHNESS = mix(0.34 + smoothstep(100.0, 900.0, dist) * 0.15, 0.8, foam);
	SPECULAR = 0.22;
}
