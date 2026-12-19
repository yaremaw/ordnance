shader_type spatial;
render_mode cull_disabled; // an AI-made model is not always closed
// Models with textures of their own, made from a Tripo model by tools/blender/tripo_office.py: colour, normal and
// R unused, G roughness, B metal. Weathered and muted the same way as body.gdshader, so they stand among the others.
uniform sampler2D baked_c : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D baked_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D baked_rm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float shade = 0.66;   // how dark: the log house at 0.66 (user, 2026-12-18); Models.BAKED_SHADE sets others
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float dirt = 1.0;
uniform vec4 clip = vec4(0.0, 0.0, 0.0, 1000.0);
varying vec3 lp;
varying vec3 ln;
varying float cloud;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cloud = textureLod(noise_tex, w.xz * 0.0016 + TIME * vec2(0.0018, 0.0009), 2.0).r;
}

void fragment() {
	//CLIPCODE
	vec3 c = texture(baked_c, UV).rgb;
	vec4 rm = texture(baked_rm, UV);
	vec3 an = abs(ln);
	vec2 gq = an.y > max(an.x, an.z) ? lp.xz : (an.x > an.z ? lp.zy : lp.xy);
	float flat_ = smoothstep(0.7, 0.95, normalize(ln).y);
	vec4 g = texture(noise_tex, gq * 0.083);
	float low = 1.0 - smoothstep(0.0, 2.4, lp.y);
	float soil = clamp(low * mix(0.6, 0.25, flat_) + (g.r - 0.6) * 0.5, 0.0, 1.0) * dirt;   // splashed with mud low down
	c = mix(c, vec3(0.15, 0.125, 0.09) * (0.35 + c * 1.6), soil * 0.3);
	c *= mix(0.8, 1.06, smoothstep(0.36, 0.6, cloud));
	// the screen grade takes colour out and light in: the model has to keep the colours the user chose in Tripo
	c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 1.3) * shade;
	ALBEDO = c;
	NORMAL_MAP = texture(baked_n, UV).rgb;
	ROUGHNESS = clamp(rm.g + soil * 0.2, 0.3, 1.0);
	METALLIC = rm.b * (1.0 - soil * 0.7);
	SPECULAR = 0.22;   // old timber and painted sheets hardly mirror the sky
	float under = 0.5 + 0.5 * normalize(ln).y;
	AO = clamp(mix(0.78, 1.0, under) * mix(0.8, 1.0, smoothstep(0.0, 2.2, lp.y)), 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.0;
}
