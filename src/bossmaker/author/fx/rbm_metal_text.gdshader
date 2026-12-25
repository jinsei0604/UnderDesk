shader_type canvas_item;
render_mode unshaded;
// 金の浮き彫りの字（rbm_metal_text.gd。表示専用）: 上ほど明るい金・まん中の暗い線・上のふちの光・まわりの濃いふちどりと影。
// mask = 字の形（1字の点 = 1px、透明 = 地）。絵は字の形の times 倍 + まわり2ドット + 影で、1ドットごとに色を決める。
uniform sampler2D mask : filter_nearest, repeat_disable;
uniform int times = 2;
uniform int drop = 1;
uniform vec4 line : source_color = vec4(0.10, 0.05, 0.02, 1.0);
uniform vec3 ramp[7] : source_color;

bool on(ivec2 p, ivec2 size) {
	if (p.x < 0 || p.y < 0 || p.x >= size.x || p.y >= size.y) return false;
	return texelFetch(mask, p / times, 0).a > 0.5;
}
void fragment() {
	ivec2 size = textureSize(mask, 0) * times;
	ivec2 at = ivec2(floor(UV * vec2(size + ivec2(4, 4 + drop))));
	ivec2 p = at - ivec2(2);
	vec4 col = vec4(0.0);
	if (on(p, size)) {
		float q = float(p.y) / max(1.0, float(size.y - 1));
		float i = times > 2 ? 5.0 - 3.0 * q : 5.7 - 1.7 * q;
		if (abs(q - 0.52) < 0.09) i -= times > 2 ? 1.2 : 0.5;
		if (!on(p - ivec2(0, 1), size)) i = 6.0;
		else if (!on(p + ivec2(0, 1), size)) i = min(i, 2.0);
		i += (at.x + at.y) % 2 == 0 ? 0.25 : -0.25;
		col = vec4(ramp[clamp(int(floor(i + 0.5)), 1, 6)], 1.0);
	} else {
		bool near = false;
		for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) near = near || on(p + ivec2(x, y), size);
		for (int d = 1; d <= drop; d++) for (int x = -1; x <= 1; x++) near = near || on(p + ivec2(x, -1 - d), size);
		if (near) col = line;
	}
	COLOR = col * vec4(1.0, 1.0, 1.0, COLOR.a);
}
