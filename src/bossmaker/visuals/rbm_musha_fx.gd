extends RBMHeroFxBase
## 2026-12-26: 朽ちた機械武者（覚醒前）の単体「無音の居合」・全体「縦断・千切」のエフェクト。
## 動き・時刻・音・当たりは本番と同じ。白い刃の線が画面を縦に裂き、裂け目の内側から墨があふれ、床が割れて土と石が飛ぶ。
## 座標は 640×360 のドット。刃の光は技の属性の色。
const Motion := preload("res://src/bossmaker/visuals/rbm_musha_motion.gd")
const FLOOR := 138.0

var kind := "single"
var hits: Array = []
var center := Vector2(175, 200)
var home := Vector2(390, 238)
var behind := Vector2(150, 250)
var feet := Vector2(214, 263)
var tone := Color.WHITE
## 刀の振りの弧 [時刻, 寿命, 始点, 制御点, 終点, 太さ]
var swipes: Array = []
## 最後の一太刀で飛ぶ墨のしずくの大きさ（覚醒後は細かい）
var drop_size := 4.6

var light: ColorRect
var shade: ColorRect
var scar: ColorRect
var wave: ColorRect
var wave2: ColorRect
var ink_back: ColorRect
var ink_front: ColorRect
var dust_back: ColorRect
var dust_front: ColorRect
var cut: ColorRect
var arc_q: ColorRect
var pool: Array[ColorRect] = []
var lq: RBMFxLiquid
var lq_floor: RBMFxLiquid
var rk: RBMFxSprites
var rkf: RBMFxSprites
var pf: RBMFxSprites
var pff: RBMFxSprites
var b_leaf: RBMHeroFxBatch
var b_leaf_f: RBMHeroFxBatch
var b: RBMHeroFxBatch
var b_ink: RBMHeroFxBatch

func _ramp6(c: Color) -> Array:
	var d := c.lerp(Color("#0a0d18"), 0.80)
	return _hex([d, c.lerp(Color("#10152a"), 0.52), c.lerp(Color("#2a3350"), 0.18), c.lerp(Color.WHITE, 0.30), c.lerp(Color.WHITE, 0.68), Color.WHITE])

func _hex(cols: Array) -> Array:
	var out := []
	for c in cols:
		out.append("#" + Color(c).to_html(false))
	return out

func _build() -> void:
	var col := Vector3(tone.r, tone.g, tone.b)
	shade = ColorRect.new()
	shade.size = Vector2(700, 420)
	shade.position = Vector2(-30, -30)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(shade)
	light = light_quad(back, FLOOR, {"wall": 0.30})
	lq_floor = RBMFxLiquid.make(back, RBMHeroFx.pal(RBMFxBook.INKLIQUID), {"glow": 0.0})
	scar = cut_quad(back, ["#17110d", "#2a1f18", "#3b2c21", "#4f3c2d", "#6b523d", "#8a6c51"], {"glow": 0.0})
	wave = wave_quad(back, _hex([Color("#2c231d"), Color("#5c4a3b"), tone.lerp(Color("#8d7660"), 0.55), tone.lerp(Color.WHITE, 0.45), Color.WHITE]), {"seed": 2.1, "gaps": .92})
	wave2 = wave_quad(back, ["#231b16", "#463729", "#755e49", "#a98e72", "#dcc8ac"], {"seed": 7.7, "gaps": .9})
	pf = puff_layer(back, RBMFxBook.COURTDUST, RBMFxBook.COURTDUST)
	b_leaf = pixel_batch(back, false)
	dust_back = book_quad(back, "dust_back", RBMFxBook.COURTFIRE, RBMFxBook.COURTDUST, {"seed": 3.0, "halo": 0.0})
	ink_back = book_quad(back, "splash_a_back" if kind == "single" else "splash_b_back", RBMFxBook.INKFIRE, RBMFxBook.INKBODY, {"seed": 4.0, "halo": 0.0, "grain": 0.03})
	rk = rock_layer(back, RBMFxBook.COURTROCK, RBMFxBook.COURTFIRE)
	arc_q = slash_quad(front, _ramp6(tone), {"glow_col": col * 0.8})
	for i in range(8):
		pool.append(cut_quad(front, _ramp6(tone), {"glow_col": col * 0.8, "glow": 0.5}))
	b_ink = pixel_batch(front, false)
	cut = cut_quad(front, _ramp6(tone), {"glow_col": col * 0.85, "glow": 0.75})
	ink_front = book_quad(front, "splash_a_front" if kind == "single" else "splash_b_front", RBMFxBook.INKFIRE, RBMFxBook.INKBODY, {"seed": 4.0, "halo": 0.0, "grain": 0.03})
	dust_front = book_quad(front, "dust_front", RBMFxBook.COURTFIRE, RBMFxBook.COURTDUST, {"seed": 3.0, "halo": 0.0})
	rkf = rock_layer(front, RBMFxBook.COURTROCK, RBMFxBook.COURTFIRE)
	pff = puff_layer(front, RBMFxBook.COURTDUST, RBMFxBook.COURTDUST)
	lq = RBMFxLiquid.make(front, RBMHeroFx.pal(RBMFxBook.INKLIQUID), {"glow": 0.0, "shine": 0.6})
	b_leaf_f = pixel_batch(front, false)
	b = pixel_batch(front, true)

