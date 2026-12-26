extends RBMHeroFxBase
## 2026-12-26 爆発と柱を作り直し、飛び上がりは「踏み切る瞬間に姿が消え、気づくと空中にいる」に変えた（時刻・当たりは前と同じ）
## ⑤ 覚醒後・全体「双鏡執行・落陽断」＝断罪: 四人へ断罪の線が降り、ボスの振り下ろしと一緒に画面そのものが切れる。
## 刃先の通った線（一本だけ）で画面が裂け、四人をまとめて斬る。大地が裂けて黒い炎の柱が順に噴き上がり、最後に黒紅の炎が噴き出して、切れた画面が閉じる。

const T := RBMHeroFxTiming.PRESS
const TIP := Vector2(225, 276)
## 画面の切れる線。振り下ろした刃先の通り道（右上→左下）に合わせ、少しパーティー側へ寄せている。
const CUT_A := Vector2(423, -130)
const CUT_B := Vector2(117, 396)
## 線の上の基準の点（ここからの距離で裂け目の先頭を決める）
const CUT_P := Vector2(188, 274)
## パーティーの中心
const PARTY_C := Vector2(175, 225)
## 四人に当たる順（味方の番号）
const ORDER := [1, 0, 3, 2]
## 手前に出す斬線の太さ（後ろの帯に対する割合）
const FRONT_K := .17
## 地面を離れる所（ここで姿が消え、空中に現れるまで誰もいない）
const TAKEOFF := Vector2(388, 238)
## 空中で刃を振りかぶって止まる足元（ここから一気に降下する）
const HANG := Vector2(369, 142)
## 屋上の床の土ぼこり
const ROOFDUST := ["#12141d", "#1b1e2a", "#272b39", "#363b4b", "#484e60", "#5e6478", "#7a8094"]
const CORE_PAL := ["#ed274c", "#ff9a88", "#ffffff", "#ffffff", "#ffffff", "#ffffff"]
## 黒い炎の柱の高さ（jets の順）
const JET_H := [190.0, 140.0, 160.0, 120.0, 145.0, 105.0, 125.0, 110.0, 95.0, 100.0, 90.0]

var b_sky: RBMHeroFxBatch
var b_wall: RBMHeroFxBatch
var b_wall_add: RBMHeroFxBatch
var b_back: RBMHeroFxBatch
var b_front_wall: RBMHeroFxBatch
var b_front_add: RBMHeroFxBatch
var b_mix: RBMHeroFxBatch
var aura: ColorRect
var fissure: ColorRect
var jets_q: Array = []
var plume: ColorRect
var light: ColorRect
var kit: Dictionary
var side_back: Array = []
var side_front: Array = []
var gust: ColorRect
var gust2: ColorRect
var gust3: ColorRect
var rk: RBMFxSprites
var rk_back: RBMFxSprites
var blast: ColorRect
var hit_blast: ColorRect
var edge: RBMHeroFxRibbon
var edge2: RBMHeroFxRibbon
var stroke_b: RBMHeroFxRibbon
var stroke_f: RBMHeroFxRibbon
var stroke_c: RBMHeroFxRibbon
var lift_wave: ColorRect
var lift_dust_b: ColorRect
var lift_dust_f: ColorRect

## 急降下の足元（1コマごとになめらかに速くなる）。ほかの時は元の位置のまま
static func dive_foot(t: float, raw: Vector2) -> Vector2:
	var a: float = t - float(T.dive)
	var b: float = float(T.drop) - float(T.dive)
	if a >= b or t < float(T.appear):
		return raw
	if a < 0.0:
		# 空中で止まる: わずかに浮き上がって止まり、振りかぶりでもう少しだけ上がる
		return raw + Vector2(0, 4.0 * (1.0 - RBMHeroFx.ramp(t, float(T.appear) - .1, float(T.appear) + .24)) - 3.0 * RBMHeroFx.ramp(t, float(T.dive) - .08, T.dive))
	return (HANG + Vector2(0, -3)).lerp(Vector2(284, 276), pow(a / b, 1.6))

