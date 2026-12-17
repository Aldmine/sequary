shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;

// xy = 左上角 uv，zw = 右下角 uv；zw.x <= xy.x 视为该槽未启用
uniform vec4 mask_a = vec4(0.0);
uniform vec4 mask_b = vec4(0.0);
uniform int mode_a = 0;
uniform int mode_b = 0;

const vec3 LUMA = vec3(0.299, 0.587, 0.114);

vec3 apply_mask(vec3 c, vec2 uv, vec4 r, int mode) {
	if (r.z <= r.x || r.w <= r.y) {
		return c;
	}
	if (uv.x < r.x || uv.x > r.z || uv.y < r.y || uv.y > r.w) {
		return c;
	}
	if (mode == 1) {
		return vec3(1.0) - c;
	}
	return vec3(dot(c, LUMA));
}

void fragment() {
	vec3 c = texture(screen_texture, SCREEN_UV).rgb;
	c = apply_mask(c, UV, mask_a, mode_a);
	c = apply_mask(c, UV, mask_b, mode_b);
	COLOR = vec4(c, 1.0);
}
