extends "res://src/bossmaker/visuals/encounter/rbm_defeat_stage_base.gd"
## 宇宙飛行士の撃破（覚醒前）「酸素タンクの爆発」（2026-12-27 ユーザーが案1を採用）: 背中のタンクに火花が散り、裂け目から白い空気が噴き出す
## → 宇宙服のひびが橙に光っていく → 一瞬、噴き出しも音も止まって → タンクごと大爆発。月の床が割れ、
## 宇宙服の破片と岩が低い重力でゆっくり飛んで落ちる。煙が晴れると何も残らない。

const SOUNDS := ["enc:astro_static", "enc:astro_beep", "enc:slime_fizz", "game:lightning_impact_light", "game:astronaut/all", "enc:golem_pebbles"]
const AIR := ["#6a7690", "#8492aa", "#a0adc2", "#bcc8d8", "#d6e0ea", "#ecf3f8", "#ffffff"]
const DUSTRING := ["#31303e", "#5e5b6a", "#96929a", "#d8d2d4", "#ffffff"]
const WARM := Color(1.0, 0.62, 0.30)
const HOT := Color("#fff2c0")
const EMBER := Color("#ff7a24")
## 裂け目: [開く時刻, 絵の中の場所, 向き, 強さ]
const LEAKS := [[0.05, Vector2(67, 38), -0.62, 1.0], [0.36, Vector2(69, 58), 0.20, 0.75], [0.60, Vector2(37, 53), PI + 0.42, 0.95]]
const HUSH := 1.02
const BOOM := 1.12
var pieces: Node2D
var _cracked := false

func duration() -> float:
	return 3.20

func prepare() -> void:
	blow = {"hot": Color("#ffffff"), "cool": Color("#9cc8ff"), "light": Color(0.82, 0.90, 1.0), "chips": RBMFxBook.METAL, "count": 7, "size": 4.0, "dust": RBMFxBook.MOONDUST, "spark": 22}

func foot_at() -> Vector2:
	return home() + Vector2(18, 0)

func spot(c: Vector2) -> Vector2:
	var m := Sprites.meta(asset)
	return (foot_at() + (c - Vector2(m.foot)) * float(m.scale)) * 0.5

func build(f: RBMHeroFxBase) -> void:
	f.parts["dust"] = f.live(f.puff_layer(f.back, RBMFxBook.ROCKETFIRE, RBMFxBook.MOONDUST))
	f.parts["kit"] = f.boom_kit("burst_b", RBMFxBook.ROCKETFIRE, RBMFxBook.SOOT, {"seed": 4.0, "slab": "slab_slam", "rock": RBMFxBook.MOONROCK, "dust_pal": RBMFxBook.MOONDUST, "halo_col": Vector3(1.0, 0.5, 0.16), "lit": Vector3(0.62, 0.36, 0.19)})
	f.parts["air2"] = f.book_quad(f.back, "air_a", RBMFxBook.ROCKETFIRE, RBMFxBook.SOOT, {"halo": 0.6, "halo_col": Vector3(1.0, 0.5, 0.16), "seed": 9.0})
	f.parts["pop1"] = f.book_quad(f.front, "air_b", RBMFxBook.ROCKETFIRE, RBMFxBook.SOOT, {"halo": 0.5, "halo_col": Vector3(1.0, 0.5, 0.16), "seed": 6.0})
	f.parts["pop2"] = f.book_quad(f.back, "air_b", RBMFxBook.ROCKETFIRE, RBMFxBook.SOOT, {"halo": 0.5, "halo_col": Vector3(1.0, 0.5, 0.16), "seed": 12.0})
	f.parts["wave"] = f.wave_quad(f.back, DUSTRING)
	f.parts["air_b"] = f.live(f.puff_layer(f.back, RBMFxBook.ROCKETFIRE, AIR))
	f.parts["air"] = f.live(f.puff_layer(f.front, RBMFxBook.ROCKETFIRE, AIR))
	pieces = f.live(shatter(f.front, 11, foot_at(), 30, 77, spot(Vector2(62, 48)) * 2.0))
	f.parts["rocks"] = f.live(f.rock_layer(f.front, RBMFxBook.MOONROCK, RBMFxBook.ROCKETFIRE))
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func act(t: float, _dt: float) -> void:
	p.at(0.0, "static", func(): p.sfx.play("enc:astro_static", -3.0))
	for i in range(LEAKS.size()):
		var at := float(LEAKS[i][0])
		p.at(at, "leak%d" % i, func():
			p.sfx.play("enc:slime_fizz", -3.0 + i, 0.0, HUSH - at, 1.45 - 0.14 * i)
			p.sfx.play("game:lightning_impact_light", -9.0, 0.0, -1.0, 1.25)
			p.camera.shake(2 + i, 0.18))
	for i in range(3):
		p.at(0.18 + 0.30 * i, "beep%d" % i, func(): p.sfx.play("enc:astro_beep", -12.0, 0.0, 0.16, 1.35))
	p.at(BOOM - 0.012, "boom", func(): p.sfx.play("game:astronaut/all", 3.0, 3.235, 3.4))
	p.at(BOOM + 0.85, "fall", func(): p.sfx.play("enc:golem_pebbles", -10.0, 0.0, -1.0, 1.25))
	bs.pose = 11
	var push := smoothstep(0.05, HUSH, t)
	var jit := 0.0 if t > HUSH else roundf((1.0 + 1.4 * push) * sin(t * 71.0))
	bs.foot = foot_at() + Vector2(jit * 2.0, 0)
	if not _cracked:
		_cracked = true
		make_cracks(11, foot_at(), spot(Vector2(62, 47)) * 2.0, 7, 40.0, 23)
	fit_cracks()
	body["crack"] = smoothstep(0.18, HUSH, t)
	body["crack_glow"] = 0.75 + 0.25 * sin(t * 38.0)
	body["crack_hot"] = Vector3(1.0, 0.95, 0.72)
	body["crack_warm"] = Vector3(1.0, 0.52, 0.16)
	body["crack_dark"] = Vector3(0.28, 0.10, 0.04)
	body["heat"] = 0.70 * smoothstep(0.35, HUSH, t)
	body["heat_col"] = Vector3(1.55, 0.86, 0.42)
	body["heat_low"] = 0.0
	body["flash_col"] = Vector3(1.0, 0.95, 0.80)
	white = 0.92 * smoothstep(HUSH, BOOM, t)
	gone = t > BOOM + 0.03

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(home()) + Vector2(9, 0)
	var tank := spot(Vector2(64, 46))
	var b: RBMHeroFxBatch = f.parts["add"]
	var e := t - BOOM
	f.view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [0.5, 0.22], [HUSH, 0.52], [BOOM, 0.55], [BOOM + 0.08, 0.14], [BOOM + 0.7, 0.26], [duration(), 0.0]])
	f.view["dim_col"] = Color(0.01, 0.01, 0.04)
	if e < 0.0:
		_leaks(f, g, tank, t, b)
	else:
		_burst(f, g, tank, e, b)

