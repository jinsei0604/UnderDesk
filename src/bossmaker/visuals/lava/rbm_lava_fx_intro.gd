extends RBMLavaFxBase
## 熔鉱炉の番人・登場（流れ・時刻は 2026-11-14 ユーザー案のまま。2026-12-27 エフェクトを作り直し）:
## 画面の右上から溶岩の塊が炎と黒煙の尾を引いて降ってくる → 巨人の立ち位置に落ち、床が割れて溶岩が跳ねる
## → 塊がつぶれて小山になる → だんだん震え、割れ目の光が脈打ち、湯気が噴き、床の小石が跳ねる
## → 一気に爆発（溶岩の飛沫の冠・炎と黒煙・赤熱した岩）→ 爆炎の中から溶岩の巨人が両腕を広げて現れる（覚醒前全体の3枚目を借りる）→ 構えへ。
const Kit = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_stage_fx.gd")

const T := {"fall0": 0.15, "land": 1.05, "tremble": 1.35, "boom": 3.05, "stance": 3.95, "end": 5.20}
const HOT := Color("#ffe08a")
const ORANGE := Color("#f07a20")
const EMBER := Color("#ff9a24")
const WHITE := Color("#fff6d8")
const REVEAL := 9
## 降り始め（画面の右上の外）と落ちる所（立ち位置の少し上 = 小山の中心）
const SKY := Vector2(700, -70)
const R_MASS := 30.0
const VENTS := [Vector2(-24, 6), Vector2(3, -22), Vector2(26, 4)]

var k: RBMHeroFxBase
var light: ColorRect
var slab_land: ColorRect
var slab_boom: ColorRect
var mass: ColorRect
var pool: ColorRect
var tail_q: ColorRect
var burst: ColorRect
var splash_b: ColorRect
var splash_f: ColorRect
var db: ColorRect
var df: ColorRect
var sm: RBMFxSprites
var jets: Array = []
var pf: RBMFxSprites
var rk: RBMFxSprites
var lq_b: RBMFxLiquid
var lq_f: RBMFxLiquid
var b_back: RBMHeroFxBatch
var b_glow: RBMHeroFxBatch
var b_add: RBMHeroFxBatch
var _live: Array = []

func duration() -> float:
	return T.end

func impact() -> float:
	return T.boom

func stops() -> Array:
	return [[T.land, 0.06], [T.boom, 0.12]]

func extra_poses() -> Dictionary:
	return {REVEAL: ["pre_all", 3]}

func pose_keys() -> Array:
	# 最後は待機の絵（0）。登場には技の絵の並びが無いので 1 は使わない
	return [[0.0, REVEAL], [T.stance, 0]]

func _build() -> void:
	k = Kit.new()
	add_child(k)
	k.back = back
	k.front = front
	k.stage_bg()
	light = k.light_quad(back, 130.0, {"wall": 0.50})
	slab_land = k.slab_quad(back, "slab_slam", RBMFxBook.MAGMA, RBMFxBook.BASALT)
	slab_boom = k.slab_quad(back, "slab_up", RBMFxBook.MAGMA, RBMFxBook.BASALT)
	b_back = batch(back, false)
	pool = molten_quad(back, {"seed": 4.0, "squash": 0.3, "glow": 0.6})
	db = book_quad(back, "dust_back", RBMFxBook.FIRE, RBMFxBook.ASH, {"halo": 0.0, "seed": 5.0})
	sm = puff_layer(back, RBMFxBook.FIRE, RBMFxBook.ASH)
	for i in range(3):
		jets.append(book_quad(back, "flame", RBMFxBook.MAGMA, RBMFxBook.ASH, {"halo": 0.4, "halo_col": Vector3(1.0, 0.45, 0.12), "seed": 9.0 + 3.0 * i}))
	b_glow = batch(back)
	burst = book_quad(back, "burst_a", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 4.0, "halo": 0.9, "halo_col": Vector3(1.0, 0.45, 0.12)})
	splash_b = book_quad(back, "splash_b_back", RBMFxBook.MAGMA, RBMFxBook.ASH, {"seed": 6.0, "halo": 0.3, "warp": 0.0, "grain": 0.03})
	lq_b = RBMFxLiquid.make(back, RBMHeroFx.pal(RBMFxBook.MAGMA), {"glow": 0.5, "glow_col": Vector3(1.0, 0.4, 0.1)})
	tail_q = book_quad(front, "flame", RBMFxBook.MAGMA, RBMFxBook.ASH, {"halo": 0.7, "halo_col": Vector3(1.0, 0.45, 0.12), "seed": 2.0})
	mass = molten_quad(front, {"seed": 2.0, "glow": 0.75})
	splash_f = book_quad(front, "splash_b_front", RBMFxBook.MAGMA, RBMFxBook.ASH, {"seed": 6.0, "halo": 0.3, "warp": 0.0, "grain": 0.03})
	df = book_quad(front, "dust_front", RBMFxBook.FIRE, RBMFxBook.ASH, {"halo": 0.0, "seed": 7.0})
	pf = puff_layer(front, RBMFxBook.FIRE, RBMFxBook.ASH)
	rk = rock_layer(front, RBMFxBook.BASALT, RBMFxBook.FIRE)
	lq_f = RBMFxLiquid.make(front, RBMHeroFx.pal(RBMFxBook.MAGMA), {"glow": 0.5, "glow_col": Vector3(1.0, 0.4, 0.1)})
	b_add = pixel_batch(front)
	_live = [b_back, b_glow, b_add, sm, pf, rk, lq_b, lq_f]

