extends "res://src/bossmaker/visuals/encounter/rbm_defeat_stage_base.gd"
const Galaxy = preload("res://src/bossmaker/visuals/rbm_astronaut_galaxy.gd")
var galaxy: RefCounted
## 覚醒後の宇宙飛行士が倒れる「星の最期」（2026-12-27 作り直し。重力が内側へ縮んで星が爆発する、という前の流れのまま）:
## 月の砂と石が渦を巻いて集まり、光の円盤が体を締めつける → 体が欠片になって1点へ吸い込まれる → 音の無い一瞬
## → 超新星。青紫の爆発と光の波 → 渦巻く星雲が広がり、星になって散っていく → 最後の星がひとつ、空へ昇って輝く。

const SOUNDS := ["enc:astro_static", "enc:astro_float", "enc:astro_collapse", "enc:sparkle"]
const SUCK := 0.60
const POINT := 1.02
const NOVA := 1.18
const LILAC := Color("#a090ff")
const HOT := Color("#f0f4ff")
const SKY := Vector2(500, 44)
var pieces: Node2D

func duration() -> float:
	return 3.90

func prepare() -> void:
	blow = {"hot": Color("#ffffff"), "cool": Color("#9a7cff"), "light": Color(0.70, 0.62, 1.0), "chips": RBMFxBook.METAL, "count": 7, "size": 4.0, "dust": RBMFxBook.GRAVDUST, "spark": 26}

func _foot(t: float) -> Vector2:
	return home() + Vector2(18, -24.0 * smoothstep(0.05, SUCK, t)).snapped(Vector2(2, 2))

func core() -> Vector2:
	return dot(home()) + Vector2(9, -44)

func build(f: RBMHeroFxBase) -> void:
	f.parts["ring_b"] = f.halo_quad(f.back, ["#2c1764", "#4d2da6", "#7a5cf0", "#a6a0ff", "#d6e4ff", "#ffffff"], {"glow_col": Vector3(0.45, 0.35, 1.0), "glow": 0.7})
	f.parts["dust"] = f.live(f.puff_layer(f.back, RBMFxBook.NOVAFIRE, RBMFxBook.GRAVDUST))
	galaxy = Galaxy.new()
	galaxy.setup(f.back, null, 2.0)
	f.parts["shaft"] = f.shaft_quad(f.back, ["#3c2596", "#5b44d6", "#7b78fb", "#a3b6ff", "#d0e4ff", "#ffffff"], {"glow_col": Vector3(0.45, 0.40, 1.0), "glow": 0.9})
	f.parts["kit"] = f.boom_kit("air_a", RBMFxBook.NOVAFIRE, RBMFxBook.NOVASMOKE, {"slab": "", "dust_pal": RBMFxBook.GRAVDUST, "seed": 4.0, "lit": Vector3(0.50, 0.42, 1.0), "halo_col": Vector3(0.42, 0.36, 1.0)})
	f.parts["air2"] = f.book_quad(f.back, "air_b", RBMFxBook.NOVAFIRE, RBMFxBook.NOVASMOKE, {"halo": 0.5, "halo_col": Vector3(0.42, 0.36, 1.0), "seed": 9.0})
	f.parts["wave"] = f.wave_quad(f.back, ["#2c1c78", "#5b44d6", "#8f8cff", "#c8dcff", "#ffffff"])
	f.parts["wave2"] = f.wave_quad(f.front, ["#2c1c78", "#5b44d6", "#8f8cff", "#c8dcff", "#ffffff"])
	pieces = f.live(shatter(f.front, 11, _foot(SUCK), 34, 77, core() * 2.0))
	f.parts["rocks"] = f.live(f.rock_layer(f.front, RBMFxBook.MOONROCK, RBMFxBook.COSMOSFIRE))
	f.parts["ring_f"] = f.halo_quad(f.front, ["#2c1764", "#4d2da6", "#7a5cf0", "#a6a0ff", "#d6e4ff", "#ffffff"], {"glow_col": Vector3(0.45, 0.35, 1.0), "glow": 0.7})
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func act(t: float, _dt: float) -> void:
	p.at(0.0, "static", func(): p.sfx.play("enc:astro_static", -4.0, 0.0, 0.7, 0.65))
	p.at(0.10, "pull", func(): p.sfx.play("enc:astro_float", -3.0, 0.0, 0.9, 0.7))
	p.at(NOVA, "nova", func():
		p.sfx.play("enc:astro_collapse", 1.0)
		p.camera.shake(7, 0.5))
	p.at(3.02, "star", func(): p.sfx.play("enc:sparkle", -4.0))
	bs.pose = 11
	bs.foot = _foot(t) + Vector2(sin(t * 60.0), 0).snapped(Vector2.ONE) * 2.0 * roundf(smoothstep(0.2, SUCK, t))
	body["heat"] = 0.55 * smoothstep(0.1, SUCK, t)
	body["heat_col"] = Vector3(0.80, 0.72, 1.6)
	body["dark"] = 0.35 * smoothstep(0.2, SUCK, t)
	body["dark_col"] = Vector3(0.10, 0.06, 0.26)
	gone = t > SUCK

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(home()) + Vector2(9, 0)
	var c := core()
	var b: RBMHeroFxBatch = f.parts["add"]
	var e := t - NOVA
	var vio := Color(0.55, 0.45, 1.0)
	var pull := smoothstep(0.05, SUCK, t)
	f.view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [SUCK, 0.55], [POINT, 0.80], [NOVA, 0.82], [NOVA + 0.10, 0.35], [NOVA + 0.6, 0.55], [NOVA + 1.6, 0.50], [duration(), 0.0]])
	f.view["dim_col"] = Color(0.015, 0.005, 0.06)
	# 集まる円盤
	if e < 0.0:
		var r := lerpf(120.0, 5.0, pow(clampf(t / POINT, 0.0, 1.0), 1.8))
		var pw := smoothstep(0.02, 0.35, t) * (1.0 - smoothstep(POINT - 0.05, POINT + 0.04, t))
		for part in ["ring_b", "ring_f"]:
			f.show_halo(f.parts[part], c, r, t, {"power": pw, "flare": 5.0 + 9.0 * pull, "squash": 0.30, "thick": 2.0 + 3.0 * pull, "spin": -7.0, "front": 1.0 if part == "ring_f" else -1.0})
		f.lamp(g, 40.0, 190.0, vio, 0.55 * pw)
		ally_glow(f, Color("#a89cff"), 0.45 * pw)
		_spiral(f, g, c, t)
		if t > SUCK:
			_sucked(c, t)
		if t > POINT - 0.10:
			f.twinkle(b, c, 13.0 * smoothstep(POINT - 0.10, NOVA, t), Color(0.86, 0.90, 1.0, 1.0))
	else:
		_nova(f, g, c, e, b)

