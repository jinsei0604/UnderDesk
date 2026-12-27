extends "res://src/bossmaker/visuals/encounter/rbm_defeat_stage_base.gd"
## 覚醒後の機械武者が倒れる「残された刀」（2026-12-27 作り直し。まとった墨が内側から破れて散る、という前の流れのまま）:
## 刀を地に突いて踏みとどまるが、赤い放電が体を走り、まとった墨が煮え立つ → 墨が一気に噴き上がり、体がほどける
## → 墨は竜巻のように夜空へ昇って消える（地面に墨は残らない）→ 刀が1本、そのまま地に立って残り、月明かりが刃を走る。
## 刀の絵（musha_katana.png）は本人の絵 a3.png の刀をそのまま使い、手で隠れていた柄を描き足した物（1画素 = ステージの 1px）。

const SOUNDS := ["enc:musha_stance", "enc:musha_break", "enc:musha_ink_burst", "enc:musha_wind", "enc:knight_ring", "game:lightning_impact_light"]
const Frames = preload("res://src/bossmaker/visuals/rbm_musha_frames.gd")
const KATANA := "res://assets_bossmaker/battle/vfx/musha_katana.png"
const VFX_PATHS := ["res://assets_bossmaker/battle/musha_frames/a3.png", "res://assets_bossmaker/battle/vfx/musha_katana.png"]
const INKF := ["#04050a", "#080b12", "#0d111b", "#141a27", "#1f2839", "#33405a", "#566a8a", "#93a7c2", "#dfeaf6"]
const INKS := ["#030407", "#06080d", "#0a0d14", "#10141e", "#19202d", "#28324a", "#44546f"]
const RED := Color("#ff3a44")
const HOT := Color("#ffd8cc")
const RUPTURE := 0.96
const GLINT := 2.20
const MOON := Vector2(440, 17)
## 刀の絵の左上（足元からの相対、ステージ px）と、絵の中の切っ先・鍔・柄頭
const KATANA_AT := Vector2(-83, -100)
const K_TIP := Vector2(2, 94)
const K_GUARD := Vector2(42, 27)
const K_END := Vector2(56, 3)
var sword: Node2D
var eye_on := true

func duration() -> float:
	return 3.35

func prepare() -> void:
	blow = {"hot": Color("#ffffff"), "cool": Color("#e04450"), "light": Color(1.0, 0.66, 0.62), "chips": [], "count": 0, "size": 0.0, "dust": INKS, "spark": 28}

func impact_pose() -> void:
	(p.stage.get("_visuals")["boss"] as Control).visible = false
	bs = {"fr": "a3", "foot": home() + Vector2(8, 0)}

func chest_point() -> Vector2:
	return home() + Vector2(-6, -100)

func final_advance(t: float, dt: float) -> void:
	super.final_advance(t, dt)
	bs.foot = home() + Vector2(8, 0)

func _stand() -> Vector2:
	return home() + Vector2(8, 0)

