extends RBMLavaFxBase
## 2026-12-26 エフェクトを作り直した（動き・時刻・音・当たりは前と同じ）:
## 熔鉱炉の番人・覚醒前単体「岩槌落とし」。構え → 岩の拳を肩越しに掲げる（拳が燃えて溶岩が垂れる）→ 地面を蹴って高く跳び、画面の上へ消える（土煙）
## → 地面の影だけが相手の所へ移る → 炎に包まれて真上から落ちてきて叩きつける（床の板が割れて跳ね上がり、溶岩がはね、爆発する）
## → 振り抜き → また高く跳んで画面の上へ消え、元の場所へ落ちてきて着地する。
## 前の版は、輪・平たい溜まり・柱・爆炎の絵を順に重ねていた。この版は、立体で計算した爆発・土煙・しぶきを体の後ろと前に分けて置き、
## 床は背景の床の絵そのものを割り、爆発の光で床と壁を照らす。

const T := {"windup": 0.30, "leap": 0.66, "fall": 0.94, "slam": 1.10, "follow": 1.42, "hop": 1.74, "drop": 1.98, "land": 2.10, "end": 2.70}
const HOT := Color("#ffe08a")
const ORANGE := Color("#f07a20")
const EMBER := Color("#ff9a24")
## 跳んだ時の高さ（画面の上の外まで）
const SKY := -300.0

var light: ColorRect
var slab: ColorRect
var boom: ColorRect
var ring_b: ColorRect
var ring_f: ColorRect
var hop_b: ColorRect
var hop_f: ColorRect
var crown_b: ColorRect
var crown_f: ColorRect
var b_back: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var b_add: RBMHeroFxBatch
var comet: ColorRect
var comet_f: ColorRect
var pf_back: RBMFxSprites
var pf_front: RBMFxSprites
var rk_back: RBMFxSprites
var rk_front: RBMFxSprites

func duration() -> float:
	return T.end

func impact() -> float:
	return T.slam

func stops() -> Array:
	return [[T.slam, 0.12]]

func _reach() -> Vector2:
	return Vector2(-78, 22) + focus_delta

func pose_keys() -> Array:
	return [[0.0, 1], [T.windup, 2], [T.fall, 3], [T.follow, 4], [T.hop, 2], [T.land, 1]]

## 位置: 跳ぶ・落ちるは縦だけ。横の移動は画面の外（上）にいる間に済ませる（地面の上を滑らせない）
func move_keys() -> Array:
	var r := _reach()
	return [[0.0, Vector2.ZERO, "snap"], [T.leap, Vector2.ZERO, "snap"], [T.leap + 0.14, Vector2(0, SKY), "out"],
		[T.fall, Vector2(r.x, r.y - 210.0), "snap"], [T.slam, r, "lin"],
		[T.hop, r, "snap"], [T.hop + 0.14, Vector2(r.x, r.y + SKY), "out"],
		[T.drop, Vector2(0, -200.0), "snap"], [T.land, Vector2.ZERO, "lin"]]

func _build() -> void:
	light = light_quad(back, 130.0, {"wall": 0.5})
	slab = slab_quad(back, "slab_slam")
	b_back = pixel_batch(back, false)
	hop_b = book_quad(back, "dust_back", RBMFxBook.FIRE, RBMFxBook.DUST, {"halo": 0.0, "seed": 3.0})
	ring_b = book_quad(back, "dust_back", RBMFxBook.FIRE, RBMFxBook.DUST, {"halo": 0.0, "seed": 5.0})
	pf_back = puff_layer(back)
	boom = book_quad(back, "burst_a", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 2.0, "halo": .8})
	rk_back = rock_layer(back)
	crown_b = book_quad(back, "splash_a_back", RBMFxBook.MAGMA, RBMFxBook.ASH, {"seed": 1.0, "halo": 0.0, "warp": 0.0, "grain": 0.03})
	comet = book_quad(back, "flame", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 7.0, "halo": .8})
	comet_f = book_quad(front, "flame", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 8.0, "halo": 0.0})
	crown_f = book_quad(front, "splash_a_front", RBMFxBook.MAGMA, RBMFxBook.ASH, {"seed": 1.0, "halo": .5, "warp": 0.0, "grain": 0.03})
	hop_f = book_quad(front, "dust_front", RBMFxBook.FIRE, RBMFxBook.DUST, {"halo": 0.0, "seed": 4.0})
	ring_f = book_quad(front, "dust_front", RBMFxBook.FIRE, RBMFxBook.DUST, {"halo": 0.0, "seed": 6.0})
	pf_front = puff_layer(front)
	rk_front = rock_layer(front)
	b_front = pixel_batch(front, false)
	b_add = pixel_batch(front)

