shader_type canvas_item;
render_mode blend_disabled;

uniform vec2 direction = vec2(1.0, 0.0);
uniform float sigma = 32.0;
uniform int max_radius = 32;

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * direction;
	float s = max(sigma, 0.0001);
	float inv2s2 = 1.0 / (2.0 * s * s);
	int r = min(int(ceil(s * 3.0)), max_radius);
	vec4 acc = texture(TEXTURE, UV);
	float wsum = 1.0;
	for (int i = 1; i <= r; i++) {
		float fi = float(i);
		float w = exp(-fi * fi * inv2s2);
		acc += texture(TEXTURE, UV + px * fi) * w;
		acc += texture(TEXTURE, UV - px * fi) * w;
		wsum += 2.0 * w;
	}
	COLOR = acc / wsum;
}