## 光り始めて hold 秒おき、end 秒で消える
func _flash(a: float, hold: float, end: float) -> float:
	return smoothstep(-0.02, 0.02, a) * (1.0 - smoothstep(hold, end, a)) if a >= 0.0 else 0.0

func _step(t: float) -> void:
	for x in [rk, rkf, pf, pff, b_leaf, b_leaf_f, b, b_ink, lq, lq_floor]:
		x.reset()
	for q in [light, scar, wave, wave2, ink_back, ink_front, dust_back, dust_front, cut, arc_q]:
		q.visible = false
	for q in pool:
		q.visible = false
	shade.color = Color(0, 0, 0, 0)
	if kind == "single":
		_single(t)
	else:
		_all(t)
	for s in swipes:
		_swing(s, t - float(s[0]))
	for x in [rk, rkf, pf, pff, b_leaf, b_leaf_f, b, b_ink, lq, lq_floor]:
		x.commit()

# ---------------------------------------------------------------- 足元の砂ぼこり・消えた所の空気
func _foot_dust(p: Vector2, a: float, k: float, dir: float = 0.0) -> void:
	if a < 0.0 or a > 0.75:
		return
	for i in range(9):
		var side := -1.0 if i % 2 == 0 else 1.0
		var u := a / (0.5 + 0.25 * RBMHeroFx.r(i, 71))
		if u >= 1.0:
			continue
		var sp_ := (0.35 + 0.65 * RBMHeroFx.r(i, 72)) * (1.0 + dir * side)
		var x := side * (3.0 + 27.0 * sp_ * RBMHeroFx.burst(a, 6.0)) * k
		var y := -2.0 - 9.0 * u * RBMHeroFx.r(i, 73) * k + 4.0 * (RBMHeroFx.r(i, 74) - 0.5)
		book_puff(pf, p + Vector2(x, y), (10.0 + 9.0 * RBMHeroFx.r(i, 75)) * k * (0.55 + 0.6 * u), 0.16 + 0.8 * u, i, 0.0, 0.70)

func _vanish(p: Vector2, a: float, k: float) -> void:
	if a < 0.0 or a > 0.26:
		return
	for i in range(16):
		var th := (RBMHeroFx.r(i, 81) - 0.5) * PI * 0.9 + (0.0 if i % 2 == 0 else PI)
		var o := p + Vector2((RBMHeroFx.r(i, 82) - 0.5) * 24.0, (RBMHeroFx.r(i, 83) - 0.5) * 66.0)
		var d := Vector2(cos(th), sin(th) * 0.5)
		var r0 := (6.0 + 34.0 * RBMHeroFx.r(i, 84)) * RBMHeroFx.burst(a, 11.0) * k
		var ln := (10.0 + 10.0 * RBMHeroFx.r(i, 85)) * (1.0 - a / 0.26) * k
		var c := tone.lerp(Color.WHITE, 0.5)
		c.a = 0.75 * (1.0 - a / 0.26)
		b.line((o + d * r0).round(), (o + d * (r0 + ln)).round(), 1.0, Color(c, 0.0), c)

