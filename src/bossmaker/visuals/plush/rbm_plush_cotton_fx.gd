extends RBMHeroFxBase
## 2026-12-26: ぬいぐるみの攻撃のエフェクト（動き・時刻・音・当たりは前と同じ）。
## 覚醒前は綿: ほぐれた綿がはじけ、綿くずと糸くずがふわふわ落ちる。覚醒後は、床板が割れ、黒ずんだ綿と木くずが飛ぶ。
## 全体は腹からあふれる闇が部屋をのみ、暗がりの中で裂けた綿だけがかすかに見える。座標は 640×360 のドット。
const FLOOR := 146.0
const SCRAP := ["#b8a27a", "#4d6663", "#6c4c40", "#8a3a44", "#c9b58c"]

var kind := "normal_single"
var hits: Array = []
var feet: Array = []
var home := Vector2(390, 237)
var belly := Vector2(388, 194)
var duration := 3.0
var mid_layer: Node2D
var dark_layer: Node2D
var over_dark: Node2D
var rush: Array = []
var last_hit := 4.48

var light: ColorRect
var slab: ColorRect
var dust_b: ColorRect
var dust_f: ColorRect
var bloom: ColorRect
var claws: ColorRect
var kit: Dictionary
var dims: Array[ColorRect] = []
var pf: RBMFxSprites
var pfd: RBMFxSprites
var rk: RBMFxSprites
var b_shadow: RBMHeroFxBatch
var b: RBMHeroFxBatch
var b_mid: RBMHeroFxBatch
var b_dim: RBMHeroFxBatch

func _build() -> void:
	var aw := kind.begins_with("awakened")
	light = light_quad(back, FLOOR, {"wall": 0.35})
	b_shadow = pixel_batch(back, false)
	if kind == "awakened_single":
		slab = slab_quad(back, "slab_slam", RBMFxBook.DOLLFIRE, RBMFxBook.PLANK)
		dust_b = book_quad(back, "dust_back", RBMFxBook.DOLLFIRE, RBMFxBook.ATTICDUST, {"seed": 2.0, "halo": 0.0})
		kit = boom_kit("burst_b", RBMFxBook.DOLLFIRE, RBMFxBook.ROTCOTTON, {"seed": 6.0, "slab": "", "dust": false, "parent": mid_layer, "halo": 0.4, "halo_col": Vector3(0.46, 0.30, 0.74), "lit": Vector3(0.34, 0.22, 0.52)})
		b_mid = pixel_batch(mid_layer, false)
		claws = slash_quad(front, ["#12081a", "#331848", "#6a3a86", "#a874c0", "#dcb8ea", "#ffffff"], {"glow_col": Vector3(0.6, 0.35, 0.75)})
		rk = rock_layer(front, RBMFxBook.PLANK, RBMFxBook.DOLLFIRE)
		pf = puff_layer(front, RBMFxBook.DOLLFIRE, RBMFxBook.ROTCOTTON)
		dust_f = book_quad(front, "dust_front", RBMFxBook.DOLLFIRE, RBMFxBook.ATTICDUST, {"seed": 2.0, "halo": 0.0})
	elif kind == "awakened_all":
		bloom = _fx_rect(dark_layer, "darkbloom", {"pal": RBMHeroFx.pal(["#000000", "#0a0610", "#191022", "#2e1d3d", "#4c3362"])})
		bloom.position = Vector2(-20, -20)
		bloom.size = Vector2(680, 400)
		for i in range(6):
			dims.append(book_quad(over_dark, "air_a" if i % 2 == 0 else "air_b", RBMFxBook.DOLLDIM, RBMFxBook.DIMCOTTON, {"seed": 2.0 + i * 3.1, "halo": 0.0}))
		kit = boom_kit("burst_b", RBMFxBook.DOLLDIM, RBMFxBook.DIMCOTTON, {"seed": 8.0, "slab": "", "dust": false, "parent": over_dark, "halo": 0.25, "halo_col": Vector3(0.20, 0.12, 0.32), "lit": Vector3(0.12, 0.08, 0.20)})
		pfd = puff_layer(over_dark, RBMFxBook.DOLLDIM, RBMFxBook.DIMCOTTON)
		b_dim = pixel_batch(over_dark, false)
	else:
		dust_b = book_quad(back, "dust_back", RBMFxBook.DOLLFIRE, RBMFxBook.ATTICDUST, {"seed": 2.0, "halo": 0.0})
		pf = puff_layer(front, RBMFxBook.COTTONLIT, RBMFxBook.COTTON)
	b = pixel_batch(front, false)

