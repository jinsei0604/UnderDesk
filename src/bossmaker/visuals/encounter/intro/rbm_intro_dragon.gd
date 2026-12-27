extends "res://src/bossmaker/visuals/encounter/rbm_intro_stage_base.gd"
## 竜の登場（流れと時刻は案B・第2版のまま。2026-12-27 エフェクトを作り直し）。覚醒前の緑の竜だけを使う。
## 寄り: 流れる雲を裂いて、大きな翼の影が横切る（風圧で天井から砂と小石がこぼれる）。
## 引き: 羽ばたきで床のほこりを吹き分けながら舞い降り、着地で石の床が砕ける（厚い土煙・岩・揺れ）。
## 寄り: 首をもたげて咆哮し、口から特大の炎を吐く（画面の左半分が炎で埋まる）。
## 引き: 翼を広げ切ったまま、炎が味方の頭の上を通って画面の外まで伸びる → 火の粉が降る → 題字。
## （2026-12-27 ユーザー「口から炎だすならもっと大きくだして 迫力なさすぎる」）
const SOUNDS := ["enc:dragon_wind", "enc:dragon_wing", "enc:dragon_land", "enc:dragon_roar", "enc:dragon_detonation", "game:dragon_normal_breath"]
const EXTRA_PATHS := ["res://src/bossmaker/visuals/dragon/shaders/dragon_breath.gdshader"]
const DragonBody = preload("res://src/bossmaker/visuals/rbm_dragon_body.gd")
const EYE := Color(1.0, 0.62, 0.2)
const STONEC := ["#141a26", "#1f2937", "#2d3b4c", "#3f5265", "#576d80", "#7690a0", "#a0b8c2"]
const DUSTC := ["#26303c", "#36434f", "#485765", "#5f6f7c", "#7a8a95", "#98a7af", "#bcc8cc"]
const DUST9 := ["#26303c", "#36434f", "#485765", "#5f6f7c", "#7a8a95", "#98a7af", "#bcc8cc", "#d4dde0", "#e8eef0"]
const CLOUD := ["#1a2a3c", "#223850", "#2e4a66", "#3d617e", "#517a96", "#6e97b0", "#98bccc"]
const LAND := 1.75
const ROAR := 2.20
const WIDE := 2.85
## 炎: 吸い込み → 噴き出す → 吐き終わり（その後は口から離れて流れ去る）
const INHALE := 1.98
const FIRE := 2.32
const CUT := 3.44
const FLOW_LIFE := 0.50
const REACH := 400.0
## 炎の色（竜の全体の息吹と同じ段階色）
const FIRE9 := ["#3a2226", "#7a1f1a", "#a52c1b", "#c8361c", "#f0641e", "#ff9f29", "#ffd27a", "#fff4d8", "#ffffff"]
const HOT8 := ["#c8361c", "#f0641e", "#ff9f29", "#ff9f29", "#ffd27a", "#ffd27a", "#fff4d8", "#fff4d8"]
const ORANGE := Color(1.0, 0.46, 0.15)
## 炎の舌 [口からの距離（流れの長さに対する割合）, 大きさ, 横のずれ, 傾き, 速さ]
const TONGUES := [[0.52, 1.75, -26.0, -0.10, 1.05], [0.46, 1.70, 28.0, 0.11, 0.95], [0.24, 1.45, -9.0, -0.05, 1.15], [0.20, 1.35, 12.0, 0.06, 1.05], [0.035, 1.16, 0.0, 0.0, 1.25]]

func prepare() -> void:
	super.prepare()
	eye_color = EYE

func duration() -> float:
	return 4.6

## 目・口の位置（本番の竜の本体と同じ目印。frames.json の範囲で写す）
func mark(pose: int, kind: String, foot: Vector2) -> Vector2:
	var m := Sprites.meta(asset)
	var rec: Dictionary = (m.poses as Array)[pose]
	var point: Vector2 = DragonBody.NORMAL_MARKS[pose][{"mouth": 0, "eye": 1, "tail": 2}[kind]]
	var src: Array = rec.source_bbox
	var b: Array = rec.bbox
	var raw := Vector2(b[0], b[1]) + (point - Vector2(src[0], src[1])) * Vector2(float(b[2]) / src[2], float(b[3]) / src[3])
	return (foot + (raw - Vector2(m.foot)) * float(m.scale)).round()