## 月の砂と石が、渦を巻いて1点へ吸い寄せられる
func _spiral(f: RBMHeroFxBase, g: Vector2, c: Vector2, t: float) -> void:
	var pf: RBMFxSprites = f.parts["dust"]
	var rk: RBMFxSprites = f.parts["rocks"]
	var b: RBMHeroFxBatch = f.parts["add"]
	for i in range(78):
		var start := 0.62 * n1(i, 11)
		var life := (POINT - start) * (0.75 + 0.25 * n1(i, 12))
		var u := (t - start) / life
		if u <= 0.0 or u >= 1.0:
			continue
		var th := TAU * n1(i, 13) - (3.4 + 1.6 * n1(i, 14)) * pow(u, 1.8) * 1.6
		var r0 := 70.0 + 120.0 * n1(i, 15)
		var r := r0 * (1.0 - pow(u, 2.2))
		var ground := Vector2(cos(th) * r, sin(th) * r * 0.26)
		var lift := smoothstep(0.10, 0.75, u)
		var pos := (g + ground + Vector2(0, 2)).lerp(c + ground, lift)
		if i % 3 == 0:
			f.book_rock(rk, pos, (4.0 + 6.0 * n1(i, 16)) * (1.0 - 0.6 * u), i, t * (3.0 + 4.0 * n1(i, 17)), 1.0, 0.5 * u, 0.9)
		elif i % 3 == 1:
			f.book_puff(pf, pos, (9.0 + 11.0 * n1(i, 18)) * (0.5 + 0.6 * sin(PI * minf(u * 1.2, 1.0))), 0.25 + 0.45 * u, i, 0.0, 0.9, 0.85)
		else:
			var back := th + 0.22
			var rb := r + 6.0
			b.line(c + Vector2(cos(back) * rb, sin(back) * rb * 0.26) if lift > 0.98 else pos + Vector2(cos(back) * rb - cos(th) * r, (sin(back) * rb - sin(th) * r) * 0.26), pos, 1.0, Color(LILAC, 0.0), Color(HOT if i % 2 == 0 else LILAC, smoothstep(0.0, 0.2, u)))

## 体の欠片が、近い所から順に1点へ吸い込まれる
func _sucked(c: Vector2, t: float) -> void:
	for i in range(pieces.pieces.size()):
		var o: Vector2 = pieces.pieces[i]["c"]
		var wait := 0.16 * clampf(o.distance_to(c) / 40.0, 0.0, 1.0)
		var u := clampf((t - SUCK - wait) / (POINT - SUCK - 0.14), 0.0, 1.0)
		if u >= 1.0:
			continue
		var k := pow(u, 2.4)
		var v := (o - c) * (1.0 - k)
		pieces.add(i, c + v.rotated(-2.8 * k), -5.0 * k * (0.5 + n1(i, 33)), Color.WHITE.lerp(Color(1.4, 1.3, 1.9), k), 1.0 - 0.75 * k)

