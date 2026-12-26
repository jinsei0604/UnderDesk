extends RBMHeroFxBase
## 2026-12-26: 宇宙飛行士の技のエフェクト（動き・時刻・音・当たりは前と同じ）。座標は 640×360 のドット。
## 爆発は流体計算の本、ブラックホールと銀河はその場で計算して描く。重力が弱いので、岩と砂は高くゆっくり飛ぶ。
const Timeline := preload("res://src/bossmaker/visuals/rbm_astronaut_timeline.gd")
const Galaxy := preload("res://src/bossmaker/visuals/rbm_astronaut_galaxy.gd")
const Cosmos := preload("res://src/bossmaker/visuals/rbm_astronaut_cosmos.gd")
const FLOOR := 121.0
const WARM := Color(1.0, 0.56, 0.22)
const COLD := Color(0.42, 0.62, 1.0)
const VIOLET := Color(0.56, 0.44, 1.0)
const HOT5 := ["#40180c", "#94400f", "#e8842a", "#ffd890", "#fffdf0"]
const COLD5 := ["#141a4c", "#2c49a8", "#5f9cf4", "#c0e6ff", "#ffffff"]
const VIOLET5 := ["#1e1450", "#4a34a8", "#8674f0", "#cfd4ff", "#ffffff"]

var kind := "single"
var target := Vector2(175, 224)
var center := Vector2(175, 190)
var home := Vector2(390, 238)
var unit := 116.0 / 66.0 * 0.5
var hits: Array = []
var accent := Color.WHITE
## ボスより前（銀河の手前の半分）／前の層のうち、いちばん下（ロケットや星の絵の後ろ）
var top: Node2D
var under: Node2D
var galaxy_phase := 0.0

var light: ColorRect
var shade: RBMHeroFxBatch
var kit: Dictionary
var kit2: Dictionary
var rk: RBMFxSprites
var rk2: RBMFxSprites
var pf: RBMFxSprites
var rkf: RBMFxSprites
var pff: RBMFxSprites
var b: RBMHeroFxBatch
var bu: RBMHeroFxBatch
var bs: RBMHeroFxBatch
var wave: ColorRect
var wave2: ColorRect
var tail: ColorRect
var air: ColorRect
var hole: ColorRect
var rift: ColorRect
var sheath: ColorRect
var crack: ColorRect
var pieces: Array = []
var gal: RefCounted
## 覚醒した後ずっとまとう物（rbm_astronaut_aura.gd）と同じ物。覚醒の途中で現れ、終わりの形がそのまま続く
var cosmos: RefCounted

func _soft(parent: Node) -> RBMHeroFxBatch:
	return batch(parent, false)

