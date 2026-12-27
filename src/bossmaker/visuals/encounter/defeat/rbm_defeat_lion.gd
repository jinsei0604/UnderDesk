extends "res://src/bossmaker/visuals/encounter/rbm_defeat_key_base.gd"
## 金環の聖獣／日蝕の獅皇の撃破（2026-12-26 エフェクトだけ作り直した。流れ・時刻・音は 2026-11-13 に採用したものと同じ。
## 2026-12-27 ユーザーの希望で、残る剣だけは前の絵のまま＝RBMLionFxBase.draw_sword）。
## 覚醒前: 背に金環日食 → 上から両側へ欠け、輪のかけらが金の塊になって草地へ落ちて弾む → 聖獣は上から光に燃え、輪へ還る
##   → 最後のひとかけらが剣になって草地へ突き立ち、陽だまりに残る。
## 覚醒後: 深紅の光冠が燃え上がり、欠けるたびに黒い太陽の炎が爆ぜる → 最後のかけらが消えた瞬間に大爆発 → 煙の中へ大剣が空から落ちて残る。

const T := {"ring": 0.0, "full": 0.45, "wane": 0.70, "melt": 0.95, "last": 2.25, "sword": 2.30, "stab": 2.48, "gone": 2.55, "end": 3.10}
const TA := {"ring": 0.0, "full": 0.40, "flare": 0.55, "wane": 0.85, "melt": 1.05, "last": 2.35, "burst": 2.42, "gone": 2.50, "sword": 2.85, "stab": 3.05, "end": 3.75}
const SOUNDS := ["game:lion/defeat", "game:lion/defeat_awakened"]
const VFX_PATHS := ["res://assets_bossmaker/battle/lion/motion/awaken/02.png", "res://assets_bossmaker/battle/lion/motion/post_all/01.png", "res://assets_bossmaker/battle/lion/aura_fields/post_all_1.res", "res://src/bossmaker/visuals/lion/shaders/eclipse.gdshader"]
const CORONA_GOLD := ["#4a3412", "#7a5418", "#b07a20", "#e0a83a", "#ffd27a", "#fff1c8"]
const GOLDROCK := ["#3a2208", "#6a4210", "#a0681a", "#d2942c", "#f2c04e", "#ffe08c", "#fff6d2"]
const EMBERROCK := ["#0a0506", "#1a0b0b", "#321210", "#541c14", "#7e2c1a", "#ac4a24", "#dc7a3a"]
const PULSE := 0.3
var lx: RBMLionFxBase
var aw := false
var tt := {}
var fire: Array = []
var haze: Array = []
var hot := Color("#fff6dc")
var warm := Color("#ffc860")

func duration() -> float:
	return float((TA if asset.ends_with("_awakened") else T).end)

func prepare() -> void:
	aw = asset.ends_with("_awakened")
	tt = TA if aw else T
	set_key(RBMLionMotion.pose_path("post_all", 1) if aw else RBMLionMotion.pose_path("awaken", 2), RBMLionMotion.ORIGIN)
	aura_pose = ["post_all", 1]
	fire = RBMFxBook.BLACKSUN if aw else RBMFxBook.SOLAR
	haze = RBMFxBook.BLACKSUN_SMOKE if aw else RBMFxBook.SOLAR_HAZE
	if aw:
		hot = Color("#ffe2b0")
		warm = Color("#ff6a30")
	blow = {"hot": hot, "cool": warm, "light": Color(1.0, 0.55, 0.32) if aw else Color(1.0, 0.86, 0.52), "chips": [], "count": 0, "size": 0.0, "dust": RBMFxBook.MEADOW, "spark": 26, "glare": 0.70}

func begin() -> void:
	super.begin()
	p.sfx.play("game:lion/defeat_awakened" if aw else "game:lion/defeat", 1.0)

func center() -> Vector2:
	return ground() + Vector2(14, -88 if aw else -84)

func radius() -> float:
	return 58.0 if aw else 46.0

func tip() -> Vector2:
	return ground() + Vector2(3, 4)

