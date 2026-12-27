extends "res://src/bossmaker/visuals/encounter/rbm_defeat_key_base.gd"
## 白磁のカラー／喪華のカラー女王の撃破（2026-12-26 エフェクトだけ作り直した。流れ・時刻・音は 2026-11-14〜16 に採用したものと同じ）。
## 覚醒前: 白磁の体にひびが走って乾いた色へ褪せ、上から花びらになって風に運ばれる → 一輪のカラーが残り、静かな光に照らされる
##   （2026-12-27 ユーザーの希望で、最後の一輪だけは前の絵のまま＝_remain_before）。
## 覚醒後: 深紅の花びらが渦を巻き、背に巨大な喪華が開いて枯れ、深紅の炎とともに弾ける → 花びらが舞い落ちる中に喪華が一輪残る。

const T := {"wither": 0.30, "melt": 1.20, "gone": 2.45, "remain": 2.55, "end": 4.40}
const TA := {"storm": 0.30, "bloom": 0.85, "wither": 1.55, "burst": 2.15, "melt": 2.20, "gone": 3.05, "remain": 3.30, "end": 5.20}
const SOUNDS := ["game:flower/defeat", "game:flower/defeat_awakened"]
const VFX_PATHS := ["res://assets_bossmaker/battle/flower/motion/awaken/02.png", "res://assets_bossmaker/battle/flower/motion/post_all/04.png", "res://assets_bossmaker/battle/flower/aura_fields/post_all_4.res", "res://src/bossmaker/visuals/flower/shaders/bloom.gdshader"]
const PORC := [Color("#5c6a54"), Color("#b4bca2"), Color("#ece8d8"), Color("#ffffff")]
const DRYP := [Color("#4e4632"), Color("#94825c"), Color("#cfc09a"), Color("#f4ecd4")]
const MOUR := [Color("#1a0610"), Color("#5a1434"), Color("#a8305c"), Color("#f08cae")]
const DEEP := [Color("#10030a"), Color("#38091f"), Color("#741a40"), Color("#b84a74")]
const SMOKY := ["#2c1026", "#3a1832", "#4c2340", "#5f3250", "#754862", "#8f6278", "#ae8698"]
const MOURN := ["#08020a", "#160412", "#26081c", "#3a0e28", "#521634", "#6e2244", "#8e3458", "#b45276"]
var flx: RBMFlowerFxBase
var aw := false
var tt := {}
var light := Color("#eef4cc")

func duration() -> float:
	return float((TA if asset.ends_with("_awakened") else T).end)

func prepare() -> void:
	aw = asset.ends_with("_awakened")
	tt = TA if aw else T
	set_key(RBMFlowerMotion.pose_path("post_all", 4) if aw else RBMFlowerMotion.pose_path("awaken", 2), RBMFlowerMotion.ORIGIN)
	if aw:
		light = Color("#f06a9c")
	blow = {"hot": Color("#ffe6ee") if aw else Color("#ffffff"), "cool": Color("#e04a80") if aw else Color("#c8dc98"), "light": Color(1.0, 0.5, 0.68) if aw else Color(0.95, 1.0, 0.82), "chips": [], "count": 0, "size": 0.0, "dust": RBMFxBook.FLAGSTONE, "spark": 20}

func begin() -> void:
	super.begin()
	p.sfx.play("game:flower/defeat_awakened" if aw else "game:flower/defeat", 1.0)
	if not aw:
		make_cracks(11, stand(), stand() + Vector2(-6, -84), 4, 46.0, 17, 0.0, true)

