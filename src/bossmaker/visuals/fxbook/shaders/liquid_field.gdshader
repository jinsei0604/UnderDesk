shader_type canvas_item;
render_mode blend_add;
// 液体のもと: 粒1つのふくらみ（なめらかな山）を足し合わせる。頂点の色: r=熱 g=強さ b=皮(冷えた所)
varying vec4 vc;
void vertex(){ vc = COLOR; }
void fragment(){
	vec2 d = (UV - .5) * 2.;
	float k = max(0., 1. - dot(d, d));
	k = k * k * (3. - 2. * k) * .30 * vc.g;
	COLOR = vec4(k * vc.r, k, k * vc.b, 1.);
}
