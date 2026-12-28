shader_type canvas_item;
// PASS 1: flat hi-res art -> true dot grid. Drawn once into a SubViewport whose
// size IS the asset's dot size, so one fragment is one dot.
render_mode unshaded, blend_disabled;

uniform vec2 dots = vec2(160.0, 192.0);
uniform int taps = 5;
uniform float line_keep : hint_range(0.0, 1.0) = 0.34; // how much line art survives
uniform float line_luma = 0.31;
// Tiny sprites: eyes are too small to survive sampling, so they are set on exact dots.
uniform vec4 eye_a = vec4(-1.0); // x0 y0 x1 y1 in dots
uniform vec4 eye_b = vec4(-1.0);

bool box(vec2 d, vec4 e) { return e.x >= 0.0 && d.x >= floor(e.x) && d.x < ceil(e.z) && d.y >= floor(e.y) && d.y < ceil(e.w); }
bool pupil(vec2 d, vec4 e) { return e.x >= 0.0 && d.x == floor((e.x + e.z) * 0.5) && d.y >= floor(e.y + 0.5) && d.y < floor(e.y + 0.5) + 3.0; }

float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

void fragment() {
	vec2 cell = floor(UV * dots) / dots;
	vec2 st = 1.0 / dots / float(taps);
	vec3 dark = vec3(0.0), fill = vec3(0.0);
	float nd = 0.0, nf = 0.0, total = float(taps * taps);
	for (int y = 0; y < taps; y++) for (int x = 0; x < taps; x++) {
		vec4 c = textureLod(TEXTURE, cell + (vec2(float(x), float(y)) + 0.5) * st, 0.0);
		if (c.a > 0.5) {
			if (luma(c.rgb) < line_luma) { dark += c.rgb; nd += 1.0; }
			else { fill += c.rgb; nf += 1.0; }
		}
	}
	float n = nd + nf;
	if (n < total * 0.45) {
		COLOR = vec4(0.0);
	} else {
		vec2 d = floor(UV * dots);
		bool is_line = nd > n * line_keep;
		if (nf > 0.0 && (box(d, eye_a) || box(d, eye_b))) is_line = false;
		vec3 mean = is_line ? dark / nd : fill / max(nf, 1.0);
		// Snap to a colour that really exists in the art instead of a muddy average.
		vec3 best = mean; float bd = 9.0;
		for (int y = 0; y < taps; y++) for (int x = 0; x < taps; x++) {
			vec4 c = textureLod(TEXTURE, cell + (vec2(float(x), float(y)) + 0.5) * st, 0.0);
			float d = distance(c.rgb, mean);
			if (c.a > 0.5 && (luma(c.rgb) < line_luma) == is_line && d < bd) { bd = d; best = c.rgb; }
		}
		if (pupil(d, eye_a) || pupil(d, eye_b)) best = vec3(0.2, 0.17, 0.22);
		COLOR = vec4(floor(best * 40.0 + 0.5) / 40.0, 1.0);
	}
}
