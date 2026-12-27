extends "res://src/bossmaker/visuals/encounter/rbm_defeat_stage_base.gd"
## 竜が倒れる「竜が燃え尽きる」（2026-12-26 作り直し。2026-12-27 ユーザーの希望で、口からの炎と、後に残る鱗をやめた）:
## 天を仰いで叫ぶ → 巨体が崩れ落ちて石の床が砕ける → 体の中の炎が鱗の間からあふれ、尾の方から燃え尽きていく（高い炎と火の粉）
## → 火柱が一度大きくふくらんで消え、割れた床に残り火と細い煙が残る。

const SOUNDS := ["enc:dragon_cry", "enc:dragon_fall", "enc:dragon_burn", "enc:dragon_detonation"]
const STONEC := ["#141a26", "#1f2937", "#2d3b4c", "#3f5265", "#576d80", "#7690a0", "#a0b8c2"]
const DUSTC := ["#26303c", "#36434f", "#485765", "#5f6f7c", "#7a8a95", "#98a7af", "#bcc8cc"]
const ROAR := 0.18
const FALL := 0.66
const BURN := 1.20
const POP := 2.02

func duration() -> float:
	return 3.0

func prepare() -> void:
	blow = {"hot": Color("#fffbe0"), "cool": Color("#9ae04a"), "light": Color(1.0, 0.86, 0.55), "chips": ["#142408", "#23420e", "#366618", "#4f8c22", "#72b430", "#a0d850", "#d8f498"], "count": 12, "size": 5.0, "dust": DUSTC, "spark": 24}

func _stand() -> Vector2:
	return home() + Vector2(18, 0)