func build(f: RBMHeroFxBase) -> void:
	flx = RBMFlowerFxBase.new()
	f.add_child(flx)
	f.parts["shaft"] = f.live(f.pixel_batch(f.back) if aw else f.batch(f.back))
	if aw:
		add_aura(f, RBMFlowerSunAura.new())
		f.parts["core"] = f.live(f.pixel_batch(f.back, false))
		f.parts["big"] = flx.bloom_quad(f.back, MOURN, [], {"outline_col": Vector3(.05, .01, .03), "core_a": Vector3(.95, .6, 1.0), "core_b": Vector3(.55, .2, .7), "glow_col": Vector3(.9, .4, .8), "petals": 12.0, "seed": 9.0, "tilt": Vector3(8., 24., 44.), "core_k": 0.0})
		f.parts["blaze"] = f.book_quad(f.back, "blaze_back", RBMFxBook.MOURNFIRE, RBMFxBook.MOURN_SMOKE, {"seed": 3.0, "halo": 0.6, "halo_col": Vector3(0.95, 0.3, 0.6)})
		f.parts["kit"] = f.boom_kit("burst_b", RBMFxBook.MOURNFIRE, SMOKY, {"seed": 5.0, "slab": "slab_slam", "rock": RBMFxBook.FLAGSTONE, "dust_pal": RBMFxBook.FLAGSTONE, "halo_col": Vector3(0.95, 0.3, 0.6), "lit": Vector3(1.0, 0.55, 0.75)})
		f.parts["air"] = f.book_quad(f.back, "air_b", RBMFxBook.MOURNFIRE, SMOKY, {"seed": 7.0, "halo": 0.9, "halo_col": Vector3(0.95, 0.3, 0.6)})
		f.parts["wave"] = f.wave_quad(f.back, ["#2e0820", "#6a143e", "#c04474", "#f4a8c0", "#fff0f4"], {"seed": 3.0, "gaps": 0.45})
		f.parts["rocks"] = f.live(f.rock_layer(f.front, RBMFxBook.FLAGSTONE, RBMFxBook.MOURNFIRE))
	else:
		f.parts["mist"] = f.mist_quad(f.back, ["#5a6656", "#717e6a", "#8b9882", "#a7b29c", "#c3ccb6", "#dee4d2", "#f6f8ec"], {"grain": Vector2(96, 28), "seed": 5.0, "cover": 0.60})
	f.parts["puffs"] = f.live(f.puff_layer(f.back, RBMFxBook.MOURNFIRE if aw else RBMFxBook.POLLEN, RBMFxBook.MOURN_SMOKE if aw else RBMFxBook.POLLEN_MIST))
	f.parts["behind"] = f.live(f.pixel_batch(f.back, false))
	f.parts["petals"] = f.live(f.pixel_batch(f.front, false))
	f.parts["flower"] = f.live(f.pixel_batch(f.front, false) if aw else f.batch(f.front, false))
	if not aw:
		f.parts["glow"] = f.live(f.batch(f.front))
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func melt_u(t: float) -> float:
	return RBMHeroFx.ramp(t, float(tt.melt), float(tt.gone) - 0.05)

func burn_y(t: float) -> float:
	return burn_line(melt_u(t))

func act(t: float, _dt: float) -> void:
	var u := melt_u(t)
	burn_down(u, 0.78, 0.13)
	body["widths"] = Vector4(0.012, 0.030, 0.055, 0.14)
	gone = u >= 1.0
	if aw:
		body["pal"] = hexes(["#ffe0e6", "#f07a9c", "#a8285a", "#4a0e2c", "#1c0612"])
		var k := smoothstep(float(tt.storm), float(tt.burst), t)
		body["heat"] = 0.34 * k
		body["heat_low"] = 0.0
		body["heat_col"] = Vector3(1.3, 0.42, 0.72)
		bs.foot = stand() + Vector2(sin(t * 53.0), 0).snapped(Vector2.ONE) * 2.0 * (1.0 if t > 0.9 and t < float(tt.burst) else 0.0)
		aura_power = (1.0 + 0.9 * k) * (1.0 - smoothstep(float(tt.burst), float(tt.burst) + 0.22, t))
		p.at(float(tt.burst), "burst", func(): p.camera.shake(9, 0.5))
	else:
		body["pal"] = hexes(["#ffffff", "#f2efdc", "#c8bc94", "#8a7c58", "#5c5440"])
		var w := smoothstep(float(tt.wither), float(tt.melt) + 0.1, t)
		body["desat"] = 0.55 * w
		body["dark"] = 0.22 * w
		body["dark_col"] = Vector3(0.46, 0.38, 0.24)
		body["crack"] = smoothstep(float(tt.wither), float(tt.melt), t)
		body["crack_glow"] = 0.55 * (1.0 - w) + 0.10
		body["crack_hot"] = Vector3(0.96, 1.0, 0.86)
		body["crack_warm"] = Vector3(0.72, 0.80, 0.55)
		body["crack_dark"] = Vector3(0.30, 0.27, 0.18)
		fit_cracks()
		bs.foot = stand() + Vector2(sin(t * 47.0), 0).snapped(Vector2.ONE) * 2.0 * RBMHeroFx.env(t, 0.35, 0.55, 1.1, 1.4)

func step(f: RBMHeroFxBase, t: float) -> void:
	if aw:
		_after(f, t)
	else:
		_before(f, t)

