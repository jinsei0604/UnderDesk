shader_type canvas_item;
// 戦闘背景の小さな動き（2026-12-05 採用。試作 prototypes/bg_anim_2026-12-05 の bg_anim.gdshader と同じ）。表示専用。背景の絵（640×360 のドット絵を2倍）をそのまま描き、
// 印（マスク）のある所だけ、ドット単位で明るさを少し変える。計算はすべて 1 ドット単位（2×2 画素が同じ値）。
// 2026-12-05 ユーザーの判断: 元の絵をずらして揺らす動き（草・雲・旗・陽炎など）は不自然なのでやめた。明るさの変化と、層に分けた新しい動き（雲・振り子）だけ。
// light_mask: R = 光の組（0 なし、1〜15 を ×16 で）、G = 効き（0〜1）
// motion_mask: R = 空（雲の層が見える所）、B = 流れ（明るさの帯が流れる。注がれる溶けた鉄）
// 雲: 雲を抜いた空（sky_tex）の上に、雲だけの層（cloud_tex）を横へ1ドットずつ流して重ねる。雲の層は画面より広く（cloud_period）、
// 画面の端で切れていた雲は鏡写しで続きを補ってある。右の画面外へ出た雲は、しばらく後に左の画面外から入ってくる。
// 振り子: 振り子だけの絵（rig_tex）を支点のまわりに回し、ドット単位で読み直す。後ろは振り子を抜いた絵（rig_base）。

uniform sampler2D light_mask : filter_nearest;
uniform sampler2D motion_mask : filter_nearest;
uniform vec2 dots = vec2(640.0, 360.0);
uniform float t = 0.0;

uniform sampler2D sky_tex : filter_nearest;
uniform sampler2D cloud_tex : filter_nearest;
uniform float cloud_on = 0.0;
uniform float cloud_speed = 0.8; // ドット/秒
uniform float cloud_period = 640.0; // 雲の層の幅（ドット、画面の幅＋画面外の分）

uniform sampler2D rig_tex : filter_nearest;
uniform sampler2D rig_base : filter_nearest;
uniform float rig_on = 0.0;
uniform vec4 rig_rect = vec4(0.0);
uniform vec2 rig_pivot = vec2(0.0);
uniform float rig_angle = 0.0;

// 流れ: 明るさの帯が flow_dir の向きに流れる
uniform float flow_amp = 0.0;
uniform float flow_speed = 20.0;
uniform float flow_period = 14.0;
uniform vec2 flow_dir = vec2(0.0, 1.0);

// 光の組: value は台本が毎コマ決める明るさの変化（-1〜1 × 強さ）。mode 1 = ドットごとにまたたく、2 = 帯が通り過ぎる
uniform float group_value[16];
uniform float group_mode[16];
uniform vec4 group_param[16]; // mode 1: (強さ, 速さ, -, -)  mode 2・3: (強さ, 速さ, 向き x, 向き y)
uniform vec4 group_param2[16]; // mode 3（風の帯・しわの陰影）: (波長, 鋭さ, ゆらぎ, 明暗の両方なら 1)
// 背景の modulate（CanvasItem の色。2026-12-07）。fragment の COLOR には絵の色も入っているので、vertex の COLOR（頂点の色×modulate）を受け取って掛ける。
// 掛けないと、宵闇の亡霊の耐久勝利の退場が背景を明るくする所（rbm_survival_ghost.gd）が効かなかった。ふだんは白（1）なので絵は同じ。
varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

float bayer4(vec2 d) {
	int x = int(mod(d.x, 4.0));
	int y = int(mod(d.y, 4.0));
	int i = y * 4 + x;
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i]) + 0.5) / 16.0;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 d = floor(UV * dots);
	vec4 c = texture(TEXTURE, (d + 0.5) / dots);
	vec4 lm = texture(light_mask, (d + 0.5) / dots);
	vec4 mm = texture(motion_mask, (d + 0.5) / dots);
	float fm = mm.b;
	if (rig_on > 0.5 && d.x >= rig_rect.x && d.x < rig_rect.z && d.y >= rig_rect.y && d.y < rig_rect.w) {
		vec2 q = d + 0.5 - rig_pivot;
		float ca = cos(-rig_angle);
		float sa = sin(-rig_angle);
		vec2 s = floor(rig_pivot + vec2(ca * q.x - sa * q.y, sa * q.x + ca * q.y));
		vec4 spr = texture(rig_tex, (s + 0.5) / dots);
		c = spr.a > 0.5 ? spr : texture(rig_base, (d + 0.5) / dots);
	}
	if (cloud_on > 0.5 && mm.r > 0.5) {
		float off = floor(t * cloud_speed);
		float sx = mod(d.x - off, cloud_period);
		vec4 cl = texture(cloud_tex, vec2((sx + 0.5) / cloud_period, (d.y + 0.5) / dots.y));
		c = cl.a > 0.5 ? cl : texture(sky_tex, (d + 0.5) / dots);
	}
	if (fm > 0.0 && flow_amp > 0.0) {
		float ph = (dot(d, flow_dir) - t * flow_speed) / flow_period;
		float wave = sin(ph * 6.2831853) * 0.6 + sin(ph * 2.7 + 1.3) * 0.4;
		c.rgb *= 1.0 + flow_amp * fm * wave;
	}
	int g = int(floor(lm.r * 255.0 / 16.0 + 0.5));
	if (g > 0 && g < 16) {
		float v = group_value[g];
		float m = group_mode[g];
		vec4 p = group_param[g];
		if (m > 0.5 && m < 1.5) {
			v = p.x * (vnoise(vec2(t * p.y + hash(d) * 50.0, hash(d.yx) * 30.0)) - 0.5) * 2.0;
		} else if (m > 1.5 && m < 2.5) {
			float ph = fract((d.x * p.z + d.y * p.w) / 640.0 - t * p.y);
			v = p.x * (smoothstep(0.0, 0.04, ph) - smoothstep(0.04, 0.10, ph));
		} else if (m > 2.5) {
			vec4 p2 = group_param2[g];
			float ph = (dot(d, p.zw) / p2.x - t * p.y) * 6.2831853 + (vnoise(d / 48.0 + vec2(t * 0.05, 0.0)) - 0.5) * p2.z * 6.2831853;
			v = p2.w > 0.5 ? p.x * sin(ph) : p.x * pow(0.5 + 0.5 * sin(ph), p2.y);
		}
		c.rgb *= 1.0 + v * lm.g;
	}
	COLOR = c * v_modulate;
}