func _build() -> void:
	light = light_quad(back, 150.0, {"wall": 0.55})
	gust = wave_quad(back, ["#2c0618", "#7a0f26", "#e02646", "#ffa890", "#fff0ea"], {"seed": 1.6, "gaps": .45})
	gust2 = wave_quad(back, ["#2c0618", "#7a0f26", "#e02646", "#ffa890", "#fff0ea"], {"seed": 4.1, "gaps": .55})
	gust3 = wave_quad(back, ["#2c0618", "#7a0f26", "#e02646", "#ffa890", "#fff0ea"], {"seed": 7.7, "gaps": .5})
	lift_wave = wave_quad(back, ["#2c0618", "#7a0f26", "#e02646", "#ffa890", "#fff0ea"], {"seed": 9.3, "gaps": .55})
	lift_dust_b = book_quad(back, "dust_back", RBMFxBook.VOIDFIRE, ROOFDUST, {"halo": 0.0, "seed": 31.0})
	sp(lift_dust_b.get_meta("dust"), {"soft": 0.9})
	b_sky = batch(back)
	aura = quad(back, Rect2(0, 0, 260, 240), "aura", {"pal_a": RBMHeroFx.pal(RBMHeroFx.AURA_DARK), "pal_b": RBMHeroFx.pal(RBMHeroFx.AURA_DARK), "seed": 2.2, "corrupt": 1.2, "glow_col": Vector3(.8, .06, .18), "glow_col_b": Vector3(.8, .06, .18)})
	kit = boom_kit("burst_b", RBMFxBook.VOIDFIRE, RBMFxBook.VOIDSMOKE, {"dust_pal": RBMFxBook.VOIDDUST, "seed": 4.0, "slab": "slab_slam", "rock": RBMFxBook.ROOFTOP, "halo_col": Vector3(1.0, 0.18, 0.26), "lit": Vector3(1.0, 0.18, 0.26), "halo": 1.0})
	plume = book_quad(back, "column_back", RBMFxBook.VOIDFIRE, RBMFxBook.VOIDSMOKE, {"seed": 2.0, "halo": .8, "halo_col": Vector3(1.0, 0.18, 0.26)})
	blast = book_quad(back, "air_a", RBMFxBook.VOIDFIRE, RBMFxBook.VOIDSMOKE, {"seed": 7.0, "halo": .9, "halo_col": Vector3(1.0, 0.18, 0.26)})
	hit_blast = pop_quad(back, 1, RBMFxBook.VOIDFIRE, RBMFxBook.VOIDSMOKE, {"halo": 1.0, "halo_col": Vector3(1.0, 0.18, 0.26)})
	rk_back = rock_layer(back, RBMFxBook.ROOFTOP, RBMFxBook.VOIDFIRE)
	b_wall_add = batch(back)
	b_wall = batch(back, false)
	b_back = batch(back)
	fissure = quad(back, Rect2(-100, 225, 840, 110), "fissure", {"size": Vector2(840, 110), "origin": (TIP.x + 100.0) / 840.0, "pal": RBMHeroFx.pal(["#05030a", "#3a0f33", "#a0132f", "#ed274c", "#ff9a88", "#ffc8bc"]), "seed": 4.5})
	for i in range(10):
		jets_q.append(book_quad(back, "column" if i % 2 == 0 else "column_back", RBMFxBook.VOIDFIRE, RBMFxBook.VOIDSMOKE, {"seed": 11.0 + float(i) * 2.3, "halo": .5, "halo_col": Vector3(1.0, 0.18, 0.26)}))
	for i in range(2):
		side_back.append(book_quad(back, "dust_back", RBMFxBook.VOIDFIRE, RBMFxBook.VOIDDUST, {"halo": .4, "halo_col": Vector3(1.0, 0.18, 0.26), "seed": 21.0 + i}))
	for i in range(2):
		side_front.append(book_quad(front, "dust_front", RBMFxBook.VOIDFIRE, RBMFxBook.VOIDDUST, {"halo": 0.0, "seed": 25.0 + i}))
	# 切る線: 太い帯はボスと四人の後ろ、細い線はいちばん手前（誰も隠さずに、手前を切っているように見せる）
	var main_path := RBMHeroFx.bow(CUT_A, CUT_B, 0.0, 28)
	stroke_b = ribbon(back, RBMHeroFx.R_TEAR, {"body": .9, "taper": .32, "skew": 2.4, "rough": .6, "rough_freq": 26., "streak": .25, "gain": 1.15, "glow": .9, "glow_col": Vector3(.95, .08, .18), "seed": 2.0})
	stroke_b.set_path(main_path, 74.0)
	edge2 = ribbon(front, RBMHeroFx.R_DARK, {"body": .86, "taper": .85, "skew": .42, "rough": .55, "rough_freq": 12., "streak": .7, "glow": .9, "glow_col": Vector3(1., .08, .18), "seed": 3.0})
	edge = ribbon(front, ["#ed274c", "#ff9a88", "#ffefe8", "#ffffff", "#ffffff", "#ffffff"], {"body": .3, "taper": .9, "skew": .42, "streak": .3, "gain": 1.6, "glow": .5, "glow_col": Vector3(1., .4, .4), "seed": 6.0})
	stroke_f = ribbon(front, RBMHeroFx.R_TEAR, {"body": .15, "taper": .32, "skew": 2.4, "rough": .6, "rough_freq": 26., "streak": .25, "gain": 1.15, "glow": 0.0, "seed": 2.0})
	stroke_f.set_path(main_path, 74.0)
	stroke_c = ribbon(front, CORE_PAL, {"body": .3, "taper": .32, "skew": 2.4, "streak": .1, "gain": 2.0, "glow": .4, "glow_col": Vector3(1., .5, .5)})
	stroke_c.set_path(main_path, 18.0)
	lift_dust_f = book_quad(front, "dust_front", RBMFxBook.VOIDFIRE, ROOFDUST, {"halo": 0.0, "seed": 33.0})
	sp(lift_dust_f.get_meta("dust"), {"soft": 0.9})
	b_front_add = batch(front)
	b_front_wall = batch(front, false)
	b_mix = batch(front, false)
	rk = rock_layer(front, RBMFxBook.ROOFTOP, RBMFxBook.VOIDFIRE)

