extends RBMLionFxBase
## 2026-12-26 エフェクトを作り直した（動き・時刻・音・当たりは前と同じ）:
## 日蝕の獅皇・覚醒後単体「断罪の爪撃」: 低く構える → 後脚で立ち上がり爪に黒金の炎（背に小さな日蝕）
## → 一瞬で消える（黒い炎の名残だけ）→ 相手の前に急に現れ、現れた時にはもう爪が振り抜かれている（速すぎて見えなかった）
## → 振り抜きで叩きつけ、地面が割れて黒金の炎が爆ぜる → また消えて、元の位置へ急に現れる（覚醒後の立ち姿）。

const T := {"windup": 0.26, "vanish": 0.66, "appear": 0.90, "slam": 1.22, "vanish2": 1.62, "back": 1.84, "end": 2.40}
const GOLD := Color("#ffd27a")
const HOT := Color("#fff1c8")
const RED := Color("#e0402a")
const CRIM := Color("#a0132f")
const VOID := Color("#0a0608")

var b_back: RBMHeroFxBatch
var b_add: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var light: ColorRect
var kit: Dictionary
var puff: ColorRect
var puff_f: ColorRect
var wave_q: ColorRect
var claw_a: ColorRect
var claw_b: ColorRect
var claw_fire: ColorRect
var pf: RBMFxSprites
var rk_back: RBMFxSprites
var rk_front: RBMFxSprites
const CLAW := ["#3a0709", "#a01a14", "#ec5a20", "#ffb648", "#fff0c0", "#ffffff"]
const WAVE := ["#5e0d10", "#a01a14", "#e8622a", "#ffc05a", "#fff3cc"]
var eclipse: ColorRect
var final_share := 0.55

func duration() -> float:
	return T.end

func impact() -> float:
	return T.slam

func hits() -> Array:
	return [[T.appear, 3]]

func stops() -> Array:
	return [[T.appear, 0.12], [T.slam, 0.12]]

func _reach() -> Vector2:
	return Vector2(-52, 26) + focus_delta

func pose_keys() -> Array:
	return [[0.0, 1], [T.windup, 2], [T.appear, 3], [T.slam, 4], [T.back, 0]]

func move_keys() -> Array:
	var r := _reach()
	return [[0.0, Vector2.ZERO, "snap"], [T.appear, Vector2.ZERO, "snap"], [T.appear + 0.001, r, "snap"], [T.slam, r, "snap"], [T.slam + 0.06, r + Vector2(-10, 0), "out"], [T.back, r + Vector2(-10, 0), "snap"], [T.back + 0.001, Vector2.ZERO, "snap"]]

func _build() -> void:
	light = light_quad(back, 145.0, {"wall": 0.4})
	wave_q = wave_quad(back, WAVE, {"seed": 4.0, "gaps": .5})
	b_back = pixel_batch(back, false)
	eclipse = pquad(back, Rect2(0, 0, 10, 10), "eclipse", {"pal": RBMHeroFx.pal(ECLIPSE), "seed": 5.5})
	kit = boom_kit("burst_a", RBMFxBook.BLACKSUN, RBMFxBook.BLACKSUN_SMOKE, {"seed": 3.0, "slab": "slab_slam", "rock": RBMFxBook.MEADOW, "flip": true, "dust_pal": RBMFxBook.MEADOW, "halo_col": Vector3(1., .35, .1), "lit": Vector3(1.0, 0.5, 0.2)})
	claw_fire = book_quad(back, "air_b", RBMFxBook.BLACKSUN, RBMFxBook.BLACKSUN_SMOKE, {"seed": 5.0, "halo": .8, "halo_col": Vector3(1., .35, .1)})
	puff = book_quad(back, "air_b", RBMFxBook.BLACKSUN, RBMFxBook.BLACKSUN_SMOKE, {"seed": 2.0, "halo": .5, "halo_col": Vector3(1., .25, .1)})
	rk_back = rock_layer(back, RBMFxBook.MEADOW, RBMFxBook.BLACKSUN)
	puff_f = book_quad(front, "air_a", RBMFxBook.BLACKSUN, RBMFxBook.BLACKSUN_SMOKE, {"seed": 7.0, "halo": .5, "halo_col": Vector3(1., .25, .1)})
	pf = puff_layer(front, RBMFxBook.BLACKSUN, RBMFxBook.BLACKSUN_SMOKE)
	rk_front = rock_layer(front, RBMFxBook.MEADOW, RBMFxBook.BLACKSUN)
	claw_a = slash_quad(front, CLAW, {"seed": 3.0, "glow": .8, "glow_col": Vector3(1., .35, .12)})
	claw_b = slash_quad(front, CLAW, {"seed": 8.0, "glow": .8, "glow_col": Vector3(1., .35, .12)})
	b_front = batch(front, false)
	b_add = pixel_batch(front)

