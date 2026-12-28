shader_type canvas_item;
// Additive light in the air, above every character: lamp cones, sun shafts, dust.
render_mode unshaded, blend_add;
#include "res://shaders/dots.gdshaderinc"

global uniform vec4 g_sun;
global uniform vec4 g_lamp;
global uniform float g_night;
uniform vec2 dots = vec2(640.0, 360.0);
uniform vec2 lamps[3];
uniform vec4 windows[2];

void fragment() {
	vec2 d = floor(UV * dots);
	vec3 add = vec3(0.0);
	float air = 0.0;
	for (int i = 0; i < 3; i++) {
		vec2 v = d - lamps[i];
		float w = max(v.y, 0.0) * 0.62 + 22.0;
		float cone = step(0.0, v.y) * clamp(1.0 - abs(v.x) / w, 0.0, 1.0) * exp(-max(v.y, 0.0) / 120.0);
		air += cone * 0.9 + exp(-length(v) / 20.0) * 0.8;
	}
	air = band(clamp(air, 0.0, 1.0), 6.0, d, 0.85);
	add += g_lamp.rgb * air * g_lamp.a * 0.2;
	float shaft = 0.0;
	for (int i = 0; i < 2; i++) {
		float dir = i == 0 ? 0.55 : 0.35;
		float x = d.x - (d.y - windows[i].y) * dir;
		float in_w = step(windows[i].x, x) * step(x, windows[i].z);
		float bars = step(0.24, fract((x - windows[i].x) / 46.0));
		shaft += in_w * bars * step(windows[i].y, d.y) * exp(-max(d.y - windows[i].w, 0.0) / 80.0);
	}
	shaft = band(clamp(shaft, 0.0, 1.0), 5.0, d, 0.85);
	add += g_sun.rgb * shaft * g_sun.a * 0.13 * (1.0 - g_night * 0.85);
	// dust motes: one dot each, only visible inside light
	vec2 cell = floor((d + vec2(TIME * 2.0, -TIME * 3.0)) / 26.0);
	vec2 at = floor(vec2(hash21(cell), hash21(cell + 9.0)) * 26.0);
	vec2 loc = floor(mod(d + vec2(floor(TIME * 2.0), -floor(TIME * 3.0)), 26.0));
	float mote = step(distance(loc, at), 0.5) * step(0.45, hash21(cell + 4.0));
	add += mix(g_sun.rgb, g_lamp.rgb, g_night) * mote * (air * g_lamp.a + shaft * g_sun.a) * 0.55;
	COLOR = vec4(add, 1.0);
}
