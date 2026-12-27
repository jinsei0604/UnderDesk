extends "res://src/bossmaker/visuals/encounter/rbm_defeat_plush_body.gd"
## 忘れ去られたぬいぐるみの撃破（覚醒後）「闇があふれて爆発する」（2026-12-27 採用。ユーザーの希望「爆発して消えるようにしたい」）:
## 腹の裂け目から黒い闇が噴き出し、縫い目が内側から紫に光って裂けていく → 体が震えて膨らむ力が限界になり、一瞬静まる
## → 闇ごと大爆発。床板が割れ、布・綿・ボタンが燃えながら飛び散る → 煙が晴れると何も残らない。

const SOUNDS := ["enc:ghost_whisper", "enc:slime_stretch", "enc:slime_fizz", "enc:dragon_detonation", "enc:gentleman_burst", "game:wind_burst"]
const VFX_PATHS := [POSES, AURA]
const VIO := Color(0.62, 0.36, 1.0)
const LILAC := Color("#c49cff")
const PALE := Color("#f6eaff")
const CRIM := Color("#ff5a78")
const RIPS := [0.10, 0.44, 0.74]
const HUSH := 1.02
const BOOM := 1.14
var pieces: Node2D
var _cracked := false

func duration() -> float:
	return 3.40

func build(f: RBMHeroFxBase) -> void:
	f.parts["fog"] = f.mist_quad(f.back, ["#08030e", "#120818", "#1e1028", "#2c1a3a", "#3e274e", "#543866", "#6e4e80"], {"seed": 3.0, "grain": Vector2(74, 22), "flow": 0.16, "cover": 0.90})
	f.parts["dust"] = f.live(f.puff_layer(f.back, RBMFxBook.DOLLFIRE, RBMFxBook.ATTICDUST))
	f.parts["plume"] = f.book_quad(f.back, "column_back", RBMFxBook.DOLLFIRE, RBMFxBook.ROTCOTTON, {"seed": 4.0, "halo": 0.3, "halo_col": Vector3(0.36, 0.20, 0.60)})
	f.parts["gloom"] = f.live(f.puff_layer(f.back, RBMFxBook.CURSEFIRE, RBMFxBook.VOIDSMOKE))
	f.parts["kit"] = f.boom_kit("burst_b", RBMFxBook.CURSEFIRE, RBMFxBook.ROTCOTTON, {"seed": 6.0, "slab": "slab_slam", "rock": RBMFxBook.PLANK, "dust_pal": RBMFxBook.ATTICDUST, "halo": 0.8, "halo_col": Vector3(0.72, 0.28, 1.0), "lit": Vector3(0.62, 0.32, 0.90)})
	f.parts["air2"] = f.book_quad(f.back, "air_a", RBMFxBook.CURSEFIRE, RBMFxBook.ROTCOTTON, {"halo": 0.6, "halo_col": Vector3(0.72, 0.28, 1.0), "seed": 9.0})
	f.parts["pop2"] = f.book_quad(f.back, "air_b", RBMFxBook.CURSEFIRE, RBMFxBook.ROTCOTTON, {"halo": 0.5, "halo_col": Vector3(0.72, 0.28, 1.0), "seed": 11.0})
	f.parts["pop1"] = f.book_quad(f.back, "air_b", RBMFxBook.CURSEFIRE, RBMFxBook.ROTCOTTON, {"halo": 0.5, "halo_col": Vector3(0.72, 0.28, 1.0), "seed": 5.0})
	f.parts["wave"] = f.wave_quad(f.back, ["#2d1540", "#5a3478", "#8c67a6", "#d0b0ec", "#ffffff"])
	f.parts["cotton_b"] = f.live(f.puff_layer(f.back, RBMFxBook.COTTONLIT, RBMFxBook.COTTON))
	f.parts["gloom_f"] = f.live(f.puff_layer(f.front, RBMFxBook.CURSEFIRE, RBMFxBook.VOIDSMOKE))
	pieces = f.live(cut_frame(f.front, 0.60, home() + Vector2(8, 0), 40, 77, home() + Vector2(-8, -88)))
	pieces.side = 1.0
	pieces.side_col = Color(0.90, 0.86, 0.84)
	f.parts["cotton"] = f.live(f.puff_layer(f.front, RBMFxBook.COTTONLIT, RBMFxBook.COTTON))
	f.parts["cloth"] = f.live(f.pixel_batch(f.front, false))
	f.parts["rocks"] = f.live(f.rock_layer(f.front, RBMFxBook.PLANK, RBMFxBook.DOLLFIRE))
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func act(t: float, _dt: float) -> void:
	_t = minf(t * 0.45, 0.60)
	var strain := smoothstep(0.05, HUSH, t)
	aura_k = 0.62 * (1.0 - smoothstep(HUSH - 0.1, BOOM, t))
	p.at(0.02, "spill", func(): p.sfx.play("enc:ghost_whisper", -2.0, 0.0, -1.0, 0.62))
	for i in range(RIPS.size()):
		p.at(float(RIPS[i]), "rip%d" % i, func():
			p.sfx.play("enc:slime_stretch", -4.0 + 1.5 * i, 0.0, -1.0, 1.25 - 0.18 * i)
			p.sfx.play("enc:slime_fizz", -7.0 + 1.5 * i, 0.0, 0.5, 0.62 + 0.08 * i)
			p.camera.shake(2 + i, 0.2))
	p.at(BOOM - 0.012, "boom", func():
		p.sfx.play("enc:dragon_detonation", 2.0, 0.0, -1.0, 0.92)
		p.sfx.play("enc:gentleman_burst", -1.0, 0.0, -1.0, 0.78)
		p.camera.shake(8, 0.55))
	p.at(BOOM + 0.42, "wind", func(): p.sfx.play("game:wind_burst", -7.0, 0.0, -1.0, 0.7))
	var jit := 0.0 if t > HUSH else roundf((0.6 + 1.6 * strain) * sin(t * 67.0))
	bs.foot = home() + Vector2(8.0 + jit * 2.0, 0)
	if not _cracked:
		_cracked = true
		make_cracks(11, home() + Vector2(8, 0), home() + Vector2(-8, -88), 9, 62.0, 19)
	fit_cracks()
	body["crack"] = 0.34 * smoothstep(RIPS[0], RIPS[0] + 0.12, t) + 0.33 * smoothstep(RIPS[1], RIPS[1] + 0.12, t) + 0.33 * smoothstep(RIPS[2], RIPS[2] + 0.14, t)
	body["crack_glow"] = 0.72 + 0.28 * sin(t * 36.0)
	body["crack_hot"] = Vector3(1.0, 0.92, 1.0)
	body["crack_warm"] = Vector3(0.72, 0.34, 1.0).lerp(Vector3(1.0, 0.92, 1.0), smoothstep(HUSH, BOOM - 0.03, t))
	body["crack_dark"] = Vector3(0.12, 0.03, 0.20)
	body["dark"] = 0.50 * smoothstep(0.35, HUSH, t)
	body["dark_col"] = Vector3(0.07, 0.02, 0.13)
	body["flash_col"] = Vector3(0.97, 0.90, 1.0)
	white = 0.90 * smoothstep(HUSH + 0.02, BOOM, t)
	gone = t > BOOM + 0.03

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(home() + Vector2(8, 0))
	var belly := g + Vector2(-8, -44)
	var b: RBMHeroFxBatch = f.parts["add"]
	var e := t - BOOM
	var strain := smoothstep(0.05, HUSH, t)
	f.view["dim"] = RBMHeroFx.key(t, [[0.0, 0.08], [0.5, 0.42], [HUSH, 0.66], [BOOM, 0.68], [BOOM + 0.08, 0.20], [BOOM + 0.7, 0.42], [duration(), 0.0]])
	f.view["dim_col"] = Color(0.05, 0.0, 0.10)
	f.show_mist(f.parts["fog"], Rect2(g.x - 180, g.y - 34, 360, 62), t, RBMHeroFx.env(t, 0.05, 0.5, BOOM, BOOM + 0.25), {"lit": Vector3(0.30, 0.16, 0.50) * strain, "lit_at": Vector3(g.x, g.y, 90.0)})
	if e < 0.0:
		_strain(f, g, belly, t, strain, b)
	else:
		_boom(f, g, belly, e, b)

