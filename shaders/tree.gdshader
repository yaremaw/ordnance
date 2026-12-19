shader_type spatial;
render_mode cull_disabled, specular_disabled, skip_vertex_transform;
// Trees and bushes near the camera, see FloraMesh and FloraField. COLOR of an instance: green of its leaves, A: its own
// number 0..1, plus 1 for small plants that are gone beyond `small` metres.
uniform sampler2D flora : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 reach = vec4(16.0, 60.0, 125.0, 155.0); // metres: all twigs, half, 28 %, and up to here every tree becomes a picture
uniform float small = 60.0;
uniform float wind = 1.0;
uniform float wind_end = 90.0;
uniform vec3 open = vec3(0.0); // x, z and radius in which they step aside for the player's tools
uniform float bake = 0.0; // 1: plain colours for flora_far.png
varying vec3 vn;
varying vec3 tone;
varying float solid;
varying float thin; // leaves let the sun through
varying float gone;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float d = mix(distance(o, CAMERA_POSITION_WORLD), 0.0, bake);
	float own = fract(COLOR.a);
	bool little = COLOR.a >= 1.0;
	vec3 c = CUSTOM0.xyz;
	bool wood = CUSTOM0.w < -0.5;
	float rank = wood ? -1.0 - CUSTOM0.w : CUSTOM0.w;
	float f = little ? 1.0 - smoothstep(small * 0.5, small, d) : d < reach.y ? mix(1.0, 0.5, smoothstep(reach.x, reach.y, d)) : mix(0.5, 0.28, smoothstep(reach.y, reach.z, d));
	float k = wood && rank < 0.01 ? 1.0 : clamp((f * 1.15 - rank) / (0.15 * f + 0.001), 0.0, 1.0);
	bool bough = UV2.x > 1.5;
	float grow = wood || little ? 1.0 : pow(f, bough ? -0.2 : -0.46);   // fewer ones fill the same crown
	vec3 v = c * (1.0 - 0.06 * (grow - 1.0)) + (VERTEX - c) * k * grow;
	gone = little ? 0.0 : clamp((d - mix(reach.z, reach.w - 8.0, own)) / 8.0, 0.0, 1.0) * (1.0 - bake);
	if (gone >= 1.0 || (little && f <= 0.0)) {
		v = vec3(0.0);
	}
	v *= open.z > 0.0 ? smoothstep(open.z - 5.0, open.z, distance(o.xz, open.xy)) : 1.0;
	vec3 w = mat3(MODEL_MATRIX) * v;
	if (wind > 0.0 && d < wind_end) { // the same gusts as in grass.gdshader
		float gust = 0.45 + 0.55 * sin(o.x * 0.047 + o.z * 0.031 - TIME * 0.55 + 2.0 * sin(o.z * 0.019 + TIME * 0.13));
		float calm = wind * (1.0 - smoothstep(wind_end * 0.5, wind_end, d));
		float t = TIME * (0.8 + 0.4 * own) + own * 6.28;
		// the trunk bends as a whole, the twigs on top of that each for itself
		w.xz += vec2(0.7 + 0.5 * sin(t), 0.25 + 0.4 * sin(t * 0.71 + 1.0)) * w.y * w.y * 0.0011 * gust * calm;
		float own2 = dot(c, vec3(1.7, 2.3, 3.1));
		w += vec3(sin(t * 1.9 + own2), 0.6 * sin(t * 2.7 + own2 * 1.7), cos(t * 1.6 + own2)) * 0.055 * (bough ? UV2.x - 2.0 : UV2.x) * gust * calm;
	}
	VERTEX = (VIEW_MATRIX * vec4(o + w, 1.0)).xyz;
	vn = (VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * NORMAL, 0.0)).xyz;
	// the outer leaves are young and stand in the sun, inside and below they are darker and cooler
	vec3 age = mix(vec3(0.92, 1.0, 1.1), vec3(1.05, 1.03, 0.93), smoothstep(0.45, 1.1, UV2.y));
	tone = (wood ? vec3(1.0) : COLOR.rgb * age * 3.1) * UV2.y;
	tone = mix(vec3(dot(tone, vec3(0.3, 0.6, 0.1))), tone, wood ? 1.0 : 0.88);
	thin = wood ? 0.0 : 1.0;
	float cloud = textureLod(noise_tex, o.xz * 0.0016 + TIME * vec2(0.0018, 0.0009), 2.0).r;
	tone *= mix(mix(0.8, 1.05, smoothstep(0.36, 0.6, cloud)), 1.0, bake);
	solid = wood ? 8.0 : 1.0 + min(d * 0.004, 0.5); // the small pictures lose their thin leaves
}

void fragment() {
	vec4 t = texture(flora, UV, -1.1);   // rather crisp than soft: leaves, not a green cloth
	// a twig seen from its edge would be a smear
	vec3 flat_ = cross(dFdx(VERTEX), dFdy(VERTEX));
	float edge = abs(dot(flat_, VERTEX)) / max(length(flat_) * length(VERTEX), 1e-9);
	if (t.a * solid * (solid > 4.0 ? 1.0 : smoothstep(0.13, 0.36, edge)) < 0.45) {
		discard;
	}
	if (gone > 0.0 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) < gone) {
		discard;
	}
	NORMAL = normalize(vn);
	ALBEDO = t.rgb * tone;
	BACKLIGHT = t.rgb * tone * vec3(0.26, 0.3, 0.15) * thin;
	ROUGHNESS = 1.0;
	if (bake > 0.5) {
		EMISSION = ALBEDO;
		ALBEDO = vec3(0.0);
		BACKLIGHT = vec3(0.0);
	}
}