## 燃える（ほどける）高さから花びらが生まれ、左から吹く風に…右の奥へではなく、温室の入口（左）へ運ばれる
func _wind(f: RBMHeroFxBase, t: float, n: int, seed_: int, cols_a: Array, cols_b: Array, size_: float) -> void:
	var g := ground()
	var sb: RBMHeroFxBatch = f.parts["petals"]
	var add: RBMHeroFxBatch = f.parts["add"]
	for i in range(n):
		var born := lerpf(float(tt.melt), float(tt.gone) - 0.08, (i + n1(i, seed_)) / n)
		var a := t - born
		var life := 1.3 + 0.7 * n1(i, seed_ + 1)
		if a < 0.0 or a > life:
			continue
		var from := Vector2(g.x + (n1(i, seed_ + 2) - 0.5) * 46.0, burn_y(born) + 5.0 * n1(i, seed_ + 3))
		var sp_ := 0.6 + 0.8 * n1(i, seed_ + 4)
		var x := from.x + 10.0 * a - 95.0 * sp_ * a * a * (1.0 + 0.4 * a)
		var y := from.y - 24.0 * a * n1(i, seed_ + 5) + 16.0 * a * a + 9.0 * sin(a * 3.6 + i * 1.7)
		y = minf(y, g.y + 26.0 + 10.0 * n1(i, seed_ + 6))
		var face := sin(a * (4.0 + 3.0 * n1(i, seed_ + 7)) + i)
		var ln := size_ * (0.75 + 0.55 * n1(i, seed_ + 8))
		var fade := smoothstep(0.0, 0.06, a) * (1.0 - smoothstep(life * 0.75, life, a))
		f.petal3(sb, Vector2(x, y), ln, ln * 0.62, a * (1.6 + 1.6 * n1(i, seed_ + 9)) + i, face, cols_a if i % 3 != 0 else cols_b, fade)
		if i % 2 == 0:
			f.flecks(add, from, a, 0.7, 3, 700 + i * 5, 46.0, light.lightened(0.5), light, -PI * 0.6, 2.0, 8.0, 1.0)

## 覚醒前に残る一輪（今までの絵のまま: やわらかい光の筋・一輪・ゆっくり上る光の粒）
func _remain_before(f: RBMHeroFxBase, t: float) -> void:
	var o := RBMHeroFx.ramp(t, float(tt.remain), float(tt.remain) + 0.7)
	if o <= 0.0:
		return
	var at := ground()
	var g := RBMHeroFx.ramp(t, float(tt.remain), float(tt.remain) + 0.5) * (0.85 + 0.15 * sin(t * 2.6))
	var b: RBMHeroFxBatch = f.parts["glow"]
	var pale := Color("#f2f6c8")
	flx.light_shaft(f.parts["shaft"], at + Vector2(0, 3), 150.0, 8.0, 26.0, Color("#fbf8ee"), 0.2 * g)
	flx.disc(b, at + Vector2(2, 2), 20.0, Color(pale, 0.14 * g), 0.3)
	flx.calla(f.parts["flower"], at + Vector2(2, 2), 22.0, o, 0.12, [Color("#c4d0bc"), Color("#f4f6ee"), Color("#ffffff")], Color(Color("#4c5c4a"), 0.95), [Color("#4a5a3c"), Color("#7a9a5c")], Color("#ffd870"))
	flx.embers(b, Rect2(at.x - 24.0, at.y - 60.0, 48, 60), t, 14, 31, 30.0, pale, g * 0.8, 1.6, 6.0)