func _step(t: float) -> void:
	for b: RBMHeroFxBatch in [b_sky, b_wall, b_wall_add, b_back, b_front_add, b_front_wall, b_mix]:
		b.reset()
	rk.reset(); rk_back.reset()
	var D: float = T.drop
	var RU: float = T.rupture
	var CL: float = T.close
	var a := t - D
	var ar := t - RU
	var ac := t - CL
	view["dim"] = RBMHeroFx.key(t, [[0.0, .14], [.92, .36], [1.7, .62], [T.leap, .66], [float(T.leap) + .12, .80], [T.appear, .84], [float(T.appear) + .06, .76], [D, .82], [D + .3, .72], [RU + .2, .7], [CL + .3, .6], [5.04, .42], [6.17, .1]])
	view["dim_col"] = Color(.03, .01, .05)

	# 体の黒い炎（振り下ろしまで大きくなり続ける）
	var ap := RBMHeroFx.env(t, T.dock, 1.1, float(T.leap) - .03, float(T.leap) + .012)
	view["hero"]["dark_aura"] = RBMHeroFx.key(t, [[T.dock, 1.0], [T.edge, 1.3], [T.leap, 1.5], [T.strike, 1.85], [D, 2.2], [RU + .2, 2.2], [CL + .4, 1.7], [5.2, 1.2], [6.2, 1.0]])
	aura.visible = ap > .01
	if aura.visible:
		aura.position = foot + Vector2(-130, -236)
		sp(aura, {"power": .34 + .46 * ap, "flow": t * 2.6, "width": .18 + .1 * ap})
	embers(b_back, Rect2(foot.x - 90, foot.y - 30, 180, 34), t, 60, 2, 180.0, RBMHeroFx.C_RED, ap if t < float(T.appear) else 0.0)
	# 三眼が灯り、光が腕へ戻る
	var dock := RBMHeroFx.env(t, T.dock, T.dock + .2, 1.0, 1.25)
	if dock > 0.0:
		var c := anchor("chest")
		for i in range(3):
			var p := c + Vector2(float(i - 1) * 8.0, 0.0)
			star(b_front_add, p, dock * .85, 6, 3 + i, 22.0, 4.0, [Color(RBMHeroFx.C_RED, 1.0), RBMHeroFx.C_WHITE])
		inward(b_front_add, anchor("tip"), t, 60, 5, 6.0, 170.0, 2.2, RBMHeroFx.C_RED, dock)

	# 刃の延長（黒い炎の刃が天へ伸びる）
	var grow := RBMHeroFx.ramp(t, T.edge, 2.1)
	var up := t >= float(T.appear)
	var eo := 1.0 if up else RBMHeroFx.env(t, T.edge, T.edge + .1, float(T.leap) + .049, float(T.leap) + .05)
	# 消える時は、刃が細くなって絶える
	var thin := 1.0 if up else 1.0 - RBMHeroFx.ramp(t, float(T.leap) - .01, float(T.leap) + .05)
	# 空中では、刃が根元から一気に燃え上がる
	var lit_up := RBMHeroFx.ramp(t, float(T.appear) + .03, float(T.appear) + .15) if up else 1.0
	edge.visible = eo > 0.0
	edge2.visible = eo > 0.0
	if t >= float(T.strike):
		eo = 0.0
		edge.visible = false
		edge2.visible = false
	if eo > 0.0:
		var root := anchor("root")
		var tip := anchor("tip")
		var d := (tip - root).normalized()
		var length := 30.0 + 190.0 * grow
		var path := RBMHeroFx.bow(root, tip + d * length, 2.0 * sin(t * 6.0), 18)
		edge2.set_path(path, (26.0 + 14.0 * grow) * thin)
		edge.set_path(path, (20.0 + 7.0 * grow) * thin)
		sp(edge2, {"head": lit_up, "tail": 0.0, "flow": t * 7.0, "fade": eo})
		sp(edge, {"head": lit_up, "tail": 0.0, "flow": t * 9.0, "fade": eo})
		embers(b_front_add, Rect2(tip.x - 70, tip.y - 60, 140, 110), t, 60, 19, 200.0, RBMHeroFx.C_ROSE, grow * eo * lit_up)

	# 断罪の線: 四人の頭上から一本ずつ降りる
	var sent: Array = T.sentence
	for i in range(4):
		var s := t - float(sent[i])
		var en := 1.0 - RBMHeroFx.ramp(a, -.02, .02)
		if s >= 0.0 and en > 0.0 and present[i]:
			# 前後に並ぶ二人の線が重ならないよう、列ごとに少しずらす
			var p: Vector2 = Vector2(targets[i]) + Vector2(-5.0 if i < 2 else 5.0, 0.0)
			var drop_len := RBMHeroFx.burst(s, 18.0)
			var bright := 1.0 - .5 * RBMHeroFx.ramp(s, .1, .4)
			var y_end := lerpf(-100.0, p.y, drop_len)
			var c := Color(RBMHeroFx.C_RED, bright * en)
			var glow_c := Color(RBMHeroFx.C_RED, .3 * bright * en)
			var glow_e := Color(RBMHeroFx.C_RED, .03 * bright * en)
			b_sky.quad(Vector2(p.x - 10.0, -100), Vector2(p.x + 10.0, -100), Vector2(p.x + 10.0, y_end), Vector2(p.x - 10.0, y_end), glow_c, glow_c, glow_e, glow_e)
			b_sky.quad(Vector2(p.x - 3.5, -100), Vector2(p.x + 3.5, -100), Vector2(p.x + 3.5, y_end), Vector2(p.x - 3.5, y_end), c, c, c, c)
			var wh := Color(1, 1, 1, bright * en)
			b_front_add.quad(Vector2(p.x - 1.0, -100), Vector2(p.x + 1.0, -100), Vector2(p.x + 1.0, y_end), Vector2(p.x - 1.0, y_end), wh, wh, wh, wh)
			if drop_len > .95:
				var w_mark := 16.0 + 26.0 * (1.0 - RBMHeroFx.ramp(s, .1, .34))
				b_sky.spike(p, Vector2.LEFT, w_mark, 5.0, c, Color(c, 0.0))
				b_sky.spike(p, Vector2.RIGHT, w_mark, 5.0, c, Color(c, 0.0))
			if s < .22:
				star(b_front_add, p + Vector2(0, -24), 1.0 - RBMHeroFx.ramp(s, .05, .22), 8, 40 + i, 46.0, 7.0, [Color(RBMHeroFx.C_RED, 1.0), RBMHeroFx.C_WHITE])

	_vanish(t - float(T.leap))
	_appear(t)
	_main_cut(t, ar, ac)
	_party_hits(t)
	_jets(a, ar)
	_explode(ar)
	if a >= 0.0:
		_drop(a, t)
	else:
		fissure.visible = false
	if ar >= 0.0:
		_rupture(ar, ac)
	var lights := []
	if a >= 0.0:
		lights.append([TIP, 24.0, 170.0, Color(1.0, 0.26, 0.32), 1.7 * exp(-4.4 * a)])
		lights.append([Vector2(310, 284), 24.0, 330.0, Color(1.0, 0.20, 0.28), 1.0 * RBMHeroFx.env(a, .3, .6, .8, 1.7)])
	if ar >= 0.0:
		lights.append([PARTY_C + Vector2(6, 26), 46.0, 280.0, Color(1.0, 0.26, 0.32), 2.0 * exp(-2.4 * ar)])
	var fronts := []
	if a >= 0.0:
		fronts.append([TIP, 40.0 + 560.0 * (1.0 - exp(-3.4 * a)), 0.8 * exp(-3.6 * a)])
	if ar >= 0.0:
		fronts.append([PARTY_C + Vector2(6, 26), 40.0 + 720.0 * (1.0 - exp(-2.8 * ar)), 1.0 * exp(-3.0 * ar)])
	show_lights(light, lights, fronts, {"wave_col": Vector3(1.0, 0.18, 0.26)})
	var hits: Array = T.hits
	var events := []
	for i in range(4):
		events.append([hits[i], ORDER[i]])
		events.append([RU, i])
	ally_hits(t, events, 1.35)
	ally_launch(t, RU - .13, .96, 28.0, 19.0)
	var lit := RBMHeroFx.env(a, 0.0, .1, .5, .9) + RBMHeroFx.env(ar, 0.0, .1, .8, 1.6)
	ally_light(RBMHeroFx.sat(lit) * .9, RBMHeroFx.C_RED)
	for b: RBMHeroFxBatch in [b_sky, b_wall, b_wall_add, b_back, b_front_add, b_front_wall, b_mix]:
		b.commit()
	rk.commit(); rk_back.commit()

