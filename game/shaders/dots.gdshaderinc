float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}
// Quantise to a few light steps, mixing neighbours with an ordered dot pattern.
float band(float v, float steps, vec2 p, float dither) {
	return floor(v * steps + mix(0.5, bayer4(p), dither)) / steps;
}
float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
