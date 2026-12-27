extends "res://src/bossmaker/visuals/encounter/rbm_intro_stage_base.gd"
## 狼の登場（流れと時刻は案B・第2版のまま。2026-12-27 エフェクトを作り直し）。速さ・野生・青い毛並み・黄色の目。
## 寄り: 月明かりの森に霧が流れ、低く構えた狼の目だけが黄色く光って、白い息が漏れる。
## 引き: 霧を裂いて右から一気に駆け込む（残像・土けむり・舞う木の葉）→ 前足で地面をえぐって滑り止まり、土の波が味方の方へ
## → 頭を上げて遠吠え（月が明るくなり、霧と木の葉が声に吹き払われ、味方が身構える）→ 題字 → 牙をむいて身を低くする。
## 2026-12-27 遠吠えを本物の狼の声の長さに合わせ、天を仰ぐ姿勢を長くした（全体の長さは同じ）。
const SOUNDS := ["enc:wolf_growl", "enc:wolf_eye", "enc:wolf_run", "enc:wolf_skid", "enc:wolf_howl_short", "enc:wolf_snarl"]
const EYE := Color(1.0, 0.82, 0.25)
const EARTH := ["#2a1f22", "#3a2c2e", "#4d3b3b", "#624d4a", "#79625c", "#927a71", "#ae968b"]
const MISTC := ["#0b1020", "#121a30", "#1c2742", "#293856", "#3a4d70", "#52698e", "#7590b0"]
const BREATH := ["#3c4866", "#53628a", "#7082a8", "#92a4c4", "#b6c6dc", "#d8e4f0", "#f6fbff"]
const LEAF := [Color("#3a231c"), Color("#8a5230"), Color("#d08a48")]
const MOON := Vector2(538, 21)
## 目の位置（絵の画素から測った値。前の版はポーズ4と9の値がずれて、首の後ろが光っていた）
const EYES := {0: Vector2(164, 236), 5: Vector2(182, 194), 1: Vector2(129, 361), 10: Vector2(132, 372), 9: Vector2(176, 256), 4: Vector2(126, 398)}
const DASH := 1.30
const SKID := 1.62
const HOWL := 1.98
const SNARL := 3.56
var _t := 0.0

func prepare() -> void:
	super.prepare()
	eye_color = EYE

func duration() -> float:
	return 4.5

func eye_points() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if bs.is_empty() or not EYES.has(int(bs.pose)):
		return out
	out.append(px(EYES[int(bs.pose)], Vector2(bs.foot)))
	return out

func build(f: RBMHeroFxBase) -> void:
	f.parts["sky"] = f.live(f.pixel_batch(f.back))
	f.parts["mist"] = f.mist_quad(f.back, MISTC, {"seed": 2.0, "grain": Vector2(92, 24), "flow": 0.14, "cover": 0.85})
	f.parts["dust"] = f.live(f.puff_layer(f.back, RBMFxBook.FIRE, EARTH))
	f.parts["rocks"] = f.live(f.rock_layer(f.front, RBMFxBook.EARTHROCK, RBMFxBook.FIRE))
	f.parts["dust_f"] = f.live(f.puff_layer(f.front, RBMFxBook.FIRE, EARTH))
	f.parts["breath"] = f.live(f.puff_layer(f.front, RBMFxBook.FIRE, BREATH))
	f.parts["mist_f"] = f.mist_quad(f.front, MISTC, {"seed": 6.0, "grain": Vector2(110, 20), "flow": 0.22, "cover": 0.50})
	f.parts["leaf"] = f.live(f.pixel_batch(f.front, false))
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func run_foot(t: float) -> Vector2:
	var home: Vector2 = p.boss_foot()
	if t < SKID:
		var run := int((t - DASH) / 0.06) % 2 == 0
		return (home + Vector2(620, 0)).lerp(home + Vector2(40, 0), ease_in_out((t - DASH) / 0.32)).snapped(Vector2(2, 2)) + Vector2(0, -2 if run else 0)
	return (home + Vector2(40, 0)).lerp(home, ease_out((t - SKID) / 0.3)).snapped(Vector2(2, 2))

## 駆け込みの残像（本体の後ろに、青く薄く）
func draw_body(ci: CanvasItem) -> void:
	if _t >= DASH and _t < SKID + 0.12:
		for i in range(3, 0, -1):
			var tt := _t - 0.030 * i
			if tt < DASH:
				continue
			var pose := (2 if int((tt - DASH) / 0.06) % 2 == 0 else 3) if tt < SKID else 10
			Sprites.draw(ci, asset, pose, run_foot(tt), Color(0.45, 0.72, 1.35, 0.40 - 0.10 * i), INF)
	super.draw_body(ci)

