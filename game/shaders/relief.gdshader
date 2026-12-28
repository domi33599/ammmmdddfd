shader_type canvas_item;
// PASS 2: guesses volume from the dot art. Outlines are valleys, filled areas are
// hills, and the slope between them becomes a normal (rg) and height (b).
render_mode unshaded, blend_disabled;

uniform float radius = 7.0;
uniform float line_luma = 0.31;

float solid(sampler2D tex, vec2 uv) {
	vec4 c = textureLod(tex, uv, 0.0);
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return 0.0;
	return c.a * step(line_luma, dot(c.rgb, vec3(0.299, 0.587, 0.114)));
}

void fragment() {
	vec2 slope = vec2(0.0); float h = 0.0, w = 0.0;
	int r = int(radius);
	for (int y = -r; y <= r; y++) for (int x = -r; x <= r; x++) {
		vec2 o = vec2(float(x), float(y)); float l = length(o);
		if (l > radius || l < 0.5) continue;
		float k = exp(-l * l / (radius * radius * 0.35));
		float s = solid(TEXTURE, UV + o * TEXTURE_PIXEL_SIZE);
		h += s * k; w += k;
		slope -= o / l * s * k;
	}
	vec2 n = clamp(slope / w * 2.2, -1.0, 1.0);
	COLOR = vec4(n * 0.5 + 0.5, h / w, 1.0);
}