## 刀の振り: 3点を通る円の弧
func _swing(s: Array, a: float) -> void:
	if a < 0.0 or a >= float(s[1]):
		return
	var p0: Vector2 = s[2]
	var p2: Vector2 = s[4]
	var p1: Vector2 = p0 * 0.25 + Vector2(s[3]) * 0.5 + p2 * 0.25
	var d := 2.0 * (p0.x * (p1.y - p2.y) + p1.x * (p2.y - p0.y) + p2.x * (p0.y - p1.y))
	if absf(d) < 0.01:
		return
	var c := Vector2(
		(p0.length_squared() * (p1.y - p2.y) + p1.length_squared() * (p2.y - p0.y) + p2.length_squared() * (p0.y - p1.y)) / d,
		(p0.length_squared() * (p2.x - p1.x) + p1.length_squared() * (p0.x - p2.x) + p2.length_squared() * (p1.x - p0.x)) / d)
	var a0 := (p0 - c).angle()
	var am := a0 + angle_difference(a0, (p1 - c).angle())
	var a1 := am + angle_difference(am, (p2 - c).angle())
	show_slash(arc_q, [[c, c.distance_to(p0), float(s[5]), a0, a1]], a, {"life": float(s[1]), "hold": 0.05, "draw": 0.045, "from": 0.4})

# ---------------------------------------------------------------- 竹の葉
func _leaves(o: Vector2, a: float, n: int, seed_: int, power: float) -> void:
	if a < 0.0 or a > 2.4:
		return
	for i in range(n):
		var life := 1.3 + 1.0 * RBMHeroFx.r(i, seed_)
		var aa := a - 0.12 * RBMHeroFx.r(i, seed_ + 1)
		if aa <= 0.0 or aa >= life:
			continue
		var side := -1.0 if RBMHeroFx.r(i, seed_ + 2) < 0.5 else 1.0
		var v := Vector2(side * (90.0 + 330.0 * RBMHeroFx.r(i, seed_ + 3)), -60.0 - 230.0 * RBMHeroFx.r(i, seed_ + 4)) * power
		var k := (1.0 - exp(-aa * 2.6)) / 2.6
		var sway := sin(aa * (4.0 + 3.0 * RBMHeroFx.r(i, seed_ + 5)) + i) * 7.0 * minf(1.0, aa)
		var p := o + Vector2((RBMHeroFx.r(i, seed_ + 6) - 0.5) * 60.0, (RBMHeroFx.r(i, seed_ + 7) - 0.5) * 60.0) + v * k + Vector2(sway, 26.0 * aa * aa + 12.0 * aa)
		var th := aa * (5.0 + 6.0 * RBMHeroFx.r(i, seed_ + 8)) * side * exp(-aa * 0.7) + i * 1.7
		var ln := 2.4 + 2.2 * RBMHeroFx.r(i, seed_ + 9)
		var d := Vector2(cos(th), sin(th) * 0.8) * ln
		var nrm := Vector2(-d.y, d.x).normalized() * (0.75 + 0.6 * absf(sin(aa * 5.0 + i)))
		var g := RBMHeroFx.r(i, seed_ + 10)
		var c := Color("#33491f").lerp(Color("#7f9a3f"), g)
		c = c.lerp(tone.lerp(Color.WHITE, 0.4), 0.5 * (1.0 - smoothstep(0.0, 0.25, a)))
		c.a = 1.0 - smoothstep(life - 0.4, life, aa)
		var bb: RBMHeroFxBatch = b_leaf_f if i % 3 != 0 else b_leaf
		bb.tri(p - d, p + nrm, p + d, c, c, c)
		bb.tri(p - d, p - nrm, p + d, c.darkened(0.3), c.darkened(0.3), c.darkened(0.3))

