extends RBMLionFxBase
## 2026-12-26 エフェクトを作り直した（動き・時刻・音は前と同じ）:
## 金環の聖獣 → 日蝕の獅皇「王衣の目覚め」: 聖獣の背に金の太陽が昇る → 黒い月がゆっくり重なっていく
## （世界が少しずつ陰り、光が金から深紅へ）→ 皆既の瞬間に縁の一点が強く光り、闇が落ちる（赤黒い世界・鼓動の揺らぎ）
## → 深紅の王衣が噴き出す（一段目）→ 立ち上がって吠え、光冠が大きく燃え広がる（二段目）→ 力が集まる（鼓動3回）
## → 覚醒完了の咆哮: 光冠が爆ぜて黒金の炎が外へ噴き出す → 覚醒後の立ち姿。光冠は途中で縮めない。

const T := {"sun": 0.15, "distress": 1.00, "bite": 0.90, "total": 3.30, "early": 3.55, "late": 4.55, "tame": 5.15, "beats": [5.25, 5.50, 5.72], "done": 5.90, "stance": 6.90, "end": 7.90}
## 目の位置（絵の画素。awaken の2〜4枚目。2026-11-12 拡大して測った）
const EYES := {2: Vector2(142, 108), 3: Vector2(131, 107), 4: Vector2(124, 79)}
const GOLD := Color("#ffd27a")
const HOT := Color("#fff1c8")
const RED := Color("#e0402a")
const BLOOD := Color("#a01818")

var b_back: RBMHeroFxBatch
var b_add: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var eclipse: ColorRect
var light: ColorRect
var surge: ColorRect
var surge2: ColorRect
var crown: ColorRect
var kit: Dictionary
var plume: ColorRect
var waves_q: Array = []
var rk_back: RBMFxSprites
var rk_front: RBMFxSprites
const WAVE := ["#5e0d10", "#a01a14", "#e8622a", "#ffc05a", "#fff3cc"]

func duration() -> float:
	return T.end

func impact() -> float:
	return T.done

func stops() -> Array:
	return [[T.done, 0.14]]

func pose_keys() -> Array:
	return [[0.0, 1], [T.distress, 2], [T.early, 3], [T.late, 4], [T.done, 5], [T.stance, 0]]

func _build() -> void:
	light = light_quad(back, 145.0, {"wall": 0.8})
	for i in range(3):
		waves_q.append(wave_quad(back, WAVE, {"seed": 2.0 + i * 3.1, "gaps": .5}))
	b_back = pixel_batch(back, false)
	eclipse = pquad(back, Rect2(0, 0, 10, 10), "eclipse", {"pal": RBMHeroFx.pal(ECLIPSE), "seed": 3.1})
	crown = book_quad(back, "air_a", RBMFxBook.BLACKSUN, RBMFxBook.BLACKSUN_SMOKE, {"seed": 8.0, "halo": .9, "halo_col": Vector3(1., .35, .1)})
	surge = book_quad(back, "column_back", RBMFxBook.BLACKSUN, RBMFxBook.BLACKSUN_SMOKE, {"seed": 4.0, "halo": .7, "halo_col": Vector3(1., .25, .1)})
	surge2 = book_quad(back, "splash_a_back", RBMFxBook.BLACKSUN, RBMFxBook.BLACKSUN_SMOKE, {"seed": 5.0, "halo": .5, "halo_col": Vector3(1., .25, .1)})
	kit = boom_kit("burst_b", RBMFxBook.BLACKSUN, RBMFxBook.BLACKSUN_SMOKE, {"seed": 6.0, "slab": "slab_up", "rock": RBMFxBook.MEADOW, "flip": true, "halo_col": Vector3(1., .35, .1), "lit": Vector3(1.0, 0.45, 0.16), "halo": 1.0})
	plume = book_quad(back, "column_back", RBMFxBook.BLACKSUN, RBMFxBook.BLACKSUN_SMOKE, {"seed": 9.0, "halo": .7, "halo_col": Vector3(1., .35, .1)})
	rk_back = rock_layer(back, RBMFxBook.MEADOW, RBMFxBook.BLACKSUN)
	rk_front = rock_layer(front, RBMFxBook.MEADOW, RBMFxBook.BLACKSUN)
	b_add = pixel_batch(front)
	b_front = batch(front, false)

