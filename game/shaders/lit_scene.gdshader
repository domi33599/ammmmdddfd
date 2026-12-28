shader_type canvas_item;
// PASS 3 (shop interior and counter): ambient + lamp pools + window spill, in dots.
render_mode unshaded;
#include "res://shaders/dots.gdshaderinc"

global uniform vec4 g_ambient;
global uniform vec4 g_sun;
global uniform vec4 g_lamp;
global uniform vec4 g_shadow;
global uniform float g_night;

uniform sampler2D relief : filter_nearest;
uniform vec2 dots = vec2(640.0, 360.0);
uniform vec2 origin = vec2(0.0);           // dot offset on screen
uniform vec2 lamps[3];                      // bulb positions, screen dots
uniform vec4 windows[2];                    // x0 y0 x1 y1, screen dots
uniform vec2 shade_size = vec2(27.0, 26.0); // lamp shade, glows by itself
uniform float volume = 1.0;

void fragment() {
	vec2 d = floor(UV * dots);
	vec2 p = d + origin;
	vec4 c = textureLod(TEXTURE, (d + 0.5) / dots, 0.0);
	vec2 n = (textureLod(relief, (d + 0.5) / dots, 0.0).rg - 0.5) * 2.0;
	float flick = 1.0 - 0.05 * step(0.93, hash21(vec2(floor(TIME * 7.0), 3.0))) * g_night;

	float lamp = 0.0;
	float shade = 0.0;
	for (int i = 0; i < 3; i++) {
		vec2 v = p - lamps[i];
		float cone = smoothstep(1.35, 0.45, abs(v.x) / (max(v.y, 0.0) * 0.75 + 16.0)) * step(-2.0, v.y);
		float l = cone * exp(-max(v.y, 0.0) / 210.0);
		l += 0.55 * exp(-length(v * vec2(1.0, 1.3)) / 38.0);
		l *= 1.0 + dot(n, normalize(-v + 0.001)) * 0.7 * volume;
		lamp += l;
		if (abs(v.x) < shade_size.x && v.y <= 1.0 && v.y > -shade_size.y && c.r > 0.75) shade = 1.0;
	}
	float win = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 q = clamp(p, windows[i].xy, windows[i].zw);
		vec2 v = p - q;
		// daylight spills downwards into the room
		float l = exp(-length(v * vec2(1.0, v.y > 0.0 ? 0.42 : 1.6)) / 26.0);
		win += l * (0.75 + dot(n, vec2(0.0, -1.0)) * 0.6 * volume);
	}
	lamp = band(clamp(lamp, 0.0, 1.0) * flick, 6.0, p, 0.8);
	win = band(clamp(win, 0.0, 1.0), 5.0, p, 0.8);

	float slope = dot(n, normalize(vec2(-0.3, -1.0))) * volume;
	float s = band(clamp(0.6 + slope * 0.8, 0.0, 1.0), 3.0, p, 0.5);
	vec2 vg = (p - vec2(320.0, 170.0)) / vec2(330.0, 200.0);
	float vig = band(clamp(1.05 - dot(vg, vg) * 0.42, 0.0, 1.0), 7.0, p, 0.9);

	vec3 base = mix(g_shadow.rgb, g_ambient.rgb, s) * mix(0.62, 1.0, vig);
	vec3 light = base + g_lamp.rgb * lamp * g_lamp.a * 0.85 + g_sun.rgb * win * g_sun.a * 0.55;
	vec3 col = c.rgb * light;
	col = mix(col, mix(c.rgb, vec3(1.0, 0.93, 0.72), 0.75) * (0.75 + 0.35 * g_lamp.a) * flick, shade * clamp(g_lamp.a + 0.25, 0.0, 1.0));
	COLOR = vec4(col, c.a);
}