## 消える所の黒い炎の名残（短く弾けて消える）
func _puff(at_pos: Vector2, age: float) -> void:
	# 黒い炎が立ちのぼって、体があった場所を閉じる
	show_book(puff, at_pos + Vector2(4, -6), 0.92, age, {"speed": 1.6, "start": 0.05, "kick": 0.08, "heat": 0.46 - 0.3 * RBMHeroFx.ramp(age, 0.02, 0.2), "erode": RBMHeroFx.ramp(age, 0.10, 0.48), "light": 0.95})
	show_book(puff_f, at_pos + Vector2(-6, 6), 0.62, age, {"speed": 1.8, "start": 0.04, "heat": 0.42 - 0.3 * RBMHeroFx.ramp(age, 0.02, 0.18), "erode": RBMHeroFx.ramp(age, 0.06, 0.36), "light": 0.95})

func _step(t: float) -> void:
	b_back.reset(); b_add.reset(); b_front.reset(); pf.reset(); rk_back.reset(); rk_front.reset()
	var lights := []
	var hit := target_chest(3)
	var ground: Vector2 = targets[3] + Vector2(0, 2)
	var a1 := t - T.appear
	var a2 := t - T.slam
	# 溜め: 立ち上がった爪に黒金の炎、背に小さな日蝕
	var ch := RBMHeroFx.ramp(t, T.windup, T.vanish)
	view["dim"] = 0.25 * ch * (1.0 - RBMHeroFx.ramp(t, T.vanish, T.vanish + 0.1)) + 0.35 * RBMHeroFx.env(t, T.vanish, T.appear, T.slam + 0.2, T.vanish2)
	view["dim_col"] = Color(0.04, 0.01, 0.02)
	if t < T.vanish:
		show_eclipse(eclipse, at("top", 2, 6, -8), 10.0, 12.0 * ch, {"flow": t, "power": ch, "fade": ch, "dread": 1.0})
		var claw := at("front", 2, 4, -4)
		embers(b_add, Rect2(claw.x - 12, claw.y - 6, 24, 16), t, 30, 3, 50.0, RED, ch * 1.4, 1.3, 4.0)
		inward(b_add, claw, t, 40, 7, 4.0, 70.0, 1.2, RED, ch, 2.6)
		# 爪を包む黒金の炎
		var k0 := int(t / 0.02)
		for k in range(maxi(0, k0 - 15), k0 + 1):
			var u := (t - k * 0.02) / 0.28
			book_puff(pf, claw + Vector2((RBMHeroFx.r(k, 3) - 0.5) * 16.0, 3.0 + (RBMHeroFx.r(k, 4) - 0.5) * 8.0 - u * u * 26.0), (9.0 + 11.0 * ch) * (0.7 + 0.5 * RBMHeroFx.r(k, 5)) * ch, u, k, 0.75, 0.8)
		lights.append([HOME + Vector2(-10, 2), 34.0, 70.0, Color(1.0, 0.4, 0.16), 0.8 * ch])
	else:
		eclipse.visible = false
	view["hero"]["lit"] = 0.45 * ch
	view["hero"]["lit_col"] = RED
	# 一瞬で消える（その場に黒い炎の名残）→ 何も見えない間
	if t >= T.vanish and t < T.appear:
		body["alpha"] = 0.0
	_puff(at("center", 2) if t < T.appear else HOME + _reach() + Vector2(0, -40), t - T.vanish if t < T.vanish2 else t - T.vanish2)
	# 急に現れる: 現れた時にはもう振り抜いている。通った道に残像（現れた後に見える）
	if a1 >= 0.0 and a1 < 0.35:
		var gf := 1.0 - RBMHeroFx.ramp(a1, 0.04, 0.3)
		for k in range(3):
			var u := 0.25 + 0.25 * k
			ghost(2 if k == 2 else 3, _reach().lerp(Vector2.ZERO, u), (0.34 - k * 0.09) * gf, CRIM, 0.5)
		b_add.streak(HOME + _reach() + Vector2(40, -40), HOME + Vector2(0, -50), 3.0 * gf, Color(RED, 0.7 * gf), Color(CRIM, 0.0))
	# 一撃目: 交差する爪（深紅の外・金白の芯）。現れた瞬間に出る
	if a1 >= 0.0 and a1 < 0.6:
		var f := 1.0 - RBMHeroFx.ramp(a1, 0.25, 0.55)
		var one := []
		for i in range(3):
			one.append([hit + Vector2(40 + i * 17, -48 + i * 7), 68.0 + i * 2.0, 18.0 - i * 2.0, PI * 0.54, PI * 0.54 + 1.6])
		var two := []
		for i in range(2):
			two.append([hit + Vector2(-44 - i * 17, -46 + i * 7), 66.0, 16.0 - i * 2.0, PI * 0.46, PI * 0.46 - 1.6])
		show_slash(claw_a, one, a1, {"life": 0.50, "hold": 0.14, "from": 1.0})
		show_slash(claw_b, two, a1, {"life": 0.46, "hold": 0.12, "from": 1.0})
		sparks(b_add, hit, a1 - 0.02, 0.45, 44, 11, 620.0, HOT, RED, PI, PI * 1.3, 180.0, 1.3)
		lights.append([ground, 26.0, 100.0, Color(1.0, 0.5, 0.2), 1.3 * exp(-6.0 * a1)])
		view["shake"] += hit_shake(a1, 13.0, 90.0, 0.3)
		if a1 < 0.08:
			view["hero"]["flash"] = 0.7 * (1.0 - a1 / 0.08)
			view["hero"]["flash_col"] = HOT
	else:
		claw_a.visible = false
		claw_b.visible = false
	show_book(claw_fire, hit + Vector2(-4, 0), 0.72, a1, {"speed": 1.6, "start": 0.06, "kick": 0.08, "heat": 1.0 - 0.6 * RBMHeroFx.ramp(a1, 0.12, 0.35), "erode": RBMHeroFx.ramp(a1, 0.12, 0.46), "light": 0.95})
	# 二撃目: 叩きつけ。地面が割れ、黒金の炎が爆ぜる
	var out := 1.0 - RBMHeroFx.ramp(t, T.end - 0.45, T.end - 0.02)
	show_kit(kit, ground, 1.62, a2, {"life": 0.92, "out": out, "dust": 1.15, "speed": 1.2, "start": 0.11, "light": 0.95, "heat": 0.84, "cool": 0.5})
	show_wave(wave_q, ground, a2, {"reach": 200.0, "speed": 5.0, "life": 0.55, "trail": 46.0, "lead": 3.0})
	if a2 >= 0.0:
		debris(rk_front, null, ground, a2, 14, 33, {"speed": 190.0, "up": 380.0, "size": 12.0, "life": 1.1, "area": Vector2(28, 9), "shadow": b_back, "glow": 0.3})
		debris(rk_back, null, ground + Vector2(0, -6), a2, 12, 53, {"speed": 210.0, "up": 430.0, "size": 10.0, "life": 1.1, "area": Vector2(28, 9), "shadow": b_back, "glow": 0.3})
		sparks(b_add, ground + Vector2(0, -10), a2 - 0.03, 0.7, 60, 17, 760.0, HOT, RED, -PI * 0.5, PI * 1.2, 260.0, 1.4)
		lights.append([ground, 28.0, 150.0, Color(1.0, 0.5, 0.2), 1.5 * exp(-4.0 * a2) + 0.3 * exp(-1.4 * a2) * out])
	view["shake"] += hit_shake(a2, 18.0, 70.0, 0.45)
	ally_hits(t, [[T.appear, 3], [T.slam, 3]], 1.0)
	if a2 >= 0.0:
		view["allies"][3]["force"] = maxf(float(view["allies"][3].get("force", 0.0)), RBMHeroFx.env(a2, 0.0, 0.05, 0.15, 0.55) * 1.2)
	# また消えて、元の位置へ急に現れる
	if t >= T.vanish2 and t < T.back:
		body["alpha"] = 0.0
	if t >= T.back and t < T.back + 0.3:
		var gb := 1.0 - RBMHeroFx.ramp(t, T.back, T.back + 0.25)
		ghost(4, _reach() * 0.5, 0.15 * gb, CRIM, 0.5)
		if t < T.back + 0.08:
			view["hero"]["silhouette"] = 0.6 * (1.0 - (t - T.back) / 0.08)
			view["hero"]["sil_col"] = Color(0.12, 0.02, 0.03)
	show_lights(light, lights, [[ground, 26.0 + 420.0 * (1.0 - exp(-3.4 * a2)), 0.9 * exp(-4.0 * a2)]] if a2 >= 0.0 else [], {"wave_col": Vector3(1.0, 0.45, 0.18)})
	b_back.commit(); b_add.commit(); b_front.commit(); pf.commit(); rk_back.commit(); rk_front.commit()
