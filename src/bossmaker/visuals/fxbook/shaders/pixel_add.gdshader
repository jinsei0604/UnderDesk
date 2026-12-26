shader_type canvas_item;
render_mode blend_premul_alpha;
// 半分の解像度で描いた「足し算の光」を、足し算のまま重ねる
void fragment(){ COLOR = vec4(texture(TEXTURE, UV).rgb, 0.); }