func act(t: float, _dt: float) -> void:
	_t = t
	var home: Vector2 = p.boss_foot()
	open_from_list(t)
	fade_in(t, 0.36, 0.3)
	bars(t, 0.30)
	if t < DASH:
		p.camera.cut(2, home + Vector2(-60, -60))
		dark_bg = 0.80
		ally_tint(Color(0.15, 0.15, 0.22))
		bs = {"pose": 4, "foot": home, "mod": Color(0.14, 0.16, 0.28), "rim": Color(0.55, 0.7, 1.0, 0.7), "rim_off": Vector2(2, -2)}
		eye = 0.0
		if t >= 0.72:
			eye = 0.5 if t < 0.78 else 1.0
		p.se(0.40, "enc:wolf_growl", -4.0)
		p.se(0.72, "enc:wolf_eye", -4.0)
		return
	p.at(DASH, "cut2", func(): p.camera.cut(1, Vector2(640, 360)))
	var lift := smoothstep(DASH, DASH + 0.15, t)
	dark_bg = 0.80 * (1.0 - lift) + 0.24 * lift * (1.0 - smoothstep(3.0, 3.9, t))
	ally_tint(Color(0.15, 0.15, 0.22).lerp(Color.WHITE, lift))
	eye = 0.0
	if t < SKID:
		bs = {"pose": 2 if int((t - DASH) / 0.06) % 2 == 0 else 3, "foot": run_foot(t)}
		p.se(DASH, "enc:wolf_run", -2.0)
	elif t < 1.92:
		bs = {"pose": 10, "foot": run_foot(t)}
		p.at(SKID, "skid", func():
			p.sfx.play("enc:wolf_skid", -1.0)
			p.camera.shake(3, 0.25))
	elif t < SNARL:
		var k := RBMHeroFx.env(t, HOWL, HOWL + 0.15, SNARL - 0.25, SNARL)
		bs = {"pose": 5, "foot": home, "rim": Color(0.62, 0.80, 1.0, 0.85 * k), "rim_off": Vector2(2, -2)}
		p.at(HOWL, "howl", func(): p.sfx.play("enc:wolf_howl_short", 0.0))
		p.at(2.30, "brace", func(): allies_brace(true, 4.0))
	else:
		bs = {"pose": 9 if t < 4.15 else 0, "foot": home}
		eye = 1.0 - 0.5 * smoothstep(3.95, 4.35, t)
		p.at(SNARL, "snarl", func():
			p.sfx.play("enc:wolf_snarl", -1.0)
			p.camera.shake(2, 0.2))
	p.at(4.15, "relax", func(): allies_brace(false))
	title_card(t, 2.85, Color(0.55, 0.78, 1.0))

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(p.boss_foot())
	var moonc := Color(0.58, 0.74, 1.0)
	var b: RBMHeroFxBatch = f.parts["add"]
	var out := tail(t)
	var ah := t - HOWL
	var howl := RBMHeroFx.env(t, HOWL, HOWL + 0.18, SNARL - 0.20, SNARL + 0.25)
	var sky: RBMHeroFxBatch = f.parts["sky"]
	# 月と月明かり: 遠吠えで明るくなる
	RBMHeroRooftop.glow(sky, MOON, 34.0, Color(moonc, 0.20 + 0.45 * howl) * Color(1, 1, 1, out))
	beam(sky, MOON + Vector2(-2, 4), g + Vector2(6, 4), 7.0, 58.0, Color(moonc, (0.10 + 0.20 * howl) * out), t, 0.55)
	f.lamp(g, 30.0, 150.0, moonc, (0.16 + 0.42 * howl) * out)
	# 流れる霧: 駆け込みで裂け、遠吠えで吹き払われて、また薄く戻る
	var hole := 0.0
	var hx := g.x
	if t >= DASH:
		hole = 46.0 * smoothstep(DASH, DASH + 0.2, t)
		hx = dot(run_foot(minf(t, 1.92))).x
	if ah > 0.0:
		hole = 46.0 + 300.0 * (1.0 - exp(-2.6 * ah))
	var thick := (0.95 if t < DASH else 0.70) * out * (1.0 - 0.75 * smoothstep(HOWL, HOWL + 0.9, t))
	var opt := {"hole": Vector4(hx, g.y + 2.0, hole, 0.34), "lit": Vector3(0.24, 0.34, 0.58) * (0.5 + 0.8 * howl), "lit_at": Vector3(g.x, g.y - 10.0, 150.0)}
	f.show_mist(f.parts["mist"], Rect2(-20, g.y - 58, 680, 104), t, thick, opt)
	f.show_mist(f.parts["mist_f"], Rect2(-20, g.y - 14, 680, 74), t + 3.0, thick * 0.85, opt)
	# 白い息
	if t < DASH:
		var m := dot(px(Vector2(86, 428), p.boss_foot()))
		for j in range(2):
			for i in range(12):
				var u: float = (t - float([0.82, 1.10][j]) - 0.020 * i) / 0.66
				if u <= 0.0 or u >= 1.0:
					continue
				var out_ := 1.0 - pow(1.0 - u, 2.4)
				f.book_puff(f.parts["breath"], m + Vector2(-1.0 - 34.0 * out_, 2.0 * out_ - 9.0 * u * u + 1.6 * sin(i * 0.7 + j)), 7.0 + 19.0 * sqrt(u), 0.14 + 0.30 * u, i + j * 7, 0.0, 0.62, 0.62 * (1.0 - smoothstep(0.30, 1.0, u)))
	# 駆けた跡の土けむりと、風に巻かれる木の葉
	for i in range(30):
		var s0 := DASH + (SKID - DASH) * float(i) / 30.0
		var u := (t - s0) / (0.34 + 0.26 * n1(i, 21))
		if u <= 0.0 or u >= 1.0:
			continue
		var x := dot(run_foot(s0)).x + 14.0 + 10.0 * n1(i, 22)
		f.book_puff(f.parts["dust"], Vector2(x - 10.0 * u, g.y + 4.0 - 4.0 * n1(i, 23) - 11.0 * u), (27.0 + 16.0 * n1(i, 24)) * (0.45 + 0.8 * sqrt(u)), 0.10 + 0.86 * u, i, 0.0, 0.74, 1.0)
	var lf: RBMHeroFxBatch = f.parts["leaf"]
	leaves(lf, t - DASH - 0.03, 26, 41, Rect2(g.x - 40, g.y - 46, 260, 46), Vector2(-230, -26), 0.95, LEAF, 5.0, 9.0)
	# 滑り止まる: 前足が土をえぐり、土煙が滑った向き（味方の方）へ低く押し出される
	var a := t - SKID
	if a >= 0.0:
		for i in range(34):
			var born := 0.20 * n1(i, 71)
			var s := a - born
			var u := s / (0.40 + 0.38 * n1(i, 72))
			if u <= 0.0 or u >= 1.0:
				continue
			var from := dot(run_foot(SKID + born)) + Vector2(-20.0 + 12.0 * n1(i, 73), 5.0)
			var push := (18.0 + 74.0 * n1(i, 74)) * (1.0 - exp(-4.0 * s))
			f.book_puff(f.parts["dust_f"] if i % 4 == 0 else f.parts["dust"], from + Vector2(-push, 1.0 - 5.0 * n1(i, 75) - (4.0 + 15.0 * n1(i, 76)) * u), (15.0 + 14.0 * n1(i, 77)) * (0.45 + 0.8 * sqrt(u)), 0.14 + 0.82 * u, i + 40, 0.0, 0.84, 1.0)
		f.debris(f.parts["rocks"], null, g + Vector2(-18, 2), a, 16, 31, {"speed": 150.0, "up": 170.0, "size": 5.0, "life": 1.0, "hot": 0.0, "dir": -1.0, "area": Vector2(10, 4)})
		dust_run(f.parts["dust_f"], g + Vector2(-4, 2), a, 14, 51, 44.0, 13.0, 14.0)
		f.view["shake"] += f.hit_shake(a, 9.0, 80.0, 0.3)
		gust(f, a, 0.45, 0.6)
	# 遠吠え: 声に押されて木の葉と霧が外へ舞う
	if ah >= 0.0:
		leaves(lf, ah, 16, 61, Rect2(g.x - 70, g.y - 30, 70, 30), Vector2(-120, -62), 1.2, LEAF, 5.0, 7.0)
		leaves(lf, ah, 16, 81, Rect2(g.x + 10, g.y - 30, 70, 30), Vector2(110, -66), 1.2, LEAF, 5.0, 7.0)
		# 天へ向けて、白い息が声と一緒に立ちのぼる
		leaves(lf, ah - 0.62, 16, 101, Rect2(g.x - 70, g.y - 30, 70, 30), Vector2(-126, -58), 1.2, LEAF, 5.0, 7.0)
		leaves(lf, ah - 0.62, 16, 121, Rect2(g.x + 10, g.y - 30, 70, 30), Vector2(112, -62), 1.2, LEAF, 5.0, 7.0)
		var mo := dot(px(Vector2(132, 196), p.boss_foot()))
		for j in range(34):
			var i := (j * 13) % 34
			var born := 0.042 * i
			var u := (ah - born) / 0.92
			if u <= 0.0 or u >= 1.0:
				continue
			f.plume_puff(f.parts["breath"], mo + Vector2(-28.0 * u + 7.0 * sin(born * 6.0) * u, -50.0 * (1.0 - pow(1.0 - u, 1.7))), 7.0 + 21.0 * sqrt(u), u, i, Vector2(-0.42, -0.91), 0.62, 0.66)
		f.view["shake"] += f.hit_shake(ah, 4.0, 60.0, 0.9)
		gust(f, ah - 0.10, 0.30, 1.4)
		ally_glow(f, Color("#a8ccff"), 0.55 * howl)