func build(f: RBMHeroFxBase) -> void:
	lx = RBMLionFxBase.new()
	f.add_child(lx)
	if aw:
		add_aura(f, RBMLionSunAura.new())
	f.parts["crown"] = f.book_quad(f.back, "air_a", fire, haze, {"seed": 8.0, "halo": 0.8, "halo_col": Vector3(1.0, 0.35, 0.1)})
	f.parts["eclipse"] = lx.pquad(f.back, Rect2(0, 0, 10, 10), "eclipse", {"pal": RBMHeroFx.pal(CORONA_GOLD), "seed": 6.4})
	f.parts["kit"] = f.boom_kit("burst_a" if aw else "burst_b", fire, haze, {"seed": 6.0, "slab": "slab_slam" if aw else "slab_up", "rock": RBMFxBook.MEADOW, "dust_pal": RBMFxBook.MEADOW, "flip": true, "halo_col": Vector3(1.0, 0.35, 0.1) if aw else Vector3(1.0, 0.75, 0.3), "lit": Vector3(1.0, 0.45, 0.16) if aw else Vector3(1.0, 0.82, 0.42)})
	if aw:
		f.parts["plume"] = f.book_quad(f.back, "column_back", fire, haze, {"seed": 3.0, "halo": 0.7, "halo_col": Vector3(1.0, 0.35, 0.1)})
		f.parts["land"] = f.boom_kit("splash_b", fire, haze, {"seed": 4.0, "slab": "slab_up", "rock": RBMFxBook.MEADOW, "dust_pal": RBMFxBook.MEADOW, "halo_col": Vector3(1.0, 0.35, 0.1), "lit": Vector3(1.0, 0.45, 0.16)})
	f.parts["wave"] = f.wave_quad(f.back, ["#30100c", "#7a2010", "#d2581c", "#ffa44a", "#fff0c4"] if aw else ["#5a4a1a", "#a07a28", "#e2b04a", "#ffdf92", "#fffbe6"], {"seed": 4.0, "gaps": 0.5})
	f.parts["puffs"] = f.live(f.puff_layer(f.back, fire, haze))
	f.parts["rocks"] = f.live(f.rock_layer(f.front, EMBERROCK if aw else GOLDROCK, fire))
	f.parts["motes"] = f.live(f.pixel_batch(f.front))
	f.parts["tail"] = f.book_quad(f.front, "flame", fire, haze, {"seed": 7.0, "halo": 0.8, "halo_col": Vector3(1.0, 0.35, 0.1) if aw else Vector3(1.0, 0.78, 0.36)})
	f.parts["sword_glow"] = f.live(f.batch(f.front))
	f.parts["sword"] = f.live(f.batch(f.front, false))
	f.parts["pops"] = []
	if aw:
		for i in range(4):
			f.parts["pops"].append(f.pop_quad(f.front, i, fire, haze, {"halo_col": Vector3(1.0, 0.35, 0.1)}))
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func wane_at(t: float) -> float:
	var u := RBMHeroFx.ramp(t, float(tt.wane), float(tt.last))
	return u * u * (3.0 - 2.0 * u)

func act(t: float, _dt: float) -> void:
	bs.foot = stand() + Vector2(sin(t * 58.0), 0).snapped(Vector2.ONE) * 2.0 * (1.0 if t > float(tt.wane) and t < float(tt.melt) + 0.5 else 0.0)
	# 上から光に燃えてほどける
	var u := RBMHeroFx.ramp(t, float(tt.melt), float(tt.gone) - 0.06)
	body["pal"] = hexes(["#fffbe6", "#ffd45c", "#e8942a", "#8a4a14", "#3c1c0a"] if not aw else ["#fff0c4", "#ff9a34", "#c83c14", "#4a1410", "#140808"])
	burn_down(u)
	body["widths"] = Vector4(0.014, 0.036, 0.075, 0.20)
	body["heat"] = 0.34 * smoothstep(float(tt.full), float(tt.melt), t)
	body["heat_low"] = 0.0
	body["heat_col"] = Vector3(1.5, 0.62, 0.34) if aw else Vector3(1.5, 1.18, 0.66)
	aura_power = (1.0 + 0.6 * RBMHeroFx.env(t, float(tt.full), float(tt.full) + 0.2, float(tt.melt), float(tt.melt) + 0.3)) * (1.0 - smoothstep(float(tt.melt) + 0.02, float(tt.melt) + 0.40, t))
	gone = u >= 1.0
	var s := t - float(tt.stab)
	p.at(float(tt.stab), "stab", func(): p.camera.shake(6 if aw else 3, 0.25))
	if aw:
		p.at(float(tt.burst), "burst", func(): p.camera.shake(9, 0.5))

