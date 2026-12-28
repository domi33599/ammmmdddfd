shader_type canvas_item;
// PASS 3 (characters, icons): light on the asset's own dot grid.
render_mode unshaded;
#include "res://shaders/dots.gdshaderinc"

global uniform vec4 g_ambient;
global uniform vec4 g_sun;
global uniform vec4 g_lamp;
global uniform vec4 g_shadow;
global uniform float g_night;

uniform sampler2D relief : filter_nearest;
uniform vec2 dots = vec2(160.0, 192.0);
uniform float volume = 1.0;
uniform float rim = 1.0;
uniform int rim_width = 1;
uniform float bob = 0.0;       // dots, upper part moves down by this much
uniform float bob_split = 1.0; // 0..1 height above which the body moves
uniform float sway = 0.0;      // dots, sideways for the upper part
uniform float blink = 0.0;
uniform vec4 eye_a = vec4(-1.0); // x0 y0 x1 y1 in dots
uniform vec4 eye_b = vec4(-1.0);
uniform float highlight = 0.0;
uniform float dim = 0.0;
uniform float ui_light = 0.0;  // 1 = fixed neutral light for panels

vec4 px(sampler2D tex, vec2 d) {
	if (d.x < 0.0 || d.y < 0.0 || d.x >= dots.x || d.y >= dots.y) return vec4(0.0);
	return textureLod(tex, (d + 0.5) / dots, 0.0);
}
bool in_eye(vec2 d, vec4 e) { return e.x >= 0.0 && d.x >= floor(e.x) && d.x < ceil(e.z) && d.y >= floor(e.y) && d.y < ceil(e.w); }

void fragment() {
	vec2 d = floor(UV * dots);
	vec2 src = d;
	if (d.y < dots.y * bob_split) src -= vec2(floor(sway + 0.5), floor(bob + 0.5));
	vec4 c = px(TEXTURE, src);
	if (blink > 0.5) {
		vec4 e = in_eye(src, eye_a) ? eye_a : eye_b;
		if (in_eye(src, e)) {
			bool lid = src.y >= ceil(e.w) - 1.0;
			c = lid ? vec4(0.24, 0.19, 0.25, 1.0) : px(TEXTURE, vec2(floor((eye_a.z + eye_b.x) * 0.5), floor((e.y + e.w) * 0.5)));
		}
	}
	vec3 nrm = textureLod(relief, (src + 0.5) / dots, 0.0).rgb;
	vec2 n = (nrm.rg - 0.5) * 2.0;

	vec4 amb = mix(g_ambient, vec4(0.96, 0.93, 0.9, 1.0), ui_light);
	vec4 shd = mix(g_shadow, vec4(0.66, 0.6, 0.74, 1.0), ui_light);
	vec4 lmp = mix(g_lamp, vec4(1.0, 0.86, 0.66, 0.35), ui_light);
	vec4 sun = mix(g_sun, vec4(1.0, 0.92, 0.8, 0.35), ui_light);

	// main light: ceiling lamp, a little to the upper left. Lower body falls off.
	float up = dot(n, normalize(vec2(-0.45, -1.0))) * volume;
	float fall = mix(0.1, -0.12, UV.y);
	float lit = band(clamp(0.56 + up * 0.75 + fall, 0.0, 1.0), 3.0, d, 0.55);
	vec3 dark_tone = c.rgb * shd.rgb;
	vec3 mid_tone = c.rgb * amb.rgb;
	vec3 hi_tone = c.rgb * (amb.rgb + lmp.rgb * lmp.a * 0.55) + lmp.rgb * lmp.a * 0.05;
	vec3 col = lit < 0.5 ? mix(dark_tone, mid_tone, lit * 2.0) : mix(mid_tone, hi_tone, lit * 2.0 - 1.0);

	// rim: window light wraps the silhouette on both sides, lamp catches the top.
	float side = 0.0, top = 0.0;
	for (int i = 1; i <= rim_width; i++) {
		float k = float(i);
		if (px(TEXTURE, src + vec2(-k, 0.0)).a < 0.5 || px(TEXTURE, src + vec2(-k, -k)).a < 0.5) side = max(side, 1.0);
		if (px(TEXTURE, src + vec2(k, 0.0)).a < 0.5) side = max(side, 0.55);
		if (px(TEXTURE, src + vec2(0.0, -k)).a < 0.5) top = 1.0;
	}
	side *= step(bayer4(d) * 0.35, 1.0 - UV.y);
	col = mix(col, sun.rgb, clamp(side * sun.a * 0.8 * rim, 0.0, 1.0));
	col = mix(col, lmp.rgb, clamp(top * lmp.a * 0.85 * rim, 0.0, 1.0));

	if (highlight > 0.0 && c.a < 0.5) {
		if (px(TEXTURE, src + vec2(1.0, 0.0)).a > 0.5 || px(TEXTURE, src - vec2(1.0, 0.0)).a > 0.5 || px(TEXTURE, src + vec2(0.0, 1.0)).a > 0.5 || px(TEXTURE, src - vec2(0.0, 1.0)).a > 0.5) {
			c.a = 1.0; col = vec3(0.98, 0.9, 0.68);
		}
	}
	col = mix(col, col * vec3(0.4, 0.38, 0.5), dim);
	COLOR = vec4(col, c.a * COLOR.a);
}
