extends RBMLionFxBase
## 2026-12-26 エフェクトを作り直した（動き・時刻・音・当たりは前と同じ）:
## 金環の聖獣・覚醒前全体「王獣の咆哮」: 構え → 頭を下げて溜める（頭上に燃える金の輪が現れて回る）→ 胸を起こして咆哮
## → 咆哮の圧が草と土を巻き上げながら三重に広がって四人に当たる → 四人の足元から金の日の光が噴き上がる大爆発 → 余韻（光の粒が降る）。

const T := {"charge": 0.28, "roar": 1.30, "pulses": [1.34, 1.56, 1.78], "burst": 2.14, "settle": 2.70, "end": 3.70}
const GOLD := Color("#ffd27a")
const HOT := Color("#fff1c8")
const RING := ["#8a4a0c", "#d88a16", "#ffb52e", "#ffd66a", "#fff0b8", "#ffffff"]
const PRESSURE := ["#8a7a4a", "#c8a85c", "#f0cf7e", "#fff0bc", "#ffffff"]

var light: ColorRect
var halo_b: ColorRect
var halo_f: ColorRect
var air: Array = []
var ground_w: Array = []
var gust: Array = []
var kit: Dictionary
var plume: ColorRect
var rk_back: RBMFxSprites
var rk_front: RBMFxSprites
var pf: RBMFxSprites
var pf_b: RBMFxSprites
var b_back: RBMHeroFxBatch
var b_add: RBMHeroFxBatch
var final_share := 0.45

func duration() -> float:
	return T.end

func impact() -> float:
	return T.burst

func hits() -> Array:
	var out := []
	for i in range(4):
		out.append([float(T.pulses[1]) + i * 0.03, i])
	return out

func stops() -> Array:
	return [[T.burst, 0.1]]

func pose_keys() -> Array:
	return [[0.0, 1], [T.charge, 2], [T.roar, 3], [T.settle, 4]]

func move_keys() -> Array:
	return [[0.0, Vector2.ZERO, "snap"], [T.charge, Vector2(4, 0), "snap"], [T.roar, Vector2(4, 0), "snap"], [T.roar + 0.06, Vector2(-6, 0), "out"], [T.settle, Vector2(-6, 0), "snap"], [T.settle + 0.2, Vector2.ZERO, "out"]]

func _build() -> void:
	light = light_quad(back, 145.0, {"wall": 0.35})
	for i in range(3):
		ground_w.append(wave_quad(back, PRESSURE, {"seed": 4.0 + i * 1.7, "gaps": .9}))
	b_back = pixel_batch(back, false)
	halo_b = halo_quad(back, RING, {"seed": 2.0, "glow": .8})
	kit = boom_kit("burst_b", RBMFxBook.SOLAR, RBMFxBook.SOLAR_HAZE, {"seed": 4.0, "slab": "slab_slam", "rock": RBMFxBook.MEADOW, "dust_pal": RBMFxBook.SOLAR_HAZE, "halo_col": Vector3(1., .75, .3), "lit": Vector3(1.0, 0.82, 0.42), "halo": 1.0})
	plume = book_quad(back, "column_back", RBMFxBook.SOLAR, RBMFxBook.SOLAR_HAZE, {"seed": 6.0, "halo": .7, "halo_col": Vector3(1., .75, .3)})
	rk_back = rock_layer(back, RBMFxBook.MEADOW, RBMFxBook.SOLAR)
	pf_b = puff_layer(back, RBMFxBook.SOLAR, RBMFxBook.MEADOW)
	sp(pf_b, {"soft": 0.6})
	for i in range(3):
		gust.append(book_quad(front, "dust_front", RBMFxBook.SOLAR, RBMFxBook.MEADOW, {"halo": 0.0, "seed": 11.0 + i}))
	for i in range(3):
		air.append(wave_quad(front, PRESSURE, {"seed": 1.0 + i * 2.7, "gaps": .8}))
	halo_f = halo_quad(front, RING, {"seed": 2.0, "glow": .8})
	pf = puff_layer(front, RBMFxBook.SOLAR, RBMFxBook.MEADOW)
	sp(pf, {"soft": 0.6})
	rk_front = rock_layer(front, RBMFxBook.MEADOW, RBMFxBook.SOLAR)
	b_add = pixel_batch(front)

