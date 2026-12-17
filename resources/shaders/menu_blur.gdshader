shader_type canvas_item;

uniform float sigma : hint_range(0.0, 32.0) = 32.0;
uniform int max_radius : hint_range(0, 32) = 32;

varying vec4 v_color;

void vertex() {
	v_color = COLOR;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	float s = max(sigma, 0.0001);
	float inv2s2 = 1.0 / (2.0 * s * s);
	int r = min(int(ceil(s * 3.0)), max_radius);
	vec4 acc = texture(TEXTURE, UV);
	float wsum = 1.0;
	for (int y = 1; y <= r; y++) {
		float yf = float(y);
		float wy = exp(-yf * yf * inv2s2);
		acc += texture(TEXTURE, UV + vec2(0.0, yf * px.y)) * wy;
		acc += texture(TEXTURE, UV - vec2(0.0, yf * px.y)) * wy;
		wsum += 2.0 * wy;
		for (int x = 1; x <= r; x++) {
			float xf = float(x);
			float w = exp(-(xf * xf + yf * yf) * inv2s2);
			acc += texture(TEXTURE, UV + vec2(xf * px.x, yf * px.y)) * w;
			acc += texture(TEXTURE, UV + vec2(-xf * px.x, yf * px.y)) * w;
			acc += texture(TEXTURE, UV + vec2(xf * px.x, -yf * px.y)) * w;
			acc += texture(TEXTURE, UV + vec2(-xf * px.x, -yf * px.y)) * w;
			wsum += 4.0 * w;
		}
	}
	COLOR = (acc / wsum) * v_color;
}