func _layers() -> Array:
	return [b_shadow, b, b_mid, b_dim, pf, pfd, rk].filter(func(x): return x != null)

func _step(t: float) -> void:
	for x in _layers():
		x.reset()
	for q in [light, slab, dust_b, dust_f, bloom, claws] + dims:
		if q != null:
			q.visible = false
	match kind:
		"normal_single":
			_punch(t)
		"normal_all":
			_burst(t)
		"awakened_single":
			_slam(t)
		"awakened_all":
			_dark(t)
	for x in _layers():
		x.commit()

func _end(t: float) -> float:
	return 1.0 - smoothstep(duration - 0.40, duration - 0.04, t)

# ---------------------------------------------------------------- 綿くず・糸くず・布の切れはし・ボタン・木くず
## 飛び出してすぐ空気に止められ、ゆれながら落ちる物の位置
func _float_at(o: Vector2, v: Vector2, a: float, drag: float, fall: float, sway: float, i: int, fy: float) -> Vector2:
	var p := o + v * (1.0 - exp(-drag * a)) / drag
	p.y += fall * maxf(0.0, a - 0.12) + 5.0 * a * a
	p.x += sway * sin(a * (2.2 + 1.4 * RBMHeroFx.r(i, 401)) + i * 1.9) * minf(1.0, a * 1.6)
	p.y = minf(p.y, fy)
	return p

func _tufts(o: Vector2, a: float, n: int, seed_: int, opt: Dictionary = {}) -> void:
	if a < 0.0:
		return
	var life := float(opt.get("life", 1.7))
	var speed := float(opt.get("speed", 260.0))
	var size_ := float(opt.get("size", 12.0))
	var dir := float(opt.get("dir", -PI * 0.5))
	var spread := float(opt.get("spread", TAU))
	var fy := float(opt.get("floor", o.y + 40.0))
	var layer: RBMFxSprites = opt.get("layer", pf)
	var fade := float(opt.get("fade", 1.0))
	for i in range(n):
		var li := life * (0.55 + 0.45 * RBMHeroFx.r(i, seed_))
		var aa := a - 0.05 * RBMHeroFx.r(i, seed_ + 1)
		if aa <= 0.0 or aa >= li:
			continue
		var th := dir + (RBMHeroFx.r(i, seed_ + 2) - 0.5) * spread
		var v := Vector2(cos(th), sin(th) * 0.75) * speed * (0.25 + 0.75 * sqrt(RBMHeroFx.r(i, seed_ + 3)))
		var p := _float_at(o + Vector2((RBMHeroFx.r(i, seed_ + 4) - 0.5) * 16.0, (RBMHeroFx.r(i, seed_ + 5) - 0.5) * 16.0), v, aa, 5.2, 13.0 + 9.0 * RBMHeroFx.r(i, seed_ + 6), 7.0, i, fy + (RBMHeroFx.r(i, seed_ + 7) - 0.3) * 22.0)
		var s := size_ * (0.45 + 0.75 * pow(RBMHeroFx.r(i, seed_ + 8), 1.6)) * minf(1.0, 0.5 + aa * 6.0)
		book_puff(layer, p, s, 0.22 + 0.30 * aa / li, i * 5 + seed_, 0.0, float(opt.get("light", 1.0)), fade * (1.0 - smoothstep(li * 0.7, li, aa)))

## 綿のかたまりがはじける。大きなかたまりが外へ飛び、空気に止められながら、ちぎれて小さくなる
func _poof(o: Vector2, a: float, k: float, seed_: int, fade: float, dir: float = -PI * 0.5, aim: float = 0.0, layer: RBMFxSprites = null) -> void:
	if a < 0.0:
		return
	var lay := layer if layer != null else pf
	var n := 30
	for i in range(n):
		var ring := 1.0 - float(i) / n
		var li := 0.34 + 0.50 * RBMHeroFx.r(i, seed_)
		var aa := a + 0.035
		if aa >= li:
			continue
		var th := i * 2.399 + RBMHeroFx.r(i, seed_ + 1) * 0.9
		var v := Vector2(cos(th), sin(th) * 0.86) * (60.0 + 330.0 * ring * (0.45 + 0.75 * RBMHeroFx.r(i, seed_ + 2))) * k
		v += Vector2(cos(dir), sin(dir)) * aim * (0.4 + 0.6 * RBMHeroFx.r(i, seed_ + 3))
		var p := o + v * (1.0 - exp(-7.5 * aa)) / 7.5 + Vector2(0, 10.0 * aa + 16.0 * aa * aa)
		var s := (32.0 - 13.0 * ring) * (0.62 + 0.62 * RBMHeroFx.r(i, seed_ + 4)) * k * (0.72 + 0.42 * RBMHeroFx.burst(aa, 14.0)) * (1.0 - 0.45 * smoothstep(li * 0.4, li, aa))
		var lit := 0.78 + 0.26 * clampf(0.5 - (p.y - o.y) / (46.0 * k), 0.0, 1.0)
		book_puff(lay, p, s, 0.18 + 0.52 * aa / li, i * 3 + seed_, 0.0, lit, fade * (1.0 - smoothstep(li * 0.62, li, aa)))