func _build() -> void:
	light = light_quad(back, FLOOR, {"wall": 0.45})
	shade = _soft(back)
	match kind:
		"single":
			wave = wave_quad(back, HOT5, {"seed": 1.3, "gaps": .45})
			kit = boom_kit("burst_a", RBMFxBook.ROCKETFIRE, RBMFxBook.SOOT, {"seed": 3.0, "slab": "slab_slam", "rock": RBMFxBook.MOONROCK, "dust_pal": RBMFxBook.MOONDUST, "halo_col": Vector3(1.0, 0.5, 0.16), "lit": Vector3(0.62, 0.36, 0.19)})
			tail = book_quad(under, "flame", RBMFxBook.ROCKETFIRE, RBMFxBook.SOOT, {"seed": 2.0, "halo": .7, "halo_col": Vector3(1.0, 0.5, 0.16)})
		"all":
			wave = wave_quad(back, HOT5, {"seed": 2.3, "gaps": .45})
			wave2 = wave_quad(back, ["#23232e", "#454351", "#7a7683", "#b5b0b6", "#e8e2e0"], {"seed": 5.1, "gaps": .3})
			kit2 = boom_kit("burst_a", RBMFxBook.ROCKETFIRE, RBMFxBook.SOOT, {"seed": 9.0, "slab": "", "dust": false, "flip": true, "halo_col": Vector3(1.0, 0.5, 0.16)})
			kit = boom_kit("burst_b", RBMFxBook.ROCKETFIRE, RBMFxBook.SOOT, {"seed": 4.0, "slab": "slab_slam", "rock": RBMFxBook.MOONROCK, "dust_pal": RBMFxBook.MOONDUST, "halo_col": Vector3(1.0, 0.5, 0.16), "lit": Vector3(0.62, 0.36, 0.19)})
			tail = book_quad(under, "flame", RBMFxBook.ROCKETFIRE, RBMFxBook.SOOT, {"seed": 5.0, "halo": .7, "halo_col": Vector3(1.0, 0.6, 0.24)})
		"planet":
			crack = slab_quad(back, "slab_slam", RBMFxBook.COSMOSFIRE, RBMFxBook.MOONROCK)
			wave = wave_quad(back, COLD5, {"seed": 3.3, "gaps": .4})
			wave2 = wave_quad(back, ["#1c2030", "#3a4056", "#6c7690", "#a9b6cc", "#e6eefc"], {"seed": 6.1, "gaps": .3})
			air = book_quad(back, "air_a", RBMFxBook.COSMOSFIRE, RBMFxBook.COSMOSSMOKE, {"seed": 8.0, "halo": .8, "halo_col": Vector3(0.35, 0.55, 1.0)})
			kit2 = boom_kit("burst_b", RBMFxBook.COSMOSFIRE, RBMFxBook.COSMOSSMOKE, {"seed": 11.0, "slab": "", "dust": false, "flip": true, "halo_col": Vector3(0.35, 0.55, 1.0)})
			kit = boom_kit("burst_a", RBMFxBook.COSMOSFIRE, RBMFxBook.COSMOSSMOKE, {"seed": 6.0, "slab": "slab_slam", "rock": RBMFxBook.MOONROCK, "dust_pal": RBMFxBook.MOONDUST, "halo_col": Vector3(0.35, 0.55, 1.0), "lit": Vector3(0.26, 0.36, 0.62)})
			sheath = _fx_rect(under, "sheath", {"fire": RBMHeroFx.pal(RBMFxBook.COSMOSFIRE)})
		"blackhole":
			wave = wave_quad(back, VIOLET5, {"seed": 3.3, "gaps": .4})
			kit = boom_kit("burst_b", RBMFxBook.NOVAFIRE, RBMFxBook.NOVASMOKE, {"parent": mid, "seed": 7.0, "dust": false, "slab": "slab_slam", "rock": RBMFxBook.MOONROCK, "dust_pal": RBMFxBook.MOONDUST, "halo_col": Vector3(0.5, 0.42, 1.0), "lit": Vector3(0.55, 0.52, 1.0)})
			air = book_quad(mid, "air_b", RBMFxBook.NOVAFIRE, RBMFxBook.NOVASMOKE, {"seed": 8.0, "halo": 1.0, "halo_col": Vector3(0.5, 0.42, 1.0)})
			rift = _fx_rect(front, "rift", {"fire": RBMHeroFx.pal(RBMFxBook.ACCRETION)})
		"awakening":
			gal = Galaxy.new()
			gal.setup(back, null, 5.0)
			air = book_quad(back, "air_a", RBMFxBook.NOVAFIRE, RBMFxBook.NOVASMOKE, {"seed": 4.0, "halo": 1.0, "halo_col": Vector3(0.5, 0.42, 1.0)})
			kit = boom_kit("burst_b", RBMFxBook.NOVAFIRE, RBMFxBook.NOVASMOKE, {"seed": 12.0, "slab": "", "dust": false, "dust_pal": RBMFxBook.MOONDUST, "halo_col": Vector3(0.5, 0.42, 1.0), "lit": Vector3(0.5, 0.48, 1.0)})
			wave = wave_quad(back, VIOLET5, {"seed": 2.3, "gaps": .4})
			cosmos = Cosmos.new()
			cosmos.setup(back, top)
	pf = puff_layer(back, RBMFxBook.NOVAFIRE if kind in ["blackhole", "awakening"] else (RBMFxBook.COSMOSFIRE if kind == "planet" else RBMFxBook.ROCKETFIRE), RBMFxBook.MOONDUST)
	rk = rock_layer(back, RBMFxBook.MOONROCK, RBMFxBook.COSMOSFIRE if kind in ["planet", "blackhole", "awakening"] else RBMFxBook.ROCKETFIRE)
	if kind == "planet":
		for i in range(3):
			pieces.append(giant_quad(back if i != 1 else front, RBMFxBook.COSMOSFIRE, RBMFxBook.EARTHROCK))
	rk2 = rock_layer(front, RBMFxBook.EARTHROCK if kind == "planet" else (RBMFxBook.METAL if kind == "all" else RBMFxBook.MOONROCK), RBMFxBook.COSMOSFIRE if kind in ["planet", "blackhole", "awakening"] else RBMFxBook.ROCKETFIRE)
	if kind == "blackhole":
		pff = puff_layer(front, RBMFxBook.ACCRETION, RBMFxBook.GRAVDUST)
		hole = _fx_rect(front, "blackhole", {"fire": RBMHeroFx.pal(RBMFxBook.ACCRETION)})
	bu = batch(under)
	bs = batch(mid if kind == "blackhole" else back)
	b = batch(front)

func _step(t: float) -> void:
	for x in [shade, pf, rk, rk2, pff, bu, bs, b]:
		if x != null: x.reset()
	match kind:
		"single": _single(t)
		"all": _rocket(t)
		"planet": _planet(t)
		"blackhole": _hole(t)
		"awakening": _awaken(t)
	if kind != "awakening":
		_hit_accent(t - float(Timeline.IMPACTS[kind]))
	for x in [shade, pf, rk, rk2, pff, bu, bs, b]:
		if x != null: x.commit()

