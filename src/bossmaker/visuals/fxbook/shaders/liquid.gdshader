shader_type canvas_item;
render_mode blend_premul_alpha;
// 粒が溶け合った溶岩の液体（2026-12-26）。粒の数に制限が無く、離れると首が伸びてちぎれ、近づくと1つになる。
// 粒ごとの熱と皮（冷えた所）が流れと一緒に動くので、模様が画面に貼り付かない。
uniform vec3 pal[9];
uniform float thresh = .15;
uniform vec3 glow_col = vec3(1., .45, .12);
uniform float glow = .6;
uniform float fade = 1.;
uniform float shine = 1.;
// 全体を薄くする（1 = そのまま）。fade は粒で欠けるので、静かに消す時はこちら
uniform float soft = 1.;
// 1 = 光のにじみを網点にしない（登場・撃破）
uniform float smooth_a = 0.;
float bayer4(vec2 p){
	ivec2 q = ivec2(mod(p, 4.));
	int v = q.x ^ q.y;
	return (float(((v & 1) << 3) | ((q.y & 1) << 2) | ((v & 2)) | ((q.y & 2) >> 1)) + .5) / 16.;
}
void fragment(){
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 uv = (floor(UV / px) + .5) * px;
	vec3 v = textureLod(TEXTURE, uv, 0.).rgb;
	float bay = bayer4(floor(uv / px));
	vec4 col = vec4(0.);
	float f = v.g;
	if (f > thresh) {
		float l1 = textureLod(TEXTURE, uv - vec2(px.x, 0.), 0.).g + textureLod(TEXTURE, uv - vec2(px.x * 2., 0.), 0.).g;
		float r1 = textureLod(TEXTURE, uv + vec2(px.x, 0.), 0.).g + textureLod(TEXTURE, uv + vec2(px.x * 2., 0.), 0.).g;
		float u1 = textureLod(TEXTURE, uv - vec2(0., px.y), 0.).g + textureLod(TEXTURE, uv - vec2(0., px.y * 2.), 0.).g;
		float d1 = textureLod(TEXTURE, uv + vec2(0., px.y), 0.).g + textureLod(TEXTURE, uv + vec2(0., px.y * 2.), 0.).g;
		vec3 n = normalize(vec3(-(r1 - l1), -(d1 - u1), .30));
		float lam = dot(n, normalize(vec3(-.45, -.75, .55)));
		float heat = v.r / f;
		float crust = v.b / f;
		float depth = smoothstep(thresh, thresh + .38, f);
		float t = heat * (.42 + .30 * depth) + .20 * lam - .30 * smoothstep(.40, .72, crust) + (bay - .5) * .04;
		t = max(t, .02);
		vec3 c = pal[clamp(int(t * 9.), 0, 8)];
		if (f < thresh * 1.14) { c = pal[clamp(int(heat * 2.2), 0, 2)]; }
		if (lam > .95 && depth > .3) { c = mix(c, pal[8], .8 * shine * step(.35, heat)); }
		col = vec4(c, 1.);
	} else if (glow > 0.) {
		float k = f / thresh * (v.r / max(f, .001));
		col = vec4(glow_col * (smooth_a > .5 ? k * k : floor(k * 5. + bay) / 5.) * glow * .4, 0.);
	}
	if (bay >= fade) { col = vec4(0.); }
	COLOR = col * soft;
}