func build(f: RBMHeroFxBase) -> void:
	f.parts["spl_b"] = f.book_quad(f.back, "splash_b_back", INKF, INKS, {"halo": 0.0, "seed": 2.0})
	f.parts["air"] = f.book_quad(f.back, "air_a", INKF, INKS, {"halo": 0.0, "seed": 6.0})
	f.parts["twist_b"] = f.live(f.puff_layer(f.back, INKF, INKS))
	f.parts["column"] = f.book_quad(f.back, "column_back", INKF, INKS, {"halo": 0.0, "seed": 4.0})
	var band: Array = []
	for i in range(3):
		band.append(f.book_quad(f.back if i == 1 else f.front, "flame", INKF, INKS, {"halo": 0.0, "seed": 3.0 + i * 2.0}))
	f.parts["band"] = band
	f.parts["spl_f"] = f.book_quad(f.front, "splash_b_front", INKF, INKS, {"halo": 0.0, "seed": 2.0})
	f.parts["ink"] = f.live(RBMFxLiquid.make(f.front, hexes(INKF), {"glow": 0.0, "thresh": 0.15}))
	f.parts["twist_f"] = f.live(f.puff_layer(f.front, INKF, INKS))
	f.parts["shadow"] = f.live(f.pixel_batch(f.front, false))
	var tex: Texture2D = load(KATANA)
	var ts := Vector2(tex.get_size())
	sword = f.live(one_shape(f.front, tex, [Vector2.ZERO, Vector2(ts.x, 0), ts, Vector2(0, ts.y)], dot(_stand() + KATANA_AT), 0.5))
	f.parts["mound"] = f.live(f.rock_layer(f.front, RBMFxBook.DUST, RBMFxBook.FIRE))
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func act(t: float, _dt: float) -> void:
	p.at(0.0, "stance", func(): p.sfx.play("enc:musha_stance", -3.0, 0.0, 0.55, 0.7))
	for i in range(4):
		p.at(0.22 + 0.17 * i, "arc%d" % i, func(): p.sfx.play("game:lightning_impact_light", -8.0 + i, 0.0, 0.3, 1.2 - 0.08 * i))
	p.at(RUPTURE, "ink", func():
		p.sfx.play("enc:musha_break", 0.0)
		p.sfx.play("enc:musha_ink_burst", 1.0, 0.0, -1.0, 0.85)
		p.camera.shake(7, 0.42))
	p.at(RUPTURE + 0.35, "whirl", func(): p.sfx.play("enc:musha_wind", -4.0, 0.0, 1.5, 1.15))
	p.at(GLINT, "glint", func(): p.sfx.play("enc:knight_ring", -4.0, 0.0, 0.9, 1.5))
	bs.fr = "a3"
	bs.foot = _stand() + Vector2(sin(t * 64.0), 0).snapped(Vector2.ONE) * 2.0 * roundf(smoothstep(0.15, RUPTURE - 0.1, t))
	eye_on = t < 0.30 or int(t / 0.05) % 3 != 0
	body["pal"] = hexes(["#dfeaf6", "#566a8a", "#141a27", "#080b12", "#04050a"])
	body["char_k"] = 1.0
	body["dark"] = 0.60 * smoothstep(0.45, RUPTURE, t)
	body["dark_col"] = Vector3(0.02, 0.022, 0.035)
	body["burn"] = smoothstep(RUPTURE - 0.02, RUPTURE + 0.24, t)
	body["burn_from"] = Vector2(-20, -84)
	body["burn_reach"] = 120.0
	body["burn_dir"] = 0.45
	body["burn_grain"] = 0.12
	body["widths"] = Vector4(0.012, 0.035, 0.10, 0.34)
	gone = t > RUPTURE + 0.26

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	var s := Frames.state("a3", Vector2(bs.foot))
	s["eye"] = eye_on
	Frames.draw(ci, s, mod)

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(_stand())
	var c := g + Vector2(-6, -44)
	var e := t - RUPTURE
	var b: RBMHeroFxBatch = f.parts["add"]
	var ink: RBMFxLiquid = f.parts["ink"]
	f.view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [0.3, 0.22], [RUPTURE, 0.28], [RUPTURE + 1.1, 0.28], [GLINT + 0.45, 0.28], [duration(), 0.0]])
	f.view["dim_col"] = Color(0.02, 0.01, 0.04)
	if e < 0.05:
		_boil(f, g, t, b, ink)
	if e >= 0.0:
		_rupture(f, g, c, e, b, ink)
	_blade(f, g, t, b)

## 赤い放電と、体の上で煮え立つ墨
func _boil(f: RBMHeroFxBase, g: Vector2, t: float, b: RBMHeroFxBatch, ink: RBMFxLiquid) -> void:
	var k := smoothstep(0.12, RUPTURE, t)
	var tick := int(t / 0.06)
	for i in range(1 + int(3.0 * k)):
		var s := tick * 11 + i * 7
		if n1(s, 5) > 0.30 + 0.6 * k:
			continue
		var from := g + Vector2((n1(s, 1) - 0.6) * 44.0, -10.0 - 76.0 * n1(s, 2))
		var to := from + Vector2.from_angle(TAU * n1(s, 3)) * (18.0 + 26.0 * n1(s, 4))
		f.bolt(b, null, from, to, s, 1.4, Color(RED, 0.9), HOT, 7, 0.28)
	# 床の赤い照り返しは点滅させず、だんだん強くする（放電の明滅は体の上だけ）
	f.lamp(g + Vector2(-6, 0), 34.0, 120.0, Color(1.0, 0.30, 0.28), 0.34 * k)
	for i in range(30):
		var u := fposmod(t * (0.9 + 0.5 * n1(i, 21)) + n1(i, 22), 1.0)
		var o := g + Vector2((n1(i, 23) - 0.55) * 46.0, -4.0 - 80.0 * n1(i, 24) - 26.0 * u * k)
		ink.add(o, (2.0 + 4.6 * n1(i, 25)) * k * sin(PI * u), 0.40 * n1(i, 26), 0.0, Vector2(0, -8.0 * u * k))

