shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled, skip_vertex_transform;
// Trees far away: one card that always faces the camera, with a picture of the same tree that stands there up close.
// flora_far.png is made by tests/scenarios/flora_bake.gd: a column for every kind, a row for every height of the eye.
// The last row is the tree from straight above: that picture lies still on the land, it does not turn with the camera.
// Takes no shadows: the body that casts the shadow of this tree would darken the middle of its own card.
// COLOR: tone against the usual green of its kind, A: kind plus its own number 0..1.
uniform sampler2D flora_far : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 reach = vec4(16.0, 60.0, 125.0, 155.0);
uniform vec3 open = vec3(0.0); // as in tree.gdshader
uniform vec2 size[24]; // half the side of a picture, height of its middle
varying vec3 vn;
varying vec3 tone;
varying vec4 uv2; // the two rows between which the eye is
varying float part;
varying float solid;
varying float gone;

const vec2 GRID = vec2(10.0, 8.0); // ten kinds in a row, four rows for each of them
const float ROWS = 4.0;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float d = distance(o, CAMERA_POSITION_WORLD);
	int kind = int(COLOR.a);
	float own = fract(COLOR.a);
	gone = 1.0 - clamp((d - mix(reach.z, reach.w - 8.0, own)) / 8.0, 0.0, 1.0);
	if (kind >= 17) { // a stand has no model: it stays until one is nearly inside it
		gone = 1.0 - clamp((d - 20.0) / 8.0, 0.0, 1.0);
	}
	float big = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	vec3 mid = o + vec3(0.0, size[kind].y * tall, 0.0);
	vec3 to = normalize(CAMERA_POSITION_WORLD - mid);
	vec2 flat_ = length(to.xz) > 0.0001 ? normalize(to.xz) : vec2(0.0, 1.0);
	vec3 side = vec3(flat_.y, 0.0, -flat_.x);
	vec3 up = cross(to, side);
	vec2 q = UV * 2.0 - 1.0;
	float elev = asin(clamp(to.y, 0.0, 1.0));
	// the picture from above is taken from 70 degrees on: steeper, a tree looks like its crown and not like a side view
	float row = elev < 1.0 ? clamp((elev - 0.08) / 0.46, 0.0, 2.0) : 2.0 + clamp((elev - 1.0) / 0.3, 0.0, 1.0);
	float low = min(floor(row), ROWS - 2.0);
	part = smoothstep(0.3, 0.7, row - low); // both at once are a blur
	float top = low > 1.5 ? part : 0.0; // from above the card is as deep as the crown is wide
	vec3 v = (side * q.x * big + up * q.y * mix(tall, big, top)) * size[kind].x * (gone >= 1.0 ? 0.0 : 1.0);
	v *= open.z > 0.0 ? smoothstep(open.z - 5.0, open.z, distance(o.xz, open.xy)) : 1.0;
	VERTEX = (VIEW_MATRIX * vec4(mid + v, 1.0)).xyz;
	vn = (VIEW_MATRIX * vec4(side * q.x * 0.95 + up * q.y * 0.9 + to * 0.35 + vec3(0.0, 0.35, 0.0), 0.0)).xyz;
	vec2 in_ = vec2(own > 0.5 ? UV.x : 1.0 - UV.x, 1.0 - UV.y) * 0.98 + 0.01;
	vec2 at = vec2(float(kind % 10), float(kind / 10) * ROWS + low) + in_;
	uv2 = vec4(at / GRID, (at + vec2(0.0, 1.0)) / GRID);
	if (low > 1.5) { // the picture from above, turned by the tree's own angle and not by the camera's
		vec2 w = vec2(side.x, side.z) * q.x - flat_ * q.y; // where on the land this corner of the card is
		float a = own * 6.2832;
		vec2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * w;
		vec2 at_top = vec2(float(kind % 10), float(kind / 10) * ROWS + ROWS - 1.0) + (r * 0.5 + 0.5) * 0.98 + 0.01;
		uv2.zw = at_top / GRID;
	}
	float cloud = textureLod(noise_tex, o.xz * 0.0016 + TIME * vec2(0.0018, 0.0009), 2.0).r;
	tone = 0.86 * COLOR.rgb * mix(0.8, 1.05, smoothstep(0.36, 0.6, cloud));
	solid = 1.0 + min(d * 0.0016, 0.9);
}

void fragment() {
	vec4 t = mix(texture(flora_far, uv2.xy, -0.8), texture(flora_far, uv2.zw, -0.8), part);
	if (t.a * solid < 0.5) {
		discard;
	}
	if (gone > 0.0 && 1.0 - fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) <= gone) {
		discard;
	}
	vec3 c = t.rgb * mix(vec3(0.42), tone, smoothstep(0.98, 1.1, t.g / max(t.r, 0.001))); // a red tree has a brown trunk
	NORMAL = normalize(vn);
	ALBEDO = c;
	BACKLIGHT = c * vec3(0.23, 0.27, 0.14);
	ROUGHNESS = 1.0;
}
