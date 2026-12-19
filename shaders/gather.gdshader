shader_type canvas_item;
render_mode unshaded, blend_disabled;
// While the camera rests every second picture is taken a fraction of a pixel beside the last one. Here they are put together
// in the resolution of the window: smooth edges and more detail than one picture has, for less than multisampling costs.
// Two pictures in a row are taken from the same place, so what differs between them has moved; there the newest one counts.
uniform sampler2D now : filter_linear, repeat_disable;
uniform sampler2D last : filter_linear, repeat_disable;
uniform sampler2D before : filter_linear, repeat_disable; // the gathered picture, A: how much moved here
uniform vec2 shift = vec2(0.0); // pixels of "now" that this picture was moved by
uniform float share = 1.0;      // of the new picture, 1 = begin again
uniform bool twin = false;      // "last" was taken from the same place
uniform float seed = 0.0;

float change(vec2 at) {
	vec3 d = abs(texture(now, at).rgb - texture(last, at).rgb);
	return max(d.r, max(d.g, d.b));
}

void fragment() {
	vec2 size = vec2(textureSize(now, 0));
	vec2 p = UV * size - shift;
	vec2 at = p / size;
	vec3 c = texture(now, at).rgb;
	float moved = 0.0;
	if (share < 0.99) {
		vec2 o = 2.2 / vec2(textureSize(before, 0));
		vec4 old = texture(before, UV);
		vec2 turned = twin ? vec2(o.x, -o.y) : o;   // two corners now, the other two in the next picture
		moved = max(old.a, max(texture(before, UV + turned).a, texture(before, UV - turned).a));
		if (twin) {
			vec2 s = 1.3 / size;
			float d = max(change(at + vec2(0.0, s.y)), max(change(at + vec2(s.x, -0.6 * s.y)), change(at - vec2(s.x, 0.6 * s.y))));
			moved = max(smoothstep(0.02, 0.07, d), moved * 0.5);
		}
		vec2 q = floor(p);
		vec2 d = p - q - 0.5;
		float near = exp(-3.2 * dot(d, d)); // a pixel close to this place counts more
		vec3 m = texelFetch(now, ivec2(clamp(q, vec2(0.0), size - 1.0)), 0).rgb;
		float noise = fract(52.9829189 * fract(dot(FRAGCOORD.xy + seed * 5.588, vec2(0.06711056, 0.00583715))));
		c = mix(old.rgb, mix(c, m, near * (1.0 - moved)), max(min(1.0, share * (0.25 + 1.1 * near)), moved)) + (noise - 0.5) / 255.0;
	}
	COLOR = vec4(c, moved);
}
