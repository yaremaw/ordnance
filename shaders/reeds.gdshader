shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled, skip_vertex_transform;
// Reeds along the shore of the lake from afar, see Landscape._reeds(). They come in where the clumps of GrassField thin out.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 green = vec3(0.1, 0.135, 0.04);
uniform vec3 straw = vec3(0.235, 0.2, 0.095);
varying vec3 wp;
varying float cloud;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	cloud = textureLod(noise_tex, wp.xz * 0.0016 + TIME * vec2(0.0018, 0.0009), 2.0).r;
}

void fragment() {
	float d = length(VERTEX);
	float h = 1.0 - UV.y;
	vec4 n = texture(noise_tex, vec2(UV.x * 0.11, h * 0.03));
	vec4 m = texture(noise_tex, vec2(UV.x * 0.9, h * 0.06 + UV.x * 0.02));
	float top = 0.35 + 0.75 * n.g + (m.r - 0.5) * 0.9;
	float gaps = mix(m.b + 0.35 - h * 0.35, 1.0, smoothstep(60.0, 260.0, d));
	float dither = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (h > top || gaps < 0.5 || smoothstep(34.0, 120.0, d) <= dither) {
		discard;
	}
	vec3 c = mix(green, straw, clamp(n.r * 1.3 - 0.2 + h * 0.35, 0.0, 1.0)) * mix(0.55, 1.2, h) * (0.75 + 0.5 * m.g);
	ALBEDO = c * mix(0.8, 1.05, smoothstep(0.36, 0.6, cloud));
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
}
