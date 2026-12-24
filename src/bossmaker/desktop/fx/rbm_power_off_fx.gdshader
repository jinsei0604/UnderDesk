shader_type canvas_item;
render_mode unshaded;
// 今の画面を、area（640×360 のドット）へ縦に縮めながら明るくする（rbm_power_off_fx.gd。表示専用）。
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec4 area = vec4(0.0, 0.0, 640.0, 360.0);
uniform float k = 0.0;
uniform vec2 screen_scale = vec2(1.0); // 1280×720 の 1px が画面の何 px か
void fragment() {
	vec2 at = UV * vec2(1280.0, 720.0);
	vec2 d = floor(at / 2.0) + 0.5;
	vec2 q = (d - area.xy) / area.zw;
	vec3 c = vec3(0.0196, 0.0196, 0.0275);
	if (q.y >= 0.0 && q.y < 1.0 && q.x >= 0.0 && q.x < 1.0) {
		vec2 src = (floor(q * vec2(640.0, 360.0)) + 0.5) * 2.0;
		c = texture(screen_tex, SCREEN_UV + (src - at) * screen_scale * SCREEN_PIXEL_SIZE).rgb * (1.0 + 1.5 * k);
		c = mix(min(c, vec3(1.0)), vec3(1.0), k * 0.8);
	}
	COLOR = vec4(c, 1.0);
}