func _fibres(bb: RBMHeroFxBatch, o: Vector2, a: float, n: int, seed_: int, col: Color, opt: Dictionary = {}) -> void:
	if a < 0.0:
		return
	var life := float(opt.get("life", 1.6))
	var speed := float(opt.get("speed", 300.0))
	var fy := float(opt.get("floor", o.y + 40.0))
	for i in range(n):
		var li := life * (0.5 + 0.5 * RBMHeroFx.r(i, seed_))
		if a >= li:
			continue
		var th := RBMHeroFx.r(i, seed_ + 1) * TAU
		var v := Vector2(cos(th), sin(th) * 0.8 - 0.15) * speed * (0.3 + 0.7 * RBMHeroFx.r(i, seed_ + 2))
		var p := _float_at(o, v, a, 5.6, 10.0 + 8.0 * RBMHeroFx.r(i, seed_ + 3), 9.0, i + 50, fy)
		var ang := th + a * (3.0 * (RBMHeroFx.r(i, seed_ + 4) - 0.5) + 6.0 * exp(-a * 4.0))
		var curl := (RBMHeroFx.r(i, seed_ + 5) - 0.5) * 1.5 + 0.35 * sin(a * 3.0 + i)
		var ln := 1.8 + 1.6 * RBMHeroFx.r(i, seed_ + 6)
		var c := col
		c.a = col.a * (1.0 - smoothstep(li * 0.6, li, a))
		var q := p
		for k in range(5):
			var nq := q + Vector2(cos(ang), sin(ang) * 0.8) * ln
			bb.line(q, nq, 1.0, c, c)
			q = nq
			ang += curl

func _bits(o: Vector2, a: float, n: int, seed_: int, fy: float, fade: float) -> void:
	if a < 0.0:
		return
	for i in range(n):
		var v := Vector2((RBMHeroFx.r(i, seed_) - 0.5) * 340.0, -150.0 - 190.0 * RBMHeroFx.r(i, seed_ + 1))
		var g := fy + (RBMHeroFx.r(i, seed_ + 2) - 0.4) * 26.0
		var f := _fly(a, v.y, 620.0, g - o.y)
		var p := o + Vector2(v.x * minf(a, 0.9), float(f[0]))
		var th := a * (7.0 + 6.0 * RBMHeroFx.r(i, seed_ + 3)) * (1.0 if v.x > 0.0 else -1.0) if a < 0.8 else 2.0 + i
		if i % 4 == 0:
			_button(p, 2.6, th, Color("#39505a") if i % 8 == 0 else Color("#7a2f3a"), fade)
		else:
			_scrap(p, th, 2.6 + 2.2 * RBMHeroFx.r(i, seed_ + 4), Color(SCRAP[i % SCRAP.size()]), fade)

func _button(p: Vector2, r: float, th: float, c: Color, fade: float) -> void:
	var sx := 0.35 + 0.65 * absf(cos(th))
	c.a = fade
	var d := c.darkened(0.5)
	for k in range(8):
		var a0 := k * TAU / 8.0
		var a1 := (k + 1) * TAU / 8.0
		b.tri(p, p + Vector2(cos(a0) * r * sx, sin(a0) * r), p + Vector2(cos(a1) * r * sx, sin(a1) * r), c, c if k > 3 else d, c if k > 3 else d)
	b.dot_px(p + Vector2(-1.0 * sx, 0), 1.0, Color(0.05, 0.04, 0.06, fade))
	b.dot_px(p + Vector2(1.0 * sx, 0), 1.0, Color(0.05, 0.04, 0.06, fade))

