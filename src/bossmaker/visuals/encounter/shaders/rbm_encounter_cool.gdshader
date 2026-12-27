shader_type canvas_item;
// 冷えていく溶岩の体（2026-12-27）。炉の口（core）から遠い所から順に、赤い肌が灰色の岩へ変わる。割れ目の火（ember）は最後まで残る。
uniform float cool = 0.;
uniform float ember = 0.;
uniform float heat = 0.;
uniform vec2 core = vec2(186., 136.);
uniform vec3 dark = vec3(.075, .055, .075);
uniform vec3 lite = vec3(.50, .43, .42);
uniform vec3 hot = vec3(1., .50, .14);
varying vec4 vc;
void vertex(){ vc = COLOR; }
void fragment(){
	vec4 c = texture(TEXTURE, UV);
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	float d = clamp(length(px - core) / 82., 0., 1.);
	float k = clamp(cool * 1.7 - (1. - d) * .7, 0., 1.);
	k = floor(k * 6. + .5) / 6.;
	float l = dot(c.rgb, vec3(.42, .46, .12));
	float fire = clamp((c.r - c.b * 1.3) * 1.35 - .42 + c.g * .55, 0., 1.);
	vec3 rock = mix(dark, lite, clamp(floor(l * 1.75 * 7.) / 7., 0., 1.));
	rock = mix(rock, hot * (.45 + .75 * fire), step(.30, fire) * clamp(ember * (.6 + fire), 0., 1.));
	vec3 body = mix(c.rgb, rock, k);
	body = body * (1. + heat * vec3(.55, .30, .10)) + heat * fire * vec3(.42, .26, .06);
	COLOR = vec4(body * vc.rgb, c.a * vc.a);
}