## 地面を離れる瞬間: 体が細い一筋に絞られて消え、足元には床を蹴った輪と土ぼこりだけが残る。
func _vanish(a: float) -> void:
	show_wave(lift_wave, TAKEOFF + Vector2(0, 2), a, {"reach": 270.0, "speed": 4.4, "life": 0.55, "trail": 52.0, "lead": 2.2})
	var o := {"speed": 1.25, "start": 0.05, "kick": 0.10, "heat": 0.0, "erode": RBMHeroFx.ramp(a, 0.10, 0.46), "light": 0.62, "fade": 1.0 - 0.9 * RBMHeroFx.ramp(a, 0.16, 0.46)}
	show_book(lift_dust_b, TAKEOFF + Vector2(0, 2), 0.92, a, o)
	show_book(lift_dust_f, TAKEOFF + Vector2(0, 4), 0.92, a, o)
	if a < 0.0 or t_of(a) >= float(T.appear):
		return
	view["hero"]["gone"] = true
	debris(rk, null, TAKEOFF, a, 9, 113, {"speed": 130.0, "up": 250.0, "size": 7.0, "life": 0.6, "area": Vector2(20, 6), "hot": 0.0})
	# 白い影になった1コマの後、もういない
	if a < 0.015:
		view["ghosts"] = [["spring", TAKEOFF + Vector2(-1, 0), Vector2.ONE, Color(RBMHeroFx.C_WHITE, 1.0)]]
	elif a < 0.048:
		view["ghosts"] = [["spring", TAKEOFF + Vector2(-1, 0), Vector2.ONE, Color(RBMHeroFx.C_RED, 0.6 if a < 0.032 else 0.28)]]
	# 上へ抜けた一筋（すぐ消える）
	if a < 0.24:
		var k := 1.0 - RBMHeroFx.ramp(a, 0.05, 0.24)
		var y0 := lerpf(TAKEOFF.y - 6.0, 20.0, RBMHeroFx.ramp(a, 0.02, 0.17))
		b_front_add.streak(Vector2(TAKEOFF.x - 6.0, y0), Vector2(TAKEOFF.x - 6.0, -30.0), 3.0 * k + 0.6, Color(RBMHeroFx.C_RED, 0.0), Color(RBMHeroFx.C_RED, k))
		b_front_add.streak(Vector2(TAKEOFF.x - 6.0, y0 + 10.0), Vector2(TAKEOFF.x - 6.0, -30.0), 1.0, Color(RBMHeroFx.C_WHITE, 0.0), Color(RBMHeroFx.C_WHITE, k))
		for i in range(7):
			var x := TAKEOFF.x - 6.0 + (RBMHeroFx.r(i, 811) - 0.5) * 54.0
			var ln := 40.0 + 90.0 * RBMHeroFx.r(i, 812)
			var y := lerpf(TAKEOFF.y - 30.0 * RBMHeroFx.r(i, 813), 10.0, RBMHeroFx.ramp(a, 0.0, 0.15 + 0.08 * RBMHeroFx.r(i, 814)))
			b_front_add.streak(Vector2(x, y), Vector2(x, y - ln), 1.0, Color(RBMHeroFx.C_CRIM, 0.0), Color(RBMHeroFx.C_ROSE, 0.7 * k))
	flecks(b_front_add, TAKEOFF + Vector2(0, -46), a, 0.5, 26, 121, 260.0, RBMHeroFx.C_ROSE, RBMHeroFx.C_RED, -PI * 0.5, PI * 0.9, 90.0, 1.4)