func _scrap(p: Vector2, th: float, r: float, c: Color, fade: float) -> void:
	var u := Vector2(cos(th), sin(th)) * r
	var v := Vector2(-u.y, u.x) * (0.35 + 0.5 * absf(cos(th * 0.7)))
	c.a = fade
	var d := c.darkened(0.35)
	b.tri(p - u - v, p + u - v * 0.7, p + u * 0.8 + v, c, c, c)
	b.tri(p - u - v, p + u * 0.8 + v, p - u * 0.9 + v * 1.1, d, d, d)

func _splinters(o: Vector2, a: float, n: int, seed_: int, fade: float) -> void:
	if a < 0.0:
		return
	for i in range(n):
		var far := RBMHeroFx.r(i, seed_)
		var side := (RBMHeroFx.r(i, seed_ + 1) - 0.5) * 2.0
		var v := Vector2(side * (60.0 + 190.0 * RBMHeroFx.r(i, seed_ + 2)), -170.0 - 250.0 * RBMHeroFx.r(i, seed_ + 3))
		var st := o + Vector2(side * 24.0, (far - 0.5) * 16.0)
		var f := _fly(a, v.y, 760.0, 6.0 + far * 30.0)
		var tl := (-2.0 * v.y) / 760.0
		var p := st + Vector2(v.x * minf(a, tl + 0.05), float(f[0]))
		var th := i * 1.3 + (a if a < tl else tl) * (8.0 + 8.0 * RBMHeroFx.r(i, seed_ + 4)) * signf(side)
		var ln := 4.0 + 8.0 * pow(RBMHeroFx.r(i, seed_ + 5), 1.5)
		var w := 0.9 + 1.5 * RBMHeroFx.r(i, seed_ + 6)
		var u := Vector2(cos(th), sin(th) * 0.85)
		var nn := Vector2(-u.y, u.x) * w
		var c := Color("#8a4a30").lerp(Color("#c98a52"), RBMHeroFx.r(i, seed_ + 7))
		c = c.lerp(Color("#e6bcf4"), 0.45 * (1.0 - smoothstep(0.0, 0.18, a)))
		c.a = fade * (1.0 - smoothstep(1.0, 1.5, a))
		var d := Color("#3a1c1a")
		d.a = c.a
		var bb: RBMHeroFxBatch = b if far > 0.4 else b_mid
		bb.tri(p - u * ln - nn * 0.4, p + u * ln * 0.7 - nn, p + u * ln, c, c, c)
		bb.tri(p - u * ln - nn * 0.4, p + u * ln, p + u * ln * 0.6 + nn, d.lerp(c, 0.35), c, d)
		bb.tri(p - u * ln - nn * 0.4, p + u * ln * 0.6 + nn, p - u * ln * 0.8 + nn * 0.8, d, d, d)

# ---------------------------------------------------------------- ① 綿のパンチ
func _punch(t: float) -> void:
	var a := t - 1.2
	if a < 0.0:
		return
	var h: Vector2 = hits[0]
	var g: Vector2 = feet[0]
	var e := _end(t)
	show_book(dust_b, g + Vector2(0, 3), 0.62, a, {"speed": 1.2, "start": 0.10, "kick": 0.12, "heat": 0.0, "erode": smoothstep(0.18, 0.7, a), "light": 0.6, "light_add": 0.22})
	_poof(h + Vector2(-2, 2), a, 1.0, 5, e, PI, 90.0)
	_tufts(h, a, 26, 11, {"speed": 330.0, "size": 13.0, "dir": -PI * 0.92, "spread": PI * 1.5, "life": 1.5, "floor": g.y + 4.0, "fade": e})
	_fibres(b, h, a, 26, 31, Color("#efe6d6"), {"speed": 380.0, "life": 1.4, "floor": g.y + 6.0})
	_bits(h, a, 7, 51, g.y + 2.0, e * (1.0 - smoothstep(0.9, 1.3, a)))

