extends RBMLionFxBase
## 2026-12-26 エフェクトを作り直した（動き・時刻・音・当たりは前と同じ）:
## 日蝕の獅皇・覚醒後全体「獅皇の踏破」: 獅皇は立ち姿のまま動かない。四人の頭上に金の太陽が現れ、
## 覚醒と同じ黒い月が重なっていく（世界が陰る）→ 皆既の瞬間に縁の一点が光り、闇が落ちる（赤黒い世界・鼓動の揺らぎ・灰）
## → 光冠から破滅の光が四人へ順に落ちる → 日蝕が四人の上へ崩れ落ち、画面全体を覆う黒金と深紅の大爆発 → 余韻。

const T := {"crouch": 3.02, "sun": 0.40, "bite": 0.60, "total": 1.95, "beams": [2.30, 2.55, 2.80, 3.05], "fall": 3.30, "collapse": 3.55, "settle": 4.75, "end": 5.70}
const ORDER := [1, 3, 0, 2]
const GOLD := Color("#ffd27a")
const HOT := Color("#fff1c8")
const RED := Color("#e0402a")

var b_back: RBMHeroFxBatch
var b_add: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var eclipse: ColorRect
var beams: Array = []
var light: ColorRect
var kit: Dictionary
var core: ColorRect
var plume: ColorRect
var pops: Array = []
var feet_b: Array = []
var feet_f: Array = []
var wave_q: ColorRect
var pf: RBMFxSprites
var rk_back: RBMFxSprites
var rk_front: RBMFxSprites
const SHAFT := ["#5e0d10", "#b4261a", "#f0701e", "#ffb846", "#ffe9a8", "#ffffff"]
const WAVE := ["#5e0d10", "#a01a14", "#e8622a", "#ffc05a", "#fff3cc"]
var final_share := 0.4

func duration() -> float:
	return T.end

func impact() -> float:
	return T.collapse

func hits() -> Array:
	var out := []
	for i in range(4):
		out.append([float(T.beams[i]), ORDER[i]])
	return out

func stops() -> Array:
	return [[T.collapse, 0.14]]

## 立ち姿のまま日蝕を起こす → 太陽が落ちてくる直前に一瞬かがむ → 落ちてくる所で前脚を突いて咆哮（1回だけ）→ 立ち姿。
## 後脚で立つポーズは使わない（2026-11-12 ユーザー指定）
func pose_keys() -> Array:
	return [[0.0, 4], [T.crouch, 1], [T.fall, 3], [T.settle, 4]]

func move_keys() -> Array:
	return [[0.0, Vector2.ZERO, "snap"], [T.fall, Vector2.ZERO, "snap"], [T.fall + 0.05, Vector2(-6, 0), "out"], [T.settle, Vector2(-6, 0), "snap"], [T.settle + 0.25, Vector2.ZERO, "out"]]

func _center() -> Vector2:
	var c := Vector2.ZERO
	for i in range(4):
		c += Vector2(targets[i])
	return c * 0.25

func _build() -> void:
	light = light_quad(back, 145.0, {"wall": 0.8})
	wave_q = wave_quad(back, WAVE, {"seed": 6.0, "gaps": .5})
	b_back = pixel_batch(back, false)
	eclipse = pquad(back, Rect2(0, 0, 10, 10), "eclipse", {"pal": RBMHeroFx.pal(ECLIPSE), "seed": 7.7})
	kit = boom_kit("burst_a", RBMFxBook.BLACKSUN, RBMFxBook.BLACKSUN_SMOKE, {"seed": 9.0, "slab": "slab_slam", "rock": RBMFxBook.MEADOW, "halo_col": Vector3(1., .35, .1), "lit": Vector3(1.0, 0.45, 0.16), "halo": 1.0})
	plume = book_quad(back, "column_back", RBMFxBook.BLACKSUN, RBMFxBook.BLACKSUN_SMOKE, {"seed": 3.0, "halo": .7, "halo_col": Vector3(1., .35, .1)})
	core = book_quad(back, "air_b", RBMFxBook.BLACKSUN, RBMFxBook.BLACKSUN_SMOKE, {"seed": 4.0, "halo": .9, "halo_col": Vector3(1., .35, .1)})
	for i in range(4):
		feet_b.append(book_quad(back, "dust_back", RBMFxBook.BLACKSUN, RBMFxBook.MEADOW, {"seed": 3.0 + i, "halo": 0.0}))
		pops.append(book_quad(back, "splash_a" if i % 2 == 0 else "splash_b", RBMFxBook.BLACKSUN, RBMFxBook.BLACKSUN_SMOKE, {"seed": 5.0 + i, "halo": .6, "halo_col": Vector3(1., .35, .1)}))
	for i in range(4):
		beams.append(shaft_quad(back, SHAFT, {"seed": 3.0 + i, "glow_col": Vector3(1., .36, .12)}))
	rk_back = rock_layer(back, RBMFxBook.MEADOW, RBMFxBook.BLACKSUN)
	for i in range(4):
		feet_f.append(book_quad(front, "dust_front", RBMFxBook.BLACKSUN, RBMFxBook.MEADOW, {"seed": 7.0 + i, "halo": 0.0}))
	pf = puff_layer(front, RBMFxBook.BLACKSUN, RBMFxBook.BLACKSUN_SMOKE)
	rk_front = rock_layer(front, RBMFxBook.MEADOW, RBMFxBook.BLACKSUN)
	b_add = pixel_batch(front)
	b_front = batch(front, false)

