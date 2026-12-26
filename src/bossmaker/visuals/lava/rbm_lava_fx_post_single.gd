extends RBMLavaFxBase
## 2026-12-26 エフェクトを作り直した（動き・時刻・音・当たりは前と同じ）:
## 噴界炉の巨神・覚醒後単体「熔槌の正拳」。拳を振りかぶると、足元の溶岩が粒になって拳へ吸い上げられ、燃える溶岩の塊になる
## → パーティー側へ殴ると、塊が炎の尾を引いて撃ち出される → 着弾で床が割れ、溶岩がはじけ、大爆発する → 黒煙が残る → 構えへ。

const T := {"windup": 0.30, "gather_end": 0.95, "punch": 1.00, "boom": 1.22, "follow": 1.36, "back": 2.00, "end": 2.80}
const HOT := Color("#ffe08a")
const ORANGE := Color("#f07a20")
const EMBER := Color("#ff9a24")
const BALL_R := 17.0

var light: ColorRect
var slab: ColorRect
var pool: RBMFxLiquid
var liquid: RBMFxLiquid
var tail_q: ColorRect
var tail_f: ColorRect
var boom: ColorRect
var boom2: ColorRect
var ring_b: ColorRect
var ring_f: ColorRect
var crown_b: ColorRect
var crown_f: ColorRect
var pf_back: RBMFxSprites
var pf_front: RBMFxSprites
var rk_back: RBMFxSprites
var rk_front: RBMFxSprites
var b_back: RBMHeroFxBatch
var b_add: RBMHeroFxBatch
var final_share := 0.5

func duration() -> float:
	return T.end

func impact() -> float:
	return T.boom

func stops() -> Array:
	return [[T.boom, 0.13]]

func pose_keys() -> Array:
	return [[0.0, 1], [T.windup, 2], [T.punch, 3], [float(T.follow) + 0.2, 4], [T.back, 1]]

func move_keys() -> Array:
	return [[0.0, Vector2.ZERO, "snap"], [T.punch - 0.02, Vector2.ZERO, "snap"], [T.punch + 0.05, Vector2(-12, 0), "out"], [T.back, Vector2(-12, 0), "snap"], [T.back + 0.25, Vector2.ZERO, "out"]]

func _build() -> void:
	light = light_quad(back, 130.0, {"wall": 0.5})
	slab = slab_quad(back, "slab_slam")
	b_back = pixel_batch(back, false)
	pool = RBMFxLiquid.make(back, RBMHeroFx.pal(RBMFxBook.MAGMA), {"shine": 0.5, "glow": 0.9})
	ring_b = book_quad(back, "dust_back", RBMFxBook.FIRE, RBMFxBook.ASH, {"halo": 0.0, "seed": 3.0})
	pf_back = puff_layer(back)
	boom2 = book_quad(back, "air_b", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 9.0, "halo": .5})
	boom = book_quad(back, "burst_b", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 4.0, "halo": .9})
	rk_back = rock_layer(back)
	crown_b = book_quad(back, "splash_b_back", RBMFxBook.MAGMA, RBMFxBook.ASH, {"seed": 1.0, "halo": 0.0, "warp": 0.0, "grain": 0.03})
	crown_f = book_quad(front, "splash_b_front", RBMFxBook.MAGMA, RBMFxBook.ASH, {"seed": 1.0, "halo": .4, "warp": 0.0, "grain": 0.03})
	ring_f = book_quad(front, "dust_front", RBMFxBook.FIRE, RBMFxBook.ASH, {"halo": 0.0, "seed": 5.0})
	tail_q = book_quad(front, "flame", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 7.0, "halo": .8})
	liquid = RBMFxLiquid.make(front, RBMHeroFx.pal(RBMFxBook.MAGMA), {"glow": 0.9})
	tail_f = book_quad(front, "flame", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 8.0, "halo": 0.0})
	pf_front = puff_layer(front)
	rk_front = rock_layer(front)
	b_add = pixel_batch(front)