func t_of(a: float) -> float:
	return a + float(T.leap)

## 空中: 動きなしで、もうそこにいる。三つの目が灯り、刃が燃え上がる。降りる間は残像を引く。
func _appear(t: float) -> void:
	var a := t - float(T.appear)
	if a < 0.0:
		return
	if a < 0.22:
		# 胸の三つの灯（この姿勢では足元の真ん中より左にある）
		var c := body_foot + Vector2(-28, -45)
		var k := 1.0 - RBMHeroFx.ramp(a, .08, .22)
		for i in range(3):
			star(b_front_add, c + Vector2(float(i - 1) * 5.0, float(i - 1)), k * .55, 4, 3 + i, 17.0, 3.0, [Color(RBMHeroFx.C_RED, 1.0), RBMHeroFx.C_WHITE])
	var d := t - float(T.dive)
	var D: float = float(T.drop) - float(T.dive)
	if d > 0.03 and d < D + 0.08:
		var list := []
		for i in range(3):
			var behind := 0.030 * float(3 - i)
			var k := (0.20 + 0.14 * float(i)) * (1.0 - RBMHeroFx.ramp(d, D, D + 0.08))
			if minf(d, D) - behind > 0.0 and k > 0.0:
				list.append(["overhead", dive_foot(float(T.dive) + minf(d, D) - behind, HANG), Vector2.ONE, Color(RBMHeroFx.C_CRIM, k)])
		view["ghosts"] = list
	# 降りた道に残る細い筋（すぐ消える）
	if d > 0.03 and d < D + 0.16:
		var top := HANG + Vector2(2, -60)
		var way := (Vector2(284, 276) - HANG).normalized()
		var side := Vector2(-way.y, way.x)
		var now := dive_foot(float(T.dive) + minf(d, D - 0.001), Vector2(284, 276))
		var fade := 1.0 - RBMHeroFx.ramp(d, D - 0.02, D + 0.16)
		for i in range(9):
			var off := side * (RBMHeroFx.r(i, 821) - 0.5) * 58.0
			var from := top + off + way * 60.0 * RBMHeroFx.r(i, 822)
			var to := now + Vector2(0, -50) + off * 0.8 - way * 26.0 * RBMHeroFx.r(i, 823)
			if (to - from).dot(way) > 6.0:
				b_back.streak(from, to, 1.0 + float(i % 3 == 0), Color(RBMHeroFx.C_CRIM, 0.0), Color(RBMHeroFx.C_ROSE if i % 3 == 0 else RBMHeroFx.C_RED, 0.8 * fade))