func _step(t: float) -> void:
	for b in [b_back, b_add, rk_back, rk_front, pf, pf_b]:
		b.reset()
	var mouth := at("top", 3, -23, 23) if t >= T.roar else at("top", 2, -14, 26)
	var party := (Vector2(targets[0]) + Vector2(targets[1]) + Vector2(targets[2]) + Vector2(targets[3])) * 0.25 + Vector2(4, 6)
	var lights := []
	var waves := []
	var a := t - T.burst
	# 溜め: 頭上に燃える金の輪が現れて回る。光が胸の宝石へ集まる
	var ch := RBMHeroFx.ramp(t, T.charge, T.roar)
	var halo_on := RBMHeroFx.ramp(t, T.charge, T.charge + 0.5) * (1.0 - RBMHeroFx.ramp(t, T.burst, T.burst + 0.4))
	view["dim"] = 0.34 * ch * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.08)) + 0.22 * RBMHeroFx.env(a, 0.0, 0.05, 0.4, 1.0)
	view["dim_col"] = Color(0.07, 0.05, 0.02)
	var hc := at("top", -1, -2, -9)
	var ho := {"power": halo_on * (0.75 + 0.35 * ch), "flare": 5.0 + 8.0 * ch + 8.0 * RBMHeroFx.env(t, T.roar, T.roar + 0.05, T.roar + 0.3, T.burst), "thick": 2.4 + ch, "spin": 2.0 + 1.5 * ch, "front": -1.0}
	show_halo(halo_b, hc, 20.0 + 10.0 * ch, t, ho)
	var hf := ho.duplicate()
	hf["front"] = 1.0
	show_halo(halo_f, hc, 20.0 + 10.0 * ch, t, hf)
	if halo_on > 0.0:
		inward(b_add, at("mark", 2), t, 80, 5, 6.0, 130.0, 1.3, GOLD, ch * (1.0 - RBMHeroFx.ramp(t, T.roar, T.roar + 0.05)), 2.2)
		embers(b_add, Rect2(HOME.x - 80, HOME.y - 24, 160, 34), t, 44, 7, 80.0, GOLD, halo_on * ch, 1.3, 8.0)
		lights.append([HOME + Vector2(-6, 4), 30.0, 78.0, GOLD, 0.95 * ch * halo_on])
	view["hero"]["lit"] = 0.6 * ch * (1.0 - RBMHeroFx.ramp(t, T.roar, T.roar + 0.3))
	view["hero"]["lit_col"] = HOT
	# 咆哮: 口から圧が三重に走り、床の草と土を巻き上げながら四人へ届く
	for i in range(3):
		var pt := t - float(T.pulses[i])
		show_wave(air[i], mouth, pt, {"reach": 420.0 - 30.0 * i, "speed": 3.4, "life": 0.62, "squash": 0.62, "lead": 3.2, "trail": 54.0 - 6.0 * i, "power": 0.85, "dir": PI * 0.96, "arc": 2.5})
		show_wave(ground_w[i], HOME + Vector2(-10, 0), pt, {"reach": 430.0, "speed": 3.0, "life": 0.75, "lead": 2.6, "trail": 90.0, "power": 0.8})
		show_book(gust[i], HOME + Vector2(-12, 6), 1.0 + 0.35 * i, pt, {"speed": 1.7, "start": 0.04, "erode": RBMHeroFx.ramp(pt, 0.06, 0.46), "light": 1.0, "lit": Vector3(1.0, 0.85, 0.5), "lit_k": 0.4 * exp(-4.0 * maxf(pt, 0.0))})
		pass
		if pt >= 0.0:
			waves.append([HOME + Vector2(-10, 0), 20.0 + 430.0 * (1.0 - exp(-3.0 * pt)), 0.8 * exp(-2.6 * pt)])
			# 圧の先頭で、床の土がちぎれて転がる
			for k in range(9):
				var born := 0.05 + 0.044 * k
				var g := (pt - born) / 0.42
				var x := -20.0 - 400.0 * (1.0 - exp(-3.0 * born))
				var gy := (RBMHeroFx.r(k + i * 20, 5) - 0.5) * 84.0
				book_puff(pf if gy > 14.0 else pf_b, HOME + Vector2(x - 50.0 * g, gy - 10.0 * g), 16.0 + 34.0 * g, 0.66 + 0.34 * g, k + i * 5, 0.0, 1.0, 1.0 - RBMHeroFx.ramp(a, -0.04, 0.10))
		view["shake"] += hit_shake(pt, 6.0 + 3.0 * i, 80.0, 0.3)
	ally_hits(t, [[T.pulses[1], 0], [T.pulses[1] + 0.03, 1], [T.pulses[1] + 0.06, 2], [T.pulses[1] + 0.09, 3]], 0.7)
	# 最後: 四人の足元から日の光が噴き上がる
	var out := 1.0 - RBMHeroFx.ramp(t, T.end - 0.95, T.end - 0.35)
	show_book(plume, party + Vector2(0, -4), 1.30, a, {"speed": 1.5, "start": 0.10, "kick": 0.42, "heat": 1.0 - 0.65 * RBMHeroFx.ramp(a, 0.35, 0.85), "erode": RBMHeroFx.ramp(a, 0.26, 0.95), "light": 1.0, "stretch": Vector2(1.25, 1.0)})
	show_kit(kit, party, 2.02, a, {"life": 1.10, "out": out, "cool": 0.70, "light": 1.0, "dust": 1.62, "heat": 0.98})
	if a >= 0.0:
		debris(rk_front, null, party, a, 14, 33, {"speed": 215.0, "up": 420.0, "size": 12.0, "life": 1.3, "shadow": b_back, "area": Vector2(40, 12)})
		debris(rk_back, null, party + Vector2(0, -8), a, 14, 53, {"speed": 230.0, "up": 480.0, "size": 10.0, "life": 1.3, "shadow": b_back, "area": Vector2(40, 12)})
		flecks(b_add, party + Vector2(0, -26), a - 0.04, 0.9, 70, 41, 860.0, HOT, GOLD, -PI * 0.5, PI * 1.6, 160.0, 1.4)
		lights.append([party, 36.0, 230.0, Color(1.0, 0.82, 0.45), 0.95 * exp(-3.0 * a) + 0.25 * exp(-1.0 * a) * out])
		waves.append([party, 40.0 + 640.0 * (1.0 - exp(-2.8 * a)), 0.9 * exp(-3.4 * a)])
		view["shake"] += hit_shake(a, 16.0, 70.0, 0.5)
		ally_light(RBMHeroFx.env(a, 0.0, 0.05, 0.4, 0.9), GOLD, 0.0)
		for i in range(4):
			view["allies"][i]["force"] = maxf(float(view["allies"][i].get("force", 0.0)), RBMHeroFx.env(a, 0.0, 0.05, 0.12, 0.5))
	# 余韻: 金の粒が降る
	var fall_on := RBMHeroFx.env(t, T.burst + 0.3, T.burst + 0.6, T.end - 0.5, T.end)
	embers(b_add, Rect2(20, 10, 460, 220), t, 90, 51, -60.0, GOLD, fall_on, 1.3, 12.0)
	set_post({"vig": 0.3 * ch * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.3)), "vig_col": Vector3(.05, .03, 0.0), "vig_r": .3})
	show_lights(light, lights, waves.slice(-3), {"wave_col": Vector3(1.0, 0.8, 0.4)})
	for b in [b_back, b_add, rk_back, rk_front, pf, pf_b]:
		b.commit()