## 覚醒後に残る一輪と、照らす光
func _remain(f: RBMHeroFxBase, t: float, col: Color) -> void:
	var o := RBMHeroFx.ramp(t, float(tt.remain), float(tt.remain) + 0.7)
	if o <= 0.0:
		return
	var g := ground() + Vector2(2, 2)
	var b: RBMHeroFxBatch = f.parts["add"]
	var fl: RBMHeroFxBatch = f.parts["flower"]
	var a := t - float(tt.remain)
	var k := RBMHeroFx.ramp(t, float(tt.remain), float(tt.remain) + 0.5) * (0.85 + 0.15 * sin(t * 2.6))
	flx.light_shaft(f.parts["shaft"], g + Vector2(-2, 1), 190.0, 12.0, 34.0, col.lightened(0.35), 0.20 * k)
	f.lamp(g + Vector2(0, 2), 24.0, 104.0, col, 0.42 * k + 0.36 * RBMHeroFx.env(a, 0.45, 0.6, 0.65, 1.2))
	f.ripple(g, 6.0 + 90.0 * (1.0 - exp(-3.0 * maxf(a - 0.45, 0.0))), 0.35 * exp(-3.0 * maxf(a - 0.45, 0.0)) * smoothstep(0.44, 0.46, a), col)
	flx.calla(fl, g, 25.0, o, 0.12, [Color("#24081a"), Color("#6e2244"), Color("#c4648a")], Color(Color("#1a0610"), 0.95), [Color("#2a1a1c"), Color("#5a3a3c")], Color("#c088e8"))
	f.embers(b, Rect2(g.x - 26, g.y - 58, 52, 60), t, 14, 31, 20.0, col.lightened(0.35), k * 0.85, 1.2, 6.0)
	var tw := fmod(a + 0.2, 1.9)
	if a > 0.6 and tw < 0.36:
		f.twinkle(b, g + Vector2(7, -21), 7.0 * sin(PI * tw / 0.36), Color(1, 1, 1, 0.95))

func _before(f: RBMHeroFxBase, t: float) -> void:
	var g := ground()
	var b: RBMHeroFxBatch = f.parts["add"]
	f.view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [tt.melt, 0.30], [tt.gone, 0.32], [tt.end, 0.0]])
	f.view["dim_col"] = Color(0.03, 0.05, 0.04)
	var m := 0.50 * smoothstep(0.3, 1.2, t) * (1.0 - smoothstep(float(tt.remain) + 0.2, float(tt.end) - 0.2, t))
	f.show_mist(f.parts["mist"], Rect2(g.x - 300.0, g.y - 46.0, 560.0, 84.0), t, m, {"lit": Vector3(0.95, 1.0, 0.80) * 0.35, "lit_at": Vector3(g.x, g.y - 30.0, 150.0)})
	# こぼれる花びら（ドレスのすそから）
	var sb: RBMHeroFxBatch = f.parts["petals"]
	for i in range(12):
		var born := float(tt.wither) + 0.09 * i
		var a := t - born
		if a < 0.0 or a > 1.5:
			continue
		var from := g + Vector2((n1(i, 5) - 0.5) * 56.0, -18.0 - 44.0 * n1(i, 6))
		var y := minf(from.y + 26.0 * a + 16.0 * a * a, g.y + 6.0 + 9.0 * n1(i, 7))
		var on_floor := y >= g.y + 5.9 + 9.0 * n1(i, 7)
		var x := from.x + 8.0 * sin(a * 2.6 + i) * (0.4 if on_floor else 1.0) - 12.0 * a
		f.petal3(sb, Vector2(x, y), 4.6 + 1.6 * n1(i, 8), 3.0, i * 1.3 + a * (0.4 if on_floor else 1.8), 0.45 if on_floor else sin(a * 4.0 + i), DRYP if i % 2 == 0 else PORC, 1.0 - smoothstep(1.1, 1.5, a))
	# 陶器のかけら
	for k in range(3):
		var at: Vector2 = g + [Vector2(-8, -78), Vector2(12, -56), Vector2(-14, -34)][k]
		f.flecks(b, at, t - (0.42 + 0.22 * k), 0.5, 9, 61 + k * 5, 110.0, Color.WHITE, light, -0.6 + 0.8 * k, 2.4, 260.0, 1.2)
	_wind(f, t, 46, 21, PORC, DRYP, 5.6)
	if t > float(tt.melt) and t < float(tt.gone) + 0.3:
		f.embers(b, Rect2(g.x - 26, burn_y(t) - 8, 52, 12), t, 22, 57, 60.0, light, 0.9, 1.4, 7.0)
		f.lamp(g, g.y - burn_y(t) + 10.0, 120.0, Color("#eef6cc"), 0.40 * RBMHeroFx.env(t, float(tt.melt), float(tt.melt) + 0.3, float(tt.gone) - 0.3, float(tt.gone) + 0.2))
	_remain_before(f, t)