## 振り下ろしの線。振り下ろしたコマが出た瞬間に、線は端から端までつながり、画面も一度に大きくずれる。
func _main_cut(t: float, ar: float, ac: float) -> void:
	var S: float = T.strike
	var D: float = T.drop
	var on := t >= S and ac < .14
	stroke_b.visible = on and ac < 0.0
	stroke_f.visible = on and ac < 0.0
	stroke_c.visible = on
	if not on:
		return
	var u := 1.0
	var a := t - D
	var narrow := lerpf(1.0, .34, RBMHeroFx.ramp(a, .06, .4))
	var closing := 1.0 - RBMHeroFx.ramp(ac, -.08, .0)
	var body_k := narrow * closing
	if stroke_b.visible:
		sp(stroke_b, {"head": u, "tail": 0.0, "body": .9 * body_k, "flow": t * .5, "fade": 1.0})
		sp(stroke_f, {"head": u, "tail": 0.0, "body": .9 * FRONT_K * body_k, "flow": t * .5, "fade": 1.0})
	# 閉じた瞬間に線が一度だけ光って消える
	var core_body := .3 * maxf(body_k, .45) if ac < 0.0 else .3
	sp(stroke_c, {"head": u, "tail": 0.0, "body": core_body, "flow": t, "fade": 1.0 - RBMHeroFx.ramp(ac, .0, .14)})
	if ac >= 0.0:
		return
	var d := (CUT_B - CUT_A).normalized()
	set_post({"split_world": CUT_P, "split_dir": d, "split_amt": .15 * closing, "split_gap": .022 * closing, "split_col": Vector3(1., .86, .82), "split_head": 99.0})