func burn_y(t: float) -> float:
	return burn_line(RBMHeroFx.ramp(t, float(tt.melt), float(tt.gone) - 0.06))

func step_blow(f: RBMHeroFxBase, _a: float) -> void:
	pass

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := ground()
	var c := center()
	var r := radius()
	var b: RBMHeroFxBatch = f.parts["add"]
	var appear := RBMHeroFx.ramp(t, float(tt.ring), float(tt.full))
	var wane := wane_at(t)
	var last := t - float(tt.last)
	var flare := RBMHeroFx.env(t, 0.55, 0.63, 0.80, 1.25) if aw else 0.0
	var light := Color(1.0, 0.42, 0.20) if aw else Color(1.0, 0.80, 0.42)
	if aw:
		f.view["dim"] = RBMHeroFx.key(t, [[0.0, 0.30], [tt.full, 0.60], [tt.last, 0.66], [float(tt.burst) + 0.06, 0.16], [float(tt.burst) + 0.5, 0.42], [tt.stab, 0.38], [tt.end, 0.0]])
		f.view["dim_col"] = Color(0.05, 0.0, 0.02)
	else:
		f.view["dim"] = RBMHeroFx.key(t, [[0.0, 0.24], [tt.full, 0.48], [tt.last, 0.52], [tt.gone, 0.22], [tt.end, 0.0]])
		f.view["dim_col"] = Color(0.03, 0.02, 0.05)
	# 金環日食（ユーザーの案のまま。上から両側へ欠ける）
	var fade := appear * (1.0 - RBMHeroFx.ramp(last, 0.05 if aw else 0.12, 0.12 if aw else 0.3))
	if fade > 0.0:
		var corona := (24.0 if aw else 20.0) + (14.0 if aw else 12.0) * appear * (1.0 - wane) + 12.0 * flare
		lx.show_eclipse(f.parts["eclipse"], c, r + 4.0 * flare, corona, {"flow": t * (1.1 if aw else 0.8), "power": 0.6 + 0.4 * appear + 0.5 * flare, "fade": fade, "sun_fill": 1.0, "moon_k": 0.84, "wane": wane, "disc_fade": 1.0 - smoothstep(0.15, 0.80, wane), "cut_rag": 1.0, "dread": 1.0 if aw else 0.0, "rim": 1.0, "sun_col": Vector3(1.0, 0.42, 0.26) if aw else Vector3(1.0, 0.86, 0.5)})
	else:
		(f.parts["eclipse"] as ColorRect).visible = false
	# 輪の光が床へ落ちる
	var shine := appear * (1.0 - 0.75 * wane) * (1.0 - RBMHeroFx.ramp(last, 0.0, 0.15))
	f.lamp(g + Vector2(8, 4), 40.0, 230.0, light, (0.46 + 0.30 * flare) * shine)
	ally_glow(f, light.lightened(0.3), 0.6 * shine)
	_pieces(f, g, c, r, t, wane, b)
	_melt(f, g, c, r, t, b)
	if aw:
		_dread(f, g, c, r, t, flare, b)
	_sword(f, g, c, r, t, b, light)

