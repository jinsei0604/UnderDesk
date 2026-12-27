extends "res://src/bossmaker/visuals/encounter/rbm_defeat_stage_base.gd"
## 覚醒後の竜が倒れる「黒き雷、砕け散る」（2026-12-26 作り直し。2026-12-27 ユーザーの希望で、後に残る鱗と角をやめた）:
## 天へ吼える竜の体に赤い亀裂が走り、押さえ切れなくなった黒い雷が体じゅうから噴き出す（肩・翼・尾で小さく爆ぜる）
## → 床の石を跳ね上げる大爆発。赤黒い火柱が立ち、煙の中に雷が残って消える。

const SOUNDS := ["enc:dragon_cry", "enc:dragon_burn", "enc:dragon_detonation", "game:lightning_impact_light"]
const ROAR := 0.16
const BLAST := 1.04
const RED := Color("#ff4a4e")
const HOT := Color("#ffe0d0")
const POPS := [[0.42, Vector2(-14, -52), 0.30], [0.60, Vector2(46, -58), 0.36], [0.76, Vector2(52, -14), 0.30], [0.88, Vector2(4, -30), 0.42]]
var _cracked := false

func duration() -> float:
	return 3.3

func prepare() -> void:
	blow = {"hot": Color("#fff0e4"), "cool": Color("#e8303e"), "light": Color(1.0, 0.45, 0.36), "chips": RBMFxBook.BASALT, "count": 14, "size": 6.0, "dust": RBMFxBook.DRAGONSMOKE, "spark": 32}

func build(f: RBMHeroFxBase) -> void:
	f.parts["blaze"] = f.book_quad(f.back, "blaze_back", RBMFxBook.DRAGONRED, RBMFxBook.BLACKFLAME.slice(0, 7), {"halo": 0.6, "halo_col": Vector3(1.0, 0.16, 0.14)})
	f.parts["column"] = f.book_quad(f.back, "column", RBMFxBook.DRAGONRED, RBMFxBook.BLACKSMOKE, {"halo": 0.9, "halo_col": Vector3(1.0, 0.18, 0.14), "seed": 5.0})
	f.parts["b2"] = f.boom_kit("burst_b", RBMFxBook.DRAGONRED, RBMFxBook.BLACKSMOKE, {"slab": "", "dust": false, "seed": 8.0, "lit": Vector3(1.0, 0.26, 0.20), "halo_col": Vector3(1.0, 0.18, 0.14)})
	f.parts["kit"] = f.boom_kit("burst_a", RBMFxBook.DRAGONRED, RBMFxBook.BLACKSMOKE, {"slab": "slab_up", "rock": RBMFxBook.CASTLESTONE, "dust_pal": RBMFxBook.DRAGONSMOKE, "seed": 3.0, "lit": Vector3(1.0, 0.30, 0.22), "halo_col": Vector3(1.0, 0.18, 0.14)})
	f.parts["b3"] = f.boom_kit("burst_b", RBMFxBook.DRAGONRED, RBMFxBook.BLACKSMOKE, {"slab": "", "dust": false, "seed": 12.0, "flip": true, "parent": f.front, "lit": Vector3(1.0, 0.26, 0.20), "halo_col": Vector3(1.0, 0.18, 0.14)})
	f.parts["wave"] = f.wave_quad(f.back, ["#3a0a14", "#7e1220", "#c82434", "#ff6a55", "#ffd8c4"])
	var pops: Array = []
	for i in range(POPS.size()):
		pops.append(f.pop_quad(f.front, i, RBMFxBook.DRAGONRED, RBMFxBook.BLACKSMOKE, {"halo_col": Vector3(1.0, 0.2, 0.16)}))
	f.parts["pops"] = pops
	f.parts["rocks"] = f.live(f.rock_layer(f.front, RBMFxBook.CASTLESTONE, RBMFxBook.DRAGONRED))
	f.parts["puffs"] = f.live(f.puff_layer(f.front, RBMFxBook.DRAGONRED, RBMFxBook.BLACKSMOKE))
	f.parts["add"] = f.live(f.pixel_batch(f.front))
	f.parts["core"] = f.live(f.pixel_batch(f.front, false))