## 着弾の炎と、四人への当たり（画面は切らない。小さな火花だけ）。
func _party_hits(t: float) -> void:
	var a := t - float(T.drop)
	show_pop(hit_blast, TIP + Vector2(0, -16), 1.30, a, {"life": 0.62, "speed": 1.7, "start": 0.08, "heat": 0.94 - 0.55 * RBMHeroFx.ramp(a, 0.1, 0.36)})
	var hits: Array = T.hits
	for i in range(4):
		var s := t - float(hits[i])
		if s >= 0.0 and present[ORDER[i]]:
			flecks(b_front_add, target_chest(ORDER[i]), s, .6, 26, 71 + i * 9, 520.0, RBMHeroFx.C_ROSE, RBMHeroFx.C_RED, 0.0, TAU, 200.0, 1.5)

## 亀裂に沿って、黒紅の炎の柱が刃先から外へ順に噴き上がる。破断でひと回り大きく燃え上がり、煙になって消える。
func _jets(a: float, ar: float) -> void:
	var jets: Array = T.jets
	var n := 0
	for i in range(jets.size()):
		if float(jets[i][0]) < 0.0:
			continue
		var q: ColorRect = jets_q[n]
		n += 1
		var ja: float = a - float(jets[i][1])
		var surge := 1.0 + .22 * RBMHeroFx.env(ar, 0.0, .1, .3, .7)
		show_book(q, Vector2(float(jets[i][0]), 284.0 + 3.0 * sin(float(i) * 1.7)), .52 + JET_H[i] / 205.0, ja, {"speed": 1.75, "start": 0.08, "kick": 0.30, "heat": 0.98 - 0.5 * RBMHeroFx.ramp(ja, 0.25, 0.8), "erode": RBMHeroFx.ramp(ja, 0.40, 1.0), "light": 0.95, "flip": i % 3 == 0, "stretch": Vector2(1.34 + 0.16 * sin(float(i) * 2.1), surge)})

## 破断: パーティーの真ん中で黒紅の爆発が膨れ上がり、柱が画面の上まで抜ける。左右の地面も煙と火で埋まる。
func _explode(a: float) -> void:
	var ground := PARTY_C + Vector2(6, 26)
	var out2 := 1.0 - RBMHeroFx.ramp(a, 1.3, 1.9)
	show_book(plume, ground + Vector2(0, -2), 1.70, a, {"speed": 1.5, "start": 0.10, "kick": 0.44, "heat": 1.0 - 0.5 * RBMHeroFx.ramp(a, 0.32, 0.85), "erode": RBMHeroFx.ramp(a, 0.42, 1.15), "light": 1.0, "stretch": Vector2(1.3, 1.0)})
	show_book(blast, ground + Vector2(8, -62), 1.95, a, {"speed": 1.35, "start": 0.09, "kick": 0.13, "heat": 1.0 - 0.5 * RBMHeroFx.ramp(a, 0.24, 0.7), "erode": RBMHeroFx.ramp(a, 0.32, 0.98), "light": 0.95})
	show_kit(kit, ground, 2.55, a, {"life": 1.25, "out": out2, "dust": 1.85, "speed": 1.12, "light": 0.95, "heat": 1.0, "cool": 0.6})
	for i in range(2):
		var x: float = [40.0, 420.0][i]
		var b := a - 0.05 - 0.06 * float(i)
		var o := {"speed": 1.0, "start": 0.06, "kick": 0.12, "heat": 0.86 - 0.5 * RBMHeroFx.ramp(b, 0.1, 0.5), "erode": RBMHeroFx.ramp(b, 0.3, 1.05), "light": 0.95, "flip": i == 1}
		show_book(side_back[i], Vector2(x, 282), 1.55, b, o)
		show_book(side_front[i], Vector2(x, 282), 1.55, b, o)
	show_wave(gust, ground, a, {"reach": 720.0, "speed": 3.4, "life": 0.95, "trail": 120.0, "lead": 4.0})
	show_wave(gust2, ground, a - 0.10, {"reach": 420.0, "speed": 3.8, "life": 0.75, "trail": 66.0, "lead": 2.6})
	if a >= 0.0:
		debris(rk, null, ground, a, 20, 67, {"speed": 250.0, "up": 470.0, "size": 10.0, "life": 1.35, "area": Vector2(58, 16), "hot": 0.35})
		debris(rk_back, null, ground + Vector2(0, -8), a, 14, 87, {"speed": 260.0, "up": 520.0, "size": 9.0, "life": 1.35, "area": Vector2(58, 16), "hot": 0.35})