## 欠けた輪のかけら: 塊のまま落ち、草地で弾んで転がり、光を失って消える
func _pieces(f: RBMHeroFxBase, g: Vector2, c: Vector2, r: float, t: float, _wane: float, b: RBMHeroFxBatch) -> void:
	var rk: RBMFxSprites = f.parts["rocks"]
	var pf: RBMFxSprites = f.parts["puffs"]
	var n := 46 if aw else 34
	for i in range(n):
		var born := lerpf(float(tt.wane) + 0.02, float(tt.last) - 0.05, (i + 0.5) / n)
		var a := t - born
		if a <= 0.0 or a > 1.7:
			continue
		var side := -1.0 if i % 2 == 0 else 1.0
		var ang := wane_at(born) * PI
		var from := c + Vector2(sin(ang) * side, -cos(ang)) * r * 0.92 + Vector2(n1(i, 11) - 0.5, n1(i, 12) - 0.5) * 7.0
		var fy := g.y - 8.0 + 26.0 * n1(i, 13)
		var s: Array = f._fly(a, 26.0 * n1(i, 14), 430.0, maxf(fy - from.y, 1.0))
		var x := from.x + side * (10.0 + 26.0 * n1(i, 15)) * minf(float(s[1]), 1.2)
		var pos := Vector2(x, fy - float(s[0]))
		var size_ := (6.5 if aw else 5.5) + 5.0 * n1(i, 16)
		var out := 1.0 - smoothstep(1.15, 1.7, a)
		f.book_rock(rk, pos, size_, i, float(s[2]) * 0.5 + 4.0 * n1(i, 17), 0.6, 0.9 * exp(-1.6 * a) + 0.25, 1.15, out)
		var land := a - float(s[3])
		if land < 0.0:
			var tail_ := (30.0 if aw else 16.0) * minf(a * 4.0, 1.0)
			b.line(pos + Vector2(-side * 2.0, -tail_), pos, 3.0 if aw else 2.0, Color(warm, 0.0), Color(warm, 0.70 if aw else 0.55))
			b.line(pos + Vector2(-side, -tail_ * 0.55), pos, 1.0, Color(hot, 0.0), Color(hot, 0.75))
		elif land < 0.30:
			f.flecks(b, Vector2(x, fy), land, 0.28, 6, 500 + i * 9, 130.0, hot, warm, -PI * 0.5, 2.2, 240.0, 1.1)
			f.book_puff(pf, Vector2(x, fy - 1.0 - 8.0 * land), 8.0 + 26.0 * land, 0.25 + 2.2 * land, i, 0.4, 1.0, 0.55)
			f.lamp(Vector2(x, fy), 6.0, 34.0, warm, 0.55 * exp(-10.0 * land))
		elif i % 3 == 0 and out > 0.2 and int((t + i * 0.17) * 9.0) % 6 == 0:
			f.twinkle(b, pos + Vector2(-1, -2), 4.5, Color(hot, out))
	# 欠けている縁: 熱い火花
	if t >= float(tt.wane) and t < float(tt.last):
		var ang2 := wane_at(t) * PI
		for side in [-1.0, 1.0]:
			var e := c + Vector2(sin(ang2) * side, -cos(ang2)) * r * 0.92
			f.twinkle(b, e, 8.0 + 3.0 * sin(t * 31.0 + side), Color(hot, 0.95))
			f.embers(b, Rect2(e.x - 7, e.y - 8, 14, 14), t, 10, 41 + int(side), 46.0, warm, 1.0, 1.6, 5.0)

## 聖獣がほどけた光: 燃えている高さから生まれ、輪の残っている下の弧へ渦を巻いて還る
func _melt(f: RBMHeroFxBase, g: Vector2, c: Vector2, r: float, t: float, b: RBMHeroFxBatch) -> void:
	var m: RBMHeroFxBatch = f.parts["motes"]
	var pf: RBMFxSprites = f.parts["puffs"]
	var t0 := float(tt.melt)
	var t1 := float(tt.gone) - 0.10
	if t < t0:
		return
	for i in range(150):
		var born := lerpf(t0, t1, n1(i, 31))
		var a := t - born
		var life := 0.55 + 0.35 * n1(i, 32)
		var u := a / life
		if u <= 0.0 or u >= 1.0:
			continue
		var y := burn_y(born) + 6.0 * n1(i, 33)
		var x := g.x + (n1(i, 34) - 0.5) * (92.0 if aw else 84.0)
		var th := PI * (0.12 + 0.76 * n1(i, 35))
		var goal := c + Vector2(cos(th), sin(th)) * r * 0.92
		var k := u * u * (3.0 - 2.0 * u)
		var from := Vector2(x, y)
		var bend := Vector2((x - g.x) * 0.55, -8.0)
		var pos := from.lerp(goal, k) + bend * sin(PI * k)
		var k2 := maxf(0.0, k - 0.07)
		var tail := from.lerp(goal, k2) + bend * sin(PI * k2)
		var al := smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.86, 1.0, u))
		m.line(tail, pos, 1.6 if i % 4 != 0 else 2.4, Color(warm, 0.0), Color(hot, al))
		if i % 5 == 0:
			m.dot_px(pos, 1.4, Color(1, 1, 1, al))
		if i % 7 == 0 and not aw:
			f.fire_puff(pf, from + Vector2(0, -18.0 * u), 16.0 + 10.0 * n1(i, 36), 0.12 + 0.42 * u, i, 1.1 - u, 1.0, 0.8 * (1.0 - u))
	if t < t1 + 0.1:
		var y2 := burn_y(t)
		f.embers(b, Rect2(g.x - 44, y2 - 6, 88, 10), t, 26, 57, 70.0, warm, 0.9, 1.8, 6.0)