func _landing() -> Vector2:
	return HOME + Vector2(0, -R_MASS * 0.8)

## 落ちている塊の位置（右上から、少し弧を描いて加速しながら）
func _fall_pos(u: float) -> Vector2:
	var e := u * u
	return SKY.lerp(_landing(), e) + Vector2(0, -60.0 * sin(PI * u) * (1.0 - u))

## 溶岩の塊の形（金属球の集まり）。落下中は進む向きに伸びたしずく形、着地後はつぶれた小山。
func _mass_balls(t: float, shake_px: Vector2, pulse: float) -> Array:
	var out: Array = []
	if t < T.land:
		var u := RBMHeroFx.ramp(t, T.fall0, T.land)
		var p := _fall_pos(u)
		var back_dir := (_fall_pos(maxf(0.0, u - 0.05)) - p).normalized()
		if back_dir == Vector2.ZERO:
			back_dir = (SKY - _landing()).normalized()
		out.append(Vector4(p.x, p.y, R_MASS * 0.75, 1.0))
		for i in range(5):
			var q := p + back_dir * (10.0 + i * 8.0) + back_dir.orthogonal() * sin(t * 12.0 + i) * 2.0
			out.append(Vector4(q.x, q.y, R_MASS * (0.55 - i * 0.08), 1.0))
		return out
	var la := t - T.land
	# 着地: 一度つぶれて広がり、少し戻る（小山）
	var sq := 1.0 + 0.35 * exp(-la * 7.0) * cos(la * 18.0)
	var c := _landing() + shake_px
	var h := pulse
	out.append(Vector4(c.x, c.y + 6.0, R_MASS * 0.95 * sq, 0.7 + 0.3 * h))
	out.append(Vector4(c.x - 22.0 * sq, c.y + 16.0, R_MASS * 0.62, 0.6 + 0.3 * h))
	out.append(Vector4(c.x + 22.0 * sq, c.y + 16.0, R_MASS * 0.62, 0.6 + 0.3 * h))
	out.append(Vector4(c.x - 4.0, c.y - 16.0 / sq, R_MASS * 0.6, 0.8 + 0.2 * h))
	out.append(Vector4(c.x + 9.0, c.y - 8.0 / sq, R_MASS * 0.5, 0.8 + 0.2 * h))
	return out