## 床に落ちる、ふちのやわらかい影（網点の代わりに段で薄くする）
func _shadow(p: Vector2, r: Vector2, power: float) -> void:
	if power <= 0.02: return
	for k in range(5):
		var q := 1.0 - k * 0.16
		var pts := 28
		for i in range(pts):
			var a0 := TAU * i / pts
			var a1 := TAU * (i + 1) / pts
			var c := Color(0.02, 0.025, 0.06, power * 0.24)
			shade.tri(p, p + Vector2(cos(a0) * r.x, sin(a0) * r.y) * q, p + Vector2(cos(a1) * r.x, sin(a1) * r.y) * q, c, c, c)

## 当たった味方の所に、技の属性の色の火の粉
func _hit_accent(a: float) -> void:
	for i in hits.size():
		flecks(b, hits[i], a, 0.5, 9, 300 + i * 13, 260.0, accent.lerp(Color.WHITE, 0.35), accent, 0.0, TAU, 120.0, 1.2)

## 冷えた煙の中に残る星（星雲に見えるように）
func _nebula_stars(o: Vector2, r: Vector2, a: float, from: float, to: float, n: int) -> void:
	if a < from or a > to: return
	var k := smoothstep(from, from + 0.35, a) * (1.0 - smoothstep(lerpf(from, to, 0.55), to, a))
	for i in range(n):
		var th := RBMHeroFx.r(i, 201) * TAU
		var q := sqrt(RBMHeroFx.r(i, 202))
		var p := (o + Vector2(cos(th) * r.x, sin(th) * r.y) * q).round()
		var tw := 0.45 + 0.55 * sin(a * (4.0 + 7.0 * RBMHeroFx.r(i, 203)) + i)
		var col := Color("#dfe6ff").lerp(Color("#ff9ee4"), RBMHeroFx.r(i, 204) * 0.7)
		col.a = clampf(k * tw, 0.0, 1.0)
		bs.dot_px(p, 1.0, col)
		if i % 11 == 0:
			col.a *= 0.5
			for off in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]: bs.dot_px(p + off, 1.0, col)

# --- ① 隕石 ---------------------------------------------------------------------

func _single(t: float) -> void:
	var a := t - 3.27
	var g := target
	if tail != null:
		tail.visible = false
	if t > 2.91 and t < 3.27:
		var p := (t - 2.91) / 0.36
		var entry := target + Vector2(61, -262) * unit
		var c := entry.lerp(target + Vector2(0, -7) * unit, pow(p, 1.7))
		var dir := (target - entry).normalized()
		show_flame(tail, c + dir * 6.0, dir, 0.78, t, {"heat": 1.15, "light": 0.9, "rate": 1.4})
		_shadow(g, Vector2(10 + 16 * p, 3 + 5 * p), p * 0.8)
		show_lights(light, [[g, 30.0, 60.0 + 90.0 * p, WARM, 0.9 * p * p]])
		return
	var out := 1.0 - smoothstep(2.5, 3.3, a)
	show_kit(kit, g, 1.75, a, {"life": 2.7, "dust": 1.35, "speed": 0.80, "start": 0.07, "kick": 0.18, "heat": 1.02, "cool": 0.75, "slab_unit": 0.82, "slab_speed": 1.0, "out": out, "dust_light": 0.8, "dust_flash": 3.0, "dust_life": 0.8})
	show_wave(wave, g + Vector2(0, 2), a, {"reach": 210.0, "speed": 4.6, "life": 0.60, "trail": 44.0, "lead": 2.4})
	debris(rk, pf, g, a, 26, 61, {"speed": 110.0, "up": 190.0, "grav": 210.0, "size": 12.0, "life": 2.9, "trail": 0.16, "trail_to": 0.42, "hot": 0.9, "glow": 0.5, "area": Vector2(24, 8), "shadow": shade})
	flecks(b, g + Vector2(0, -16), a, 0.9, 40, 17, 460.0, Color("#fff2c0"), Color("#ff7a24"), -PI * 0.5, PI * 1.25, 130.0, 1.4)
	if a >= 0.0:
		show_lights(light, [[g, 46.0, 230.0, WARM, 2.6 * exp(-2.3 * a)]], [[g, 20.0 + 300.0 * (1.0 - exp(-4.0 * a)), 0.8 * exp(-4.0 * a)]], {"wave_col": Vector3(1.0, 0.7, 0.4)})
	else:
		light.visible = false

# --- ② ロケット -----------------------------------------------------------------