## 裂け目から噴き出す闇。3回、だんだん強く
func _strain(f: RBMHeroFxBase, g: Vector2, belly: Vector2, t: float, strain: float, b: RBMHeroFxBatch) -> void:
	var pt := t - 0.06
	f.show_book(f.parts["plume"], g + Vector2(4, 0), 0.98, pt, {"speed": 1.05, "start": 0.10, "kick": 0.20, "heat": 0.55 - 0.30 * strain, "erode": smoothstep(HUSH - 0.10, BOOM, t), "light": 0.95})
	for k in range(RIPS.size()):
		var from := float(RIPS[k])
		var stop := HUSH
		var o: Vector2 = belly + [Vector2(0, 0), Vector2(26, -26), Vector2(-22, -40)][k]
		var ang: float = [PI + 0.30, -0.42, -PI * 0.70][k]
		var n := int((stop - from) / 0.009)
		for j in range(n):
			var i := (j * 37) % n
			var s0 := from + (stop - from) * float(i) / n
			var u := (t - s0) / (0.34 + 0.18 * n1(i, 31 + k))
			if u <= 0.0 or u >= 1.0:
				continue
			var th := ang + 0.16 * sin(s0 * 23.0 + k) + (n1(i, 41 + k) - 0.5) * 0.30
			var dir := Vector2.from_angle(th)
			f.plume_puff(f.parts["gloom_f"] if k != 1 else f.parts["gloom"], o + dir * (1.0 + (66.0 + 30.0 * n1(i, 51 + k)) * (1.0 - pow(1.0 - u, 2.0))), (10.0 + 24.0 * sqrt(u)) * (0.85 + 0.12 * k), u, i, dir, 1.25, 0.95)
		var a := t - from
		if a >= 0.0:
			f.view["shake"] += f.hit_shake(a, 4.0 + 1.5 * k, 80.0, 0.22)
			f.flecks(b, o, a, 0.6, 16, 61 + 7 * k, 260.0, PALE, LILAC, ang, 1.3, 60.0, 1.3)
			_cotton(f, o, a, 4, 701 + 31 * k, 1.3, 0.35)
			f.lamp(g, 40.0, 150.0, VIO, 0.55 * exp(-6.0 * a))
	f.lamp(g, 40.0, 170.0, VIO, (0.18 + 0.55 * strain) * (0.80 + 0.20 * sin(t * 41.0)))
	ally_glow(f, Color("#c8a0ff"), 0.32 * strain)
	if t > HUSH - 0.06:
		f.gather(b, belly, t, 30, 91, 90.0, LILAC, smoothstep(HUSH - 0.06, BOOM, t), 4.5)