func _step(t: float) -> void:
	for l in _live:
		l.reset()
	k.lights = []
	k.waves = []
	k.view = view
	var la := t - T.land
	var ab := t - T.boom
	var ground := HOME + Vector2(2, 4)
	var tr := RBMHeroFx.ramp(t, T.tremble, T.boom)
	# 震え: だんだん強く・速く（1〜4px、2px の格子）
	var freq := 18.0 + 40.0 * tr
	var shake_px := Vector2(sin(t * freq) * (1.0 + 3.0 * tr * tr), cos(t * freq * 0.7) * tr).round() * float(tr > 0.0 and ab < 0.0)
	# 割れ目の光の脈（だんだん速く）
	var pulse := 0.5 + 0.5 * sin(t * (5.0 + 22.0 * tr * tr))
	var red := Color(1.0, 0.42, 0.14)
	view["dim"] = RBMHeroFx.key(t, [[0.0, 0.35], [T.land, 0.4], [T.boom - 0.05, 0.6], [float(T.boom) + 0.05, 0.15], [T.stance, 0.3], [T.end, 0.0]])
	view["dim_col"] = Color(0.05, 0.01, 0.0)
	body["hidden"] = ab < 0.02
	var swell := RBMHeroFx.ramp(t, T.boom - 0.25, float(T.boom) + 0.05)
	# 塊: 落下 → 小山 → 震え → 白熱してふくらみ、爆発で消える（ヒットストップの間はこの白熱した塊が見える）
	if ab < 0.05:
		var mb := _mass_balls(t, shake_px, pulse * tr)
		if swell > 0.0:
			var c := _landing()
			for i in range(mb.size()):
				var bv: Vector4 = mb[i]
				mb[i] = Vector4(c.x + (bv.x - c.x) * (1.0 + 0.3 * swell), c.y + (bv.y - c.y) * (1.0 + 0.3 * swell) - 4.0 * swell, bv.z * (1.0 + 0.3 * swell), 1.0)
		show_molten(mass, mb, {"flow": t * 1.6, "heat": (0.9 if la < 0.0 else 0.55 + 0.45 * pulse * tr + 0.25 * exp(-la * 4.0)) + 0.6 * swell, "glow": 0.75 + 0.6 * swell})
	else:
		mass.visible = false
	_fall(t, la, ground, red)
	# 着地: 床が割れ、溶岩が跳ね、土煙と岩が飛ぶ
	if la >= 0.0:
		view["shake"] += hit_shake(la, 12.0, 60.0, 0.45)
		k.show_slab(slab_land, ground, la, {"speed": 1.25, "start": 0.03, "heat": (0.55 + 0.45 * pulse * tr + 0.5 * exp(-4.0 * la) + 0.5 * swell), "fade": 1.0 if ab < 0.02 else 0.0, "lit": Color(0.50, 0.18, 0.05) * exp(-4.0 * la)})
		var od := {"speed": 0.95, "start": 0.05, "erode": smoothstep(0.35, 0.95, la), "light": 0.85, "heat": 0.35 * exp(-5.0 * la), "lit": Vector3(1.0, 0.42, 0.14), "lit_k": 0.8 * exp(-3.5 * la)}
		show_book(db, ground, 0.95, la, od)
		show_book(df, ground, 0.95, la, od)
		lq_f.spray(ground + Vector2(0, -14), la, 26, 11, {"speed": 300.0, "size": 6.5, "life": 0.8, "grav": 620.0, "floor": ground.y + 14.0, "area": Vector2(30, 8)})
		debris(rk, pf, ground, la, 16, 13, {"speed": 180.0, "up": 270.0, "size": 12.0, "hot": 1.0, "life": 1.1, "shadow": b_back})
		k.ripple(ground, 20.0 + 300.0 * (1.0 - exp(-3.0 * la)), 0.45 * exp(-4.0 * la))
		k.lamp(ground, 26.0, 190.0, red, (0.75 * exp(-3.0 * la) + 0.34 + 0.46 * pulse * tr + 0.5 * swell) * (1.0 - RBMHeroFx.ramp(ab, 0.0, 0.05)))
		var pb: Array = []
		for i in range(7):
			var ang := -PI + float(i) / 6.0 * PI
			var rr := (26.0 + 18.0 * RBMHeroFx.r(i, 21)) * RBMHeroFx.burst(la, 9.0)
			pb.append(Vector4(ground.x + cos(ang) * rr * 1.5, ground.y + 2.0 + absf(sin(ang)) * 3.0, 9.0 + 5.0 * RBMHeroFx.r(i, 22), 0.8))
		pb.append(Vector4(ground.x, ground.y + 2.0, 26.0, 0.9))
		show_molten(pool, pb, {"flow": t, "heat": (0.6 + 0.4 * pulse * tr) * (1.0 - 0.6 * RBMHeroFx.ramp(ab, 0.5, 1.8)), "fade": 1.0 - RBMHeroFx.ramp(t, T.end - 0.4, T.end)})
	else:
		pool.visible = false
		slab_land.visible = false
		db.visible = false
		df.visible = false
	if la > 0.12 and ab < 0.25:
		_tremble(t, la, tr, ab, shake_px, ground)
	else:
		for q in jets:
			(q as ColorRect).visible = false
	if ab >= 0.0:
		_boom(t, ab, ground, red)
	else:
		for q in [slab_boom, burst, splash_b, splash_f]:
			(q as ColorRect).visible = false
	view["shake"] += hit_shake(ab, 22.0, 55.0, 0.8)
	for i in range(4):
		var cur: Dictionary = view["allies"][i]
		cur["force"] = 0.30 * RBMHeroFx.env(la - 0.05 - 0.03 * i, 0.0, 0.06, 0.2, 0.5) + 0.85 * RBMHeroFx.env(ab - 0.05 - 0.03 * i, 0.0, 0.06, 0.28, 0.7)
		cur["lit"] = maxf(maxf(0.5 * exp(-3.0 * maxf(la, 0.0)) * float(la >= 0.0), 0.9 * exp(-2.6 * maxf(ab, 0.0)) * float(ab >= 0.0)), 0.30 * tr * pulse * float(ab < 0.0))
		cur["lit_col"] = Color("#ffb060")
	embers(b_add, Rect2(-20, 100, 680, 250), t, 90, 49, 110.0, ORANGE, RBMHeroFx.env(ab, 0.3, 0.6, 1.6, 2.1), 2.0, 14.0)
	set_post({"vig": 0.35 * (1.0 - RBMHeroFx.ramp(ab, 0.3, 1.5)) + 0.1, "vig_col": Vector3(.06, .01, .0), "vig_r": .28})
	k.show_lights(light, k.lights, k.waves)
	k.light_slabs()
	for l in _live:
		l.commit()