func _after(f: RBMHeroFxBase, t: float) -> void:
	var g := ground()
	var chest := g + Vector2(-2, -56)
	var heart := g + Vector2(6, -64)
	var b: RBMHeroFxBatch = f.parts["add"]
	var sb: RBMHeroFxBatch = f.parts["petals"]
	var bb: RBMHeroFxBatch = f.parts["behind"]
	var e := t - float(tt.burst)
	var storm := RBMHeroFx.ramp(t, float(tt.storm), float(tt.burst))
	f.view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [tt.bloom, 0.46], [float(tt.burst) - 0.05, 0.62], [float(tt.burst) + 0.06, 0.24], [tt.gone, 0.42], [tt.end, 0.12]])
	f.view["dim_col"] = Color(0.05, 0.0, 0.035)
	# 深紅の花びらの渦（体の前と後ろを回る）
	if e < 0.0:
		var on := RBMHeroFx.ramp(t, float(tt.storm), float(tt.storm) + 0.4)
		for i in range(30):
			var u := n1(i, 7)
			if i > 10.0 + 20.0 * storm:
				continue
			var th := TAU * u + t * (1.6 + 1.0 * n1(i, 8)) * (1.0 + 0.8 * storm)
			var h := n1(i, 9)
			var r := (30.0 + 34.0 * storm) * (0.7 + 0.5 * n1(i, 10))
			var pos := g + Vector2(cos(th) * r, sin(th) * r * 0.30 - 8.0 - 92.0 * fposmod(h + 0.16 * t, 1.0))
			var ln := 4.6 + 2.2 * n1(i, 11)
			f.petal3(sb if sin(th) > 0.0 else bb, pos, ln, ln * 0.62, th + PI * 0.5 + 0.5 * sin(t * 3.0 + i), sin(t * 4.0 + i), MOUR if i % 3 != 0 else DEEP, on)
		f.blaze(f.parts["blaze"], g + Vector2(0, 4), 0.62 + 0.30 * storm, t, 0.75 * storm * smoothstep(0.4, 0.9, t))
		f.lamp(g, 50.0, 220.0, light, 0.62 * storm)
		ally_glow(f, Color("#ffa0c0"), 0.35 * storm)
	# 背の大輪: 開く → 枯れる → 弾ける
	var om := RBMHeroFx.ramp(t, float(tt.bloom), float(tt.bloom) + 0.55)
	var wi := RBMHeroFx.ramp(t, float(tt.wither), float(tt.burst) - 0.05)
	var cr := RBMHeroFx.ramp(e, 0.0, 0.18)
	if om > 0.0 and cr < 1.0:
		flx.show_bloom(f.parts["big"], heart, 96.0, {"open": om, "rot": t * 0.1, "squash": 0.92, "glow": 0.22 * om * (1.0 - wi), "wither": wi, "crumble": cr, "fade": 1.0})
		# 花の真ん中の穴から後ろの光が星のように見えないように、暗い芯を敷く
		var cb: RBMHeroFxBatch = f.parts["core"]
		for i in range(14):
			var a0 := TAU * i / 14.0
			var a1 := TAU * (i + 1) / 14.0
			cb.tri(heart + Vector2(0, -7), heart + Vector2(cos(a0), sin(a0)) * 26.0 * om + Vector2(0, -7), heart + Vector2(cos(a1), sin(a1)) * 26.0 * om + Vector2(0, -7), Color("#1a0612"), Color("#26081c"), Color("#26081c"))
	else:
		(f.parts["big"] as ColorRect).visible = false
	if om > 0.0 and e < 0.0:
		f.view["shake"] += Vector2(sin(t * 40.0), 0.0) * 1.4 * wi
		# 枯れた花から灰がはがれ落ちる
		var pf0: RBMFxSprites = f.parts["puffs"]
		for i in range(18):
			var a := t - float(tt.wither) - 0.03 * i
			if a <= 0.0 or a > 0.9:
				continue
			var th2 := TAU * n1(i, 121)
			var from := heart + Vector2(cos(th2), sin(th2) * 0.92) * (40.0 + 52.0 * n1(i, 122))
			f.petal3(bb, from + Vector2(6.0 * sin(a * 5.0 + i), 20.0 * a + 50.0 * a * a), 4.0 + 2.0 * n1(i, 123), 2.4, a * 3.0 + i, sin(a * 6.0 + i), DEEP, 1.0 - smoothstep(0.6, 0.9, a))
			if i % 3 == 0:
				f.book_puff(pf0, from + Vector2(0, 14.0 * a), 11.0, 0.2 + 0.8 * a, i, 0.0, 0.8, 0.7)
	if e >= 0.0:
		_burst(f, g, heart, chest, e, b, sb)
	_wind(f, t, 40, 21, MOUR, DEEP, 5.8)
	# 静かに降る花びら。床に落ちたものは残る
	if e > 0.5:
		for i in range(26):
			var born := 0.45 + 1.5 * n1(i, 151)
			var a := e - born
			if a < 0.0:
				continue
			var fy := g.y - 40.0 + 130.0 * n1(i, 152)
			var y := minf(-20.0 + 96.0 * a * (0.8 + 0.4 * n1(i, 153)), fy)
			var lay := y >= fy
			var x := g.x + (n1(i, 154) - 0.5) * 420.0 + (11.0 * sin(a * 2.2 + i) if not lay else 11.0 * sin((fy + 20.0) / (96.0 * (0.8 + 0.4 * n1(i, 153))) * 2.2 + i))
			f.petal3(sb, Vector2(x, y), 4.8 + 1.4 * n1(i, 155), 3.0, i * 1.9 + (a * 1.4 if not lay else 0.0), 0.42 if lay else sin(a * 3.4 + i), MOUR if i % 3 != 0 else DEEP, 1.0 - smoothstep(float(tt.end) - 0.7, float(tt.end) - 0.1, t) * (1.0 if n1(i, 156) < 0.65 else 0.0))
	_remain(f, t, light)

