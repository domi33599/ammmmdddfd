shader_type canvas_item;
// Sky, skyline and individually lit city windows outside the shop.
render_mode unshaded;
#include "res://shaders/dots.gdshaderinc"

global uniform vec4 g_ambient;
global uniform vec4 g_sun;
global uniform vec4 g_shadow;
global uniform float g_night;

uniform sampler2D relief : filter_nearest;
uniform sampler2D window_ids : filter_nearest;
uniform sampler2D neon_ids : filter_nearest;
uniform vec2 dots = vec2(640.0, 360.0);
uniform vec4 sky_top : source_color = vec4(0.6, 0.7, 0.75, 1.0);
uniform vec4 sky_low : source_color = vec4(0.85, 0.82, 0.74, 1.0);
uniform vec2 sun_pos = vec2(130.0, 130.0);

// Brightness of the sign at dot d: 0 = no sign. Some signs stutter, most stay on.
float neon(vec2 d) {
	float id = textureLod(neon_ids, (d + 0.5) / dots, 0.0).r;
	if (id < 0.2) return 0.0;
	float k = fract(id * 91.7);
	float t = floor(TIME * 9.0);
	float cut = step(0.86, k) * step(0.72, hash21(vec2(floor(t / 9.0), k))) * step(0.5, hash21(vec2(t, k)));
	float wave = step(k, 0.2) * step(0.5, fract(TIME * 0.35 + k * 5.0)) * 0.45;
	return 1.0 - cut * 0.8 - wave;
}

void fragment() {
	vec2 d = floor(UV * dots);
	vec4 c = textureLod(TEXTURE, (d + 0.5) / dots, 0.0);
	float g = band(clamp((d.y - 70.0) / 150.0, 0.0, 1.0), 8.0, d, 0.9);
	vec3 sky = mix(sky_top.rgb, sky_low.rgb, g);
	float halo = band(clamp(1.0 - distance(d, sun_pos) / 80.0, 0.0, 1.0), 6.0, d, 0.9);
	sky += g_sun.rgb * halo * 0.35 * (1.0 - g_night * 0.6);
	if (distance(d, sun_pos) < 9.0) sky = mix(g_sun.rgb, vec3(1.0, 0.97, 0.88), 0.55);
	// slow flat clouds
	vec2 q = vec2(floor(d.x + TIME * 1.5), d.y);
	float cl = sin(q.x * 0.021 + floor(q.y / 9.0) * 1.7) + sin(q.x * 0.05 + floor(q.y / 4.0) * 0.9) * 0.5;
	sky = mix(sky, mix(sky_low.rgb, g_sun.rgb, 0.4), step(1.05, cl) * step(80.0, d.y) * 0.35);
	// stars
	sky += step(0.9965, hash21(d)) * g_night * step(d.y, 190.0) * (0.4 + 0.4 * step(0.5, fract(TIME * 0.4 + hash21(d.yx))));

	vec2 n = (textureLod(relief, (d + 0.5) / dots, 0.0).rg - 0.5) * 2.0;
	float s = band(clamp(0.55 + dot(n, vec2(-0.8, -0.6)) * 0.9, 0.0, 1.0), 3.0, d, 0.5);
	vec3 col = c.rgb * mix(g_shadow.rgb, g_ambient.rgb + g_sun.rgb * 0.18, s);
	float haze = band(clamp((300.0 - d.y) / 260.0, 0.0, 1.0), 6.0, d, 0.8);
	col = mix(col, sky_low.rgb, haze * 0.4);
	float id = textureLod(window_ids, (d + 0.5) / dots, 0.0).r;
	if (id > 0.05) {
		bool on = id < g_night * 0.72 + 0.04;
		vec3 glass = mix(sky_top.rgb, c.rgb * 0.3, 0.35) * 0.8;
		vec3 glow = fract(id * 37.0) < 0.22 ? vec3(0.72, 0.8, 0.86) : vec3(1.0, 0.82, 0.5);
		col = on ? glow : glass;
	}
	col = mix(sky, col, step(0.5, c.a));

	// neon: dim by day, full at night, with a dotted halo around each sign
	float power = mix(0.35, 1.0, smoothstep(0.0, 0.75, g_night));
	float self = neon(d);
	vec3 halo_col = vec3(0.0);
	for (int i = 0; i < 16; i++) {
		float a = float(i) * 0.7854 + (i < 8 ? 0.0 : 0.39);
		vec2 q = d + floor(vec2(cos(a), sin(a)) * (i < 8 ? 2.5 : 6.0) + 0.5);
		float w = neon(q);
		if (w > 0.0) halo_col += textureLod(TEXTURE, (q + 0.5) / dots, 0.0).rgb * w * (i < 8 ? 0.085 : 0.05);
	}
	float hb = max(halo_col.r, max(halo_col.g, halo_col.b));
	halo_col *= band(clamp(hb, 0.0, 1.0), 5.0, d, 0.9) / max(hb, 0.001);
	col += halo_col * power * 0.75;
	if (self > 0.0) col = mix(c.rgb * g_ambient.rgb * 0.75, c.rgb * 1.08 + 0.1, power * self);

	// flying traffic: short light streaks on fixed lanes
	for (int i = 0; i < 4; i++) {
		float f = float(i);
		float lane = 104.0 + f * 23.0;
		float dir = mod(f, 2.0) < 0.5 ? 1.0 : -1.0;
		float x = mod(d.x * dir - floor(TIME * (16.0 + f * 7.0)) + f * 57.0, 190.0);
		if (self <= 0.0 && d.y == lane && x < 7.0) col = mix(col, dir > 0.0 ? vec3(1.0, 0.35, 0.42) : vec3(0.85, 0.97, 1.0), (x < 2.0 ? 0.95 : 0.4) * mix(0.55, 1.0, g_night));
		if (self <= 0.0 && d.y == lane - 1.0 && x > 1.0 && x < 6.0) col = mix(col, vec3(0.16, 0.15, 0.24), 0.9);
	}
	COLOR = vec4(col, 1.0);
}