## 爆発でちぎれ飛ぶ綿: 大きさも速さもばらばらに、煙の外まで飛び出し、紫に照らされたまま落ちて消える
func _tufts(f: RBMHeroFxBase, o: Vector2, g: Vector2, e: float) -> void:
	for i in range(26):
		var b := e - 0.05 * n1(i, 811)
		if b <= 0.0:
			continue
		var ang := -PI * 0.5 + (n1(i, 812) - 0.5) * PI * 1.45
		var fast := pow(n1(i, 813), 0.7)
		var v := Vector2(cos(ang) * (1.35 if cos(ang) > 0.0 else 0.62), sin(ang)) * (180.0 + 560.0 * fast)
		var k := (1.0 - exp(-3.0 * b)) / 3.0
		var big := 9.0 + 27.0 * pow(n1(i, 814), 2.4)
		var fy := g.y + 2.0 + 30.0 * (n1(i, 815) - 0.3)
		var q := o + v * k + Vector2(0, (46.0 + 40.0 * n1(i, 816)) * b * b)
		q.y = minf(q.y, fy - big * 0.25)
		var life := 0.80 + 0.75 * n1(i, 817)
		var fade := 1.0 - smoothstep(life * 0.62, life, b)
		if fade <= 0.02:
			continue
		var lit := exp(-3.4 * b)
		f.book_puff(f.parts["cotton"] if i % 5 < 2 else f.parts["cotton_b"], q, big * (0.7 + 0.5 * minf(b / 0.25, 1.0)), 0.14 + 0.16 * n1(i, 818) + 0.12 * b, i, 0.0, 0.72 + 0.35 * lit, fade)
		if fast > 0.55 and b < 0.32:
			var d := v.normalized()
			f.parts["add"].line(q - d * (26.0 * (1.0 - b / 0.32)), q, 2.0, Color(LILAC, 0.0), Color(PALE, 0.75 * (1.0 - b / 0.32)))