func _step(t: float) -> void:
	b_back.reset(); b_add.reset(); b_front.reset(); pf.reset(); rk_back.reset(); rk_front.reset()
	var lights := []
	var floor_waves := []
	var party := _center()
	var sky := Vector2(party.x + 6, 66)
	var a := t - T.collapse
	var sun := RBMHeroFx.ramp(t, T.sun, T.sun + 0.4)
	var bite := RBMHeroFx.ramp(t, T.bite, T.total)
	bite = bite * bite * (3.0 - 2.0 * bite)
	var total := RBMHeroFx.ramp(t, T.total - 0.05, T.total + 0.05)
	var dread := RBMHeroFx.ramp(t, T.bite + 0.6, T.total + 0.1)
	var drop := RBMHeroFx.ramp(t, T.fall, T.collapse)
	var r := 46.0 * (1.0 - 0.35 * drop * drop)
	var corona := 18.0 + 16.0 * bite + 34.0 * total + 26.0 * RBMHeroFx.env(t, T.fall, T.fall + 0.1, T.collapse, T.collapse + 0.05)
	var center := sky.lerp(party + Vector2(0, -20), drop * drop)
	if a < 0.06:
		show_eclipse(eclipse, center, r, corona, {"flow": t * 1.1, "power": 0.6 + 0.4 * bite + 0.5 * total, "bite": Vector2(lerpf(2.3, 0.0, bite) * r, -lerpf(0.5, 0.0, bite) * r), "fade": sun,
			"sun_fill": 1.0 - total, "dread": dread, "rim": 1.0})
	else:
		eclipse.visible = false
	# 皆既の瞬間: 縁の一点が強く光る
	var ring_flash := RBMHeroFx.env(t, T.total - 0.12, T.total - 0.02, T.total + 0.05, T.total + 0.4)
	if ring_flash > 0.0:
		var bead := center + Vector2(-0.72, -0.7) * r
		disc(b_add, bead, 4.0 + 10.0 * ring_flash, Color(HOT, 0.9 * ring_flash))
		disc(b_add, bead, 2.0 + 4.0 * ring_flash, Color(1, 1, 1, ring_flash))
	# 世界: 陰り、皆既で赤黒く落ちる。四人は深紅に照らされ、縮み上がる
	view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [T.bite, 0.1], [T.total - 0.1, 0.6], [T.total + 0.1, 0.88], [T.collapse, 0.92], [T.collapse + 0.3, 0.5], [T.end, 0.15]])
	view["dim_col"] = Color(0.05, 0.0, 0.01).lerp(Color(0.04, 0.03, 0.01), 1.0 - dread)
	set_post({"desat": 0.45 * dread * (1.0 - RBMHeroFx.ramp(a, -0.03, 0.01)), "vig": 0.15 + 0.5 * dread * (1.0 - RBMHeroFx.ramp(a, -0.02, 0.2)), "vig_col": Vector3(.12, .0, .01), "vig_r": .24})
	for k in range(3):
		var pt := T.total + 0.1 + k * 0.4
		pass
	embers(b_add, Rect2(40, 10, 400, 40), t, 70, 3, -260.0, Color(0.45, 0.35, 0.33), total * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.2)), 2.0, 12.0)
	if a < 0.0:
		ally_light(0.5 * total, RED, -1.0)
	# 獅皇は立ち姿のまま: 日蝕の後は深紅の縁の光と胸の宝石の光だけ
	view["hero"]["lit"] = 0.55 * dread * (1.0 - RBMHeroFx.ramp(a, 0.3, 1.0))
	view["hero"]["lit_col"] = RED
	view["hero"]["lit_side"] = -1.0
	var gem := at("mark")
	disc(b_add, gem, 3.0 + 3.0 * total, Color(RED, 0.8 * total * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.5))))
	# 破滅の光が四人へ順に落ちる
	for i in range(4):
		var bt := t - float(T.beams[i])
		var tgt: Vector2 = targets[ORDER[i]]
		var bf := RBMHeroFx.ramp(bt, 0.0, 0.03) * (1.0 - RBMHeroFx.ramp(bt, 0.22, 0.5))
		var here: bool = present[ORDER[i]]
		var on := bf if bt >= 0.0 and here else 0.0
		show_shaft(beams[i], tgt + Vector2(0, 3), lerpf(5.0, 15.0, RBMHeroFx.burst(bt, 16.0)) * (1.0 - 0.6 * RBMHeroFx.ramp(bt, 0.12, 0.45)) if bt >= 0.0 else 0.0, t * 3.0 + i, on * 1.15)
		var ba := bt if here else -1.0
		show_book(pops[i], tgt + Vector2(0, 3), 0.56, ba, {"speed": 1.7, "start": 0.05, "kick": 0.06, "heat": 1.1 - 0.7 * RBMHeroFx.ramp(ba, 0.15, 0.45), "erode": RBMHeroFx.ramp(ba, 0.20, 0.60), "light": 0.95, "flip": i % 2 == 1})
		for q in [feet_b[i], feet_f[i]]:
			show_book(q, tgt + Vector2(0, 3), 0.50, ba, {"speed": 1.4, "start": 0.04, "erode": RBMHeroFx.ramp(ba, 0.12, 0.55), "light": 0.95, "lit": Vector3(1.0, 0.5, 0.2), "lit_k": 0.85 * exp(-4.0 * maxf(ba, 0.0))})
		if ba >= 0.0 and ba < 1.2:
			debris(rk_front, null, tgt + Vector2(0, 3), ba, 7, 31 + i * 7, {"speed": 100.0, "up": 260.0, "size": 7.0, "life": 0.7, "area": Vector2(12, 4), "shadow": b_back, "glow": 0.4})
			flecks(b_add, tgt + Vector2(0, -6), ba - 0.02, 0.5, 26, 7 + i, 440.0, HOT, RED, -PI * 0.5, PI * 1.1, 260.0, 1.3)
			lights.append([tgt + Vector2(0, 3), 18.0, 62.0, Color(1.0, 0.5, 0.2), 1.8 * exp(-5.0 * ba)])
			view["shake"] += hit_shake(ba, 6.0, 80.0, 0.25)
	var evs := []
	for i in range(4):
		evs.append([float(T.beams[i]), ORDER[i]])
	ally_hits(t, evs, 1.0)
	# 日蝕が崩れ落ち、画面全体の大爆発
	var ground := party + Vector2(4, 6)
	var out := 1.0 - RBMHeroFx.ramp(t, T.end - 0.9, T.end - 0.3)
	# 落ちてくる日蝕は炎の尾を引く
	if drop > 0.0 and a < 0.0:
		lights.append([ground, 60.0, 170.0, Color(1.0, 0.42, 0.16), 1.1 * drop])
	show_book(core, ground + Vector2(2, -46), 1.85, a, {"speed": 1.2, "start": 0.08, "kick": 0.12, "heat": 0.85 - 0.5 * RBMHeroFx.ramp(a, 0.3, 0.9), "erode": RBMHeroFx.ramp(a, 0.34, 1.1), "light": 0.95})
	show_book(plume, ground + Vector2(6, -2), 1.55, a, {"speed": 1.3, "start": 0.08, "kick": 0.40, "heat": 1.05 - 0.6 * RBMHeroFx.ramp(a, 0.4, 1.1), "erode": RBMHeroFx.ramp(a, 0.45, 1.35), "light": 0.95, "stretch": Vector2(1.4, 0.95)})
	show_kit(kit, ground, 2.45, a, {"life": 1.6, "out": out, "dust": 1.9, "start": 0.12, "light": 0.95, "heat": 0.80})
	show_wave(wave_q, ground, a, {"reach": 680.0, "speed": 3.2, "life": 1.0, "trail": 130.0, "lead": 4.0})
	if a >= 0.0:
		debris(rk_front, null, ground, a, 20, 33, {"speed": 250.0, "up": 500.0, "size": 15.0, "life": 1.8, "area": Vector2(56, 16), "shadow": b_back, "glow": 0.35})
		debris(rk_back, null, ground + Vector2(0, -8), a, 20, 53, {"speed": 270.0, "up": 580.0, "size": 12.0, "life": 1.8, "area": Vector2(56, 16), "shadow": b_back, "glow": 0.35})
		flecks(b_add, ground + Vector2(0, -30), a - 0.04, 1.2, 100, 33, 1200.0, HOT, RED, 0.0, TAU, 160.0, 1.6)
		lights.append([ground, 44.0, 280.0, Color(1.0, 0.46, 0.18), 1.9 * exp(-2.4 * a) + 0.35 * exp(-0.9 * a) * out])
		floor_waves.append([ground, 40.0 + 760.0 * (1.0 - exp(-2.6 * a)), 1.0 * exp(-3.0 * a)])
	view["shake"] += hit_shake(a, 20.0, 70.0, 0.7) + hit_shake(t - T.fall, 6.0, 60.0, 0.3) + hit_shake(t - T.fall, 9.0, 60.0, 0.45)
	if a >= 0.0:
		ally_light(RBMHeroFx.env(a, 0.0, 0.05, 0.4, 0.9), RED, 0.0)
		for i in range(4):
			view["allies"][i]["force"] = maxf(float(view["allies"][i].get("force", 0.0)), RBMHeroFx.env(a, 0.0, 0.05, 0.2, 0.6) * 1.3)
	embers(b_add, Rect2(-20, 100, 680, 250), a, 160, 45, 260.0, RED, RBMHeroFx.env(a, .4, .7, 1.4, 2.1), 1.4, 18.0)
	show_lights(light, lights.slice(-6), floor_waves, {"wave_col": Vector3(1.0, 0.42, 0.16)})
	b_back.commit(); b_add.commit(); b_front.commit(); pf.commit(); rk_back.commit(); rk_front.commit()