## 裂け目から噴き出す空気と、タンクの火花
func _leaks(f: RBMHeroFxBase, g: Vector2, tank: Vector2, t: float, b: RBMHeroFxBatch) -> void:
	var glow := smoothstep(0.1, HUSH, t)
	for k in range(LEAKS.size()):
		var from := float(LEAKS[k][0])
		var o := spot(LEAKS[k][1])
		var ang := float(LEAKS[k][2])
		var pw := float(LEAKS[k][3])
		var n := int((HUSH - from) / 0.0075)
		var pf: RBMFxSprites = f.parts["air"] if k != 1 else f.parts["air_b"]
		for j in range(n):
			var i := (j * 37) % n
			var s0 := from + (HUSH - from) * float(i) / n
			var u := (t - s0) / (0.30 + 0.16 * n1(i, 31 + k))
			if u <= 0.0 or u >= 1.0:
				continue
			var th := ang + 0.10 * sin(s0 * 27.0 + k) + (n1(i, 41 + k) - 0.5) * 0.18
			var dir := Vector2.from_angle(th)
			f.plume_puff(pf, o + dir * (1.0 + (60.0 + 26.0 * n1(i, 51 + k)) * pw * (1.0 - pow(1.0 - u, 2.3))), (6.5 + 17.0 * sqrt(u)) * (0.65 + 0.35 * pw), u, i, dir, 1.12, 0.92)
		if t > from and t < HUSH:
			# 噴き出し口の速い空気の筋
			for j in range(3):
				var d2 := Vector2.from_angle(ang + (n1(int(t * 60.0) * 3 + j, 61 + k) - 0.5) * 0.16)
				b.line(o + d2 * 20.0 * pw, o, 1.4, Color(0.9, 0.96, 1.0, 0.0), Color(1.0, 1.0, 1.0, 0.85))
	# 噴き出す勢いで床の砂が流れる
	f.dust_run(f.parts["dust"], g, t - 0.10, 22, 71, 74.0, 15.0, 12.0, 0.95, 8.0)
	var tick := int(t / 0.045)
	if t < HUSH and n1(tick, 81) < 0.35 + 0.5 * glow:
		for j in range(2):
			var s := tick * 7 + j * 3
			var a0 := tank + Vector2((n1(s, 82) - 0.5) * 9.0, (n1(s, 83) - 0.5) * 22.0)
			f.arc(b, a0, a0 + Vector2.from_angle(TAU * n1(s, 84)) * (12.0 + 15.0 * n1(s, 85)), s, 1.4, Color(1.0, 0.70, 0.34, 0.95), HOT, 6, 0.30)
		f.flecks(b, tank, fposmod(t, 0.045) + 0.02, 0.30, 7, tick, 200.0, HOT, EMBER, -0.3, 2.6, 60.0, 1.2)
	f.lamp(Vector2(tank.x, g.y), g.y - tank.y, 130.0, WARM, (0.20 + 0.70 * glow) * (0.80 + 0.20 * sin(t * 47.0)))
	ally_glow(f, Color("#ffc48a"), 0.35 * glow)
	if t > HUSH - 0.05:
		f.gather(b, tank, t, 16, 91, 46.0, HOT, smoothstep(HUSH - 0.05, BOOM, t), 5.0)