func _rocket(t: float) -> void:
	var a := t - 3.25
	var g := target
	tail.visible = false
	if a < 0.0:
		var q := smoothstep(1.3, 3.2, t)
		if t > 1.3:
			_shadow(g, Vector2(18 + q * 72, 6 + q * 20), 0.35 + 0.55 * q)
		light.visible = false
		if t > 2.35:
			var p := (t - 2.35) / 0.90
			var bottom := lerpf(-20.0, target.y / unit, pow(p, 2.25)) * unit
			# 逆さに落ちてくるので、噴射の炎は上へ伸びる
			show_flame(tail, Vector2(g.x, bottom - 96.0 * unit), Vector2(0, 1), 0.92, t, {"heat": 1.2, "light": 1.0, "rate": 1.7, "stretch": Vector2(0.62, 1.25)})
			for i in range(18):
				var x := g.x + (RBMHeroFx.r(i, 3) - 0.5) * 96.0
				var yy := fposmod(RBMHeroFx.r(i, 4) * 300.0 + t * (900.0 + 500.0 * RBMHeroFx.r(i, 5)), 340.0) - 40.0
				if yy < bottom + 10.0:
					bu.line(Vector2(x, yy - 14.0 - 22.0 * RBMHeroFx.r(i, 6)), Vector2(x, yy), 1.0, Color(1.0, 0.75, 0.45, 0.0), Color(1.0, 0.85, 0.6, 0.42 * p))
			show_lights(light, [[g, 60.0, 90.0 + 170.0 * p, WARM, 1.3 * p * p]])
		return
	var out := 1.0 - smoothstep(2.3, 3.1, a)
	show_kit(kit2, g + Vector2(-66, 6), 2.15, a - 0.05, {"flare": 0.55, "life": 2.5, "speed": 0.82, "start": 0.05, "kick": 0.16, "heat": 0.98, "cool": 0.8})
	show_kit(kit, g + Vector2(10, 4), 3.0, a, {"flare": 0.75, "life": 2.9, "dust": 2.25, "speed": 0.80, "start": 0.07, "kick": 0.20, "heat": 1.04, "cool": 0.75, "slab_unit": 1.35, "slab_speed": 0.9, "out": out, "dust_light": 0.75, "dust_flash": 3.0, "dust_life": 0.8})
	show_wave(wave, g + Vector2(0, 4), a, {"reach": 420.0, "speed": 3.6, "life": 0.75, "trail": 80.0, "lead": 3.4})
	show_wave(wave2, g + Vector2(0, 4), a - 0.10, {"reach": 380.0, "speed": 2.6, "life": 1.05, "trail": 90.0, "lead": 2.0, "power": 0.8})
	debris(rk, pf, g, a, 40, 71, {"speed": 190.0, "up": 260.0, "grav": 230.0, "size": 15.0, "life": 2.8, "trail": 0.16, "trail_to": 0.42, "hot": 0.8, "glow": 0.5, "area": Vector2(60, 18), "shadow": shade})
	debris(rk2, null, g + Vector2(0, -20), a, 22, 131, {"speed": 230.0, "up": 300.0, "grav": 230.0, "size": 9.0, "life": 2.6, "hot": 0.0, "glow": 0.25, "area": Vector2(30, 10)})
	flecks(b, g + Vector2(0, -40), a, 1.1, 80, 27, 760.0, Color("#fff2c0"), Color("#ff7a24"), -PI * 0.5, PI * 1.4, 150.0, 1.5)
	show_lights(light, [[g, 90.0, 420.0, WARM, 3.0 * exp(-1.9 * a)]], [[g, 30.0 + 520.0 * (1.0 - exp(-3.0 * a)), 0.9 * exp(-3.0 * a)]], {"wave_col": Vector3(1.0, 0.7, 0.4)})

# --- ④ 地球が落ちてくる -----------------------------------------------------------