func eye_points() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if bs.is_empty() or float(bs.get("alpha", 1.0)) < 0.5 or shadow > 0.5:
		return out
	out.append(mark(int(bs.pose), "eye", bs.foot))
	return out

func build(f: RBMHeroFxBase) -> void:
	f.parts["cloud"] = f.mist_quad(f.back, CLOUD, {"seed": 4.0, "grain": Vector2(120, 26), "flow": 0.9, "cover": 0.72})
	f.parts["slab"] = f.slab_quad(f.back, "slab_slam", RBMFxBook.FIRE, STONEC)
	f.parts["burst"] = f.book_quad(f.back, "burst_a", DUST9, DUSTC, {"halo": 0.0, "seed": 4.0})
	f.parts["db"] = f.book_quad(f.back, "dust_back", RBMFxBook.FIRE, DUSTC, {"halo": 0.0, "seed": 5.0})
	f.parts["dust"] = f.live(f.puff_layer(f.back, DUST9, DUSTC))
	f.parts["cloud_f"] = f.mist_quad(f.front, CLOUD, {"seed": 9.0, "grain": Vector2(150, 22), "flow": 1.5, "cover": 0.50})
	f.parts["far"] = f.live(f.puff_layer(f.back, FIRE9, RBMFxBook.DRAGONSMOKE))
	var tongues: Array = []
	for i in range(TONGUES.size()):
		tongues.append(f.book_quad(f.back, "flame", FIRE9, RBMFxBook.DRAGONSMOKE, {"halo": 0.0, "seed": 21.0 + i * 2.3}))
	f.parts["tongues"] = tongues
	f.parts["core"] = _strip(f, f.front)
	f.parts["mouth"] = f.book_quad(f.front, "flame", FIRE9, RBMFxBook.SOOT, {"halo": 0.0, "seed": 6.0})
	f.parts["pop"] = f.pop_quad(f.front, 1, FIRE9, RBMFxBook.DRAGONSMOKE, {"halo": 0.8, "halo_col": Vector3(1.0, 0.56, 0.22)})
	f.parts["rocks"] = f.live(f.rock_layer(f.front, STONEC, RBMFxBook.FIRE))
	f.parts["df"] = f.book_quad(f.front, "dust_front", RBMFxBook.FIRE, DUSTC, {"halo": 0.0, "seed": 8.0})
	f.parts["dust_f"] = f.live(f.puff_layer(f.front, DUST9, DUSTC))
	f.parts["grit"] = f.live(f.pixel_batch(f.front, false))
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func act(t: float, _dt: float) -> void:
	var home: Vector2 = p.boss_foot()
	open_from_list(t)
	fade_in(t, 0.36, 0.25)
	bars(t, 0.30)
	if t < 1.25:
		p.camera.cut(2, Vector2(560, 190))
		dark_bg = 0.35
		ally_tint(Color(0.5, 0.5, 0.6))
		var k := clampf((t - 0.48) / 0.62, 0.0, 1.0)
		if t >= 0.48 and t < 1.12:
			var x := lerpf(1160.0, -60.0, k)
			bs = {"pose": 9, "foot": Vector2(x, 360 + 26 * sin(k * PI)).round(), "rim": Color(0.45, 0.80, 0.90, 0.85), "rim_off": Vector2(0, -2)}
			shadow = 0.94
		else:
			bs = {}
		p.se(0.36, "enc:dragon_wind", -4.0)
		p.se(0.55, "enc:dragon_wing", -1.0)
		p.at(0.78, "pass_shake", func(): p.camera.shake(2, 0.25))
		return
	shadow = 0.0
	if t < 2.10:
		p.at(1.25, "cut2", func(): p.camera.cut(1, Vector2(640, 360)))
		var lift := smoothstep(1.25, 1.45, t)
		dark_bg = 0.35 * (1.0 - lift)
		ally_tint(Color(0.5, 0.5, 0.6).lerp(Color.WHITE, lift))
		var d := clampf((t - 1.25) / 0.5, 0.0, 1.0)
		if t < LAND:
			var flap := int((t - 1.25) / 0.12) % 2 == 0
			bs = {"pose": 9 if flap else 4, "foot": (home + Vector2(70, -440)).lerp(home, ease_in(d) * 0.85 + d * 0.15).round()}
			p.at(1.37, "flap1", func(): p.sfx.play("enc:dragon_wing", -3.0))
			p.at(1.61, "flap2", func(): p.sfx.play("enc:dragon_wing", -2.0))
		elif t < 1.95:
			bs = {"pose": 10, "foot": home + Vector2(0, land_dip(t - LAND, 6.0))}
		else:
			bs = {"pose": 0, "foot": home}
		p.at(LAND, "land", func():
			p.camera.shake(6, 0.45)
			p.sfx.play("enc:dragon_land", 0.0))
		p.at(1.80, "brace", func(): allies_brace(true, 4.0))
		eye = 0.0
		return
	if t < WIDE:
		var mouth := mark(8, "mouth", home)
		# 口を画面の右寄りに置いて、左側をまるごと炎の場所にあける
		p.at(2.10, "cut3", func(): p.camera.cut(2, mouth + Vector2(-92, -30)))
		bs = {"pose": 1 if t < ROAR else 8, "foot": home}
		eye = 1.0
		dark_bg = lerpf(0.22, 0.42, smoothstep(FIRE - 0.10, FIRE + 0.10, t))
		dark_bg_color = Color(0.03, 0.012, 0.02)
		if t >= FIRE:
			bs["rim"] = Color(1.0, 0.62, 0.24, 0.95)
			bs["rim_off"] = Vector2(-2, -2)
		p.at(ROAR, "roar", func():
			# 声を低くした分、体感の音量が約1.3dB下がるので、鳴らす音量を上げて迫力を保つ
			p.sfx.play("enc:dragon_roar", 2.0))
		p.at(FIRE, "fire", func():
			p.sfx.play("enc:dragon_detonation", 0.0)
			p.sfx.play("game:dragon_normal_breath", 0.0, 1.35, 1.75)
			p.camera.shake(5, 0.5))
		return
	p.at(WIDE, "cut4", func():
		p.camera.cut(1, Vector2(640, 360))
		p.sfx.play("enc:dragon_wing", -4.0)
		p.camera.shake(3, 0.5))
	var lit := 1.0 - smoothstep(CUT, CUT + 0.42, t)
	dark_bg = 0.42 * lit
	bs = {"pose": 9 if t < 3.95 else 0, "foot": home}
	if lit > 0.05:
		bs["rim"] = Color(1.0, 0.62, 0.24, 0.95 * lit)
		bs["rim_off"] = Vector2(-2, -2)
	eye = 1.0 - 0.6 * smoothstep(3.0, 3.6, t)
	p.at(3.95, "relax", func(): allies_brace(false))
	title_card(t, 2.95, Color(0.55, 0.95, 0.5))

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(p.boss_foot())
	var b: RBMHeroFxBatch = f.parts["add"]
	var gr: RBMHeroFxBatch = f.parts["grit"]
	var rk: RBMFxSprites = f.parts["rocks"]
	# 流れる雲を、翼の影が裂いていく
	if t < 1.45:
		var x := 700.0
		var y := 95.0
		if not bs.is_empty() and t < 1.12:
			var foot := dot(Vector2(bs.foot))
			x = foot.x
			y = foot.y - 60.0
		elif t >= 1.12:
			x = -40.0
		var cl := 1.0 - smoothstep(1.25, 1.42, t)
		var o := {"hole": Vector4(x, y, 58.0, 0.62), "lit": Vector3(0.28, 0.46, 0.52), "lit_at": Vector3(330.0, 30.0, 190.0)}
		f.show_mist(f.parts["cloud"], Rect2(-20, 30, 680, 150), t, 0.85 * cl, o)
		f.show_mist(f.parts["cloud_f"], Rect2(-20, 70, 680, 120), t + 2.0, 0.55 * cl, o)
	else:
		(f.parts["cloud"] as ColorRect).visible = false
		(f.parts["cloud_f"] as ColorRect).visible = false
	# 風圧と咆哮で、天井から砂と小石がこぼれる
	_grit(gr, rk, g, t - 0.80, 0, Vector2(230.0, 4.0), 190.0)
	_grit(gr, rk, g, t - LAND - 0.10, 1, Vector2(230.0, -6.0), 400.0)
	_grit(gr, rk, g, t - ROAR - 0.08, 2, Vector2(g.x - 120.0, -6.0), 230.0)
	# 羽ばたくたびに、床のほこりが外へ押し分けられる
	for w in [[1.40, 0.7], [1.64, 1.0]]:
		dust_run(f.parts["dust"], g, t - float(w[0]), 22, 41 + int(float(w[0]) * 10.0), 120.0 * float(w[1]), 26.0, 10.0, 0.55, 5.0, 0.9)
		gust(f, t - float(w[0]), 0.30 * float(w[1]), 0.45)
	# 着地: 石の床が砕ける
	var a := t - LAND
	if a >= 0.0:
		floor_slab(f.parts["slab"], g + Vector2(-2, 2), a, 2.05, {"speed": 1.15, "start": 0.03, "unit": 1.08, "heat": 0.0})
		f.show_book(f.parts["burst"], g + Vector2(0, 2), 0.86, a, {"speed": 1.05, "start": 0.06, "kick": 0.10, "heat": 0.0, "erode": smoothstep(0.34, 0.95, a), "light": 0.95})
		var od := {"speed": 0.95, "start": 0.05, "erode": smoothstep(0.55, 1.45, a), "light": 0.95}
		f.show_book(f.parts["db"], g, 1.22, a, od)
		f.show_book(f.parts["df"], g + Vector2(0, 5), 1.22, a, od)
		f.debris(rk, f.parts["dust_f"], g + Vector2(0, 2), a, 30, 151, {"speed": 200.0, "up": 310.0, "size": 11.0, "life": 1.5, "hot": 0.0, "trail": 0.20, "trail_to": 0.35, "area": Vector2(48, 9)})
		f.view["shake"] += f.hit_shake(a, 18.0, 70.0, 0.5)
		gust(f, a, 0.95, 0.75)
	# 咆哮: 熱い空気を吸い込み、口から特大の炎を吐く
	_fire(f, g, t)
	f.view["shake"] += f.hit_shake(t - ROAR, 6.0, 60.0, 0.4) + f.hit_shake(t - FIRE, 15.0, 66.0, 0.55)
	# 翼を広げ切る: 風が残りの土煙を外へ払い、火の粉が流れる
	var w2 := t - WIDE
	if w2 >= 0.0:
		dust_run(f.parts["dust"], g, w2, 26, 81, 150.0, 30.0, 24.0, 0.80, 12.0, 0.9)
		dust_run(f.parts["dust_f"], g + Vector2(0, 6), w2, 14, 91, 130.0, 28.0, 30.0, 0.70, 8.0, 0.9)
		f.embers(b, Rect2(g.x - 90, g.y - 60, 180, 60), t, 26, 61, 70.0, Color("#ffb050"), RBMHeroFx.env(t, WIDE, WIDE + 0.2, 3.3, 4.1), 1.3, 10.0)
		f.view["shake"] += f.hit_shake(w2, 9.0, 60.0, 0.4)
		gust(f, w2, 0.55, 0.8)

