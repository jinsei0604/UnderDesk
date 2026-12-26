extends RBMLionFxBase
## 2026-12-26 エフェクトを作り直した（動き・時刻・音・当たりは前と同じ）:
## 金環の聖獣・覚醒前単体「飛びかかり」: 構え → 後脚を縮めて溜める（背に燃える金の輪）→ 日の光をまとって一瞬で飛びかかる
## → 白熱した三本爪の斬撃と、金の光の爆発（ヒットストップ）→ 振り抜き → 金の光の粒になって元の位置へ戻る。

const T := {"windup": 0.22, "leap": 0.70, "contact": 0.80, "follow": 1.06, "vanish": 1.30, "back": 1.40, "end": 1.85}
const GOLD := Color("#ffd27a")
const HOT := Color("#fff1c8")
const AMBER := Color("#ff9f29")
const RING := ["#8a4a0c", "#d88a16", "#ffb52e", "#ffd66a", "#fff0b8", "#ffffff"]
const CLAW := ["#7a3a08", "#c8701a", "#ffa929", "#ffd45e", "#fff2c0", "#ffffff"]

var light: ColorRect
var halo: ColorRect
var tail_q: ColorRect
var kick_b: ColorRect
var kick_f: ColorRect
var claw_q: ColorRect
var claw_burst: ColorRect
var ring_dust_b: ColorRect
var ring_dust_f: ColorRect
var rk: RBMFxSprites
var b_back: RBMHeroFxBatch
var b_add: RBMHeroFxBatch

func duration() -> float:
	return T.end

func impact() -> float:
	return T.contact

func stops() -> Array:
	return [[T.contact, 0.09]]

## 相手の前（爪が胸に届く所）までのずれ
func _reach() -> Vector2:
	return Vector2(-50, 26) + focus_delta

func pose_keys() -> Array:
	return [[0.0, 1], [T.windup, 2], [T.leap, 3], [T.follow, 4], [T.back, 1]]

func move_keys() -> Array:
	var r := _reach()
	return [[0.0, Vector2.ZERO, "snap"], [T.leap, Vector2.ZERO, "snap"], [T.contact, r, "out"], [T.follow, r, "snap"], [T.follow + 0.08, r + Vector2(-8, 0), "out"], [T.back, r + Vector2(-8, 0), "snap"], [T.back + 0.001, Vector2.ZERO, "snap"]]

func _build() -> void:
	light = light_quad(back, 145.0, {"wall": 0.4})
	b_back = pixel_batch(back, false)
	ring_dust_b = book_quad(back, "dust_back", RBMFxBook.SOLAR, RBMFxBook.MEADOW, {"halo": 0.0, "seed": 3.0})
	kick_b = book_quad(back, "dust_back", RBMFxBook.SOLAR, RBMFxBook.MEADOW, {"halo": 0.0, "seed": 8.0})
	halo = halo_quad(back, RING, {"seed": 2.0})
	tail_q = book_quad(back, "flame", RBMFxBook.SOLAR, RBMFxBook.SOLAR_HAZE, {"seed": 7.0, "halo": .8, "halo_col": Vector3(1., .75, .3)})
	claw_burst = book_quad(back, "air_a", RBMFxBook.SOLAR, RBMFxBook.SOLAR_HAZE, {"seed": 2.0, "halo": .9, "halo_col": Vector3(1., .75, .3)})
	kick_f = book_quad(front, "dust_front", RBMFxBook.SOLAR, RBMFxBook.MEADOW, {"halo": 0.0, "seed": 9.0})
	ring_dust_f = book_quad(front, "dust_front", RBMFxBook.SOLAR, RBMFxBook.MEADOW, {"halo": 0.0, "seed": 5.0})
	rk = rock_layer(front, RBMFxBook.MEADOW, RBMFxBook.SOLAR)
	claw_q = slash_quad(front, CLAW, {"seed": 3.0, "glow": .8, "glow_col": Vector3(1., .72, .3)})
	b_add = pixel_batch(front)