## 覚醒後だけ: 光冠の燃え上がり・欠けるたびの爆ぜ・最後の大爆発
func _dread(f: RBMHeroFxBase, g: Vector2, c: Vector2, r: float, t: float, flare: float, b: RBMHeroFxBatch) -> void:
	var af := t - 0.55
	f.show_book(f.parts["crown"], c, 1.30, af, {"speed": 1.35, "start": 0.05, "kick": 0.10, "erode": smoothstep(0.12, 0.55, af), "light": 1.0, "heat": 1.0})
	if af >= 0.0 and af < 0.7:
		for k in range(12):
			var d := Vector2.from_angle(TAU * k / 12.0 + 0.2)
			f.flecks(b, c + d * r, af, 0.55, 6, 71 + k * 3, 300.0, hot, warm, d.angle(), 0.8, 60.0, 1.7)
		f.view["shake"] += f.hit_shake(af, 7.0, 80.0, 0.35)
	for k in range(4):
		var pa := t - (float(tt.wane) + 0.12 + k * 0.34)
		var side := -1.0 if k % 2 == 0 else 1.0
		var ang := wane_at(float(tt.wane) + 0.12 + k * 0.34) * PI
		var e := c + Vector2(sin(ang) * side, -cos(ang)) * r * 0.95
		f.show_pop(f.parts["pops"][k], e, 0.27 + 0.03 * k, pa, {"life": 0.55})
		if pa >= 0.0 and pa < 0.4:
			f.flecks(b, e, pa, 0.4, 14, 91 + k * 7, 260.0, hot, warm, side * 0.4 - (PI if side < 0 else 0.0), 1.8, 200.0, 1.5)
			f.lamp(Vector2(e.x, g.y), g.y - e.y, 150.0, Color(1.0, 0.42, 0.2), 0.5 * exp(-9.0 * pa))
			f.view["shake"] += f.hit_shake(pa, 3.0 + k, 80.0, 0.2)
	var ab := t - float(tt.burst)
	if ab < 0.0:
		return
	f.show_kit(f.parts["kit"], g + Vector2(0, 4), 2.05, ab, {"life": 1.35, "dust": 1.50, "lift": 10.0, "speed": 1.12, "start": 0.06, "kick": 0.18, "flare": 0.2, "cool": 0.55, "slab_unit": 1.25, "out": 1.0 - smoothstep(1.0, 1.7, ab), "dust_life": 1.1})
	f.show_book(f.parts["crown"], g + Vector2(2, -58), 1.75, ab, {"speed": 1.2, "start": 0.08, "kick": 0.12, "heat": 0.9 - 0.5 * RBMHeroFx.ramp(ab, 0.25, 0.8), "erode": smoothstep(0.30, 0.95, ab), "light": 1.0})
	f.show_book(f.parts["plume"], g + Vector2(6, 2), 1.40, ab - 0.05, {"speed": 1.35, "start": 0.05, "kick": 0.12, "erode": smoothstep(0.40, 1.0, ab), "light": 0.9})
	f.show_wave(f.parts["wave"], g + Vector2(0, 3), ab, {"reach": 430.0, "speed": 4.2, "life": 0.66, "lead": 4.0, "trail": 42.0, "squash": 0.25, "power": 1.0})
	f.debris(f.parts["rocks"], f.parts["puffs"], g, ab, 30, 311, {"speed": 270.0, "up": 330.0, "size": 8.5, "life": 1.4, "hot": 0.9, "glow": 0.8, "area": Vector2(50, 10)})
	f.flecks(b, g + Vector2(4, -50), ab, 1.0, 110, 331, 700.0, hot, warm, -PI * 0.5, TAU, 200.0, 2.0)
	f.lamp(g, 60.0, 460.0, Color(1.0, 0.45, 0.2), 1.4 * exp(-3.4 * ab))
	f.ripple(g, 40.0 + 400.0 * (1.0 - exp(-4.0 * ab)), 0.6 * exp(-4.0 * ab), Color(1.0, 0.84, 0.50))
	ally_glow(f, Color("#ffa060"), exp(-2.8 * ab))
	gust(f, ab, 1.0, 0.8)
	f.view["shake"] += f.hit_shake(ab, 18.0, 70.0, 0.6)