## 地面の影（空にいる間も地面に残り、着地点へ移る。高いほど小さく薄い）
func ground_shadow(t: float) -> void:
	var r := _reach()
	var off: Vector2 = body.get("off", Vector2.ZERO)
	var x := HOME.x
	var y := HOME.y
	var lift := 0.0
	if t >= T.leap and t < T.slam:
		var u := RBMHeroFx.ramp(t, T.leap + 0.1, T.fall + 0.06)
		var e := u * u * (3.0 - 2.0 * u)
		x = HOME.x + r.x * e
		y = HOME.y + r.y * e
		lift = (HOME.y + r.y * e) - (HOME.y + off.y)
	elif t >= T.hop and t < T.land:
		var u2 := RBMHeroFx.ramp(t, T.hop + 0.1, T.drop + 0.06)
		var e2 := 1.0 - u2 * u2 * (3.0 - 2.0 * u2)
		x = HOME.x + r.x * e2
		y = HOME.y + r.y * e2
		lift = (HOME.y + r.y * e2) - (HOME.y + off.y)
	else:
		return
	var k := clampf(1.0 - lift / 320.0, 0.35, 1.0)
	disc(b_back, Vector2(x, y + 1), 34.0 * k, Color(0.05, 0.03, 0.03, 0.55 * (0.4 + 0.6 * k)), 0.16)

## 体（拳）が通った跡に残る火と煙。step 秒ごとに1かたまり、体の上から出る
func body_trail(t: float, t0: float, t1: float, pose_n: int, life: float, size_: float, heat: float) -> void:
	var keys := move_keys()
	var k0 := int(maxf(t0, t - life) / 0.008)
	var k1 := int(minf(t, t1) / 0.008)
	for k in range(k0, k1 + 1):
		var tb := k * 0.008
		if tb < t0 or tb > t1:
			continue
		var u := (t - tb) / (life * (0.7 + 0.3 * RBMHeroFx.r(k, 3)))
		var off := move_at(keys, tb)
		var top: Vector2 = at("top", pose_n) - Vector2(body.get("off", Vector2.ZERO)) + off
		var p := top + Vector2((RBMHeroFx.r(k, 5) - 0.5) * 66.0, 14.0 + RBMHeroFx.r(k, 6) * 46.0 - u * 26.0)
		book_puff(pf_back if k % 3 != 0 else pf_front, p, size_ * (0.6 + 0.6 * RBMHeroFx.r(k, 7)) * (0.8 + 0.7 * u), u, k, heat)