func _planet(t: float) -> void:
	var a := t - 4.15
	var g := target
	var press := smoothstep(0.95, 3.4, t) * (1.0 - smoothstep(4.15, 4.3, t))
	sheath.visible = false
	crack.visible = false
	var lights := []
	if a < 0.0:
		_shadow(g, Vector2(24 + press * 78, 7 + press * 23), press)
		# 落ちてくる重さで、当たる前から床がひび割れ、砂が外へ押し出される
		if t > 1.9:
			show_slab(crack, g, 1.0, {"speed": 0.0, "start": 0.19 * smoothstep(1.9, 4.15, t), "unit": 1.25, "heat": 0.35 * press, "lit": Color(0.3, 0.45, 1.0) * (0.25 * press)})
		if t > 2.5:
			for i in range(46):
				var life := 0.95
				var q := fposmod(RBMHeroFx.r(i, 5) + t * 0.75, 1.0)
				var born := t - q * life / 0.75 * 0.75
				var k := smoothstep(2.5, 4.0, born)
				if k <= 0.0: continue
				var an := RBMHeroFx.r(i, 6) * TAU
				var far := (34.0 + 110.0 * q) * (0.6 + 0.5 * k)
				var p := g + Vector2(cos(an) * far, sin(an) * far * 0.30 - 5.0 * q)
				book_puff(pf, p, (16.0 + 26.0 * q) * (0.6 + 0.6 * k), 0.28 + 0.70 * q, i, 0.0, 0.85, 1.0)
			for i in range(16):
				var k2 := smoothstep(2.3, 4.0, t)
				var an2 := RBMHeroFx.r(i, 16) * TAU
				var rr := 26.0 + 74.0 * RBMHeroFx.r(i, 17)
				var up := k2 * (6.0 + 26.0 * RBMHeroFx.r(i, 18)) + 2.0 * sin(t * 9.0 + i)
				book_rock(rk, g + Vector2(cos(an2) * rr, sin(an2) * rr * 0.30 - up * k2), 4.0 + 6.0 * RBMHeroFx.r(i, 19), i, RBMHeroFx.r(i, 20) + t * 0.35, 0.4, 0.0, 0.95, smoothstep(0.0, 0.25, k2))
		if t > 2.8:
			var p2 := (t - 2.8) / 1.35
			var c := Vector2(g.x / unit, lerpf(-144.0, g.y / unit - 116.0, pow(p2, 1.75))) * unit
			var rad := 117.0 * unit
			var h := rad * 4.4
			sheath.visible = true
			sheath.size = Vector2(rad * 3.1, h).round()
			sheath.position = (c - Vector2(sheath.size.x * 0.5, h * 0.70)).round()
			sp(sheath, {"size": sheath.size, "radius": rad, "cy": 0.70, "t": t, "power": smoothstep(0.0, 0.35, p2)})
			lights.append([g, 60.0, 120.0 + 200.0 * p2, COLD, 1.7 * p2 * p2])
		show_lights(light, lights)
		return
	var out := 1.0 - smoothstep(2.4, 3.2, a)
	show_book(air, g + Vector2(6, -124), 2.0, a - 0.04, {"speed": 0.85, "start": 0.05, "kick": 0.16, "heat": 0.92 - 0.75 * smoothstep(0.5, 1.7, a), "erode": smoothstep(0.9, 2.5, a), "light": 0.95})
	show_kit(kit2, g + Vector2(-78, 4), 2.3, a - 0.05, {"life": 2.6, "speed": 0.80, "start": 0.05, "kick": 0.16, "heat": 0.92, "cool": 0.8})
	show_kit(kit, g + Vector2(14, 4), 3.15, a, {"life": 3.0, "dust": 2.3, "speed": 0.78, "start": 0.07, "kick": 0.20, "heat": 1.12, "cool": 0.85, "slab_unit": 1.45, "slab_speed": 0.9, "out": out, "dust_heat": 0.3, "dust_light": 0.7, "dust_flash": 3.0, "dust_life": 0.8})
	show_wave(wave, g + Vector2(0, 4), a, {"reach": 470.0, "speed": 3.4, "life": 0.85, "trail": 90.0, "lead": 3.6})
	show_wave(wave2, g + Vector2(0, 4), a - 0.12, {"reach": 420.0, "speed": 2.4, "life": 1.1, "trail": 100.0, "lead": 2.0, "power": 0.8})
	debris(rk, pf, g, a, 34, 81, {"speed": 200.0, "up": 250.0, "grav": 220.0, "size": 14.0, "life": 2.9, "trail": 0.16, "trail_to": 0.42, "hot": 0.7, "glow": 0.4, "area": Vector2(60, 18), "shadow": shade})
	debris(rk2, null, g + Vector2(0, -40), a, 40, 141, {"speed": 230.0, "up": 290.0, "grav": 215.0, "size": 14.0, "life": 2.9, "hot": 0.8, "glow": 0.35, "area": Vector2(56, 20)})
	# 砕けた星の大きなかけら
	for i in range(3):
		var dly := 0.02
		var aa := a - dly
		var vx: float = [-118.0, 74.0, 176.0][i]
		var vy: float = [232.0, 176.0, 262.0][i]
		var r0: float = [23.0, 30.0, 18.0][i]
		var y := -46.0 - vy * aa + 0.5 * 205.0 * aa * aa
		var pc := g + Vector2(vx * aa * 1.1, y)
		var gone := smoothstep(1.9, 2.3, aa)
		if aa > 0.0 and gone < 1.0 and y < 40.0:
			show_giant(pieces[i], pc, r0 * smoothstep(0.0, 0.08, aa) , fposmod(0.17 * i + aa * (0.32 + 0.1 * i), 1.0), {"heat": 0.75 * (1.0 - smoothstep(0.2, 1.4, aa)), "light": 1.0, "fade": 1.0 - gone})
			for j in range(10):
				var tb := aa - j * 0.045
				if tb < 0.02 or tb > 0.55: continue
				var pp := g + Vector2(vx * tb * 1.1, -46.0 - vy * tb + 0.5 * 205.0 * tb * tb)
				book_puff(pf, pp + Vector2(RBMHeroFx.r(j, i) - 0.5, RBMHeroFx.r(j, i + 4) - 0.5) * r0 * 0.5, r0 * (1.5 + 0.09 * j), 0.10 + j / 14.0, i * 5 + j, 1.1 - 1.2 * tb, 0.9)
		else:
			(pieces[i] as ColorRect).visible = false
	flecks(b, g + Vector2(0, -44), a, 1.2, 90, 37, 820.0, Color("#f2fbff"), Color("#4f8cff"), -PI * 0.5, PI * 1.5, 140.0, 1.5)
	show_lights(light, [[g, 100.0, 460.0, COLD, 3.0 * exp(-1.7 * a)]], [[g, 30.0 + 560.0 * (1.0 - exp(-2.8 * a)), 0.9 * exp(-2.8 * a)]], {"wave_col": Vector3(0.5, 0.75, 1.0)})