func _sword(f: RBMHeroFxBase, g: Vector2, c: Vector2, r: float, t: float, b: RBMHeroFxBatch, light: Color) -> void:
	if t < float(tt.sword):
		(f.parts["tail"] as ColorRect).visible = false
		return
	var size_ := 1.6 if aw else 1.15
	var s := t - float(tt.stab)
	var u := RBMHeroFx.ramp(t, float(tt.sword), float(tt.stab))
	var from := tip() + Vector2(0, -330.0) if aw else c + Vector2(0, r * 0.92)
	var at := from.lerp(tip(), u * u)
	var up := Vector2(0, -1).rotated(-0.07)
	if s < 0.0:
		f.show_flame(f.parts["tail"], at + Vector2(0, -8), Vector2(0, 1), 0.62 if aw else 0.42, t, {"heat": 1.0, "light": 1.0, "erode": 0.10})
	else:
		(f.parts["tail"] as ColorRect).visible = false
	# 剣は今までの絵のまま（刺さった瞬間に強く光り、その後は静かに光り続ける）
	var still := 0.65 + 0.12 * sin(t * 2.6)
	var aura_ := still + (1.4 * (1.0 - RBMHeroFx.ramp(s, 0.0, 0.5)) if s >= 0.0 else 0.6)
	lx.draw_sword(f.parts["sword"], f.parts["sword_glow"], at, -0.07, 52.0 * size_, 5.5 * size_, aura_, RBMHeroFx.ramp(t, float(tt.sword), float(tt.sword) + 0.06), RBMLionFxBase.SWORD_CRIMSON if aw else RBMLionFxBase.SWORD_GOLD)
	if s < 0.0:
		return
	var big := 1.45 if aw else 1.0
	lx.disc(f.parts["sword_glow"], tip(), 22.0 * size_, Color(light.lightened(0.2), 0.16 * still), 0.3)
	var kit: Dictionary = f.parts["land" if aw else "kit"]
	f.show_kit(kit, tip() + Vector2(0, 2), 0.62 if aw else 0.42, s, {"life": 0.80, "dust": 0.9, "lift": 0.0, "speed": 1.5, "start": 0.04, "kick": 0.10, "flare": 0.12, "cool": 0.4, "slab_unit": 0.62 if aw else 0.40, "out": 1.0 - smoothstep(0.5, 1.2, s), "dust_life": 0.9})
	if not aw:
		f.show_wave(f.parts["wave"], tip(), s, {"reach": 190.0, "speed": 4.6, "life": 0.48, "lead": 2.0, "trail": 20.0, "squash": 0.25, "power": 0.75})
		gust(f, s, 0.35, 0.4)
	f.flecks(b, tip() + Vector2(0, -4), s, 0.55, 40 if aw else 28, 91, 300.0, hot, warm, -PI * 0.5, PI * 0.9, 260.0, 1.5)
	f.view["shake"] += f.hit_shake(s, 8.0 if aw else 4.5, 80.0, 0.3)
	ally_glow(f, light.lightened(0.3), 0.6 * exp(-4.0 * s))
	# 残る間: 陽だまり（光の柱・床の明かり・舞う光の粒）。結果の画面まで静かに続く
	var settle := smoothstep(0.05, 0.5, s) * (0.88 + 0.12 * sin(t * 2.6))
	f.lamp(tip() + Vector2(0, 3), 26.0, 130.0 if aw else 116.0, light, 0.85 * exp(-6.0 * s) + 0.46 * settle)
	f.embers(b, Rect2(tip().x - 20 * big, tip().y - 58 * big, 40 * big, 56 * big), t, 12 if aw else 10, 97, 22.0, Color(hot, 0.9), settle, 1.2, 5.0)
	var gl := fmod(s + 0.55, 1.7)
	if gl < 0.42:
		var k := gl / 0.42
		f.twinkle(b, tip() + up * lerpf(8.0, (60.0 if aw else 43.0), k), 7.0 * sin(PI * k), Color(1.0, 0.98, 0.9, 1.0))