func _step(t: float) -> void:
	for b in [b_back, b_add, b_front, pf_back, pf_front, rk_back, rk_front]:
		b.reset()
	var a := t - T.slam
	var ground: Vector2 = targets[3] + Vector2(10, 2)
	var off: Vector2 = body.get("off", Vector2.ZERO)
	var lights := []
	var waves := []
	view["dim"] = 0.25 * RBMHeroFx.env(t, T.windup, T.leap, T.follow, T.hop)
	view["dim_col"] = Color(0.06, 0.02, 0.01)
	# 掲げた拳が燃え、溶岩が垂れる
	var ch := RBMHeroFx.ramp(t, T.windup, T.leap) * (1.0 - RBMHeroFx.ramp(t, T.slam, T.slam + 0.1))
	if t >= T.windup and t < T.leap + 0.1:
		var fist := at("top", 2, 30, 18)
		var k1 := int((minf(t, T.leap) - T.windup) / 0.016)
		for k in range(maxi(0, k1 - 26), k1 + 1):
			var tb: float = T.windup + k * 0.016
			var u := (t - tb) / 0.34
			var g := RBMHeroFx.ramp(tb, T.windup, T.leap)
			var p := fist + Vector2((RBMHeroFx.r(k, 11) - 0.5) * 26.0, (RBMHeroFx.r(k, 12) - 0.5) * 12.0 - u * u * 34.0)
			book_puff(pf_front if k % 2 == 0 else pf_back, p, (9.0 + 13.0 * g) * (0.8 + 0.5 * RBMHeroFx.r(k, 13)), u, k, 0.75 + 0.35 * g)
		for k in range(4):
			var dt := t - (T.windup + 0.12 + k * 0.09)
			if dt > 0.0 and t < T.leap:
				globs(b_front, fist + Vector2(-8 + k * 5, 6), dt, 0.5, 1, 9 + k, 14.0, 2.2, PI * 0.5, 0.5, 420.0)
		lights.append([HOME + Vector2(10, 0), 100.0, 60.0, EMBER, 0.55 * ch * (0.85 + 0.15 * sin(t * 31.0))])
	embers(b_add, Rect2(HOME.x - 20, HOME.y - 130, 60, 60), t, 16, 3, 60.0, ORANGE, ch * float(t < T.leap), 1.2, 6.0)
	view["hero"]["lit"] = 0.45 * ch
	view["hero"]["lit_col"] = EMBER
	view["hero"]["lit_side"] = -1.0
	ground_shadow(t)
	# 跳び立ち・着地の土煙（床を輪になって広がる。体の後ろと前に分ける）と小石
	hop_b.visible = false
	hop_f.visible = false
	for k in [[T.leap, HOME, 0.62, 5.0], [T.hop, HOME + _reach(), 0.62, 5.0], [T.land, HOME, 0.78, 9.0]]:
		var dt := t - float(k[0])
		if dt < 0.0 or dt >= 0.75:
			continue
		var er := RBMHeroFx.ramp(dt, 0.08, 0.55)
		for q in [hop_b, hop_f]:
			show_book(q, Vector2(k[1]) + Vector2(0, -2), float(k[2]), dt, {"speed": 1.6, "start": 0.05, "erode": er, "light": 0.8})
		debris(rk_front, pf_front, Vector2(k[1]), dt, 9, 11, {"speed": 90.0, "up": 170.0, "size": 7.0, "life": 0.8, "hot": 0.0, "shadow": b_back})
		view["shake"] += hit_shake(dt, float(k[3]), 70.0, 0.22)
	# 炎に包まれて落ちてくる・跳び上がった跡
	if t >= T.leap and t < T.leap + 0.5:
		body_trail(t, T.leap, T.leap + 0.10, 2, 0.30, 30.0, 0.5)
	if t >= T.hop and t < T.hop + 0.5:
		body_trail(t, T.hop, T.hop + 0.10, 2, 0.30, 26.0, 0.35)
	if t >= T.drop and t < T.land + 0.3:
		body_trail(t, T.drop, T.land, 2, 0.22, 26.0, 0.45)
	# 落ちてくる体を包む炎（体の後ろに大きく、前にも少し）。当たった後は上へ吹き抜けて消える
	var up := maxf(0.0, a)
	comet.visible = false
	comet_f.visible = false
	if t >= T.fall and a < 0.34:
		var head := HOME + (off if a < 0.0 else _reach()) + Vector2(0, -44.0 - up * 150.0)
		var gone := RBMHeroFx.ramp(a, 0.02, 0.34)
		show_flame(comet, head + Vector2(6, 0), Vector2(0, 1), 1.5, t, {"erode": gone, "stretch": Vector2(1.0, 0.92)})
		if a < 0.0:
			show_flame(comet_f, at("front", 3) + Vector2(3, -3), Vector2(-0.25, 1), 0.5, t, {"phase": 13.0})
	if t >= T.fall and a < 0.0:
		var fu := RBMHeroFx.ramp(t, T.fall, T.slam)
		lights.append([HOME + _reach(), 190.0 * (1.0 - fu) + 20.0, 60.0 + 40.0 * fu, EMBER, 0.3 + 0.7 * fu])
		view["hero"]["lit"] = 0.8
	# 叩きつけ: 床が割れて跳ね上がり、溶岩がはね、爆発が開く
	var out := 1.0 - RBMHeroFx.ramp(t, T.end - 0.32, T.end)
	var glow := exp(-3.2 * maxf(a, 0.0))
	show_slab(slab, ground, a, {"speed": 1.15, "start": 0.03, "fade": out, "heat": 1.0 - 0.75 * RBMHeroFx.ramp(a, 0.5, 1.3), "lit": Color(1.0, 0.45, 0.14) * (0.9 * glow)})
	var er2 := RBMHeroFx.ramp(a, 0.5, 1.25)
	show_book(boom, ground + Vector2(4, 0), 1.36, a, {"speed": 1.15, "start": 0.07, "kick": 0.12, "heat": 1.0 - 0.6 * RBMHeroFx.ramp(a, 0.35, 0.95), "erode": er2, "fade": out, "light": 0.9, "under": Vector3(0.5, 0.16, 0.04) * glow})
	for q in [ring_b, ring_f]:
		show_book(q, ground, 1.12, a, {"speed": 0.95, "start": 0.05, "kick": 0.08, "erode": RBMHeroFx.ramp(a, 0.28, 1.0), "light": 0.9, "lit": Vector3(1.0, 0.58, 0.20), "lit_k": 0.8 * glow, "under": Vector3(0.55, 0.2, 0.06) * glow})
	for q in [crown_b, crown_f]:
		show_book(q, ground + Vector2(-2, 2), 0.95, a, {"speed": 1.15, "start": 0.06, "kick": 0.06, "heat": 1.06 - 0.75 * RBMHeroFx.ramp(a, 0.4, 0.85), "light": 0.55, "erode": RBMHeroFx.ramp(a, 0.6, 1.0)})
	if a >= 0.0:
		debris(rk_front, pf_front, ground, a, 15, 17, {"speed": 175.0, "up": 360.0, "size": 14.0, "life": 1.5, "trail": 0.26, "shadow": b_back})
		debris(rk_back, pf_back, ground + Vector2(0, -6), a, 13, 27, {"speed": 200.0, "up": 420.0, "size": 11.0, "life": 1.5, "trail": 0.22, "shadow": b_back})
		globs(b_front, ground + Vector2(0, -8), a, 1.0, 26, 21, 330.0, 2.6, -PI * 0.5, PI * 1.15, 520.0)
		sparks(b_add, ground + Vector2(0, -8), a - 0.05, 0.6, 26, 19, 560.0, HOT, ORANGE, -PI * 0.5, PI * 1.2, 380.0, 1.4)
		embers(b_add, Rect2(ground.x - 70, ground.y - 110, 140, 110), t, 40, 21, 46.0, EMBER, RBMHeroFx.env(a, 0.1, 0.4, 0.9, 1.4), 1.2, 9.0)
		lights.append([ground, 26.0, 120.0, Color(1.0, 0.56, 0.2), 1.9 * exp(-4.2 * a) + 0.35 * exp(-1.6 * a) * (0.9 + 0.1 * sin(t * 27.0))])
		waves.append([ground, 30.0 + 560.0 * (1.0 - exp(-3.4 * a)), 0.9 * exp(-4.5 * a)])
	show_lights(light, lights, waves)
	view["shake"] += hit_shake(a, 22.0, 60.0, 0.55)
	ally_hits(t, [[T.slam, 3]], 1.2)
	if a >= 0.0:
		view["allies"][3]["lit"] = 0.75 * RBMHeroFx.env(a, 0.0, 0.03, 0.3, 0.8)
		view["allies"][3]["lit_col"] = ORANGE
		view["hero"]["lit"] = maxf(float(view["hero"]["lit"]), 0.8 * RBMHeroFx.env(a, 0.0, 0.02, 0.25, 0.9))
		for i in range(3):
			view["allies"][i]["lit"] = 0.4 * RBMHeroFx.env(a, 0.0, 0.03, 0.2, 0.7)
			view["allies"][i]["lit_col"] = ORANGE
	for b in [b_back, b_add, b_front, pf_back, pf_front, rk_back, rk_front]:
		b.commit()