func _rupture(f: RBMHeroFxBase, g: Vector2, c: Vector2, e: float, b: RBMHeroFxBatch, ink: RBMFxLiquid) -> void:
	var so := {"speed": 1.30, "start": 0.05, "kick": 0.08, "heat": 0.8, "light": 1.0, "erode": smoothstep(0.34, 0.80, e)}
	f.show_book(f.parts["spl_b"], g + Vector2(-6, 6), 1.55, e, so)
	f.show_book(f.parts["spl_f"], g + Vector2(-6, 6), 1.55, e, so)
	f.show_book(f.parts["air"], c + Vector2(0, -6), 1.70, e, {"speed": 1.35, "start": 0.05, "kick": 0.10, "heat": 0.55, "light": 0.95, "erode": smoothstep(0.22, 0.75, e)})
	f.ripple(g, 26.0 + 290.0 * (1.0 - exp(-4.8 * e)), 0.36 * exp(-4.6 * e), Color(0.50, 0.76, 1.0))
	f.lamp(g, 44.0, 260.0, Color(0.52, 0.76, 1.0), 0.75 * exp(-7.0 * e))
	ally_glow(f, Color("#e6eeff"), 0.6 * exp(-6.0 * e))
	gust(f, e, 0.9, 0.85)
	f.view["shake"] += f.hit_shake(e, 15.0, 80.0, 0.45)
	_splash(ink, c + Vector2(0, 8), e, 70, 31, g.y - 1.0)
	f.flecks(b, c, e, 0.8, 46, 61, 420.0, HOT, RED, -PI * 0.5, TAU, 160.0, 1.5)
	# 墨の竜巻が月へ昇る
	var pb: RBMFxSprites = f.parts["twist_b"]
	var pf: RBMFxSprites = f.parts["twist_f"]
	f.show_book(f.parts["column"], g + Vector2(-4, 4), 1.05, e - 0.06, {"speed": 1.25, "start": 0.08, "kick": 0.12, "heat": 0.4, "light": 0.95, "erode": smoothstep(0.42, 0.98, e)})
	# 3本の墨の帯が、互いに巻きつきながら月へ昇って細くなり消える
	for i in range(3):
		var q: ColorRect = f.parts["band"][i]
		var u := (e - 0.26 - 0.09 * i) / 1.05
		if u <= 0.0 or u >= 1.0:
			q.visible = false
			continue
		var at := _band(g, i, u)
		var dir := (_band(g, i, minf(u + 0.02, 1.0)) - _band(g, i, maxf(u - 0.02, 0.0))).normalized()
		f.show_flame(q, at, dir, (0.62 - 0.05 * i) * lerpf(1.0, 0.30, u), e + i * 0.3, {"heat": 0.55, "light": 1.05, "erode": smoothstep(0.72, 1.0, u), "phase": 9.0 * i, "tail": 1.0})
		for j in range(12):
			var w := u - 0.018 * (j + 1)
			if w <= 0.0:
				break
			var pos := _band(g, i, w) + Vector2(n1(j, 71 + i) - 0.5, n1(j, 74 + i) - 0.5) * 16.0 * (1.0 - w)
			f.book_puff(pf if i != 1 else pb, pos, (9.0 + 8.0 * n1(j, 77)) * (1.0 - 0.6 * w), 0.12 + 0.05 * j, i * 13 + j, 0.0, 1.0, 1.0)
			if j % 4 == 1:
				b.dot_px(pos + Vector2(0, -4), 1.0, Color(RED, 0.8 * (1.0 - u)))
	# 月が墨の通った後に光る
	var m := RBMHeroFx.env(e, 1.15, 1.35, 1.6, 2.1)
	if m > 0.02:
		f.twinkle(b, MOON + Vector2(4, 2), 12.0 * m, Color(0.90, 0.94, 1.0, m))

