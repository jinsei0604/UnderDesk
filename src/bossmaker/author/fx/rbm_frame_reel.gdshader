shader_type canvas_item;
// 色の番号の絵（rbm_frame_reel.gd。R = 番号）を、番号の色で塗る。0番は透明。
uniform vec4 colors[32];
void fragment() {
	COLOR = colors[int(texture(TEXTURE, UV).r * 255.0 + 0.5)];
}