func act(t: float, _dt: float) -> void:
	p.at(0.02, "roar", func(): p.sfx.play("enc:dragon_cry", 0.0, 0.0, -1.0, 0.82))
	for i in range(POPS.size()):
		p.at(float(POPS[i][0]), "pop%d" % i, func():
			p.sfx.play("game:lightning_impact_light", -5.0 + i, 0.0, -1.0, 0.8 + 0.08 * i)
			p.camera.shake(2, 0.12))
	p.at(BLAST, "blast", func():
		p.sfx.play("enc:dragon_detonation", 1.0)
		p.sfx.play("enc:dragon_burn", -5.0, 0.0, 1.4, 0.65)
		p.camera.shake(7, 0.5))
	bs.pose = 11 if t < ROAR else 9
	bs.foot = home() + Vector2(18, 0) + Vector2(sin(t * 70.0), 0).snapped(Vector2.ONE) * 2.0 * roundf(smoothstep(0.25, BLAST, t))
	if t >= ROAR and not _cracked:
		_cracked = true
		make_cracks(9, home() + Vector2(18, 0), home() + Vector2(2, -76), 7, 46.0, 41)
	if _cracked:
		fit_cracks()
		body["crack"] = smoothstep(ROAR, BLAST - 0.08, t)
		body["crack_glow"] = 0.7 + 0.3 * sin(t * 34.0)
		body["crack_hot"] = Vector3(1.0, 0.90, 0.82)
		body["crack_warm"] = Vector3(1.0, 0.24, 0.24)
		body["crack_dark"] = Vector3(0.30, 0.02, 0.05)
	body["heat"] = 0.55 * smoothstep(0.5, BLAST, t)
	body["heat_col"] = Vector3(1.5, 0.42, 0.40)
	gone = t > BLAST + 0.07

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(home()) + Vector2(9, 0)
	var c := g + Vector2(-4, -36)
	var b: RBMHeroFxBatch = f.parts["add"]
	var dk: RBMHeroFxBatch = f.parts["core"]
	var pf: RBMFxSprites = f.parts["puffs"]
	var rk: RBMFxSprites = f.parts["rocks"]
	var e := t - BLAST
	var red := Color(1.0, 0.26, 0.24)
	var build_up := smoothstep(ROAR, BLAST, t) * (1.0 if e < 0.0 else 0.0)
	f.view["dim"] = 0.55 * RBMHeroFx.env(t, 0.0, 0.5, BLAST + 0.9, BLAST + 1.9)
	f.view["dim_col"] = Color(0.05, 0.0, 0.02)
	# 体から噴き出す黒い炎と雷
	f.blaze(f.parts["blaze"], g + Vector2(4, 4), 0.72, t, build_up, false, {"heat": 0.9})
	var tick := int(t / 0.065)
	if e < 0.0 and t > ROAR + 0.06:
		var n := 2 + int(4.0 * build_up)
		for i in range(n):
			var s := tick * 13 + i * 7
			if n1(s, 5) > 0.35 + 0.6 * build_up:
				continue
			var from := g + Vector2((n1(s, 1) - 0.5) * 70.0, -14.0 - 46.0 * n1(s, 2))
			var to: Vector2
			if n1(s, 3) < 0.62:
				var side := -1.0 if n1(s, 4) < 0.5 else 1.0
				to = g + Vector2(side * (44.0 + 96.0 * n1(s, 6) * build_up), 2.0 + 20.0 * (n1(s, 7) - 0.4))
				f.lamp(to, 4.0, 46.0, red, 0.5)
				f.flecks(b, to, fposmod(t, 0.065), 0.16, 5, s, 130.0, HOT, RED, -PI * 0.5, 2.4, 200.0, 1.2)
			else:
				to = from + Vector2.from_angle(-PI * 0.5 + (n1(s, 8) - 0.5) * 2.2) * (50.0 + 70.0 * build_up)
			f.bolt(b, dk, from, to, s, 1.8 + 1.0 * build_up, Color(RED, 0.95), HOT, 10, 0.26)
	f.lamp(g, 30.0, 170.0, red, 0.30 + 0.35 * build_up if e < 0.0 else 0.0)
	for i in range(POPS.size()):
		var a := t - float(POPS[i][0])
		var at: Vector2 = g + POPS[i][1]
		f.show_pop(f.parts["pops"][i], at, float(POPS[i][2]), a)
		if a >= 0.0 and a < 0.7:
			f.lamp(Vector2(at.x, g.y), g.y - at.y, 110.0, red, 0.7 * exp(-8.0 * a))
			f.flecks(b, at, a, 0.45, 16, 51 + i * 9, 230.0, HOT, RED, -PI * 0.5, TAU, 200.0, 1.4)
			f.debris(rk, null, at, a, 4, 61 + i * 5, {"speed": 90.0, "up": 120.0, "size": 5.0, "y0": g.y - at.y, "life": 1.0, "hot": 0.6})
			ally_glow(f, red, 0.35 * exp(-9.0 * a))
	if e >= 0.0:
		_burst(f, g, c, e, b, rk, pf)