## 降ってくる塊: 炎の尾・通った跡に残る黒煙・火の粉・床の影と照り返し
func _fall(t: float, la: float, ground: Vector2, red: Color) -> void:
	var u := RBMHeroFx.ramp(t, T.fall0, T.land)
	if t >= T.fall0 and la < 0.0:
		var p := _fall_pos(u)
		var dir := (p - _fall_pos(maxf(0.0, u - 0.04))).normalized()
		if dir == Vector2.ZERO:
			dir = (_landing() - SKY).normalized()
		show_flame(tail_q, p + dir * 24.0, dir, 1.42, t, {"rate": 1.4, "heat": 1.05})
		disc(b_back, ground, 38.0 * (0.3 + 0.7 * u), Color(0.06, 0.02, 0.0, 0.42 * u), 0.28)
		k.lamp(Vector2(p.x, 236.0), maxf(20.0, 236.0 - p.y), 170.0, red, 0.62 * u * u)
	elif la >= 0.0 and la < 0.55:
		# 着いた後、引いてきた炎が消えて煙になって昇る
		show_flame(tail_q, _landing() + Vector2(0, 16), Vector2(-0.62 * exp(-3.0 * la), 1.0).normalized(), 1.42, t, {"rate": 1.4, "heat": 1.05 * exp(-6.0 * la), "erode": smoothstep(0.02, 0.52, la)})
	else:
		tail_q.visible = false
	for i in range(34):
		var s1 := float(T.fall0) + 0.08 + (float(T.land) - float(T.fall0) - 0.08) * (float(i) / 34.0)
		var v := (t - s1) / (0.35 + 0.35 * RBMHeroFx.r(i, 13))
		if v <= 0.0 or v >= 1.0:
			continue
		var o := _fall_pos(RBMHeroFx.ramp(s1, T.fall0, T.land)) + Vector2(RBMHeroFx.r(i, 14) - 0.5, RBMHeroFx.r(i, 15) - 0.5) * (22.0 + 40.0 * v) + Vector2(0, 40.0 * v * v)
		b_add.dot_px(o, 1.0 if i % 3 != 0 else 2.0, Color(HOT.lerp(ORANGE, v), 1.0 - v))

## 震える間: 割れ目から湯気が噴き、溶岩が小さく跳ね、床の小石が跳ねる。中から光が漏れる
func _tremble(t: float, la: float, tr: float, ab: float, shake_px: Vector2, ground: Vector2) -> void:
	var on := RBMHeroFx.ramp(la, 0.12, 0.30) * (1.0 - RBMHeroFx.ramp(ab, 0.0, 0.05))
	if ab < 0.0:
		view["shake"] += Vector2(sin(t * (18.0 + 40.0 * tr) * 1.3), 0.0) * (0.5 + 2.5 * tr * tr) * float(tr > 0.0)
	for i in range(3):
		var v: Vector2 = _landing() + VENTS[i] + shake_px
		var lean: float = (float(i) - 1.0) * 0.55
		# 塊の後ろから煙が立ちのぼり、だんだん勢いを増して炎が混じる
		var q: ColorRect = jets[i]
		var up := Vector2(-lean * 0.9 + 0.10 * sin(t * 2.1 + i), 1.0).normalized()
		var s := (0.62 if i == 1 else 0.48) + (0.34 if i == 1 else 0.26) * tr
		show_flame(q, v + Vector2(0, 20.0) + up * 6.0, up, s, t + i * 0.7, {"rate": 0.9 + 0.9 * tr, "heat": 0.10 + 1.0 * tr * tr, "light": 1.0, "erode": 1.0 - on * (0.80 + 0.20 * tr)})
		var beat := fmod(t * (0.9 + tr * 1.5) + i / 3.0, 1.0)
		if tr > 0.05 and ab < 0.0:
			lq_f.spray(v + Vector2(0, 2), beat * 0.55, 4, 41 + i, {"speed": 90.0 + 110.0 * tr, "size": 3.4, "life": 0.5, "grav": 420.0, "spread": 1.2, "area": Vector2(4, 2), "floor": ground.y + 10.0})
	if tr > 0.1 and ab < 0.0:
		var hop := fmod(t, 0.34)
		debris(rk, null, ground, hop, 9, 61 + int(t / 0.34), {"speed": 26.0, "up": 40.0 + 90.0 * tr, "size": 6.0, "hot": 0.6, "life": 0.36, "area": Vector2(92, 22)})
		k.gather(b_add, _landing(), t, 34, 33, 96.0, HOT, RBMHeroFx.ramp(t, T.boom - 0.7, T.boom), 1.7, 0.75)