func _burst(f: RBMHeroFxBase, g: Vector2, tank: Vector2, e: float, b: RBMHeroFxBatch) -> void:
	f.show_kit(f.parts["kit"], g, 2.30, e, {"flare": 0.55, "life": 1.70, "dust": 1.70, "speed": 1.0, "start": 0.07, "kick": 0.20, "heat": 1.03, "cool": 0.80, "slab_unit": 1.20, "slab_speed": 1.0, "out": 1.0 - smoothstep(1.25, 1.90, e), "dust_light": 0.8, "dust_flash": 2.4, "dust_life": 0.95})
	f.show_book(f.parts["air2"], tank + Vector2(24, -26), 1.42, e - 0.05, {"speed": 0.95, "start": 0.06, "kick": 0.16, "erode": smoothstep(0.55, 1.30, e), "light": 0.92, "heat": 1.05 - 0.75 * smoothstep(0.35, 1.0, e)})
	f.show_book(f.parts["pop2"], g + Vector2(76, -52), 0.86, e - 0.24, {"speed": 1.15, "start": 0.05, "kick": 0.12, "erode": smoothstep(0.62, 1.25, e), "light": 0.92, "heat": 1.05 - 0.75 * smoothstep(0.55, 1.0, e)})
	f.show_book(f.parts["pop1"], g + Vector2(-62, -30), 0.78, e - 0.36, {"speed": 1.2, "start": 0.05, "kick": 0.12, "erode": smoothstep(0.70, 1.30, e), "light": 0.92, "heat": 1.05 - 0.75 * smoothstep(0.65, 1.1, e)})
	f.show_wave(f.parts["wave"], g + Vector2(0, 4), e, {"reach": 400.0, "speed": 3.4, "life": 0.80, "trail": 74.0, "lead": 3.2, "squash": 0.26, "power": 1.0})
	f.lamp(g, 60.0, 400.0, WARM, 1.30 * exp(-2.8 * e) + 0.50 * exp(-1.5 * e) * (0.85 + 0.15 * sin(e * 29.0)))
	f.ripple(g, 30.0 + 420.0 * (1.0 - exp(-3.4 * e)), 0.55 * exp(-3.4 * e), Color(1.0, 0.70, 0.42))
	ally_glow(f, Color("#ffb06a"), exp(-2.0 * e))
	gust(f, e, 1.0, 1.0)
	f.view["shake"] += f.hit_shake(e, 20.0, 66.0, 0.7)
	f.flecks(b, tank, e, 1.3, 100, 201, 620.0, HOT, EMBER, -PI * 0.5, TAU, 70.0, 1.8)
	f.debris(f.parts["rocks"], null, g, e, 30, 211, {"speed": 180.0, "up": 215.0, "grav": 230.0, "size": 11.0, "life": 2.0, "hot": 0.8, "glow": 0.5, "area": Vector2(40, 12)})
	f.dust_run(f.parts["dust"], g, e - 0.02, 30, 221, 190.0, 26.0, 26.0, 1.3, 14.0)
	# 宇宙服の破片: 白く光って飛び、低い重力でゆっくり落ちながら燃えて消える
	for i in range(pieces.pieces.size()):
		var c: Vector2 = pieces.pieces[i]["c"]
		var d := (c - tank + Vector2(0.01, 0)).normalized()
		var v := d * (130.0 + 190.0 * n1(i, 231)) + Vector2(-26.0, -78.0 - 70.0 * n1(i, 232))
		var k := (1.0 - exp(-1.7 * e)) / 1.7
		var q := c + v * k + Vector2(0, 58.0 * e * e)
		var fy := g.y + 2.0 + 24.0 * (n1(i, 233) - 0.3)
		q.y = minf(q.y, fy)
		var life := 0.95 + 0.75 * n1(i, 234)
		var hot := exp(-2.6 * e)
		var burn := smoothstep(life * 0.55, life, e)
		pieces.add(i, q, (n1(i, 235) - 0.5) * 11.0 * k, Color(0.95 + 1.3 * hot, 0.82 + 0.8 * hot - 0.4 * burn, 0.78 + 0.3 * hot - 0.6 * burn, 1.0), 1.0 - burn)
		if burn > 0.0 and burn < 1.0 and int(e * 60.0) % 2 == 0:
			f.flecks(b, q, 0.05 + 0.2 * burn, 0.4, 2, i * 5 + int(e * 60.0), 30.0, HOT, EMBER, -PI * 0.5, 2.0, 20.0, 1.0)