# ---------------------------------------------------------------- 大きな一太刀
## g: 斬った相手（または全員の真ん中）の足元
## mark: 床に傷と墨の跡を残すか（全体攻撃では残さない。2026-12-26 ユーザー）
## line: 刃の線 [始まり, 終わり, 太さ, show_cut の opt]（空なら画面を縦に裂く線）
func _finale(g: Vector2, a: float, k: float, mark: bool = true, line: Array = []) -> void:
	if a < 0.0:
		return
	var x := g.x
	# まわりが一瞬だけ墨の暗さに沈み、刃の線だけが白い
	var dk := smoothstep(0.0, 0.03, a) * (1.0 - smoothstep(0.10, 0.55, a))
	shade.color = Color(0.012, 0.016, 0.035, 0.62 * dk)
	view["dim"] = dk * 0.5
	show_lights(light, [[g, 50.0 * k, 190.0 * k, tone.lerp(Color(0.8, 0.88, 1.0), 0.6), 0.70 * _flash(a, 0.08, 0.5)]], [[g, 40.0 + 420.0 * RBMHeroFx.burst(a, 2.4), 0.45 * (1.0 - smoothstep(0.1, 0.8, a))]], {"wave_col": Vector3(tone.r, tone.g, tone.b)})
	if line.is_empty():
		show_cut(cut, Vector2(x + 3.0, -26.0), Vector2(x - 2.0, minf(g.y + 92.0 * k, 372.0)), 15.0 * k, a, {"life": 0.62, "thin": 0.10, "draw": 0.045, "hold": 0.09, "open": 1.0, "t0": 0.10, "t1": 0.34, "flow": 4.5, "seed": 1.0 + k})
	else:
		show_cut(cut, line[0], line[1], float(line[2]), a, line[3])
	# 床に残る傷（奥は細く、手前は太い）
	if a >= 0.03 and mark:
		show_cut(scar, Vector2(x + 2.0, g.y - 58.0 * k), Vector2(x - 4.0, minf(g.y + 112.0 * k, 380.0)), 5.5 * k, a, {"life": 9.0, "draw": 0.05, "open": 0.9, "decay": 0.9 * smoothstep(1.5, 2.3, a), "t0": 0.35, "t1": 0.22, "persp": 1.0, "jag": 0.3, "flow": 0.0, "seed": 3.0})
	show_wave(wave, g + Vector2(0, 3), a - 0.02, {"reach": 380.0 * k, "speed": 3.1, "life": 0.85, "lead": 1.9, "trail": 54.0, "squash": .34, "power": 0.95})
	show_wave(wave2, g + Vector2(0, 3), a - 0.12, {"reach": 330.0 * k, "speed": 2.6, "life": 0.95, "lead": 1.6, "trail": 44.0, "squash": .34, "power": 0.8})
	# 裂け目から左右へ押し出される土の壁
	var er := smoothstep(0.55, 1.45, a)
	var lit := Vector3(tone.r, tone.g, tone.b).lerp(Vector3(0.85, 0.72, 0.58), 0.5) * 0.7
	var lk := 0.9 * (1.0 - smoothstep(0.05, 0.5, a))
	show_book(dust_back, g + Vector2(0, 4), 1.75 * k, a - 0.02, {"speed": 0.95, "start": 0.15, "kick": 0.16, "heat": 0.0, "erode": smoothstep(0.30, 1.1, a), "light": 0.55, "light_add": 0.36, "lit": lit, "lit_k": 0.5 * lk})
	show_book(dust_front, g + Vector2(0, 10), 1.5 * k, a - 0.05, {"speed": 0.95, "start": 0.14, "kick": 0.14, "heat": 0.0, "erode": smoothstep(0.20, 0.8, a), "light": 0.52, "light_add": 0.30, "lit": lit, "lit_k": 0.5 * lk})
	# 裂け目からあふれる墨
	var ie := smoothstep(0.24, 0.72, a)
	show_book(ink_back, g + Vector2(0, 8), 1.15 * k, a - 0.03, {"speed": 1.0, "start": 0.05, "kick": 0.12, "heat": 0.0, "erode": ie, "lit": lit, "lit_k": 0.12 * lk})
	show_book(ink_front, g + Vector2(0, 14), 0.90 * k, a - 0.03, {"speed": 1.0, "start": 0.05, "kick": 0.12, "heat": 0.0, "erode": ie, "lit": lit, "lit_k": 0.12 * lk})
	var io := {"speed": 430.0 * k, "size": drop_size, "stretch": 0.026, "life": 1.3, "spread": PI * 1.05, "area": Vector2(12, 70), "grav": 760.0, "floor": g.y + 40.0}
	var o := g + Vector2(0, -52)
	drops(lq, o, a - 0.03, int(46 * k), 61, io)
	if mark:
		io["stay"] = 1.5
		io["depth"] = 34.0
		stains(lq_floor, o, a - 0.03, int(46 * k), 61, io)
	debris(rk, null, g + Vector2(0, -2), a - 0.02, int(26 * k), 41, {"speed": 190.0, "up": 330.0, "size": 9.0, "life": 1.5, "hot": 0.0, "glow": 0.0, "area": Vector2(10, 40), "y0": 18.0})
	debris(rkf, null, g + Vector2(0, 14), a - 0.02, int(12 * k), 47, {"speed": 230.0, "up": 270.0, "size": 11.0, "life": 1.4, "hot": 0.0, "glow": 0.0, "area": Vector2(12, 20), "y0": 30.0})
	flecks(b, g + Vector2(0, -40), a, 0.5, 40, 91, 520.0, Color.WHITE, tone.lerp(Color("#5a6a90"), 0.4), 0.0, TAU, 260.0, 1.2)
	_leaves(g + Vector2(0, -60), a, int(46 * k), 131, 1.0 * k)