func _drop(a: float, t: float) -> void:
	# 地を横断する亀裂
	var open_ := RBMHeroFx.burst(a, 5.0)
	var f := 1.0 - RBMHeroFx.ramp(a, 1.5, 2.3)
	fissure.visible = f > 0.0
	if fissure.visible:
		var wid := key_open(a)
		sp(fissure, {"head_l": (TIP.x + 100.0) / 840.0 * (1.0 - open_ * 1.1), "head_r": lerpf((TIP.x + 100.0) / 840.0, 1.1, open_), "open_w": wid, "flow": t, "fade": f, "glow": .9})
	# 着弾
	show_wave(gust3, TIP, a, {"reach": 560.0, "speed": 3.8, "life": 0.8, "trail": 90.0, "lead": 3.2})
	sparks(b_front_add, TIP, a, .95, 80, 31, 1150.0, RBMHeroFx.C_ROSE, RBMHeroFx.C_RED, -PI * .5, PI * 1.25, 250.0, 1.8)
	debris(rk, null, TIP, a, 12, 37, {"speed": 190.0, "up": 360.0, "size": 8.0, "life": 0.95, "area": Vector2(20, 8), "hot": 0.35})
	embers(b_front_add, Rect2(-20, 240, 680, 90), t, 200, 41, 240.0, RBMHeroFx.C_RED, RBMHeroFx.env(a, .1, .5, 2.2, 2.9), 2.4, 12.0)
	view["shake"] += hit_shake(a, 15.0, 74.0, .55)

func key_open(a: float) -> float:
	return RBMHeroFx.key(a, [[0.0, 2.0], [.16, 6.0], [.5, 9.0], [.57, 14.0], [.95, 10.0], [1.5, 5.0], [2.3, 2.5]])

func _rupture(a: float, ac: float) -> void:
	# 刃の列が砕ける
	shards(b_front_add, Vector2(200, 180), a, 1.15, 26, 51, 1200.0, 6.0, RBMHeroFx.C_RED, RBMHeroFx.C_CRIM, 220.0)
	shards(b_mix, Vector2(200, 200), a, 1.25, 26, 57, 1100.0, 8.0, Color("#3a0f33"), RBMHeroFx.C_VOID, 300.0)
	flecks(b_front_add, Vector2(200, 240), a, 1.25, 110, 61, 1400.0, RBMHeroFx.C_ROSE, RBMHeroFx.C_RED, 0.0, TAU, 200.0, 1.8)
	# 閉じた瞬間、線に沿って火花が散る
	if ac >= 0.0 and ac < 1.0:
		for i in range(6):
			var p := CUT_B.lerp(CUT_A, .18 + float(i) * .13)
			flecks(b_front_add, p, ac, .7, 20, 501 + i * 7, 520.0, RBMHeroFx.C_ROSE, RBMHeroFx.C_RED, 0.0, TAU, 200.0, 1.5)
	view["shake"] += hit_shake(a, 20.0, 68.0, .9) + hit_shake(ac, 12.0, 90.0, .42)