func _burst(f: RBMHeroFxBase, g: Vector2, c: Vector2, e: float, b: RBMHeroFxBatch, rk: RBMFxSprites, pf: RBMFxSprites) -> void:
	var red := Color(1.0, 0.34, 0.26)
	f.show_kit(f.parts["kit"], g, 2.05, e, {"life": 1.45, "dust": 1.60, "lift": 6.0, "speed": 1.05, "start": 0.06, "kick": 0.16, "flare": 0.18, "out": 1.0 - smoothstep(1.6, 2.35, e), "slab_unit": 1.35, "dust_life": 1.25})
	f.show_kit(f.parts["b2"], g + Vector2(-88, 3), 1.12, e - 0.12, {"life": 1.1, "lift": 4.0, "flare": 0.1})
	f.show_kit(f.parts["b3"], g + Vector2(94, 8), 1.08, e - 0.20, {"life": 1.1, "lift": 2.0, "flare": 0.1})
	f.show_book(f.parts["column"], g + Vector2(4, 4), 1.60, e - 0.06, {"speed": 1.15, "start": 0.10, "kick": 0.12, "heat": 1.05 - 0.6 * smoothstep(0.45, 1.2, e), "erode": smoothstep(0.75, 1.55, e), "light": 0.85, "lit": Vector3(1.0, 0.26, 0.20), "lit_k": 0.3})
	f.show_wave(f.parts["wave"], g + Vector2(0, 4), e, {"reach": 440.0, "speed": 4.2, "life": 0.70, "lead": 4.0, "trail": 46.0, "squash": 0.26, "power": 1.0})
	f.lamp(g, 60.0, 440.0, red, 1.25 * exp(-3.2 * e) + 0.45 * exp(-1.3 * e) * (0.8 + 0.2 * sin(e * 31.0)))
	f.ripple(g, 40.0 + 400.0 * (1.0 - exp(-3.8 * e)), 0.6 * exp(-3.8 * e), Color(1.0, 0.44, 0.30))
	ally_glow(f, Color("#ff7a60"), exp(-2.4 * e))
	gust(f, e, 1.0, 0.95)
	f.view["shake"] += f.hit_shake(e, 20.0, 68.0, 0.7)
	f.flecks(b, c, e, 1.1, 110, 201, 700.0, HOT, RED, -PI * 0.5, TAU, 210.0, 2.0)
	f.debris(rk, pf, g, e, 34, 211, {"speed": 280.0, "up": 360.0, "size": 9.0, "life": 1.9, "hot": 0.9, "glow": 0.6, "area": Vector2(40, 10)})
	# 煙の中に残る雷
	var dk: RBMHeroFxBatch = f.parts["core"]
	var tick := int(e / 0.06)
	if e > 0.12 and e < 1.25:
		for i in range(2):
			var s := tick * 17 + i * 5 + 900
			if n1(s, 5) > 0.75 - 0.5 * e:
				continue
			var from := g + Vector2((n1(s, 1) - 0.5) * 190.0, -30.0 - 145.0 * n1(s, 2))
			f.bolt(b, dk, from, from + Vector2.from_angle(TAU * n1(s, 3)) * (40.0 + 46.0 * n1(s, 4)), s, 1.8, Color(RED, 0.95), HOT, 9, 0.28)