# ---------------------------------------------------------------- ① 無音の居合
func _single(t: float) -> void:
	var hit: Vector2 = hits[0]
	_foot_dust(home, t - 0.40, 0.55)
	_foot_dust(home + Vector2(-3, 0), t - 1.22, 1.15, 0.5)
	_foot_dust(behind + Vector2(4, 0), t - 1.28, 1.1)
	_foot_dust(behind, t - 1.88, 0.6)
	_foot_dust(home, t - 1.96, 0.8)
	_vanish(home + Vector2(0, -44), t - 1.22, 1.0)
	_vanish(behind + Vector2(0, -40), t - 1.28, 0.8)
	_vanish(behind + Vector2(0, -40), t - 1.88, 0.6)
	_vanish(home + Vector2(0, -40), t - 1.96, 0.7)
	# 背後からの初撃: 相手を抜ける一筋と、遅れて開く斜めの傷
	var a1 := t - Motion.SINGLE_FIRST_HIT
	show_cut(pool[0], hit + Vector2(-70, 12), hit + Vector2(126, -14), 3.0, t - 1.30, {"life": 0.40, "draw": 0.05, "hold": 0.08, "open": 0.8, "flow": 5.0, "seed": 2.0})
	show_cut(pool[1], hit + Vector2(44, -52), hit + Vector2(-8, 40), 3.4, a1, {"life": 0.38, "draw": 0.04, "hold": 0.08, "open": 0.9, "flow": 4.0, "seed": 4.0, "t0": 0.6, "t1": 0.25})
	if a1 >= 0.0:
		flecks(b, hit, a1, 0.34, 22, 21, 330.0, Color.WHITE, tone.lerp(Color("#5a6a90"), 0.4), -0.13, PI * 0.8, 200.0, 1.0)
		var io := {"speed": 240.0, "size": 3.6, "life": 0.8, "spread": PI * 1.1, "area": Vector2(16, 20), "grav": 640.0, "floor": feet.y + 14.0}
		drops(lq, hit, a1, 16, 23, io)
		io["stay"] = 0.9
		io["depth"] = 12.0
		stains(lq_floor, hit, a1, 16, 23, io)
		show_lights(light, [[feet, 30.0, 120.0, tone.lerp(Color(0.8, 0.88, 1.0), 0.5), 0.7 * _flash(a1, 0.05, 0.25)]])
	_finale(feet, t - Motion.SINGLE_FINAL, 1.0)