## 炎の芯の帯（竜の全体の息吹と同じシェーダー）
func _strip(f: RBMHeroFxBase, parent: Node) -> ColorRect:
	var root := Node2D.new()
	parent.add_child(root)
	var q := ColorRect.new()
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load(EXTRA_PATHS[0])
	q.material = m
	q.visible = false
	root.add_child(q)
	f.sp(q, {"pal": RBMHeroFx.pal(HOT8), "seed": 7.3})
	return q

func _fire(f: RBMHeroFxBase, g: Vector2, t: float) -> void:
	var b: RBMHeroFxBatch = f.parts["add"]
	var q: ColorRect = f.parts["mouth"]
	var core: ColorRect = f.parts["core"]
	var close := t < WIDE
	var m := dot(mark(8 if close else 9, "mouth", p.boss_foot())) + (Vector2(3, 1) if close else Vector2(1, 2))
	# 寄りは画面の左半分へ、引きは味方の頭の上を越えて左上の空へ
	var th := deg_to_rad(20.0 if close else 26.0)
	var dir := Vector2(-cos(th), -sin(th))
	var side := Vector2(-dir.y, dir.x)
	# 吸い込み: 火の粉が口へ集まり、牙のすき間から炎がもれる
	var inh := RBMHeroFx.env(t, INHALE, INHALE + 0.16, FIRE - 0.02, FIRE + 0.03)
	if t >= 2.10:
		f.gather(b, m, t, 46, 71, 92.0, Color("#ffb04a"), inh, 2.6, 0.75)
	if inh > 0.02 and t >= ROAR:
		f.show_flame(q, m + Vector2(3, 2), Vector2(0.55, 1.0).normalized(), 0.16 * inh, t, {"rate": 1.6, "heat": 1.1})
	else:
		q.visible = false
	var e := t - FIRE
	f.show_pop(f.parts["pop"], m + dir * 16.0, 0.74, e, {"life": 0.42, "speed": 1.8, "start": 0.08, "heat": 1.05, "light": 1.0})
	core.visible = false
	if e < 0.0:
		return
	var tail_ := RBMHeroFx.ramp(t, CUT, CUT + FLOW_LIFE)
	var on := RBMHeroFx.env(t, FIRE, FIRE + 0.05, CUT, CUT + 0.42)
	# 芯の帯: 口から白く輝いて流れる
	if tail_ < 1.0:
		core.visible = true
		var root := core.get_parent() as Node2D
		var h := 84.0
		var long := REACH * 0.62
		root.position = m
		root.rotation = dir.angle()
		core.position = Vector2(0, -h * 0.5)
		core.size = Vector2(long, h)
		f.sp(core, {"aspect": long / h, "head": 1.02 * (1.0 - pow(1.0 - minf(1.0, e / FLOW_LIFE), 1.45)), "tail": tail_, "flow": e * 1.2, "speed": 4.4,
			"w0": 0.15 * (1.0 - 0.6 * tail_), "w1": 0.36 * (1.0 - 0.75 * tail_), "rough": 0.70, "core": 0.84, "cool": 0.74, "glow": 0.0, "fade": 1.0 - smoothstep(0.22, 0.62, tail_)})
	_flow(f, e, m, dir, side)
	# 炎の舌: 根元をずらして重ね、先へ行くほど大きくうねる
	var tongues: Array = f.parts["tongues"]
	for i in range(tongues.size()):
		var tq: ColorRect = tongues[i]
		var o: Array = TONGUES[i]
		var s0 := float(o[0])
		var born := smoothstep(s0 * FLOW_LIFE, s0 * FLOW_LIFE + 0.16, e)
		var gone := RBMHeroFx.ramp(t, CUT + s0 * FLOW_LIFE * 0.8, CUT + s0 * FLOW_LIFE * 0.8 + 0.26)
		if born <= 0.02 or gone >= 1.0:
			tq.visible = false
			continue
		var lean := float(o[3]) + 0.05 * sin(t * 7.0 + i * 1.7)
		var run := REACH * (s0 + 0.42 * gone)
		f.show_flame(tq, m + dir * run + side * float(o[2]), -dir.rotated(lean), float(o[1]) * (0.55 + 0.45 * born) * (1.0 + 0.06 * sin(t * 11.0 + i * 2.1)), t + i * 0.23, {"rate": o[4], "heat": 1.12 - 0.22 * s0, "light": 1.0, "erode": gone})
	# 流れに乗って飛ぶ火の粉
	for i in range(64):
		var u := fposmod(e * 1.15 * (0.7 + 0.6 * n1(i, 271)) + n1(i, 272), 1.0)
		if u > e / FLOW_LIFE or u < tail_:
			continue
		var half := lerpf(5.0, 92.0, pow(u, 0.8))
		var at := m + dir * REACH * u + side * (n1(i, 273) - 0.5) * 2.0 * half
		var cc := Color("#fff4d8") if i % 4 == 0 else Color("#ffc860")
		cc.a = 0.9 * (1.0 - u * 0.6)
		b.streak(at - dir * (7.0 + 12.0 * u), at, 1.5, Color(cc, 0.0), cc)
	# 炎の明かり: 床・壁・味方を橙に照らす
	var flick := 0.90 + 0.06 * sin(t * 31.0) + 0.04 * sin(t * 47.0)
	for k in range(3):
		var at := m + dir * (50.0 + 105.0 * k)
		f.lamp(Vector2(at.x, g.y + 4.0), 40.0 + 14.0 * k, 190.0, ORANGE, (0.62 - 0.08 * k) * on * flick)
	ally_glow(f, ORANGE, 0.85 * on * flick)
	f.view["shake"] += Vector2(0.8, 1.5) * on * sin(t * 83.0)
	# 吐いた後: 火の粉が味方の上へ降り、黒い煙が左上へ流れて消える
	for i in range(54):
		var a := t - lerpf(FIRE + 0.30, CUT + 0.30, n1(i, 281))
		var life := 0.9 + 0.5 * n1(i, 282)
		if a <= 0.0 or a >= life or close:
			continue
		var s := 0.15 + 0.80 * n1(i, 283)
		var from := m + dir * REACH * s + side * (n1(i, 284) - 0.5) * 90.0 * s
		var at := from + Vector2(-46.0 * a + 7.0 * sin(a * 5.0 + i), 18.0 * a + 62.0 * a * a)
		b.dot_px(at, 1.0 if i % 3 != 0 else 2.0, Color(Color("#ffb040").lerp(Color("#c8361c"), a / life), 1.0 - smoothstep(0.55, 1.0, a / life)))