func _step(t: float) -> void:
	for b in [b_back, b_add, pf_back, pf_front, rk_back, rk_front, pool, liquid]:
		b.reset()
	var hit := target_chest(3)
	var ground: Vector2 = targets[3] + Vector2(6, 2)
	var off: Vector2 = body.get("off", Vector2.ZERO)
	var a2 := t - T.boom
	var lights := []
	var waves := []
	view["dim"] = 0.34 * RBMHeroFx.env(t, T.windup, T.gather_end, T.follow, T.back)
	view["dim_col"] = Color(0.07, 0.02, 0.0)
	var ch := RBMHeroFx.ramp(t, T.windup, T.gather_end)
	# 足元の溶岩溜まり（覚醒後の巨神は常に灼けた地面に立つ）。溜める間は拳へ吸い上げられて縮む
	var ends := RBMHeroFx.ramp(t, 0.0, 0.2) * (1.0 - RBMHeroFx.ramp(t, T.end - 0.25, T.end))
	var drain := 1.0 - 0.35 * ch * (1.0 - RBMHeroFx.ramp(t, T.back, T.end))
	for i in range(44):
		var ring := sqrt((i + 0.5) / 44.0)
		var th := i * 2.39996 + t * (0.8 - 0.7 * ring)
		var d := 52.0 * ring * drain * (1.0 + 0.12 * sin(th * 3.0) + 0.08 * sin(th * 5.0 + 1.0))
		pool.add(HOME + off + Vector2(4, 4) + Vector2(cos(th) * d * 1.2, sin(th) * d * 0.33), (6.4 + 3.0 * ring) * ends, 0.42 + 0.34 * pow(0.5 + 0.5 * sin(t * 2.2 + i * 2.3), 2.0) + 0.2 * (1.0 - ring), 0.42 + 0.42 * sin(t * 0.9 + i * 1.9), Vector2.ZERO, 0.45)
	lights.append([HOME + off + Vector2(4, 4), 6.0, 62.0, ORANGE, 0.42 * ends * (0.9 + 0.1 * sin(t * 11.0))])
	# 溜め: 足元の溶岩が粒になって拳へ吸い上げられ、燃える塊になる
	var fist := at("top", 2, 26, 22)
	if t >= T.windup and t < T.punch + 0.02:
		var step := 0.0085
		var k1 := int((t - T.windup) / step)
		for k in range(maxi(0, k1 - 44), k1 + 1):
			var st: float = T.windup + k * step
			if st > T.gather_end - 0.05:
				continue
			var u := (t - st) / (0.30 + 0.08 * RBMHeroFx.r(k, 11))
			if u > 1.0:
				continue
			var root := HOME + off + Vector2(4.0 + (RBMHeroFx.r(k, 12) - 0.5) * 112.0, 4.0 + (RBMHeroFx.r(k, 13) - 0.5) * 22.0)
			var side := root.x - (HOME.x + off.x)
			var ctrl := Vector2(root.x + side * 0.5, lerpf(root.y, fist.y, 0.55))
			var e := u * u * (1.6 - 0.6 * u)
			var p := root.lerp(ctrl, e).lerp(ctrl.lerp(fist, e), e)
			var e2 := minf(1.0, e + 0.05)
			var q := root.lerp(ctrl, e2).lerp(ctrl.lerp(fist, e2), e2)
			liquid.add(p, 1.6 + 3.2 * pow(RBMHeroFx.r(k, 14), 1.6), 0.7 + 0.3 * u, 0.0, (q - p).limit_length(6.0))
		inward(b_add, fist, t, 36, 5, 4.0, 90.0, 1.4, HOT, ch, 1.2)
	# 溶岩の塊: 拳の上でうねる → 撃ち出されて、炎の尾を引いて飛ぶ
	var fly := RBMHeroFx.ramp(t, T.punch, T.boom)
	tail_q.visible = false
	tail_f.visible = false
	if ch > 0.0 and t < T.boom:
		var start := at("front", 3) if t >= T.punch else fist
		var bp := start.lerp(hit, fly * fly * 0.35 + fly * 0.65)
		var dirv := (hit - start).normalized() if t >= T.punch else Vector2(0, 1)
		var br := BALL_R * (1.0 - pow(1.0 - ch, 2.0))
		var stretch := 1.0 + 0.5 * float(t >= T.punch)
		for i in range(30):
			var z := 1.0 - 2.0 * (i + 0.5) / 30.0
			var rr := sqrt(1.0 - z * z)
			var th := i * 2.39996 + t * 5.0
			var o := Vector2(cos(th) * rr, z * 0.9 + 0.2 * sin(th)) * br * 0.72 * (1.0 + 0.14 * sin(t * 9.0 + i))
			o += dirv * o.dot(dirv) * (stretch - 1.0)
			liquid.add(bp + o, br * 0.34 * (0.8 + 0.5 * RBMHeroFx.r(i, 21)), 0.84 + 0.16 * sin(t * 6.0 + i * 1.7), 0.25 + 0.4 * sin(t * 2.3 + i * 2.1))
		if t >= T.punch:
			show_flame(tail_q, bp + dirv * 6.0, dirv, 1.0, t, {"heat": 1.15, "tail": 1.6, "stretch": Vector2(1.0, 0.85 * RBMHeroFx.ramp(t, T.punch, T.punch + 0.06) + 0.15)})
		else:
			show_flame(tail_q, bp + Vector2(0, 4), Vector2(0.12, 1), 0.36 + 0.34 * ch, t, {"stretch": Vector2(1.15, 0.72)})
			show_flame(tail_f, bp + Vector2(-3, 12), Vector2(-0.1, 1), 0.30 * ch, t, {"phase": 17.0, "stretch": Vector2(1.2, 0.7)})
		var lp := Vector2(bp.x, lerpf(HOME.y, ground.y, fly))
		lights.append([lp, maxf(12.0, lp.y - bp.y), 60.0 + 34.0 * ch, EMBER, (0.35 + 0.55 * ch) * (0.92 + 0.08 * sin(t * 33.0))])
		var pa := t - T.punch
		if pa >= 0.0:
			view["shake"] += hit_shake(pa, 8.0, 70.0, 0.25)
			for k in range(10):
				var u2 := pa / (0.26 + 0.1 * RBMHeroFx.r(k, 31))
				book_puff(pf_front, at("front", 3) + Vector2(10.0 + 16.0 * u2 * RBMHeroFx.r(k, 32), (RBMHeroFx.r(k, 33) - 0.5) * 34.0 * (0.4 + u2)), 16.0 + 18.0 * u2, 0.08 + u2, k, 1.0)
	view["hero"]["lit"] = 0.3 + 0.5 * ch * (1.0 - RBMHeroFx.ramp(t, T.punch, T.punch + 0.1))
	view["hero"]["lit_col"] = EMBER
	view["hero"]["lit_side"] = -1.0
	# 着弾
	var out := 1.0 - RBMHeroFx.ramp(t, T.end - 0.34, T.end)
	var glow := exp(-2.6 * maxf(a2, 0.0))
	show_slab(slab, ground, a2, {"speed": 1.2, "start": 0.03, "flip": true, "fade": out, "heat": 1.0 - 0.7 * RBMHeroFx.ramp(a2, 0.6, 1.4), "lit": Color(1.0, 0.45, 0.14) * (0.95 * glow)})
	show_book(boom, ground + Vector2(-2, 2), 1.86, a2, {"speed": 1.08, "start": 0.08, "kick": 0.14, "heat": 1.0 - 0.6 * RBMHeroFx.ramp(a2, 0.4, 1.0), "erode": RBMHeroFx.ramp(a2, 0.6, 1.5), "fade": out, "light": 0.88, "under": Vector3(0.6, 0.2, 0.05) * glow})
	show_book(boom2, hit + Vector2(34, -34), 0.95, a2 - 0.10, {"speed": 1.2, "start": 0.05, "heat": 1.0 - 0.6 * RBMHeroFx.ramp(a2, 0.4, 0.9), "erode": RBMHeroFx.ramp(a2, 0.5, 1.2), "light": 0.85})
	for q in [ring_b, ring_f]:
		show_book(q, ground, 1.40, a2, {"speed": 0.9, "start": 0.05, "erode": RBMHeroFx.ramp(a2, 0.30, 1.1), "light": 0.95, "lit": Vector3(1.0, 0.58, 0.20), "lit_k": 0.9 * glow, "under": Vector3(0.6, 0.22, 0.06) * glow})
	for q in [crown_b, crown_f]:
		show_book(q, ground + Vector2(0, 3), 1.25, a2, {"speed": 1.1, "start": 0.06, "kick": 0.06, "heat": 1.06 - 0.75 * RBMHeroFx.ramp(a2, 0.45, 0.9), "light": 0.55, "erode": RBMHeroFx.ramp(a2, 0.6, 1.0)})
	if a2 >= 0.0:
		debris(rk_front, pf_front, ground, a2, 18, 33, {"speed": 205.0, "up": 430.0, "size": 15.0, "life": 1.6, "trail": 0.30, "shadow": b_back, "glow": 0.3})
		debris(rk_back, pf_back, ground + Vector2(0, -6), a2, 16, 43, {"speed": 230.0, "up": 500.0, "size": 12.0, "life": 1.6, "trail": 0.26, "shadow": b_back, "glow": 0.3})
		drops(liquid, hit + Vector2(0, 8), a2, 46, 51, {"speed": 540.0, "size": 6.2, "life": 1.15, "spread": PI * 1.2, "area": Vector2(36, 14), "floor": ground.y + 40.0})
		flecks(b_add, hit, a2 - 0.05, 0.7, 34, 35, 780.0, HOT, ORANGE, -PI * 0.5, TAU, 320.0, 1.2)
		embers(b_add, Rect2(ground.x - 90, ground.y - 130, 180, 130), t, 50, 61, 50.0, EMBER, RBMHeroFx.env(a2, 0.1, 0.4, 1.0, 1.5), 1.2, 10.0)
		lights.append([ground, 34.0, 190.0, Color(1.0, 0.56, 0.2), 2.1 * exp(-3.4 * a2) + 0.55 * exp(-1.2 * a2) * out])
		waves.append([ground, 36.0 + 640.0 * (1.0 - exp(-3.0 * a2)), 1.0 * exp(-3.8 * a2)])
	view["shake"] += hit_shake(a2, 24.0, 60.0, 0.6)
	ally_hits(t, [[T.boom, 3]], 1.3)
	if a2 >= 0.0:
		view["allies"][3]["lit"] = 0.8 * RBMHeroFx.env(a2, 0.0, 0.03, 0.3, 0.9)
		view["allies"][3]["lit_col"] = ORANGE
		ally_light(0.55 * RBMHeroFx.env(a2, 0.0, 0.05, 0.3, 0.9), ORANGE, 0.0)
		view["hero"]["lit"] = maxf(float(view["hero"]["lit"]), 0.9 * RBMHeroFx.env(a2, 0.0, 0.02, 0.25, 0.9))
	show_lights(light, lights, waves)
	for b in [b_back, b_add, pf_back, pf_front, rk_back, rk_front, pool, liquid]:
		b.commit()