# --- ⑤ ブラックホール -------------------------------------------------------------

func _hole(t: float) -> void:
	var a := t - 5.12
	var c := center
	var g := Vector2(center.x, target.y)
	# 裂け目
	rift.visible = t >= 1.15 and t < 2.42
	if rift.visible:
		var opening := smoothstep(1.15, 1.8, t)
		var fold := smoothstep(1.95, 2.38, t)
		var hh := (5.0 + 71.0 * opening) * pow(1.0 - fold, 1.15) * unit
		var ww := (0.8 + 7.4 * opening) * (1.0 - fold) * unit
		rift.size = Vector2(150, 190)
		rift.position = (c - rift.size * 0.5).round()
		sp(rift, {"size": rift.size, "h": maxf(hh, 1.0), "wid": maxf(ww, 0.4), "t": t, "glow": smoothstep(1.15, 1.45, t) * (0.9 + 0.5 * fold)})
	var r := Timeline.radius(t) * unit
	var lights := []
	hole.visible = r > 0.8 and a < 0.0
	if hole.visible:
		var gather := smoothstep(4.12, 5.05, t)
		hole.size = (Vector2(r * 8.4, r * 6.2) + Vector2(60, 60)).round()
		hole.position = (c - hole.size * 0.5).round()
		sp(hole, {"size": hole.size, "r0": r, "t": t * 1.0 + pow(maxf(0.0, t - 4.1), 2.0) * 2.0, "power": smoothstep(2.25, 2.75, t) * (0.95 + 0.55 * gather), "outer": 3.4 + 0.5 * gather})
		lights.append([g, 60.0, 90.0 + r * 3.0, VIOLET, 0.9 * smoothstep(2.3, 3.2, t) + 0.8 * gather])
	# 吸いこまれる砂と石。床から浮き、回りながら中心へ落ちていく
	if t > 2.42 and t < 5.12:
		var force := Timeline.pull(t)
		var on := smoothstep(2.42, 3.1, t)
		for i in range(84):
			var rate := 0.42 + 0.30 * RBMHeroFx.r(i, 41) + 0.5 * force
			var u := fposmod(RBMHeroFx.r(i, 42) + (t - 2.42) * rate, 1.0)
			var born := t - u / rate
			if born < 2.30: continue
			var far := (70.0 + 120.0 * RBMHeroFx.r(i, 43)) * pow(1.0 - u, 0.8) + r * 0.7
			var an := RBMHeroFx.r(i, 44) * TAU + 4.4 * pow(u, 1.6) + t * 0.5
			var flat := lerpf(0.42, 0.24, u)
			var p := c + Vector2(cos(an) * far, sin(an) * far * flat).rotated(-0.16) + Vector2(0, (1.0 - u) * (g.y - c.y) * 0.85)
			book_puff(pff, p, lerpf(24.0, 7.0, u) * (0.6 + 0.4 * on), 0.42 + 0.40 * (1.0 - u), i, 1.7 * smoothstep(0.40, 0.90, u), 0.9, smoothstep(0.0, 0.18, u) * on)
		for i in range(30):
			var rate2 := 0.30 + 0.22 * RBMHeroFx.r(i, 51) + 0.45 * force
			var u2 := fposmod(RBMHeroFx.r(i, 52) + (t - 2.42) * rate2, 1.0)
			if t - u2 / rate2 < 2.30: continue
			var far2 := (90.0 + 130.0 * RBMHeroFx.r(i, 53)) * pow(1.0 - u2, 0.9) + r * 0.6
			var an2 := RBMHeroFx.r(i, 54) * TAU + 3.6 * pow(u2, 1.7)
			var p2 := c + Vector2(cos(an2) * far2, sin(an2) * far2 * lerpf(0.42, 0.24, u2)).rotated(-0.16) + Vector2(0, (1.0 - u2) * (g.y - c.y) * 0.9)
			book_rock(rk2, p2, (5.0 + 8.0 * pow(RBMHeroFx.r(i, 55), 2.0)) * (1.0 - 0.6 * u2 * u2), i, RBMHeroFx.r(i, 56) + t * (0.6 + 1.4 * u2), 0.6 + 0.4 * u2, 0.9 * smoothstep(0.6, 1.0, u2), 1.0, smoothstep(0.0, 0.15, u2))
	if t > 2.42 and t < 5.12:
		var f2 := Timeline.pull(t)
		for i in range(90):
			var rate3 := 0.55 + 0.45 * RBMHeroFx.r(i, 61) + 0.7 * f2
			var u3 := fposmod(RBMHeroFx.r(i, 62) + (t - 2.42) * rate3, 1.0)
			if t - u3 / rate3 < 2.30: continue
			var pts: Array[Vector2] = []
			for j in range(4):
				var uu := maxf(0.0, u3 - j * (0.022 + 0.020 * u3))
				var fr := (80.0 + 130.0 * RBMHeroFx.r(i, 63)) * pow(1.0 - uu, 0.85) + r * 1.05
				var an3 := RBMHeroFx.r(i, 64) * TAU + 5.0 * pow(uu, 1.7)
				pts.append(c + Vector2(cos(an3) * fr, sin(an3) * fr * lerpf(0.42, 0.22, uu)).rotated(-0.16) + Vector2(0, (1.0 - uu) * (g.y - c.y) * 0.7))
			var al := sin(u3 * PI) * smoothstep(2.42, 3.0, t)
			for j in range(3):
				b.line(pts[j + 1], pts[j], 1.0, Color(0.52, 0.44, 1.0, al * (0.55 - 0.18 * (j + 1))), Color(0.80, 0.82, 1.0, al * (0.80 - 0.24 * j)))
	if a < 0.0:
		show_lights(light, lights)
		return
	# つぶれきって、はじける
	var out := 1.0 - smoothstep(1.2, 1.9, a)
	show_book(air, c, 2.55, a, {"speed": 1.0, "start": 0.07, "kick": 0.20, "heat": 1.14 - 0.92 * smoothstep(0.08, 0.95, a), "erode": smoothstep(0.65, 1.6, a), "light": 0.95})
	show_kit(kit, g + Vector2(0, 6), 2.3, a - 0.03, {"life": 1.75, "dust": 2.1, "speed": 1.0, "start": 0.05, "kick": 0.16, "heat": 1.15, "cool": 0.9, "slab_unit": 1.25, "slab_speed": 1.1, "out": out, "dust_heat": 0.3, "dust_light": 0.66, "dust_flash": 3.0, "dust_life": 0.75})
	_nebula_stars(c + Vector2(0, -10.0 - 20.0 * a), Vector2(128, 96) * (0.5 + 0.6 * RBMHeroFx.burst(a, 3.4)), a, 0.2, 1.5, 120)
	show_wave(wave, g + Vector2(0, 4), a, {"reach": 430.0, "speed": 3.8, "life": 0.72, "trail": 80.0, "lead": 3.2})
	debris(rk2, null, c + Vector2(0, 8), a, 44, 151, {"speed": 270.0, "up": 210.0, "grav": 230.0, "size": 12.0, "life": 1.9, "hot": 0.35, "glow": 0.12, "area": Vector2(26, 14), "y0": 30.0})
	flecks(b, c, a, 1.0, 90, 47, 820.0, Color("#ffffff"), Color("#8a78ff"), 0.0, TAU, 60.0, 1.5)
	show_lights(light, [[g, 80.0, 400.0, VIOLET, 1.9 * exp(-2.2 * a)]], [[g, 30.0 + 520.0 * (1.0 - exp(-3.2 * a)), 0.9 * exp(-3.2 * a)]], {"wave_col": Vector3(0.7, 0.65, 1.0)})