## 飛び散る墨のしずく。丸い頭の後ろに細い尾が続き、黒くつやがある。味方の前までは届かない
func _splash(ink: RBMFxLiquid, o: Vector2, e: float, n: int, seed_: int, floor_y: float) -> void:
	for k in range(n):
		var a := e - 0.06 * n1(k, seed_ + 7)
		var li := 0.90 * (0.5 + 0.5 * n1(k, seed_))
		if a <= 0.015 or a > li:
			continue
		var v0 := Vector2.from_angle(-PI * 0.5 + (n1(k, seed_ + 1) - 0.5) * PI * 1.5) * 600.0 * (0.25 + 0.85 * n1(k, seed_ + 2))
		var pos := o + Vector2((n1(k, seed_ + 3) - 0.5) * 32.0, (n1(k, seed_ + 4) - 0.5) * 34.0) + v0 * (1.0 - exp(-2.2 * a)) / 2.2 + Vector2(0, 330.0 * a * a)
		if pos.y > floor_y:
			continue
		var v := v0 * exp(-2.2 * a) + Vector2(0, 660.0 * a)
		var u := a / li
		var r := 6.0 * (0.32 + 0.95 * pow(n1(k, seed_ + 5), 2.0)) * (1.0 - u * u * u) * minf(1.0, a / 0.05) * smoothstep(176.0, 220.0, pos.x)
		for j in range(4):
			ink.add(pos - v * 0.011 * j, r * (1.0 - 0.25 * j), 0.36, 0.0, v * 0.010)

## 墨の帯の道すじ（足元 → 月）
func _band(g: Vector2, i: int, u: float) -> Vector2:
	var k := u * u * (3.0 - 2.0 * u)
	var axis := (g + Vector2(-2, -12)).lerp(MOON + Vector2(0, 8), k) + Vector2(26.0 * sin(PI * k), 0)
	var th := TAU * i / 3.0 + 8.5 * u
	return axis + Vector2(cos(th) * 30.0, sin(th) * 9.0) * (1.0 - 0.92 * k) * smoothstep(0.0, 0.14, u)

## 残った刀: 体がほどけても、刀は1本そのまま地に立って残る。切っ先が土に食い込み、月明かりが刃を走って、柄頭で一度またたく
func _blade(f: RBMHeroFxBase, g: Vector2, t: float, b: RBMHeroFxBatch) -> void:
	if t < RUPTURE - 0.02:
		return
	var o := dot(_stand() + KATANA_AT)
	var tip := o + K_TIP * 0.5
	var guard := o + K_GUARD * 0.5
	var end := o + K_END * 0.5
	var k := smoothstep(RUPTURE + 0.05, RUPTURE + 0.40, t)
	var sb: RBMHeroFxBatch = f.parts["shadow"]
	var sh := Color(0.02, 0.015, 0.03, 0.5 * k)
	sb.quad(tip + Vector2(-5, 1), tip + Vector2(26, 1), tip + Vector2(22, 3), tip + Vector2(-3, 3), sh, sh, sh, sh)
	sword.add(0, sword.pieces[0]["c"], 0.0, Color.WHITE)
	# 切っ先のまわりに盛り上がった土
	var rk: RBMFxSprites = f.parts["mound"]
	for i in range(7):
		var x := (i - 3.0) * 2.2 + n1(i, 91) - 0.5
		f.book_rock(rk, tip + Vector2(x, 1.6 - 1.4 * (1.0 - absf(i - 3.0) / 3.0) + 0.8 * n1(i, 92)), (3.2 + 1.8 * n1(i, 93)) * k, i, n1(i, 94) * 6.0, 1.0, 0.0, 0.75)
	# 月明かりが、切っ先から鍔へ刃を走る → 柄頭で一度またたく
	var a := t - GLINT
	var dir := (guard - tip).normalized()
	if a > 0.0 and a < 0.34:
		var u := a / 0.34
		var at := tip.lerp(guard, u)
		var s := sin(PI * minf(u * 1.15, 1.0))
		b.streak(at - dir * 9.0, at + dir * 2.0, 1.6, Color(0.92, 0.96, 1.0, 0.95 * s), Color(0.7, 0.85, 1.0, 0.0))
		f.twinkle(b, at, 7.0 * s, Color(0.90, 0.95, 1.0, 1.0))
	var e := a - 0.32
	if e > 0.0:
		f.twinkle(b, end, 13.0 * exp(-7.0 * e), Color(0.92, 0.96, 1.0, 1.0))
	f.lamp(Vector2(tip.x + 14.0, g.y), 26.0, 120.0, Color(0.42, 0.68, 1.0), 0.32 * smoothstep(RUPTURE + 0.7, RUPTURE + 1.2, t) + (0.25 * exp(-4.0 * a) if a > 0.0 else 0.0))