# ---------------------------------------------------------------- ② 腹からあふれる綿
func _burst(t: float) -> void:
	var e := _end(t)
	# 息を吸うように、まわりの綿くずが腹へ集まる
	if t > 0.55 and t < 1.32:
		for i in range(26):
			var st := 0.55 + 0.45 * RBMHeroFx.r(i, 61)
			var u := (t - st) / (0.34 + 0.14 * RBMHeroFx.r(i, 62))
			if u <= 0.0 or u >= 1.0:
				continue
			var th := RBMHeroFx.r(i, 63) * TAU
			var r := (34.0 + 40.0 * RBMHeroFx.r(i, 64)) * (1.0 - u * u)
			var p := belly + Vector2(cos(th + u * 0.9), sin(th + u * 0.9) * 0.8) * r
			book_puff(pf, p, 4.0 + 4.0 * RBMHeroFx.r(i, 65), 0.35, i, 0.0, 1.0, smoothstep(0.0, 0.25, u))
	# はき出す瞬間の口元のもくもく
	var a0 := t - 1.30
	if a0 >= 0.0:
		_fibres(b, belly, a0, 18, 71, Color("#efe6d6"), {"speed": 240.0, "life": 0.9})
	if a0 >= 0.0 and a0 < 0.5:
		for i in range(9):
			var u := a0 / 0.5
			var th := RBMHeroFx.r(i, 81) * TAU
			book_puff(pf, belly + Vector2(cos(th), sin(th) * 0.8) * (6.0 + 20.0 * RBMHeroFx.burst(a0, 5.0)), 26.0 - 8.0 * u, 0.25 + 0.6 * u, i, 0.0, 1.0, 1.0 - smoothstep(0.5, 1.0, u))
	for i in range(hits.size()):
		var dst: Vector2 = Vector2(hits[i]) + Vector2(0, 1.5)
		var start := 1.30 + i * 0.025
		if t >= start and t < 1.70:
			for j in range(12):
				var k := (t - j * 0.013 - start) / (1.65 - start)
				if k <= 0.0:
					continue
				k = minf(k, 1.0)
				var p := belly.lerp(dst, k) - Vector2(0, sin(k * PI) * (17.0 + i * 4.5))
				var w := 1.0 - j / 13.0
				p += Vector2(RBMHeroFx.r(j, 90 + i) - 0.5, RBMHeroFx.r(j, 95 + i) - 0.5) * 13.0 * (0.4 + 0.6 * j / 12.0)
				book_puff(pf, p, 13.0 + 21.0 * w, 0.24 + 0.34 * j / 12.0 + 0.1 * RBMHeroFx.r(j, 99), j * 3 + i, 0.0, 1.0, 1.0)
		if t >= start:
			# 通り道にこぼれる綿くず
			for j in range(7):
				var k := (j + 0.7) / 8.0
				var a1 := t - lerpf(start, 1.65, k)
				if a1 <= 0.0 or a1 > 1.0:
					continue
				var p0 := belly.lerp(dst, k) - Vector2(0, sin(k * PI) * (17.0 + i * 4.5))
				var v := Vector2(-70.0 + 60.0 * RBMHeroFx.r(j, 110 + i), 70.0 * (RBMHeroFx.r(j, 115 + i) - 0.6))
				book_puff(pf, _float_at(p0, v, a1, 3.0, 16.0, 6.0, j + i * 7, feet[i].y), 5.0 + 6.0 * RBMHeroFx.r(j, 120 + i), 0.3 + 0.25 * a1, j + i * 11, 0.0, 1.0, e * (1.0 - smoothstep(0.6, 1.0, a1)))
		var a := t - 1.65
		if a >= 0.0:
			var g: Vector2 = feet[i]
			_poof(dst + Vector2(0, 1), a, 0.86, 23 + i * 31, e, PI, 70.0)
			_tufts(dst, a, 17, 131 + i * 17, {"speed": 300.0, "size": 12.0, "life": 1.5, "floor": g.y + 4.0, "fade": e})
			_fibres(b, dst, a, 14, 171 + i * 13, Color("#efe6d6"), {"speed": 330.0, "life": 1.3, "floor": g.y + 6.0})
			_bits(dst, a, 3, 191 + i * 7, g.y + 2.0, e * (1.0 - smoothstep(0.8, 1.2, a)))

