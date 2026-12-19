shader_type canvas_item;

// 主菜单背景：同心椭圆拱门光道（白金色、线条状、缓慢向深处流动）
// 大拱门 + 中心（隧道尽头）蓝白扩散光
// 放在 GlitchEffect 的 Ground 之前绘制，底部会被地面遮住。

uniform vec2 center = vec2(0.5, 0.68);        // 椭圆中心（屏幕 UV）
uniform vec2 radius = vec2(0.50, 0.72);       // 椭圆半轴（越大覆盖范围越广）
// 注意：不再用写死的 aspect，改为运行时按实际窗口比例自适应（窗口/拉伸变化时椭圆不变形）
uniform float ring_count : hint_range(1.0, 24.0) = 5.0;   // 环数（越大越密）
uniform float ring_curve : hint_range(1.0, 3.0) = 1.65;   // 环距分布：>1 中间稀疏、外缘渐密
uniform float line_width : hint_range(0.02, 0.5) = 0.13;  // 线宽（占环间距的比例）
uniform float flow_speed : hint_range(-2.0, 2.0) = 0.35;  // 流动速度，正数=向隧道深处推进
uniform float brightness : hint_range(0.0, 3.0) = 1.0;    // 线条亮度
uniform vec4 color_white : source_color = vec4(1.0, 1.0, 0.97, 1.0); // 近白
uniform vec4 color_gold : source_color = vec4(1.0, 0.88, 0.62, 1.0);  // 白金色
uniform float glow : hint_range(0.0, 1.0) = 0.45;         // 线外光晕
uniform float inner_fade : hint_range(0.0, 1.0) = 0.16;   // 中心(远处)线条淡出
uniform float outer_fade_start : hint_range(0.5, 1.5) = 1.0; // 外缘开始淡出的 r
uniform float outer_fade_end : hint_range(0.6, 2.0) = 1.22;  // 外缘完全淡出的 r

// ---- 中心（隧道尽头）蓝白扩散光 ----
uniform vec4 center_color : source_color = vec4(0.52, 0.76, 1.0, 1.0); // 中心光颜色（偏蓝）
uniform float center_glow : hint_range(0.0, 4.0) = 1.25;  // 中心光强度
uniform float center_size : hint_range(0.02, 0.8) = 0.15; // 中心亮核半径（r 空间）
uniform float ripple_speed : hint_range(0.0, 2.0) = 0.32; // 扩散波纹速度
uniform float ripple_strength : hint_range(0.0, 2.0) = 0.7; // 扩散波纹强度

void fragment() {
	// 按当前渲染目标（逻辑画布）的实际宽高比计算，随窗口尺寸/拉伸模式自适应
	vec2 screen_size = 1.0 / SCREEN_PIXEL_SIZE;
	float aspect = screen_size.x / screen_size.y;

	// 转成以 center 为中心的椭圆空间，r: 0=中心 1=椭圆边
	vec2 p = UV - center;
	p.x *= aspect;
	vec2 rad = vec2(radius.x * aspect, radius.y);
	float r = max(length(p / rad), 0.0001);

	// 环线相位：幂曲线让中心稀疏、外缘渐密；+TIME 使环向内推进
	float rr = pow(r, ring_curve);
	float rings = rr * ring_count + TIME * flow_speed;
	float d = abs(fract(rings + 0.5) - 0.5); // 到最近环线的距离（0=线心，最大0.5）
	float aa = fwidth(rings) * 0.75;
	float halfw = line_width * 0.5;
	float line = 1.0 - smoothstep(halfw - aa, halfw + aa, d);

	// 柔和光晕
	float halo = pow(max(0.0, 1.0 - d * 2.0), 3.0) * glow * 0.5;

	// 中心(远处)淡出 + 外缘渐隐
	float fade = smoothstep(0.0, inner_fade, r);
	fade *= 1.0 - smoothstep(outer_fade_start, outer_fade_end, r);

	// 颜色：内侧近白，外侧偏白金色
	vec3 lcol = mix(color_white.rgb, color_gold.rgb, clamp(r * 0.85, 0.0, 1.0));
	float la = clamp((line + halo) * fade * brightness, 0.0, 1.0);

	// ---- 中心（隧道尽头）蓝白扩散光 ----
	float breathe = 0.5 + 0.5 * sin(TIME * 0.9);            // 缓慢呼吸
	float core = exp(-pow(r / center_size, 2.0) * 1.8);     // 亮核
	float soft = exp(-r / (center_size * 2.4));             // 外扩柔光
	// 从中心向外扩散并淡出的光环
	float phase = fract(TIME * ripple_speed);
	float rip = exp(-pow((r - phase * 0.9) / 0.075, 2.0)) * (1.0 - phase) * (1.0 - phase);
	float cg = (core * (0.9 + 0.2 * breathe) + soft * (0.55 + 0.25 * breathe) + rip * ripple_strength) * center_glow;
	// 光只待在中心区域，避免盖住整圈线条
	float cfade = 1.0 - smoothstep(0.55, 1.0, r);
	float ca = clamp(cg * cfade, 0.0, 1.0);
	vec3 ccol = mix(center_color.rgb, vec3(1.0), clamp(core * 0.85, 0.0, 1.0));

	// 先铺中心光，再叠线条
	float out_a = ca + la * (1.0 - ca);
	vec3 out_c = (ccol * ca + lcol * la * (1.0 - ca)) / max(out_a, 0.0001);
	COLOR = vec4(out_c, out_a);
}