## 炎の流れ: 口からあふれた炎の粒が広がりながら進み、外側と先から冷えて煙になる（竜の全体の息吹と同じ作り方）
func _flow(f: RBMHeroFxBase, e: float, m: Vector2, dir: Vector2, side: Vector2) -> void:
	const STEP := 0.0058
	var far: RBMFxSprites = f.parts["far"]
	var last := CUT - FIRE
	for k in range(maxi(0, int((e - FLOW_LIFE) / STEP)), int(e / STEP) + 1):
		var born := k * STEP
		if born > last:
			break
		var u := (e - born) / FLOW_LIFE
		if u <= 0.0 or u >= 1.0:
			continue
		var s := 1.04 * (1.0 - pow(1.0 - u, 1.45))
		var lat := (n1(k, 201) - 0.5) * 2.0
		if k % 3 == 0:
			lat *= 0.45
		var half := lerpf(4.0, 74.0, pow(s, 0.80))
		var at := m + dir * REACH * s + side * (lat * half + sin(k * 0.9 + e * 5.0) * 5.0 * s) + Vector2(0, -10.0 * s * s)
		var size_ := lerpf(26.0, 142.0, pow(minf(s, 1.0), 0.70)) * (0.72 + 0.5 * n1(k, 202))
		var cool := s * 0.62 + lat * lat * 0.42 * minf(1.0, s * 2.4)
		var iu := clampf(0.12 + 0.34 * s + 0.14 * absf(lat) * s + 0.16 * u * u, 0.0, 0.97)
		# 先の方は、炎の舌だけを見せる（丸い煙の輪かくを出さない）
		f.book_puff(far, at, size_, iu, k, 1.22 - 0.80 * cool, 1.1, 1.0 - smoothstep(0.52, 0.86, s))

## 天井からこぼれる砂の筋と小石
func _grit(gr: RBMHeroFxBatch, rk: RBMFxSprites, g: Vector2, s: float, k: int, from: Vector2, width: float) -> void:
	if s <= 0.0 or s > 1.6:
		return
	for j in range(5):
		var x := from.x + width * (float(j) + 0.2 + 0.6 * n1(j, 301 + k)) / 5.0
		var t0 := 0.20 * n1(j, 311 + k)
		fx.sand_fall(gr, Vector2(x, from.y), g.y - 6.0 + 20.0 * n1(j, 321 + k), s - t0, 331 + j * 5 + k, Color("#5f7282"), Color("#a8b8c0"))
		var ar := s - t0
		if ar > 0.0:
			var yy := from.y + 0.5 * 520.0 * ar * ar
			if yy < g.y:
				fx.book_rock(rk, Vector2(x + 5.0, yy), 5.0 + 4.0 * n1(j, 351 + k), j + k, ar * 1.6 + n1(j, 361), 0.0, 0.0, 1.0, 1.0)