func _burst(f: RBMHeroFxBase, g: Vector2, heart: Vector2, chest: Vector2, e: float, b: RBMHeroFxBatch, sb: RBMHeroFxBatch) -> void:
	f.show_kit(f.parts["kit"], g + Vector2(0, 4), 1.80, e, {"life": 1.30, "dust": 1.35, "lift": 6.0, "speed": 1.15, "start": 0.05, "kick": 0.17, "flare": 0.18, "cool": 0.55, "slab_unit": 1.15, "out": 1.0 - smoothstep(1.2, 2.0, e), "dust_life": 1.1})
	f.show_book(f.parts["air"], heart + Vector2(0, -8), 1.75, e - 0.02, {"speed": 1.25, "start": 0.05, "kick": 0.11, "erode": smoothstep(0.35, 0.95, e), "light": 0.95, "heat": 1.0 - 0.45 * smoothstep(0.25, 0.7, e)})
	f.blaze(f.parts["blaze"], g, 0.9, e, 0.0)
	f.show_wave(f.parts["wave"], g + Vector2(0, 3), e, {"reach": 430.0, "speed": 4.1, "life": 0.68, "lead": 4.0, "trail": 44.0, "squash": 0.25, "power": 1.0})
	f.debris(f.parts["rocks"], f.parts["puffs"], g, e, 16, 211, {"speed": 190.0, "up": 240.0, "size": 7.0, "life": 1.4, "hot": 0.6, "glow": 0.5, "area": Vector2(30, 8)})
	f.lamp(g, 60.0, 430.0, Color(1.0, 0.45, 0.68), 1.0 * exp(-3.0 * e))
	f.ripple(g, 30.0 + 300.0 * (1.0 - exp(-4.4 * e)), 0.55 * exp(-4.5 * e), Color(1.0, 0.46, 0.64))
	ally_glow(f, Color("#ff9cc0"), exp(-2.8 * e))
	gust(f, e, 1.0, 0.8)
	f.view["shake"] += f.hit_shake(e, 17.0, 70.0, 0.6)
	f.flecks(b, heart, e, 0.95, 70, 231, 520.0, Color("#ffe6ee"), Color("#e04a80"), -PI * 0.5, TAU, 170.0, 1.8)
	# 弾けた大輪の花びら: 勢いよく飛び、空気に受け止められてひらひら落ちる
	for i in range(58):
		var life := 1.5 + 0.8 * n1(i, 241)
		if e > life:
			continue
		var th := TAU * (i + n1(i, 242)) / 58.0
		var v := 150.0 + 260.0 * n1(i, 243)
		var k := (1.0 - exp(-3.6 * e)) / 3.6
		var pos := heart + Vector2(cos(th), sin(th) * 0.72 - 0.25) * v * k * 3.0 + Vector2(12.0 * sin(e * 3.0 + i), 16.0 * e + 44.0 * e * e * n1(i, 244))
		var ln := 5.4 + 3.4 * n1(i, 245)
		f.petal3(sb, pos, ln, ln * 0.62, e * (5.0 * exp(-2.0 * e) + 1.6) * (1.0 if i % 2 == 0 else -1.0) + th, sin(e * (7.0 * exp(-1.5 * e) + 3.0) + i), MOUR if i % 4 != 0 else DEEP, 1.0 - smoothstep(life * 0.8, life, e))
