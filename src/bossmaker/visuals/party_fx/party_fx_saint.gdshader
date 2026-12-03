// 少女の聖女の祈り（2026-12-02 採用。party_fx_healer_saint.gd）: 聖女の絵の色（白く明るく・光の色・下の縁を透かす）。
shader_type canvas_item;
uniform float alpha = 1.0;
uniform float glow = 0.0;
uniform vec3 glow_col = vec3(1.0, 0.85, 0.5);
uniform float lift = 0.25;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float fb = smoothstep(0.98, 0.6, UV.y);
	vec3 col = mix(c.rgb, vec3(1.0, 0.97, 0.9), lift);
	col = mix(col, glow_col, glow);
	COLOR = vec4(col, c.a * alpha * fb);
}