func _step(t: float) -> void:
	b_back.reset(); b_add.reset(); rk.reset()
	var hit := target_chest(3)
	var ground: Vector2 = targets[3] + Vector2(4, 2)
	var a := t - T.contact
	var lights := []
	# 溜め: 背に燃える金の輪が灯り、光が前脚へ集まる
	var charge := RBMHeroFx.ramp(t, T.windup, T.leap) * (1.0 - RBMHeroFx.ramp(t, T.leap, T.leap + 0.10))
	view["dim"] = 0.16 * charge + 0.10 * RBMHeroFx.env(a, 0.0, 0.02, 0.15, 0.5)
	view["dim_col"] = Color(0.07, 0.05, 0.02)
	show_halo(halo, px(Vector2(152, 112)), 24.0 + 12.0 * charge, t, {"power": charge, "flare": 6.0 + 8.0 * charge, "thick": 2.6, "squash": 0.5, "spin": 3.0})
	if t < T.leap + 0.05:
		inward(b_add, px(Vector2(132, 134)), t, 46, 3, 4.0, 76.0, 1.2, GOLD, charge, 2.6)
		lights.append([HOME + Vector2(-14, 4), 16.0, 60.0, GOLD, 0.8 * charge])
	view["hero"]["lit"] = 0.4 * charge
	view["hero"]["lit_col"] = HOT
	# 踏み切り: 草と土を後ろへ蹴り上げる
	var kt: float = t - T.leap
	for q in [kick_b, kick_f]:
		show_book(q, HOME + Vector2(30, 2), 0.52, kt, {"speed": 1.25, "start": 0.04, "erode": RBMHeroFx.ramp(kt, 0.16, 0.62), "light": 1.0, "lit": Vector3(1.0, 0.85, 0.5), "lit_k": 0.35 * exp(-4.0 * maxf(kt, 0.0))})
	debris(rk, null, HOME + Vector2(28, 0), kt, 9, 71, {"speed": 90.0, "up": 170.0, "size": 7.0, "life": 0.7, "shadow": b_back})
	# 飛びかかり: 日の光をまとった残像
	var going := t >= T.leap and t < T.contact + 0.10
	if going:
		var gf := 1.0 - RBMHeroFx.ramp(t, T.contact, T.contact + 0.1)
		for k in range(3):
			var back_t := t - 0.04 * (k + 1)
			if back_t < T.leap:
				continue
			ghost(3, move_at(move_keys(), back_t), (0.34 - k * 0.1) * gf, GOLD, 0.6)
		var dir := _reach().normalized()
		show_flame(tail_q, px(Vector2(136, 118)), dir, 0.78, t, {"heat": 1.12, "tail": 1.7, "stretch": Vector2(0.9, RBMHeroFx.ramp(t, T.leap, T.leap + 0.05)), "erode": RBMHeroFx.ramp(t, T.contact - 0.01, T.contact + 0.10)})
	else:
		tail_q.visible = false
	# 命中: 右上から左下へ払う三本の爪と、金の光の爆発
	var arcs := []
	for i in range(3):
		arcs.append([hit + Vector2(40 + i * 17, -46 + i * 7), 66.0 + i * 2.0, 17.0 - i * 2.0, PI * 0.54, PI * 0.54 + 1.55])
	show_slash(claw_q, arcs, a, {"life": 0.44, "hold": 0.12, "from": 1.0})
	show_book(claw_burst, hit + Vector2(-8, 2), 0.86, a, {"speed": 1.5, "start": 0.06, "kick": 0.10, "heat": 1.08 - 0.25 * RBMHeroFx.ramp(a, 0.2, 0.5), "erode": RBMHeroFx.ramp(a, 0.12, 0.50), "light": 1.0})
	for q in [ring_dust_b, ring_dust_f]:
		show_book(q, ground, 0.66, a, {"speed": 1.15, "start": 0.05, "erode": RBMHeroFx.ramp(a, 0.20, 0.8), "light": 1.0, "lit": Vector3(1.0, 0.85, 0.5), "lit_k": 0.8 * exp(-4.0 * maxf(a, 0.0))})
	if a >= 0.0:
		debris(rk, null, ground, a, 10, 11, {"speed": 130.0, "up": 260.0, "size": 8.0, "life": 0.9, "shadow": b_back})
		sparks(b_add, hit, a - 0.02, 0.5, 46, 11, 560.0, HOT, GOLD, PI, PI * 1.3, 220.0, 1.3)
		embers(b_add, Rect2(hit.x - 40, hit.y - 40, 80, 50), t, 34, 21, 60.0, GOLD, RBMHeroFx.env(a, 0.05, 0.15, 0.6, 0.95), 1.3, 6.0)
		lights.append([ground, 22.0, 110.0, Color(1.0, 0.8, 0.42), 1.05 * exp(-5.0 * a)])
		view["shake"] += hit_shake(a, 14.0, 90.0, 0.32)
		ally_hits(t, [[T.contact, 3]], 1.0)
		view["allies"][3]["lit"] = 0.8 * RBMHeroFx.env(a, 0.0, 0.02, 0.15, 0.5)
		view["allies"][3]["lit_col"] = GOLD
	# 金の光の粒になって戻る
	if t >= T.vanish and t < T.back + 0.45:
		var v := RBMHeroFx.ramp(t, T.vanish, T.back)
		var from := HOME + _reach() + Vector2(-8, -34)
		var to := HOME + Vector2(0, -36)
		for i in range(150):
			var born: float = float(T.vanish) + 0.10 * RBMHeroFx.r(i, 31)
			var u := (t - born) / (0.16 + 0.14 * RBMHeroFx.r(i, 32))
			if u <= 0.0 or u >= 1.0:
				continue
			var e := u * u * (3.0 - 2.0 * u)
			var spread := Vector2((RBMHeroFx.r(i, 33) - 0.5) * 76.0, (RBMHeroFx.r(i, 34) - 0.5) * 62.0)
			var p := (from + spread).lerp(to + spread * 0.8, e) + Vector2(0, -26.0 * sin(e * PI) * RBMHeroFx.r(i, 35))
			var d := (to - from).normalized() * (3.0 + 16.0 * sin(e * PI))
			b_add.streak(p + d * 0.6, p - d * 0.6, 1.2 + 1.0 * RBMHeroFx.r(i, 36), Color(GOLD, 0.9), Color(AMBER, 0.0))
		if t < T.back:
			body["alpha"] = 1.0 - v
			view["hero"]["flash"] = v
			view["hero"]["flash_col"] = HOT
		else:
			var appear := 1.0 - RBMHeroFx.ramp(t, T.back, T.back + 0.18)
			view["hero"]["flash"] = appear * 0.8
			view["hero"]["flash_col"] = HOT
			lights.append([HOME + Vector2(0, 2), 14.0, 80.0, GOLD, 1.2 * appear])
	show_lights(light, lights, [[ground, 20.0 + 190.0 * (1.0 - exp(-5.0 * a)), 0.7 * exp(-6.0 * a)]] if a >= 0.0 else [], {"wave_col": Vector3(1.0, 0.8, 0.4)})
	b_back.commit(); b_add.commit(); rk.commit()
