extends RBMHeroFxBase
## ヒーローの登場「救難信号」（流れ・時刻は 2026-11-19 ユーザーの指摘後のまま。2026-12-27 エフェクトを作り直し。
## 表示専用。戦闘の状態・乱数には触れない）。
## 夕暮れの屋上が少し暗い。左右の照射器が最初から着地点の床を照らしている（動かさない）→ 画面の上から青い炎の尾を引いた流れ星が光の中へ落ち、
## ヒーロー着地（片膝・拳を床へ。床が割れて割れ目が青く光り、煙と破片が左右へ走る）→ 立ち上がる（照射器の光に照らされる）
## → 腕を胸の前で組み（バイザーが光る）、腕を組んだまま背後で大爆発（戦隊もののヒーローの背景の爆発。中央・左・右の3つ）→ 構えへ。
## 本体は正式モーションのコマ（release1＝ヒーロー着地、blade1＝腕組み、normal＝立ち姿）を切り替えるだけ。
## 本体の状態は view["body"] = {"cel", "hidden"}。カメラは寄らない（揺れだけ）。音は assets_bossmaker/audio/hero_boss/intro.wav（1本）。
const Kit = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_stage_fx.gd")

const T := RBMHeroFxTiming.INTRO
const HOME := Vector2(390, 238)
## 照射器が照らす床（着地点）。光の帯はレンズからここまで。
const SPOT := Vector2(390, 236)
## 流れ星が落ち始める所（画面の上の黒い帯（論理39ドットまで）の向こう）
const SKY := Vector2(424, -30)
const BLUE := Color("#5cc6fa")
const PALE := Color("#c8f4ff")

var k: RBMHeroFxBase
var light: ColorRect
var b_sky: RBMHeroFxBatch
var b_back: RBMHeroFxBatch
var b_add: RBMHeroFxBatch
var slab: ColorRect
var db: ColorRect
var df: ColorRect
var tail_q: ColorRect
var col_q: ColorRect
var booms: Array = []
var pf_b: RBMFxSprites
var pf_f: RBMFxSprites
var rk_b: RBMFxSprites
var rk_f: RBMFxSprites
var _live: Array = []

func _build() -> void:
	k = Kit.new()
	add_child(k)
	k.back = back
	k.front = front
	k.stage_bg()
	light = k.light_quad(back, 150.0, {"wall": 0.55})
	b_sky = batch(back)
	slab = k.slab_quad(back, "slab_slam", RBMFxBook.BLUEPLASMA, RBMFxBook.ROOFTOP)
	b_back = batch(back, false)
	db = book_quad(back, "dust_back", RBMFxBook.BLUEPLASMA, RBMFxBook.SOOT, {"halo": 0.0, "seed": 3.0})
	var warm := Vector3(1.0, 0.52, 0.16)
	col_q = book_quad(back, "column_back", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 5.0, "halo": 0.8, "halo_col": warm})
	for i in range(3):
		booms.append(book_quad(back, ["burst_a", "burst_b", "burst_b"][i], RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 4.0 + 2.3 * i, "halo": 0.9, "halo_col": warm}))
	pf_b = puff_layer(back, RBMFxBook.FIRE, RBMFxBook.ASH)
	rk_b = rock_layer(back, RBMFxBook.ROOFTOP, RBMFxBook.FIRE)
	tail_q = book_quad(front, "flame", RBMFxBook.BLUEPLASMA, RBMFxBook.BLUESMOKE, {"halo": 0.8, "halo_col": Vector3(0.3, 0.7, 1.0), "seed": 2.0})
	pf_f = puff_layer(front, RBMFxBook.BLUEPLASMA, RBMFxBook.SOOT)
	rk_f = rock_layer(front, RBMFxBook.ROOFTOP, RBMFxBook.BLUEPLASMA)
	df = book_quad(front, "dust_front", RBMFxBook.BLUEPLASMA, RBMFxBook.SOOT, {"halo": 0.0, "seed": 5.0})
	b_add = pixel_batch(front)
	_live = [b_sky, b_back, b_add, pf_b, pf_f, rk_b, rk_f]

## 本体のコマ（切り替えは一瞬。間を埋めない）
func cel_at(t: float) -> String:
	if t < T.rise:
		return "release1"
	if t < T.arms:
		return "normal"
	if t < T.settle:
		return "blade1"
	return "normal"

func _head(t: float) -> Vector2:
	var fk := RBMHeroFx.ramp(t, T.fall, T.land)
	return SKY.lerp(HOME + Vector2(0, -20), fk * fk)