func _boom(f: RBMHeroFxBase, g: Vector2, belly: Vector2, e: float, b: RBMHeroFxBatch) -> void:
	var pt := e + BOOM - 0.06
	f.show_book(f.parts["plume"], g + Vector2(4, 0), 0.98, pt, {"speed": 1.05, "start": 0.10, "kick": 0.20, "heat": 0.2, "erode": 1.0, "light": 0.95})
	f.show_kit(f.parts["kit"], g, 2.40, e, {"flare": 0.45, "life": 1.60, "dust": 1.75, "speed": 1.05, "start": 0.07, "kick": 0.20, "heat": 1.0, "cool": 0.80, "slab_unit": 1.30, "slab_speed": 1.0, "slab_heat": 0.8, "out": 1.0 - smoothstep(1.35, 2.05, e), "dust_light": 0.85, "dust_flash": 2.0, "dust_life": 1.0})
	f.show_book(f.parts["air2"], belly + Vector2(26, -34), 1.62, e - 0.05, {"speed": 0.98, "start": 0.06, "kick": 0.16, "erode": smoothstep(0.55, 1.30, e), "light": 0.95, "heat": 1.05 - 0.75 * smoothstep(0.35, 1.0, e)})
	f.show_book(f.parts["pop2"], g + Vector2(88, -58), 0.98, e - 0.20, {"speed": 1.10, "start": 0.05, "kick": 0.12, "erode": smoothstep(0.62, 1.25, e), "light": 0.92, "heat": 1.05 - 0.75 * smoothstep(0.55, 1.0, e)})
	f.show_book(f.parts["pop1"], g + Vector2(-78, -32), 0.88, e - 0.32, {"speed": 1.15, "start": 0.05, "kick": 0.12, "erode": smoothstep(0.70, 1.30, e), "light": 0.92, "heat": 1.05 - 0.75 * smoothstep(0.65, 1.1, e)})
	f.show_wave(f.parts["wave"], g + Vector2(0, 4), e, {"reach": 430.0, "speed": 3.9, "life": 0.75, "trail": 60.0, "lead": 3.8, "squash": 0.26, "power": 1.0})
	f.lamp(g, 60.0, 420.0, VIO, 1.30 * exp(-2.9 * e) + 0.48 * exp(-1.3 * e) * (0.85 + 0.15 * sin(e * 29.0)))
	f.ripple(g, 30.0 + 420.0 * (1.0 - exp(-3.5 * e)), 0.55 * exp(-3.5 * e), Color(0.80, 0.60, 1.0))
	ally_glow(f, Color("#d0a8ff"), exp(-2.1 * e))
	gust(f, e, 1.0, 1.0)
	f.view["shake"] += f.hit_shake(e, 21.0, 66.0, 0.7)
	f.flecks(b, belly, e, 1.3, 90, 201, 640.0, PALE, LILAC, -PI * 0.5, TAU, 130.0, 1.8)
	f.flecks(b, belly, e, 1.5, 44, 251, 420.0, Color("#ffd0c0"), CRIM, -PI * 0.5, TAU, 90.0, 1.5)
	f.debris(f.parts["rocks"], null, g, e, 26, 211, {"speed": 240.0, "up": 310.0, "size": 9.0, "life": 1.7, "hot": 0.2, "glow": 0.2, "area": Vector2(46, 13)})
	f.dust_run(f.parts["dust"], g, e - 0.02, 28, 221, 190.0, 26.0, 30.0, 1.2, 14.0)
	_tufts(f, belly, g, e)
	_scraps(f, belly, e, 34, 841, 2.7, 1.0 - smoothstep(1.35, 1.95, e))
	# ちぎれた体: 紫に光って飛び、端から焼けて消える
	for i in range(pieces.pieces.size()):
		var c: Vector2 = pieces.pieces[i]["c"]
		var d := (c - belly + Vector2(0.01, 0)).normalized()
		var v := Vector2(d.x * (1.35 if d.x > 0.0 else 0.66), d.y) * (230.0 + 330.0 * n1(i, 231)) + Vector2(0, -110.0 - 150.0 * n1(i, 232))
		var k := (1.0 - exp(-2.2 * e)) / 2.2
		var q := c + v * k + Vector2(0, 150.0 * e * e)
		q.y = minf(q.y, g.y + 2.0 + 26.0 * (n1(i, 233) - 0.3))
		var life := 0.70 + 0.70 * n1(i, 234)
		var burn := smoothstep(life * 0.5, life, e)
		var hot := exp(-3.0 * e)
		pieces.add(i, q, (n1(i, 235) - 0.5) * 12.0 * k, Color(0.96 + 0.9 * hot - 0.3 * burn, 0.92 + 0.3 * hot - 0.6 * burn, 0.96 + 1.1 * hot - 0.1 * burn, 1.0), 1.0 - burn)
		if burn > 0.0 and burn < 1.0 and int(e * 60.0) % 2 == 0:
			f.flecks(b, q, 0.05 + 0.2 * burn, 0.4, 2, i * 5 + int(e * 60.0), 34.0, PALE, CRIM, -PI * 0.5, 2.0, 10.0, 1.0)