# --- ③ 覚醒「銀河をまとう」 ---------------------------------------------------------

func _awaken(t: float) -> void:
	var a := t - 6.45
	var c := home + Vector2(0, -40)
	var build := smoothstep(0.9, 4.2, t)
	var pull := smoothstep(4.6, 6.40, t)
	galaxy_phase = 0.55 * t + 0.55 * pow(maxf(0.0, t - 2.6), 1.7) * (1.0 - smoothstep(6.45, 6.46, t)) + (0.55 * pow(3.85, 1.7) if a >= 0.0 else 0.0)
	var lights := []
	if a < 0.0:
		# 集まる: 大きな銀河が開き、回りながら体へ縮んでいく
		var rad := lerpf(120.0, 292.0, build) * (1.0 - 0.80 * pow(pull, 1.6))
		gal.show(c, rad, 0.30, -0.13, galaxy_phase, build * (0.86 + 0.6 * pull), 150, 9.0, 0.5 + 1.0 * pull)
		var on := smoothstep(3.4, 6.2, t)
		cosmos.show(home, "pre_02", t, galaxy_phase, {"gas": 1.15 * smoothstep(3.0, 4.2, t) + 0.25 * pull, "rise": smoothstep(3.0, 6.1, t), "disc": 0.9 * on, "stars": 26, "climb": on, "ground": 0.42 * smoothstep(2.6, 4.6, t)})
		lights.append([home, 40.0, 130.0 + 110.0 * build, VIOLET, 0.65 * build + 1.2 * pull])
		show_lights(light, lights)
		# 重さが消えて、足元の石と砂が浮き上がる
		for i in range(34):
			var k := smoothstep(1.4 + 1.6 * RBMHeroFx.r(i, 21), 5.2, t)
			if k <= 0.0: continue
			var sx := (RBMHeroFx.r(i, 22) - 0.5) * 250.0
			var sy := (RBMHeroFx.r(i, 23) - 0.4) * 52.0
			var spin_in := pow(pull, 2.0)
			var p := home + Vector2(sx, sy) * (1.0 - 0.75 * spin_in) + Vector2(3.0 * sin(t * 1.3 + i), -k * (14.0 + 86.0 * RBMHeroFx.r(i, 24)) + 2.0 * sin(t * 1.9 + i * 2.0))
			book_rock(rk if sy < 6.0 else rk2, p, (4.0 + 8.0 * pow(RBMHeroFx.r(i, 25), 2.0)) * (1.0 - 0.7 * spin_in), i, RBMHeroFx.r(i, 26) + t * (0.12 + 0.2 * RBMHeroFx.r(i, 27)), 0.5, 0.5 * pull, 1.0, smoothstep(0.0, 0.15, k))
		# 光の粒が弧を描いて体へ
		for i in range(70):
			var rate := 0.42 + 0.35 * RBMHeroFx.r(i, 31)
			var u := fposmod(RBMHeroFx.r(i, 32) + t * rate, 1.0)
			var s := smoothstep(2.8, 5.6, t) * sin(u * PI)
			if s <= 0.02: continue
			var an := RBMHeroFx.r(i, 33) * TAU + 1.5 * u
			var far := 250.0 * pow(1.0 - u, 1.5) + 12.0
			var p0 := c + Vector2(cos(an) * far, sin(an) * far * 0.42)
			var far2 := 250.0 * pow(1.0 - maxf(0.0, u - 0.045), 1.5) + 12.0
			var p1 := c + Vector2(cos(an - 0.07) * far2, sin(an - 0.07) * far2 * 0.42)
			b.line(p1, p0, 1.0, Color(0.6, 0.55, 1.0, 0.0), Color(0.86, 0.88, 1.0, 0.8 * s))
		return
	gal.hide()
	var settle := smoothstep(0.0, 0.9, a)
	cosmos.show(home, "00", t, galaxy_phase, {"gas": 1.0 + 0.75 * exp(-1.9 * a), "radius": lerpf(150.0, 62.0, settle), "disc": 0.9 + 0.5 * exp(-2.0 * a), "core": 0.6 * exp(-1.4 * a)})
	show_book(air, c, 2.55, a, {"speed": 0.85, "start": 0.07, "kick": 0.20, "heat": 1.14 - 0.92 * smoothstep(0.08, 1.2, a), "erode": smoothstep(0.8, 2.4, a), "light": 0.95})
	show_kit(kit, home + Vector2(0, 4), 2.0, a - 0.02, {"life": 1.9, "dust": 2.0, "speed": 0.9, "start": 0.05, "kick": 0.16, "heat": 1.18, "cool": 0.9, "dust_heat": 0.3, "dust_light": 0.62, "dust_flash": 3.0, "dust_life": 0.72})
	_nebula_stars(c + Vector2(0, -24.0 - 16.0 * a), Vector2(118, 92) * (0.5 + 0.6 * RBMHeroFx.burst(a, 3.0)), a, 0.25, 2.3, 120)
	show_wave(wave, home + Vector2(0, 2), a, {"reach": 520.0, "speed": 3.0, "life": 0.95, "trail": 100.0, "lead": 3.4})
	debris(rk2, pf, home, a, 36, 161, {"speed": 230.0, "up": 210.0, "grav": 170.0, "size": 11.0, "life": 3.0, "trail": 0.0, "hot": 0.35, "glow": 0.12, "area": Vector2(40, 14), "y0": 22.0})
	flecks(b, c, a, 1.6, 110, 57, 760.0, Color("#ffffff"), Color("#8a78ff"), 0.0, TAU, 16.0, 1.5)
	show_lights(light, [[home, 70.0, 400.0, VIOLET, 2.0 * exp(-1.7 * a) + 0.35 * (1.0 - smoothstep(1.5, 3.6, a))]], [[home, 30.0 + 600.0 * (1.0 - exp(-2.6 * a)), 0.9 * exp(-2.6 * a)]], {"wave_col": Vector3(0.7, 0.65, 1.0)})