func _nova(f: RBMHeroFxBase, g: Vector2, c: Vector2, e: float, b: RBMHeroFxBatch) -> void:
	var vio := Color(0.62, 0.52, 1.0)
	f.show_kit(f.parts["kit"], g, 2.05, e, {"life": 0.95, "dust": 1.25, "lift": 50.0, "speed": 1.35, "start": 0.05, "kick": 0.20, "flare": 0.15, "cool": 0.10, "dust_life": 1.2, "dust_light": 1.0})
	f.show_book(f.parts["air2"], c + Vector2(34, -18), 1.35, e - 0.10, {"speed": 1.2, "start": 0.05, "kick": 0.12, "erode": smoothstep(0.25, 0.78, e), "light": 1.0, "heat": 1.0 - 0.2 * smoothstep(0.3, 0.8, e)})
	f.show_shaft(f.parts["shaft"], Vector2(c.x, c.y + 8.0), 15.0 * exp(-3.0 * e) + 2.0, e, RBMHeroFx.env(e, 0.0, 0.03, 0.10, 0.42), {"foot": 0.0})
	f.show_wave(f.parts["wave"], g + Vector2(0, 2), e, {"reach": 360.0, "speed": 4.4, "life": 0.70, "lead": 4.0, "trail": 40.0, "squash": 0.24, "power": 1.0})
	f.show_wave(f.parts["wave2"], c, e - 0.03, {"reach": 300.0, "speed": 4.0, "life": 0.55, "lead": 2.0, "trail": 12.0, "squash": 0.20, "power": 0.9})
	f.lamp(g, 50.0, 340.0, vio, 1.25 * exp(-3.2 * e) + 0.42 * exp(-1.0 * e))
	f.ripple(g, 40.0 + 320.0 * (1.0 - exp(-4.0 * e)), 0.5 * exp(-4.0 * e), Color(0.74, 0.86, 1.0))
	ally_glow(f, Color("#b0a4ff"), exp(-2.2 * e))
	gust(f, e, 1.0, 0.95)
	f.view["shake"] += f.hit_shake(e, 17.0, 74.0, 0.6)
	f.debris(f.parts["rocks"], null, g, e, 20, 211, {"speed": 170.0, "up": 210.0, "size": 7.0, "grav": 260.0, "life": 2.0, "hot": 0.5, "glow": 0.5, "area": Vector2(30, 8)})
	# 渦巻く星雲
	var open := 1.0 - exp(-2.6 * maxf(e - 0.10, 0.0))
	var pw := smoothstep(0.12, 0.40, e) * (1.0 - smoothstep(1.35, 2.25, e))
	galaxy.show(c + Vector2(4, -8), 50.0 + 118.0 * open, 0.36, -0.16, 1.4 + 1.0 * e + 1.1 * (1.0 - exp(-2.0 * e)), pw * 0.86, 150, 9.0, 0.9 * (1.0 - smoothstep(0.5, 1.6, e)))
	# 散った星
	for i in range(120):
		var h := n1(i, 41)
		var th := TAU * n1(i, 42)
		var v := 60.0 + 330.0 * pow(n1(i, 43), 1.3)
		var r := v * (1.0 - exp(-2.4 * e)) / 1.5
		var pos := c + Vector2(cos(th + 0.25 * e) * r, sin(th + 0.25 * e) * r * 0.62)
		var life := 1.0 + 1.35 * h
		var fade := 1.0 - smoothstep(life * 0.6, life, e)
		if fade <= 0.02 or pos.y > g.y + 40.0:
			continue
		var col := HOT.lerp(LILAC, n1(i, 44))
		var tw := 0.55 + 0.45 * sin(e * (6.0 + 5.0 * n1(i, 45)) + i)
		if e < 0.4:
			var dir := Vector2(cos(th), sin(th) * 0.62)
			b.line(pos - dir * v * 0.05 * (1.0 - e / 0.4), pos, 1.2, Color(col, 0.0), Color(col, fade))
		b.dot_px(pos, 1.0 if i % 5 != 0 else 1.6, Color(col, fade * tw))
		if i % 9 == 0:
			f.twinkle(b, pos, 5.5 * tw * fade, Color(col, fade))
	# 最後の星が空へ昇る
	var s := e - 0.95
	if s > 0.0:
		var u := clampf(s / 0.95, 0.0, 1.0)
		var k := u * u * (3.0 - 2.0 * u)
		var at := c.lerp(SKY, k) + Vector2(-26.0 * sin(PI * k), 0)
		var tw := 0.8 + 0.2 * sin(s * 11.0)
		var flash := 1.0 + 1.5 * RBMHeroFx.env(s, 0.86, 0.96, 1.0, 1.35)
		f.twinkle(b, at, (6.5 + 2.0 * k) * tw * flash, Color(0.80, 0.86, 1.0, smoothstep(0.0, 0.15, s)))
		if u < 1.0:
			for i in range(9):
				var uu := maxf(k - 0.012 * (i + 1) * (1.0 + 2.0 * sin(PI * u)), 0.0)
				b.dot_px(c.lerp(SKY, uu) + Vector2(-26.0 * sin(PI * uu), 0), 1.0, Color(LILAC, 0.7 * (1.0 - i / 9.0)))
