shader_type sky;
// Gradient sky with two cloud sheets. Deliberately without TIME: the game moves the clouds in small steps,
// otherwise the reflections would be rendered again every frame.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 top : source_color = vec3(0.16, 0.33, 0.62);
uniform vec3 low : source_color = vec3(0.66, 0.76, 0.86);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float day = 1.0;
uniform float drift = 0.0;
uniform float cover = 0.5;

void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y, 0.0);
	vec3 c = mix(low, top, pow(h, 0.5));
	float s = max(dot(d, sun_dir), 0.0);
	c += sun_col * (pow(s, 6.0) * 0.12 + pow(s, 90.0) * 0.25 + smoothstep(0.9994, 0.9998, s) * 9.0) * day;
	if (d.y > 0.01) {
		vec2 p = d.xz / (d.y + 0.14);
		vec4 a = texture(noise_tex, p * 0.095 + drift);
		vec4 b = texture(noise_tex, p * 0.27 + drift * 1.6 + 0.4);
		vec4 e = texture(noise_tex, p * 0.8 + drift * 2.0);
		float den = a.r * 0.62 + b.g * 0.27 + e.b * 0.13;
		float m = smoothstep(1.0 - cover, 1.0 - cover + 0.2, den + 0.02);
		float thick = smoothstep(1.0 - cover + 0.06, 1.0 - cover + 0.34, den);
		float cir = smoothstep(0.5, 0.85, texture(noise_tex, vec2(p.x * 0.05, p.y * 0.2) + drift * 0.5).a) * 0.3;
		vec3 lit = mix(low * 1.05, sun_col * 1.05 + 0.05, 0.6) * (1.0 + pow(s, 8.0) * 0.5);
		vec3 cl = mix(lit, mix(low, top, 0.2) * 0.86, thick * 0.6) * mix(0.16, 1.0, day);
		float fade = smoothstep(0.01, 0.2, d.y);
		c = mix(c, lit * mix(0.16, 1.0, day), cir * fade);
		c = mix(c, cl, m * fade * 0.95);
		// stars
		vec2 g = d.xz / (d.y + 0.6) * 130.0;
		vec2 id = floor(g);
		float r = fract(sin(dot(id, vec2(127.1, 311.7))) * 43758.5453);
		c += vec3(0.8, 0.85, 1.0) * step(0.987, r) * smoothstep(0.32, 0.0, length(fract(g) - 0.5)) * (1.0 - day) * (1.0 - m) * fade;
	}
	COLOR = c;
}
