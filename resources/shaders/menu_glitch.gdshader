shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float strength : hint_range(0.0, 1.0) = 0.0;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float s = strength;
	float band = floor(uv.y * 384.0);
	float stutter = step(1.0 - s * 0.35, hash(band * 1.37 + floor(TIME * 18.0)));
	float dx = (hash(band + floor(TIME * 18.0)) - 0.5) * 0.03 * s * stutter;
	float split = (0.002 + 0.007 * hash(band * 3.1 + floor(TIME * 12.0))) * s;
	float r = texture(screen_tex, uv + vec2(dx + split, 0.0)).r;
	float g = texture(screen_tex, uv + vec2(dx, 0.0)).g;
	float b = texture(screen_tex, uv + vec2(dx - split, 0.0)).b;
	COLOR = vec4(r, g, b, 1.0);
}