func _step(t: float) -> void:
	for l in _live:
		l.reset()
	k.lights = []
	k.waves = []
	k.view = view
	var cel := cel_at(t)
	view["body"] = {"cel": cel, "hidden": t < T.land}
	var la := t - T.land
	var ba := t - T.boom
	var ground := HOME + Vector2(0, -1)
	view["dim"] = 0.28 * RBMHeroFx.ramp(t, 0.0, 0.4) * (1.0 - RBMHeroFx.ramp(t, T.settle, T.end))
	view["dim_col"] = Color(0.03, 0.04, 0.1)
	# 照射器: 最初から着地点の床を照らしている（動かさない）→ 構えた後に消える
	var on := 1.0 - RBMHeroFx.ramp(t, T.settle, T.end - 0.1)
	RBMHeroRooftop.beam(b_sky, RBMHeroRooftop.LENS_L, SPOT, 10.0, 64.0, RBMHeroRooftop.WARM, on)
	RBMHeroRooftop.beam(b_sky, RBMHeroRooftop.LENS_R, SPOT, 10.0, 64.0, RBMHeroRooftop.WARM, on)
	k.motes(b_add, Rect2(300, 40, 180, 190), t, 34, 7, Color(1.0, 0.92, 0.72, 0.55 * on), 0.12)
	# 画面の上から流れ星が光の中へ落ちる
	if t >= T.fall and t < T.land:
		var head := _head(t)
		var dir := (HOME + Vector2(0, -20) - SKY).normalized()
		show_flame(tail_q, head + dir * 12.0, dir, 0.72, t, {"rate": 1.6, "heat": 1.1})
		RBMHeroRooftop.glow(b_sky, head, 46.0, Color(BLUE, 0.5))
		k.lamp(Vector2(head.x, 236.0), maxf(16.0, 236.0 - head.y), 150.0, Color(0.42, 0.78, 1.0), 0.55 * RBMHeroFx.ramp(t, T.fall, T.land))
	else:
		tail_q.visible = false
	for i in range(30):
		var s0 := float(T.fall) + (float(T.land) - float(T.fall)) * float(i) / 30.0
		var u := (t - s0) / (0.26 + 0.34 * RBMHeroFx.r(i, 13))
		if u <= 0.0 or u >= 1.0:
			continue
		var o := _head(s0) + Vector2((RBMHeroFx.r(i, 14) - 0.5) * (14.0 + 44.0 * u), (RBMHeroFx.r(i, 15) - 0.5) * 20.0 + 26.0 * u * u)
		b_add.dot_px(o, 1.0 if i % 3 != 0 else 2.0, Color(Color.WHITE.lerp(BLUE, u), 1.0 - u))
	# ヒーロー着地: 床が割れて割れ目が青く光り、煙と破片が左右へ走る
	if la >= 0.0:
		view["shake"] += hit_shake(la, 26.0, 70.0, 0.45)
		view["hero"]["flash"] = 0.6 * (1.0 - RBMHeroFx.ramp(la, 0.0, 0.2))
		view["hero"]["flash_col"] = PALE
		k.show_slab(slab, ground, la, {"speed": 1.25, "start": 0.04, "heat": 0.95 * (1.0 - 0.75 * smoothstep(0.25, 1.2, la)), "fade": 1.0 - smoothstep(2.6, 3.2, la), "lit": Color(0.16, 0.36, 0.50) * exp(-4.0 * la)})
		var od := {"speed": 1.0, "start": 0.08, "erode": smoothstep(0.42, 1.05, la), "light": 0.95, "heat": 0.45 * exp(-6.0 * la), "lit": Vector3(0.45, 0.80, 1.0), "lit_k": 0.85 * exp(-3.5 * la)}
		show_book(db, ground, 1.02, la, od)
		show_book(df, ground, 1.02, la, od)
		k.dust_run(pf_f, ground, la, 26, 35, 170.0, 25.0, 20.0, 0.70, 10.0, 0.86)
		debris(rk_f, null, ground, la, 22, 21, {"speed": 230.0, "up": 300.0, "size": 12.0, "hot": 0.8, "life": 1.2, "shadow": b_back, "area": Vector2(30, 8)})
		flecks(b_add, ground, la, 0.6, 50, 23, 420.0, Color.WHITE, BLUE, -PI * 0.5, PI * 0.95, 300.0, 1.3)
		k.lamp(ground, 28.0, 240.0, Color(0.42, 0.78, 1.0), 0.95 * exp(-3.6 * la) + 0.20 * exp(-1.1 * la))
		k.ripple(ground, 20.0 + 430.0 * (1.0 - exp(-3.0 * la)), 0.60 * exp(-3.6 * la), Color(0.42, 0.74, 1.0))
		if la < 0.6:
			refract_wave(ground, la, 0.6, 420.0, 5.0, 0.010)
	else:
		for q in [slab, db, df]:
			(q as ColorRect).visible = false
	# 立ち上がった後: 照射器の光に照らされる（縁が淡く光る）
	if t >= T.rise:
		view["hero"]["lit"] = 0.35 * RBMHeroFx.ramp(t, T.rise, T.rise + 0.2) * (1.0 - RBMHeroFx.ramp(t, T.settle, T.end))
		view["hero"]["lit_col"] = RBMHeroRooftop.WARM
	# 腕組み: バイザーに光が走る
	var va := t - T.arms
	if va >= 0.0 and va < 0.34:
		var v := va / 0.34
		k.twinkle(b_add, anchor("head") + Vector2(lerpf(-5.0, 7.0, v), lerpf(3.0, 0.0, v)), 13.0 * sin(PI * v), Color(1.0, 0.93, 0.72, 1.0))
	# 腕を組んだまま、背後で大爆発（中央 → 左 → 右）
	var fire := Color(1.0, 0.52, 0.18)
	show_book(col_q, HOME + Vector2(4, 0), 1.10, ba, {"speed": 1.2, "start": 0.10, "kick": 0.12, "heat": 1.1 - 0.7 * smoothstep(0.2, 0.75, ba), "erode": smoothstep(0.55, 1.15, ba), "stretch": Vector2(1.3, 1.0), "light": 0.9})
	for i in range(3):
		var b: float = ba - float([0.0, 0.05, 0.09][i])
		var at_: Vector2 = HOME + [Vector2(4, 2), Vector2(-84, -10), Vector2(90, -12)][i]
		show_book(booms[i], at_, float([1.42, 0.90, 0.96][i]), b, {"speed": 1.05, "start": 0.09, "kick": 0.15, "heat": 1.15 - 0.75 * smoothstep(0.22, 0.75, b), "erode": smoothstep(0.52, 1.10, b), "light": 0.92, "flip": i == 1})
	if ba >= 0.0:
		k.debris(rk_b, pf_b, HOME + Vector2(0, -4), ba, 24, 55, {"speed": 270.0, "up": 420.0, "size": 14.0, "hot": 1.0, "glow": 1.0, "life": 1.35, "trail": 0.30, "trail_to": 0.7, "y0": 14.0})
		flecks(b_add, HOME + Vector2(0, -60), ba, 1.0, 70, 51, 560.0, Color("#fff0c4"), Color("#ff8a24"), -PI * 0.5, PI * 1.7, 110.0, 1.4)
		flecks(b_add, HOME + Vector2(0, -60), ba, 0.8, 34, 53, 460.0, Color.WHITE, BLUE, -PI * 0.5, PI * 1.6, 90.0, 1.3)
		view["shake"] += hit_shake(ba, 18.0, 65.0, 0.5)
		k.lamp(HOME + Vector2(0, -14), 60.0, 330.0, fire, 1.0 * exp(-2.0 * ba))
		k.ripple(HOME + Vector2(0, -6), 40.0 + 460.0 * (1.0 - exp(-2.6 * ba)), 0.45 * exp(-3.2 * ba))
		if ba < 0.7:
			refract_wave(HOME + Vector2(0, -50), ba, 0.7, 480.0, 5.0, 0.010)
		view["hero"]["lit"] = maxf(float(view["hero"].get("lit", 0.0)), 0.6 * RBMHeroFx.env(ba, 0.0, 0.05, 0.4, 1.0))
		view["hero"]["lit_col"] = Color("#ffb347")
		k.motes(b_add, Rect2(180, 60, 420, 190), t * 1.8, 60, 57, Color(1.0, 0.66, 0.28, 0.95 * RBMHeroFx.env(ba, 0.3, 0.5, 0.95, 1.4)), 0.34)
	for i in range(4):
		var cur: Dictionary = view["allies"][i]
		cur["force"] = 0.60 * RBMHeroFx.env(la - 0.05 - 0.03 * i, 0.0, 0.06, 0.24, 0.6) + 0.62 * RBMHeroFx.env(ba - 0.05 - 0.03 * i, 0.0, 0.06, 0.26, 0.62)
		var blue := 0.75 * exp(-4.0 * maxf(la, 0.0)) * float(la >= 0.0)
		var red := 0.85 * exp(-2.6 * maxf(ba, 0.0)) * float(ba >= 0.0)
		cur["lit"] = maxf(blue, red)
		cur["lit_col"] = PALE if blue > red else Color("#ffb347")
	k.show_lights(light, k.lights, k.waves)
	k.light_slabs()
	for l in _live:
		l.commit()