func build(f: RBMHeroFxBase) -> void:
	var foot := _stand()
	var r := Sprites.pose_rect(asset, 10, foot)
	make_cracks(10, foot, r.position + r.size * Vector2(0.55, 0.62), 8, 74.0, 33)
	f.parts["slab"] = f.slab_quad(f.back, "slab_slam", RBMFxBook.FIRE, STONEC)
	f.parts["db"] = f.book_quad(f.back, "dust_back", RBMFxBook.FIRE, DUSTC, {"halo": 0.0, "seed": 5.0})
	f.parts["blaze_b"] = f.book_quad(f.back, "blaze_back", RBMFxBook.FIRE, RBMFxBook.SOOT, {"halo": 0.0, "seed": 2.0})
	f.parts["blaze_b2"] = f.book_quad(f.back, "blaze_back", RBMFxBook.FIRE, RBMFxBook.SOOT, {"halo": 0.0, "seed": 3.0})
	f.parts["burst"] = f.book_quad(f.back, "burst_a", RBMFxBook.FIRE, RBMFxBook.SOOT, {"seed": 4.0, "halo": 0.6, "halo_col": Vector3(1.0, 0.5, 0.15)})
	f.parts["rocks"] = f.live(f.rock_layer(f.front, STONEC, RBMFxBook.FIRE))
	f.parts["blaze_f"] = f.book_quad(f.front, "blaze_front", RBMFxBook.FIRE, RBMFxBook.SOOT, {"halo": 0.0, "seed": 7.0})
	f.parts["smoke"] = f.live(f.puff_layer(f.front, RBMFxBook.FIRE, RBMFxBook.SOOT))
	f.parts["df"] = f.book_quad(f.front, "dust_front", RBMFxBook.FIRE, DUSTC, {"halo": 0.0, "seed": 8.0})
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func act(t: float, _dt: float) -> void:
	p.at(0.0, "cry", func(): p.sfx.play("enc:dragon_cry", 0.0))
	p.at(FALL, "fall", func():
		p.sfx.play("enc:dragon_fall", 1.0)
		p.camera.shake(6, 0.55))
	p.at(BURN - 0.05, "burn", func(): p.sfx.play("enc:dragon_burn", 0.0))
	p.at(POP, "pop", func():
		p.sfx.play("enc:dragon_detonation", -4.0)
		p.camera.shake(4, 0.4))
	var h := _stand()
	if t < ROAR:
		bs.pose = 11
		bs.foot = h
	elif t < FALL - 0.10:
		bs.pose = 4
		bs.foot = h + Vector2(2.0 if int(t / 0.045) % 2 == 0 else 0.0, 0)
	else:
		bs.pose = 10
		var drop := clampf((FALL - t) / 0.10, 0.0, 1.0)
		var a := t - FALL
		bs.foot = h + Vector2(0, -roundf(9.0 * drop) * 2.0 + (roundf(2.0 * sin(PI * minf(maxf(a, 0.0) / 0.16, 1.0))) * 2.0))
	fit_cracks()
	var r := body_rect()
	body["crack"] = smoothstep(FALL + 0.10, BURN + 0.15, t) if int(bs.pose) == 10 else 0.0
	body["crack_glow"] = 0.85 + 0.15 * sin(t * 23.0)
	body["crack_hot"] = Vector3(1.0, 0.95, 0.70)
	body["crack_warm"] = Vector3(1.0, 0.52, 0.16)
	body["crack_dark"] = Vector3(0.10, 0.04, 0.03)
	body["heat"] = 0.60 * smoothstep(FALL + 0.2, BURN + 0.4, t)
	body["heat_col"] = Vector3(1.5, 0.62, 0.22)
	body["heat_y"] = Vector2(r.position.y - 10.0, r.end.y)
	body["pal"] = hexes(["#fff0b0", "#ffb23e", "#e0601a", "#6e2817", "#1c0f10"])
	body["burn"] = smoothstep(BURN, POP + 0.05, t)
	body["burn_from"] = Vector2(r.end.x, r.get_center().y)
	body["burn_axis"] = Vector2(-1, 0)
	body["burn_reach"] = r.size.x
	body["burn_dir"] = 0.66
	gone = t > POP + 0.06

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(_stand())
	var orange := Color(1.0, 0.56, 0.22)
	var pf: RBMFxSprites = f.parts["smoke"]
	var rk: RBMFxSprites = f.parts["rocks"]
	var b: RBMHeroFxBatch = f.parts["add"]
	var fire := RBMHeroFx.env(t, BURN - 0.05, BURN + 0.30, POP + 0.05, POP + 0.70)
	var flick := 0.88 + 0.12 * sin(t * 29.0) * sin(t * 7.0)
	f.view["dim"] = 0.36 * RBMHeroFx.env(t, FALL, BURN + 0.2, POP + 0.15, POP + 0.80)
	f.view["dim_col"] = Color(0.05, 0.02, 0.05)
	# 崩れ落ちる
	var a := t - FALL
	var stay := 1.0 - smoothstep(duration() - 0.35, duration() + 0.45, t)
	f.show_slab(f.parts["slab"], g + Vector2(-2, 2), a, {"speed": 1.1, "start": 0.03, "unit": 1.0, "heat": 0.80 * smoothstep(BURN - 0.2, POP, t) * (1.0 - 0.62 * smoothstep(POP + 0.25, duration(), t)), "fade": stay, "lit": Color(0.42, 0.20, 0.07) * fire})
	var od := {"speed": 0.9, "start": 0.04, "erode": smoothstep(0.45, 1.15, a), "light": 0.95}
	f.show_book(f.parts["db"], g, 1.12, a, od)
	f.show_book(f.parts["df"], g + Vector2(0, 4), 1.12, a, od)
	f.debris(rk, null, g + Vector2(0, 2), a, 24, 41, {"speed": 170.0, "up": 260.0, "size": 10.0, "life": 1.7, "hot": 0.0, "area": Vector2(56, 10)})
	f.view["shake"] += f.hit_shake(a, 15.0, 70.0, 0.5)
	gust(f, a, 0.8, 0.8)
	# 燃える
	f.lamp(g, 30.0, 230.0, orange, 0.80 * fire * flick + 0.25 * smoothstep(FALL + 0.1, BURN, t) * (1.0 - smoothstep(POP, POP + 0.3, t)))
	ally_glow(f, Color("#ffb070"), 0.85 * fire)
	var k := 0.80 + 0.28 * smoothstep(BURN, BURN + 0.6, t)
	f.blaze(f.parts["blaze_b"], g + Vector2(-20, 1), k, t, fire)
	f.blaze(f.parts["blaze_b2"], g + Vector2(36, 2), k * 0.86, t + 0.5, fire, false, {"flip": true})
	f.blaze(f.parts["blaze_f"], g + Vector2(4, 8), k * 0.88, t + 0.9, fire, true, {"stretch": Vector2(1.3, 0.50 + 0.45 * smoothstep(BURN + 0.35, POP, t))})
	f.embers(b, Rect2(g.x - 80, g.y - 40, 160, 40), t, 44, 51, 150.0, Color("#ffc45a"), fire, 1.6, 9.0)
	# 火柱が大きくふくらむ
	var c := t - POP
	f.show_book(f.parts["burst"], g + Vector2(0, 4), 0.98, c, {"speed": 1.10, "start": 0.06, "kick": 0.10, "heat": 1.0 - 0.8 * smoothstep(0.2, 0.7, c), "erode": smoothstep(0.42, 1.10, c), "light": 0.95})
	f.lamp(g, 50.0, 260.0, orange, 0.9 * exp(-5.0 * c) if c >= 0.0 else 0.0)
	f.view["shake"] += f.hit_shake(c, 8.0, 80.0, 0.4)
	gust(f, c, 0.5, 0.7)
	# 割れた床の残り火と細い煙
	var rest := smoothstep(POP + 0.1, POP + 0.5, t)
	f.lamp(g + Vector2(-6, 0), 4.0, 90.0, orange, 0.34 * rest * (1.0 - 0.6 * smoothstep(POP + 0.7, duration() + 0.2, t)) * flick)
	f.embers(b, Rect2(g.x - 60, g.y - 8, 120, 14), t, 16, 71, 60.0, Color("#ffa040"), rest * (1.0 - 0.7 * smoothstep(POP + 0.8, duration() + 0.3, t)), 1.3, 6.0)
	for i in range(16):
		var u := fposmod(t * (0.55 + 0.2 * n1(i, 81)) + n1(i, 82), 1.0)
		var on := RBMHeroFx.env(t, POP + 0.25, POP + 0.5, POP + 0.85, POP + 1.25)
		f.book_puff(pf, g + Vector2((n1(i, 83) - 0.5) * 90.0 + 8.0 * u, 2.0 - 60.0 * u), 9.0 + 13.0 * u, 0.3 + 0.65 * u, i, 0.0, 1.0, 0.8 * on * (1.0 - 0.5 * u))