# ---------------------------------------------------------------- ② 縦断・千切
func _all(t: float) -> void:
	_foot_dust(home, t - 0.75, 0.6)
	_foot_dust(home + Vector2(-12, 0), t - 1.43, 1.5, -0.4)
	_foot_dust(home, t - 3.84, 0.6)
	_foot_dust(home + Vector2(-5, 0), t - 4.2, 1.1)
	var a1 := t - Motion.ALL_FIRST
	if a1 >= 0.0 and a1 < 0.6:
		var lights := []
		for i in range(mini(hits.size(), 4)):
			var h: Vector2 = hits[i]
			var d := a1 - 0.012 * i
			show_cut(pool[i * 2], h + Vector2(33, -52), h + Vector2(-20, 36), 3.2, d, {"life": 0.38, "draw": 0.04, "hold": 0.08, "open": 0.9, "flow": 4.0, "seed": 2.0 + i})
			show_cut(pool[i * 2 + 1], h + Vector2(-32, -20), h + Vector2(14, 34), 1.9, d - 0.02, {"life": 0.32, "draw": 0.04, "hold": 0.07, "open": 0.8, "flow": 4.0, "seed": 7.0 + i})
			flecks(b, h, d, 0.3, 10, 21 + i, 300.0, Color.WHITE, tone.lerp(Color("#5a6a90"), 0.4), 0.0, TAU, 200.0, 1.0)
			lights.append([h + Vector2(0, 24), 24.0, 90.0, tone.lerp(Color(0.8, 0.88, 1.0), 0.5), 0.45 * _flash(d, 0.05, 0.25)])
		show_lights(light, lights)
	if a1 >= 0.0 and a1 < 2.4:
		for i in range(hits.size()):
			var io := {"speed": 210.0, "size": 3.2, "life": 0.7, "spread": PI * 1.1, "area": Vector2(14, 18), "grav": 640.0, "floor": hits[i].y + 40.0, "stay": 0.9, "depth": 9.0}
			drops(lq, hits[i], a1, 9, 23 + i * 5, io)
			stains(lq_floor, hits[i], a1, 9, 23 + i * 5, io)
	# 千切: 28 の太刀筋。消えたあとも墨の細い線が残り、最後の一太刀ではじける
	var af := t - Motion.ALL_FINAL
	if t >= 2.4 and t < 4.9:
		for i in range(28):
			var d := t - (2.48 + i * 0.043)
			if d < 0.0:
				continue
			var h: Vector2 = hits[i % hits.size()] + Vector2(sin(i * 7.1) * 14.0, cos(i * 3.7) * 14.5)
			var th := -PI * 0.5 + sin(i * 2.7) * 0.68
			var dv := Vector2.from_angle(th) * (26.0 + (i % 5) * 7.0)
			if d < 0.30:
				show_cut(pool[i % 8], h + dv, h - dv * 0.8, 2.5, d, {"life": 0.30, "draw": 0.035, "hold": 0.06, "open": 0.75, "flow": 5.0, "seed": 1.7 * i})
				if d < 0.2:
					flecks(b, h, d, 0.2, 3, 300 + i, 260.0, Color.WHITE, tone.lerp(Color("#5a6a90"), 0.4), th, PI * 0.5, 100.0, 1.0)
			var gone := smoothstep(0.0, 0.16, af)
			if d > 0.10 and gone < 1.0:
				var n := Vector2(-dv.y, dv.x).normalized()
				var c := Color(0.02, 0.025, 0.045, minf(1.0, (d - 0.10) / 0.08) * (1.0 - gone) * lerpf(1.0, 0.55, smoothstep(0.3, 1.0, d)))
				var m := h + n * (0.7 * sin(i * 1.3))
				var w := 0.95 + 0.45 * sin(i * 2.1)
				var e := dv * (0.92 + 0.5 * gone)
				b_ink.tri(m - e, m + n * w, m + e, c, c, c)
				b_ink.tri(m - e, m - n * w, m + e, c, c, c)
		for i in range(hits.size()):
			var io2 := {"speed": 300.0, "size": 3.8, "life": 0.9, "spread": PI * 1.2, "area": Vector2(18, 26), "grav": 640.0, "floor": hits[i].y + 40.0}
			drops(lq, hits[i], af - 0.02, 14, 83 + i * 5, io2)
	_finale(Vector2(center.x, center.y + 24.0), af, 1.32, false)