# ---------------------------------------------------------------- ④ 長い腕で床へたたきつける
func _slam(t: float) -> void:
	var g: Vector2 = feet[0]
	var a := t - 2.2
	show_slash(claws, [[g + Vector2(52, -34), 62.0, 5.0, -2.36, -3.60], [g + Vector2(62, -31), 58.0, 4.4, -2.30, -3.62], [g + Vector2(43, -38), 66.0, 3.6, -2.44, -3.50]], t - 2.09, {"life": 0.17, "draw": 0.07, "hold": 0.04, "from": 0.3})
	if a < 0.0:
		return
	var e := _end(t)
	show_lights(light, [[g, 46.0, 170.0, Color(0.52, 0.40, 0.80), 0.50 * (1.0 - smoothstep(0.05, 0.42, a))]], [[g, 30.0 + 260.0 * RBMHeroFx.burst(a, 3.0), 0.40 * (1.0 - smoothstep(0.1, 0.7, a))]], {"wave_col": Vector3(0.6, 0.4, 0.75)})
	show_slab(slab, g + Vector2(0, 3), a, {"unit": 0.86, "speed": 1.2, "start": 0.13, "heat": 0.35 * (1.0 - smoothstep(0.05, 0.4, a)), "fade": e})
	show_book(dust_b, g + Vector2(0, 4), 1.05, a, {"speed": 1.05, "start": 0.12, "kick": 0.16, "heat": 0.0, "erode": smoothstep(0.32, 1.05, a), "light": 0.62, "light_add": 0.16, "lit": Vector3(0.46, 0.26, 0.55), "lit_k": 0.7 * (1.0 - smoothstep(0.05, 0.5, a))})
	show_book(dust_f, g + Vector2(0, 9), 0.92, a - 0.02, {"speed": 1.05, "start": 0.12, "kick": 0.14, "heat": 0.0, "erode": smoothstep(0.22, 0.85, a), "light": 0.55, "light_add": 0.12, "lit": Vector3(0.46, 0.26, 0.55), "lit_k": 0.6 * (1.0 - smoothstep(0.05, 0.4, a))})
	show_kit(kit, g + Vector2(0, 2), 1.12, a, {"life": 1.0, "speed": 1.25, "start": 0.08, "kick": 0.14, "heat": 0.74, "cool": 2.0, "light": 0.78})
	_splinters(g, a, 34, 211, e)
	debris(rk, null, g + Vector2(0, -2), a, 12, 231, {"speed": 150.0, "up": 270.0, "size": 7.0, "life": 1.2, "hot": 0.0, "glow": 0.0, "area": Vector2(20, 8), "y0": 16.0})
	_tufts(g + Vector2(0, -14), a, 24, 241, {"speed": 330.0, "size": 12.0, "dir": -PI * 0.5, "spread": PI * 1.25, "life": 1.6, "floor": g.y + 12.0, "fade": e, "light": 0.95})
	_fibres(b, g + Vector2(0, -12), a, 18, 261, Color("#9a86a8"), {"speed": 380.0, "life": 1.3, "floor": g.y + 10.0})

# ---------------------------------------------------------------- ⑤ 闇
func _dark(t: float) -> void:
	if t >= 1.18 and t < 2.12:
		var k := smoothstep(1.18, 2.10, t)
		bloom.visible = true
		sp(bloom, {"size": bloom.size, "center": belly - bloom.position, "radius": (12.0 + pow(k, 1.7) * 1180.0) * 0.5 * 1.04, "t": t * 1.6})
	# 暗がりで打たれるたびに、裂けた綿がかすかに散る
	for i in range(rush.size()):
		var a := t - float(rush[i])
		if a < 0.0 or a > 0.9 or hits.is_empty():
			continue
		var h: Vector2 = Vector2(hits[i % hits.size()]) + Vector2(0, 2)
		if a < 0.42:
			show_book(dims[i % 6], h, 0.62 + 0.08 * (i % 3), a, {"speed": 1.6, "start": 0.10, "kick": 0.12, "heat": 0.55 * (1.0 - smoothstep(0.0, 0.16, a)), "light": 0.85, "flip": i % 3 == 0, "erode": smoothstep(0.08, 0.40, a)})
		_tufts(h, a, 7, 301 + i * 9, {"speed": 280.0, "size": 9.0, "life": 0.8, "floor": h.y + 26.0, "layer": pfd, "light": 0.8})
		_fibres(b_dim, h, a, 6, 401 + i * 7, Color("#3f3350"), {"speed": 330.0, "life": 0.7})
	var af := t - last_hit
	if af >= 0.0 and af < 1.3 and not feet.is_empty():
		var g := Vector2.ZERO
		for f in feet:
			g += Vector2(f)
		g /= feet.size()
		show_kit(kit, g + Vector2(0, 6), 1.75, af, {"life": 0.85, "speed": 1.35, "start": 0.07, "kick": 0.14, "heat": 0.62, "cool": 2.2, "light": 0.55})
		_tufts(g + Vector2(0, -20), af, 40, 501, {"speed": 460.0, "size": 14.0, "life": 1.15, "floor": g.y + 24.0, "layer": pfd, "light": 0.8, "spread": PI * 1.5})
		_fibres(b_dim, g + Vector2(0, -20), af, 30, 541, Color("#4a3c5e"), {"speed": 520.0, "life": 1.1})