## 一気に爆発 → 巨人が現れる
func _boom(t: float, ab: float, ground: Vector2, red: Color) -> void:
	k.show_slab(slab_boom, ground, ab, {"speed": 1.15, "start": 0.05, "heat": 1.0 - 0.85 * smoothstep(0.25, 1.5, ab), "fade": 1.0 - smoothstep(1.30, 1.95, ab), "lit": Color(0.60, 0.24, 0.07) * exp(-3.5 * ab)})
	show_book(burst, ground + Vector2(0, 2), 1.98, ab, {"speed": 1.05, "start": 0.09, "kick": 0.16, "heat": 1.15 - 0.75 * smoothstep(0.22, 0.75, ab), "erode": smoothstep(0.52, 1.12, ab), "light": 0.95, "flip": true})
	var so := {"speed": 0.95, "start": 0.06, "kick": 0.05, "heat": 1.0, "erode": smoothstep(0.75, 1.15, ab)}
	show_book(splash_b, ground + Vector2(0, 4), 1.42, ab, so)
	show_book(splash_f, ground + Vector2(0, 4), 1.42, ab - 0.012, so)
	lq_b.spray(_landing(), ab, 34, 51, {"speed": 540.0, "size": 8.5, "life": 1.2, "grav": 560.0, "spread": PI * 1.5, "floor": ground.y + 16.0})
	k.debris(rk, pf, ground + Vector2(0, -8), ab, 30, 53, {"speed": 300.0, "up": 430.0, "size": 17.0, "hot": 1.0, "glow": 1.0, "life": 1.7, "trail": 0.30, "trail_to": 0.60, "shadow": b_back, "y0": 20.0})
	flecks(b_add, _landing(), ab, 1.2, 80, 57, 560.0, WHITE, ORANGE, -PI * 0.5, TAU, 170.0, 1.5)
	k.lamp(ground, 60.0, 330.0, red, 1.05 * exp(-1.9 * ab))
	k.ripple(ground, 30.0 + 480.0 * (1.0 - exp(-2.6 * ab)), 0.6 * exp(-3.0 * ab))
	if ab > 0.06 and ab < 0.8:
		refract_wave(_landing(), ab, 0.8, 520.0, 5.0, 0.010)
	# 爆煙が天井へ昇って薄れる
	for i in range(34):
		var s := ab - 0.16 - 0.012 * i
		var u := s / (0.80 + 0.35 * RBMHeroFx.r(i, 63))
		if u <= 0.0 or u >= 1.0:
			continue
		var x := (RBMHeroFx.r(i, 61) - 0.5) * (84.0 + 60.0 * u)
		book_puff(sm, ground + Vector2(x, -46.0 - 60.0 * RBMHeroFx.r(i, 62) - 66.0 * (1.0 - pow(1.0 - u, 1.6))), (46.0 + 26.0 * RBMHeroFx.r(i, 64)) * (0.6 + 0.7 * sqrt(u)), 0.10 + 0.89 * u, i, 0.5 * (1.0 - smoothstep(0.0, 0.25, u)), 0.72)
	view["hero"]["lit"] = 0.7 * (1.0 - RBMHeroFx.ramp(ab, 0.2, 1.2))
	view["hero"]["lit_col"] = EMBER
	# 殻から出た体は白熱していて、橙へ冷えてから元の色になる
	if ab < 0.42:
		view["hero"]["flash"] = 1.0 - smoothstep(0.10, 0.42, ab)
		view["hero"]["flash_col"] = Color(1.0, 0.93, 0.62).lerp(Color(1.0, 0.50, 0.14), smoothstep(0.05, 0.28, ab))