func _step(t: float) -> void:
	b_back.reset(); b_add.reset(); b_front.reset(); rk_back.reset(); rk_front.reset()
	var lights := []
	var floor_waves := []
	var c := HOME + Vector2(16, -86)
	var r := 44.0
	var a2 := t - T.done
	var sun := RBMHeroFx.ramp(t, T.sun, T.sun + 0.6)
	var bite := RBMHeroFx.ramp(t, T.bite, T.total)
	bite = bite * bite * (3.0 - 2.0 * bite)
	var total := RBMHeroFx.ramp(t, T.total - 0.05, T.total + 0.05)
	# 光冠: 皆既で一段、二段目でさらに、覚醒完了で爆ぜる（途中で縮めない）
	var corona := 16.0 + 14.0 * bite + 26.0 * total + 22.0 * RBMHeroFx.ramp(t, T.late, T.done) + 70.0 * RBMHeroFx.burst(maxf(a2, 0.0), 6.0) * RBMHeroFx.ramp(a2, -0.01, 0.0)
	var dread := RBMHeroFx.ramp(t, T.bite + 0.8, T.total + 0.1)
	# 爆ぜた光冠は広がりながら薄れて消える（縮めない）。日蝕そのものは立ち姿の間に消える
	var fade := sun * (1.0 - RBMHeroFx.ramp(a2, 0.02, 0.40))
	show_eclipse(eclipse, c, r, corona, {"flow": t * 0.9, "power": 0.6 + 0.4 * bite + 0.5 * total + 0.4 * RBMHeroFx.ramp(t, T.late, T.done), "bite": Vector2(lerpf(2.3, 0.0, bite) * r, -lerpf(0.5, 0.0, bite) * r), "fade": fade,
		"sun_fill": 1.0 - total, "dread": dread, "rim": 1.0})
	# 皆既の瞬間: 縁の一点が強く光る（ダイヤモンドリング）
	var ring_flash := RBMHeroFx.env(t, T.total - 0.12, T.total - 0.02, T.total + 0.05, T.total + 0.4)
	if ring_flash > 0.0:
		var bead := c + Vector2(-0.72, -0.7) * r
		disc(b_add, bead, 4.0 + 10.0 * ring_flash, Color(HOT, 0.9 * ring_flash))
		disc(b_add, bead, 2.0 + 4.0 * ring_flash, Color(1, 1, 1, ring_flash))
		ring_line(b_add, c, r + 1.0, 2.0, Color(HOT, 0.7 * ring_flash))
	# 世界: 少しずつ陰り、皆既で赤黒く落ちる
	view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [T.bite, 0.05], [T.total - 0.1, 0.55], [T.total + 0.1, 0.86], [T.done, 0.9], [T.done + 0.3, 0.6], [T.stance, 0.45], [T.end, 0.15]])
	view["dim_col"] = Color(0.05, 0.0, 0.01).lerp(Color(0.04, 0.03, 0.01), 1.0 - dread)
	set_post({"desat": 0.5 * dread * (1.0 - RBMHeroFx.ramp(a2, -0.03, 0.01)), "vig": 0.15 + 0.5 * dread * (1.0 - RBMHeroFx.ramp(a2, -0.02, 0.25)), "vig_col": Vector3(.12, .0, .01), "vig_r": .24})
	# 聖獣への光: 最初は金の後光、皆既の後は深紅の縁の光（逆光）
	view["hero"]["lit"] = 0.45 * sun * (1.0 - dread) + 0.6 * dread * (1.0 - RBMHeroFx.ramp(a2, 0.3, 1.0))
	view["hero"]["lit_col"] = GOLD.lerp(RED, dread)
	view["hero"]["lit_side"] = 1.0
	# 陰っていく間: 体が小さく震え、金の粒が落ちて消える
	if t >= T.distress and t < T.early:
		view["shake"] += Vector2(sin(t * 41.0), 0.0) * 0.6 * bite
		embers(b_add, Rect2(HOME.x - 70, HOME.y - 110, 140, 40), t, 40, 7, -120.0, GOLD, (1.0 - dread) * bite, 2.0, 6.0)
	# 皆既の後: 鼓動のたびに日蝕から屈折の波、灰が降る
	for k in range(6):
		var pt := T.total + 0.1 + k * 0.42
		if pt < T.done:
			pass
	embers(b_add, Rect2(0, 20, 480, 40), t, 70, 11, -280.0, Color(0.45, 0.35, 0.33), total * (1.0 - RBMHeroFx.ramp(a2, 0.5, 1.5)), 2.0, 14.0)
	# 一段目: 深紅の王衣が噴き出す
	var a1 := t - T.early
	var f1 := 1.0 - RBMHeroFx.ramp(a1, 0.35, 0.7)
	# 足元から黒い炎が噴き上がり、深紅の布のように広がって影の体を包む
	show_book(surge, HOME + Vector2(8, 4), 1.12, a1, {"speed": 1.5, "start": 0.06, "kick": 0.30, "heat": 0.82 - 0.3 * RBMHeroFx.ramp(a1, 0.2, 0.6), "erode": RBMHeroFx.ramp(a1, 0.30, 1.05), "light": 0.95, "stretch": Vector2(1.35, 0.9)})
	show_book(surge2, HOME + Vector2(6, 6), 1.25, a1, {"speed": 1.15, "start": 0.05, "heat": 0.80 - 0.3 * RBMHeroFx.ramp(a1, 0.25, 0.7), "erode": RBMHeroFx.ramp(a1, 0.35, 0.95), "light": 0.95})
	show_wave(waves_q[0], HOME + Vector2(0, 2), a1, {"reach": 260.0, "speed": 4.0, "life": 0.7, "trail": 60.0, "lead": 3.0})
	var al := t - float(T.late)
	for k in [[a1, 0.7], [al, 0.9]]:
		if float(k[0]) >= 0.0:
			floor_waves.append([HOME + Vector2(0, 2), 20.0 + 360.0 * (1.0 - exp(-3.6 * float(k[0]))), float(k[1]) * exp(-4.0 * float(k[0]))])
			lights.append([HOME + Vector2(0, 2), 20.0, 110.0, Color(1.0, 0.36, 0.14), 1.5 * float(k[1]) * exp(-3.0 * float(k[0]))])
	view["shake"] += hit_shake(a1, 9.0, 70.0, 0.3) + hit_shake(t - T.late, 12.0, 70.0, 0.35)
	show_wave(waves_q[1], HOME + Vector2(0, 2), al, {"reach": 340.0, "speed": 4.0, "life": 0.8, "trail": 80.0, "lead": 3.4})
	# 二段目: 光冠の下で、足元の土が浮き上がる
	if al >= 0.0 and a2 < 0.0:
		debris(rk_front, null, HOME + Vector2(0, 2), al, 14, 61, {"speed": 90.0, "up": 210.0, "size": 9.0, "life": 1.0, "area": Vector2(50, 14), "shadow": b_back})
		debris(rk_back, null, HOME + Vector2(0, -6), al, 12, 81, {"speed": 110.0, "up": 250.0, "size": 8.0, "life": 1.0, "area": Vector2(50, 14), "shadow": b_back})
	# 影になっている間は体の周りの火の粉を出さない（目だけが光って見えるように）
	var mantle := RBMHeroFx.ramp(t, T.early, T.late) * (1.0 - RBMHeroFx.ramp(a2, 0.5, 1.2)) * (1.0 if a2 >= 0.0 else 0.15)
	embers(b_add, Rect2(HOME.x - 70, HOME.y - 60, 140, 60), t, 60, 13, 140.0, RED, mantle, 2.0, 8.0)
	embers(b_add, Rect2(HOME.x - 60, HOME.y - 50, 120, 50), t + 0.4, 40, 15, 120.0, GOLD, mantle * 0.7, 2.0, 8.0)
	# 溜め: 周りの光が体へ集まる（鼓動3回）
	var tm := RBMHeroFx.ramp(t, T.tame, T.done)
	if t >= T.tame and a2 < 0.0:
		inward(b_add, at("center"), t, 130, 21, 10.0, 280.0, 2.2, RED, tm, 2.4)
		inward(b_add, at("center"), t + 0.3, 70, 23, 8.0, 220.0, 1.8, GOLD, tm, 2.0)
		view["shake"] += Vector2(sin(t * 33.0), cos(t * 27.0) * 0.6) * tm * 1.5
	for at_t in T.beats:
		view["shake"] += hit_shake(t - float(at_t), 6.0, 60.0, 0.18)
		pass
	# 覚醒完了: 光冠が爆ぜ、黒金の炎が外へ噴き出す
	var ground := HOME + Vector2(2, 4)
	var out := 1.0 - RBMHeroFx.ramp(t, T.end - 0.9, T.end - 0.3)
	show_book(crown, c, 2.05, a2, {"speed": 1.35, "start": 0.10, "kick": 0.16, "heat": 0.82 - 0.55 * RBMHeroFx.ramp(a2, 0.3, 0.8), "erode": RBMHeroFx.ramp(a2, 0.28, 1.0), "light": 0.95})
	show_book(plume, ground + Vector2(0, -2), 1.35, a2, {"speed": 1.35, "start": 0.08, "kick": 0.42, "heat": 1.05 - 0.6 * RBMHeroFx.ramp(a2, 0.4, 1.0), "erode": RBMHeroFx.ramp(a2, 0.42, 1.25), "light": 0.95, "stretch": Vector2(1.3, 1.0)})
	show_kit(kit, ground, 2.15, a2, {"life": 1.45, "out": out, "dust": 1.62, "start": 0.12, "light": 0.95, "heat": 0.80})
	show_wave(waves_q[2], ground, a2, {"reach": 640.0, "speed": 3.4, "life": 0.95, "trail": 120.0, "lead": 4.0})
	if a2 >= 0.0:
		pass
		debris(rk_front, null, ground, a2, 18, 33, {"speed": 230.0, "up": 470.0, "size": 14.0, "life": 1.7, "area": Vector2(48, 14), "shadow": b_back, "glow": 0.3})
		debris(rk_back, null, ground + Vector2(0, -8), a2, 18, 53, {"speed": 250.0, "up": 540.0, "size": 12.0, "life": 1.7, "area": Vector2(48, 14), "shadow": b_back, "glow": 0.3})
		flecks(b_add, HOME + Vector2(0, -50), a2 - 0.03, 1.1, 90, 31, 1050.0, HOT, RED, 0.0, TAU, 160.0, 1.5)
		lights.append([ground, 40.0, 250.0, Color(1.0, 0.46, 0.18), 1.7 * exp(-2.4 * a2) + 0.35 * exp(-0.9 * a2) * out])
		floor_waves.append([ground, 40.0 + 700.0 * (1.0 - exp(-2.6 * a2)), 1.0 * exp(-3.0 * a2)])
	view["shake"] += hit_shake(a2, 18.0, 65.0, 0.7)
	if a2 >= 0.0 and a2 < 0.12:
		view["hero"]["flash"] = 1.0 - a2 / 0.12
		view["hero"]["flash_col"] = HOT
	ally_light(0.6 * RBMHeroFx.env(a2, 0.0, 0.05, 0.4, 1.0), RED, -1.0)
	if a2 >= 0.0:
		view["hero"]["lit"] = 0.5 * (1.0 - RBMHeroFx.ramp(a2, 0.2, 1.0))
		view["hero"]["lit_col"] = RED
	embers(b_add, Rect2(-20, 120, 680, 230), a2, 160, 41, 240.0, RED, RBMHeroFx.env(a2, .3, .6, 1.4, 1.9), 1.4, 16.0)
	# 竜と同じく、皆既から覚醒完了まで姿は影になって見えず、目だけが光る（2026-11-12 ユーザー指定）
	var sil := RBMHeroFx.ramp(t, T.total - 0.08, T.total + 0.12) * (1.0 - RBMHeroFx.ramp(a2, -0.001, 0.0))
	if sil > 0.0:
		view["hero"]["silhouette"] = sil
		view["hero"]["sil_col"] = Color(0.03, 0.005, 0.01)
		var pose := int(body.get("pose", 1))
		if EYES.has(pose):
			var eye := px(EYES[pose])
			var beat := 0.0
			for at_t in T.beats:
				beat = maxf(beat, RBMHeroFx.env(t, float(at_t), float(at_t) + 0.04, float(at_t) + 0.1, float(at_t) + 0.35))
			var open := RBMHeroFx.ramp(t, T.total + 0.15, T.total + 0.45)
			# 暗がりに灯る赤い目（機械武者の覚醒の目と同じ光り方。2026-11-12 ユーザー指定）。鼓動で少し強くなる
			eye_glow(b_front, eye, sil * open * (1.0 + 0.3 * beat))
	# 覚醒完了と同時に太陽のオーラが燃え上がり、そのまま常時のオーラへ
	view["hero"]["sun_aura"] = RBMHeroFx.ramp(a2, 0.0, 0.08) * (1.0 + 0.8 * (1.0 - RBMHeroFx.ramp(a2, 0.1, 0.9)))
	show_lights(light, lights, floor_waves.slice(-3), {"wave_col": Vector3(1.0, 0.42, 0.16)})
	b_back.commit(); b_add.commit(); b_front.commit(); rk_back.commit(); rk_front.commit()
