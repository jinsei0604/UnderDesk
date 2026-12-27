extends "res://src/bossmaker/visuals/encounter/rbm_defeat_key_base.gd"
## 振り子の給仕長／終刻の給仕長の撃破（2026-12-27 エフェクトだけ作り直した。流れ・時刻・音は 2026-11-16〜17 にユーザーが採用したまま）。
## 覚醒前: 顔の針が遅くなり12時で止まる → 静けさの波が床を走り、舞っていたほこりまで宙で止まる → 体がガラスになってひび割れ、
##   上から順にかけらが宙に浮いて、落ちて砕ける・歯車が弾んで転がる → 止まった懐中時計が1つ、光の中に残る。
## 覚醒後: 空の大時計の針が逆回転して12時へ → 大時計と給仕長が同時に砕け散り、ガラスの板が降る → ひびの入った懐中時計が立って残る。

const T := {"slow": 0.30, "stop": 1.30, "crack": 1.50, "melt": 1.75, "gone": 2.85, "remain": 2.95, "end": 4.40}
const TA := {"surge": 0.30, "sky": 0.55, "twelve": 1.90, "gone": 2.95, "remain": 3.10, "end": 5.20}
const SOUNDS := ["game:clock/defeat", "game:clock/defeat_awakened"]
const VFX_PATHS := ["res://assets_bossmaker/battle/clock/motion/awaken/02.png", "res://assets_bossmaker/battle/clock/motion/post_all/04.png", "res://assets_bossmaker/battle/clock/aura_fields/post_all_4.res", "res://src/bossmaker/visuals/clock/shaders/clockface.gdshader", "res://src/bossmaker/visuals/clock/shaders/gear.gdshader", "res://src/bossmaker/visuals/encounter/shaders/rbm_encounter_cool.gdshader"]
const COOL := preload("res://src/bossmaker/visuals/encounter/shaders/rbm_encounter_cool.gdshader")
const FACE := [Vector2(172.5, 94.5), 8.6, 0.82, 0.2]
const TEAL_L := Color("#a8f0f0")
const CYAN := Color("#7ee0ec")
const CRIMSON := Color("#e03848")
const WHITE := Color("#eafcff")
const BRASS := [Color("#1e130a"), Color("#6a4a20"), Color("#b08440"), Color("#f2d894")]
const DBRASS := [Color("#0e0906"), Color("#3e2a14"), Color("#7a5a2e"), Color("#d8b878")]
const FACE_COLS := [Color("#6c6864"), Color("#a8a39c"), Color("#e2ded6")]
## 大時計の縁の割れ方（角の範囲）
const RIM := [[0.05, 0.42], [0.45, 1.20], [1.24, 1.44], [1.50, 2.02], [2.06, 2.96], [3.02, 3.20], [3.26, 3.72], [3.78, 4.62], [4.66, 4.90], [4.96, 5.62], [5.68, 6.24]]
const GLASS := [Color("#2c5a68"), Color("#8cc6d0"), Color("#f2ffff")]
const DARK_BRASS := {"brass_l": Vector3(.86, .72, .45), "brass": Vector3(.55, .40, .20), "brass_d": Vector3(.22, .14, .07), "face_l": Vector3(.86, .84, .80), "face_d": Vector3(.5, .48, .46),
	"steel": Vector3(.12, .3, .36), "sec_col": Vector3(.95, .2, .25)}
const WHEELS := [[Vector2(-122, 40), 34.0, 14.0, 1.0], [Vector2(126, 28), 42.0, 16.0, -1.0], [Vector2(-78, -52), 26.0, 12.0, -1.4], [Vector2(92, -50), 28.0, 12.0, 1.3]]
var aw := false
var cx: RBMClockFxBase
var sh: Node2D
var mat: ShaderMaterial

func duration() -> float:
	return float((TA if asset.ends_with("_awakened") else T).end)

func prepare() -> void:
	aw = asset.ends_with("_awakened")
	set_key(RBMClockMotion.pose_path("post_all", 4) if aw else RBMClockMotion.pose_path("awaken", 2), RBMClockMotion.ORIGIN)
	blow = {"hot": Color("#f4ffff"), "cool": Color("#f0d48a"), "light": Color(0.72, 0.96, 1.0), "chips": RBMFxBook.PARQUET, "count": 5, "size": 5.0, "dust": RBMFxBook.BRASS_DUST, "spark": 24}

func begin() -> void:
	super.begin()
	p.sfx.play("game:clock/defeat_awakened" if aw else "game:clock/defeat", 1.0)
	sh = fx.live(shatter_key(fx.front, stand(), 74 if aw else 66, 23, ground() + Vector2(-2, -56)))
	sh.side = 1.0
	sh.side_col = Color(0.80, 1.0, 1.0)
	mat = ShaderMaterial.new()
	mat.shader = COOL
	mat.set_shader_parameter("core", Vector2(FACE[0]))
	mat.set_shader_parameter("dark", Vector3(0.05, 0.13, 0.17))
	mat.set_shader_parameter("lite", Vector3(0.88, 1.0, 1.0))
	sh.material = mat

func build(f: RBMHeroFxBase) -> void:
	cx = RBMClockFxBase.new()
	f.add_child(cx)
	f.parts["shaft"] = f.live(f.pixel_batch(f.back))
	f.parts["wave"] = f.wave_quad(f.back, ["#0e3a4e", "#1f86a4", "#6cd2e2", "#d2fafa", "#ffffff"], {"seed": 3.0, "gaps": 0.45})
	if aw:
		add_aura(f, RBMClockSunAura.new())
		var wheels: Array = []
		for w in WHEELS:
			wheels.append(cx.gear_quad(f.back, {"teeth": w[2], "spokes": 5.0}))
		f.parts["wheels"] = wheels
		f.parts["sky"] = cx.dial_quad(f.back, DARK_BRASS.merged({"seed": 23.0, "thick": 10.0}))
		f.parts["cracks"] = f.live(f.pixel_batch(f.back, false))
		f.parts["kit"] = f.boom_kit("burst_a", RBMFxBook.TIME, RBMFxBook.TIME_MIST, {"seed": 8.0, "dust_pal": RBMFxBook.TIME_MIST, "slab": "slab_slam", "rock": RBMFxBook.PARQUET, "flip": true, "halo_col": Vector3(0.45, 0.88, 1.0), "lit": Vector3(0.6, 0.95, 1.0)})
		f.parts["plume"] = f.book_quad(f.back, "column_back", RBMFxBook.TIME, RBMFxBook.TIME_MIST, {"seed": 4.0, "halo": 0.8, "halo_col": Vector3(0.45, 0.88, 1.0)})
		f.parts["air"] = f.book_quad(f.back, "air_a", RBMFxBook.TIME, RBMFxBook.TIME_MIST, {"seed": 6.0, "halo": 0.8, "halo_col": Vector3(0.45, 0.88, 1.0)})
		f.parts["rocks"] = f.live(f.rock_layer(f.front, RBMFxBook.PARQUET, RBMFxBook.TIME))
	f.parts["puffs"] = f.live(f.puff_layer(f.back, RBMFxBook.TIME, RBMFxBook.TIME_MIST if aw else RBMFxBook.BRASS_DUST))
	f.parts["floor"] = f.live(f.pixel_batch(f.back, false))
	f.parts["chain"] = f.live(f.pixel_batch(f.front, false))
	f.parts["watch"] = cx.dial_quad(f.front, {"seed": 5.0, "thick": 3.0} if not aw else {"seed": 5.0, "thick": 2.0, "brass_l": Vector3(.78, .66, .46), "brass": Vector3(.46, .34, .20), "brass_d": Vector3(.18, .11, .07), "face_l": Vector3(.72, .72, .72), "face_d": Vector3(.40, .40, .43)})
	if not aw:
		f.parts["face"] = cx.dial_quad(f.front, {"seed": 17.0, "thick": 0.0, "brass_l": Vector3(.93, .80, .50), "brass": Vector3(.74, .56, .28), "brass_d": Vector3(.40, .27, .12), "face_l": Vector3(.96, .93, .84), "face_d": Vector3(.84, .78, .64), "steel": Vector3(.16, .12, .12)})
	f.parts["glass"] = f.live(f.pixel_batch(f.front, false))
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func act(t: float, _dt: float) -> void:
	bs.foot = stand()
	if aw:
		var su := RBMHeroFx.ramp(t, float(TA.surge), float(TA.twelve))
		body["heat"] = 0.42 * su
		body["heat_low"] = 0.0
		body["heat_col"] = Vector3(0.55, 1.25, 1.45)
		bs.foot = stand() + Vector2(sin(t * 53.0), 0).snapped(Vector2.ONE) * (2.0 if su > 0.30 and t < float(TA.twelve) else 0.0)
		aura_power = (1.0 + 0.9 * su) * (1.0 - smoothstep(float(TA.twelve), float(TA.twelve) + 0.10, t))
		gone = t >= float(TA.twelve)
		p.at(float(TA.twelve), "twelve", func(): p.camera.shake(10, 0.6))
	else:
		gone = t >= float(T.stop)

func step(f: RBMHeroFxBase, t: float) -> void:
	if aw:
		_after(f, t)
	else:
		_before(f, t)

## 覚醒前の残り: 床に寝かせた懐中時計（12時で止まり、ひびが入っている）
func _watch_lying(f: RBMHeroFxBase, t: float) -> void:
	var a := t - float(T.remain)
	var o := RBMHeroFx.ramp(a, 0.0, 0.08)
	var g := ground() + Vector2(4, 0)
	var b: RBMHeroFxBatch = f.parts["add"]
	var ch: RBMHeroFxBatch = f.parts["chain"]
	if o <= 0.0:
		(f.parts["watch"] as ColorRect).visible = false
		return
	# 上から落ちてきて1度弾み、床でくるりと揺れて止まる
	var s: Array = f._fly(a + 0.26, 0.0, 900.0, 30.0)
	var h := maxf(0.0, float(s[0]))
	var wob := exp(-5.0 * a) * sin(a * 26.0)
	var c := g + Vector2(0, -h)
	var k := smoothstep(0.10, 0.6, a) * (0.88 + 0.12 * sin(t * 2.6))
	cx.light_shaft(f.parts["shaft"], g + Vector2(0, 3), 200.0, 9.0, 30.0, WHITE, 0.20 * k)
	f.lamp(g + Vector2(0, 3), 24.0, 104.0, Color(0.70, 0.95, 1.0), 0.56 * k + 0.6 * exp(-9.0 * maxf(a - 0.02, 0.0)))
	f.ripple(g, 6.0 + 110.0 * (1.0 - exp(-3.4 * a)), 0.32 * exp(-3.4 * a), Color(0.74, 0.88, 1.0))
	var line_: Color = BRASS[0]
	var last := c + Vector2(11, 1)
	for i in range(11):
		var u := (i + 1) / 11.0
		var q := g + Vector2(11.0 + 23.0 * u, 1.0 + 3.0 * sin(u * 5.0) - h * (1.0 - u))
		ch.line(last, q, 2.6, line_, line_)
		ch.line(last, q, 1.2, BRASS[2 if i % 2 == 0 else 3], BRASS[2 if i % 2 == 0 else 3])
		last = q
	cx.show_dial(f.parts["watch"], c, 11.5, {"squash": 0.42 + 0.10 * wob, "rot": 0.05 + 0.12 * wob, "hour": 0.0, "minute": 0.0, "second": 0.0, "crack": 0.25, "crack_at": Vector2(.2, -.1), "fade": o, "glow": 0.22 * k, "glow_col": Vector3(.6, .95, 1.)})
	f.embers(b, Rect2(g.x - 20, g.y - 50, 40, 50), t, 11, 33, 20.0, TEAL_L, k * 0.8, 1.2, 5.0)
	var tw := fmod(a + 0.9, 1.8)
	if a > 0.4 and tw < 0.36:
		f.twinkle(b, g + Vector2(-5, -3), 8.0 * sin(PI * tw / 0.36), WHITE)

## 覚醒後の残り: 床に立った懐中時計（竜頭・吊り輪・鎖。ユーザーが選んだ形）
func _watch_upright(f: RBMHeroFxBase, t: float) -> void:
	var a := t - float(TA.remain)
	var o := RBMHeroFx.ramp(a, 0.0, 0.08)
	var r := 15.0
	var g := ground() + Vector2(4, 0)
	var b: RBMHeroFxBatch = f.parts["add"]
	var ch: RBMHeroFxBatch = f.parts["chain"]
	if o <= 0.0:
		(f.parts["watch"] as ColorRect).visible = false
		return
	var s: Array = f._fly(a + 0.30, 0.0, 900.0, 40.0)
	var h := maxf(0.0, float(s[0]))
	var tilt := -0.18 + 0.20 * exp(-4.2 * a) * sin(a * 17.0)
	var c := g + Vector2(0, -r * 0.96 - 2.0 - h)
	var k := smoothstep(0.10, 0.6, a) * (0.88 + 0.12 * sin(t * 2.6))
	cx.light_shaft(f.parts["shaft"], g + Vector2(0, 3), 210.0, 11.0, 38.0, WHITE, 0.22 * k)
	f.lamp(g + Vector2(0, 2), 26.0, 120.0, Color(0.66, 0.94, 1.0), 0.60 * k + 0.7 * exp(-9.0 * maxf(a - 0.02, 0.0)))
	f.ripple(g, 6.0 + 130.0 * (1.0 - exp(-3.4 * a)), 0.36 * exp(-3.4 * a), Color(0.74, 0.88, 1.0))
	var up := Vector2(sin(tilt), -cos(tilt))
	var side := Vector2(-up.y, up.x)
	var crown := c + up * (r + 1.5)
	var ring_c := c + up * (r + 6.5)
	var ln: Color = DBRASS[0]
	var dk: Color = DBRASS[1]
	var lt: Color = DBRASS[3]
	ch.quad(crown - side * 3.4 - up * 1.8, crown + side * 3.4 - up * 1.8, crown + side * 3.4 + up * 3.4, crown - side * 3.4 + up * 3.4, ln, ln, ln, ln)
	ch.quad(crown - side * 2.3 - up * 1.0, crown + side * 2.3 - up * 1.0, crown + side * 2.3 + up * 2.4, crown - side * 2.3 + up * 2.4, dk, lt, lt, dk)
	cx.ring_line(ch, ring_c, 4.2, 3.6, ln)
	cx.ring_line(ch, ring_c, 4.2, 1.8, lt, 1.0, 0.0, TAU, dk)
	var c0 := ring_c + side * 4.0
	var c1 := ring_c + side * 18.0 + Vector2(0, 2)
	var c2 := g + Vector2(18, 1)
	var c3 := g + Vector2(33, 1)
	var last := c0
	for i in range(18):
		var u := float(i + 1) / 18.0
		var q := c0.bezier_interpolate(c1, c2, c3, u)
		q.y = minf(q.y, g.y + 1.0)
		ch.line(last, q, 2.6, ln, ln)
		ch.line(last, q, 1.2, lt if i % 2 == 0 else dk, lt if i % 2 == 0 else dk)
		last = q
	cx.show_dial(f.parts["watch"], c, r, {"squash": 0.97, "rot": tilt, "hour": 0.0, "minute": 0.0, "second": 0.0, "hot_mark": 0.0, "hot_col": Vector3(.6, .95, 1.), "hot": 0.6 * k, "crack": 0.4, "crack_at": Vector2(.3, -.2), "piece": 0.7, "fade": o, "glow": 0.3 * k, "glow_col": Vector3(.6, .95, 1.)})
	f.embers(b, Rect2(g.x - 24, g.y - 60, 48, 60), t, 13, 33, 20.0, TEAL_L, k * 0.8, 1.2, 5.0)
	var tw := fmod(a + 0.9, 1.8)
	if a > 0.4 and tw < 0.36:
		f.twinkle(b, c + Vector2(-6, -7), 9.0 * sin(PI * tw / 0.36), WHITE)

## 時を刻む間だけ舞うほこり。12時で宙に止まる
func _motes(f: RBMHeroFxBase, b: RBMHeroFxBatch, clock_: float, power: float, col: Color) -> void:
	if power <= 0.02:
		return
	var g := ground()
	for i in range(44):
		var q := g + Vector2((n1(i, 301) - 0.5) * 210.0, -8.0 - 128.0 * n1(i, 302))
		q += Vector2(9.0 * sin(clock_ * (1.3 + n1(i, 303)) + i), -7.0 * clock_ * (0.4 + n1(i, 304)))
		b.dot_px(q, 1.2 if i % 4 != 0 else 1.8, Color(col, power * (0.35 + 0.65 * n1(i, 305))))

func _before(f: RBMHeroFxBase, t: float) -> void:
	var g := ground()
	var face := g + Vector2(FACE[0]) - key_origin
	var b: RBMHeroFxBatch = f.parts["add"]
	var gl: RBMHeroFxBatch = f.parts["glass"]
	var stop := t - float(T.stop)
	f.view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [1.0, 0.22], [T.stop, 0.26], [float(T.stop) + 0.14, 0.50], [T.gone, 0.44], [T.end, 0.08]])
	f.view["dim_col"] = Color(0.015, 0.055, 0.075)
	# 顔の時計の針がだんだん遅くなり、12時でかちりと止まる
	var u := RBMHeroFx.ramp(t, 0.0, float(T.stop))
	var minute := lerpf(-TAU * 2.0, 0.0, 1.0 - pow(1.0 - u, 3.0))
	if t < float(T.melt) + 0.10:
		cx.show_dial(f.parts["face"], face, float(FACE[1]), {"squash": float(FACE[2]), "rot": float(FACE[3]), "hour": minute * 0.083, "minute": minute, "second": -1.0, "crack": RBMHeroFx.ramp(t, float(T.crack), float(T.melt)), "crack_at": Vector2(.3, -.3), "fade": 1.0, "glow": 0.55 * RBMHeroFx.env(t, float(T.stop) - 0.02, float(T.stop) + 0.02, float(T.stop) + 0.12, float(T.stop) + 0.5), "glow_col": Vector3(.6, .95, 1.)})
	else:
		(f.parts["face"] as ColorRect).visible = false
	var clock_ := minf(t, float(T.stop)) + maxf(0.0, t - float(T.gone)) * 0.8
	_motes(f, b, clock_, RBMHeroFx.env(t, 0.1, 0.6, float(T.gone) + 0.2, 3.7) * 0.8, Color("#ffeecb").lerp(TEAL_L, RBMHeroFx.ramp(stop, 0.0, 0.2)))
	# 静けさの波
	if stop >= 0.0:
		f.ripple(g, 20.0 + 330.0 * (1.0 - exp(-3.2 * stop)), 0.42 * exp(-3.4 * stop), Color(0.74, 0.86, 1.0))
		if stop < 0.34:
			f.twinkle(b, face + Vector2(0, -float(FACE[1]) * 0.6), 13.0 * sin(PI * stop / 0.34), WHITE)
		f.view["shake"] += f.hit_shake(stop, 2.0, 84.0, 0.10)
	f.lamp(g, 40.0, 150.0, Color("#ffdf9c").lerp(Color(0.62, 0.92, 1.0), RBMHeroFx.ramp(stop, 0.0, 0.15)), 0.30 + 0.35 * RBMHeroFx.env(stop, 0.0, 0.04, 0.2, 1.4) - 0.25 * smoothstep(2.6, 2.95, t))
	if t < float(T.stop):
		return
	# 体がガラスになる → ひび → 上から順にかけらが宙に浮き、落ちて砕ける
	mat.set_shader_parameter("cool", 0.92 * RBMHeroFx.ramp(t, float(T.stop), float(T.melt) + 0.35))
	var top := pose_area(0, stand()).position.y * 0.5
	var gap := 0.7 * smoothstep(float(T.crack), float(T.crack) + 0.06, t) + 0.5 * smoothstep(1.62, 1.66, t)
	for i in range(sh.pieces.size()):
		var c: Vector2 = sh.pieces[i]["c"]
		var hgt := clampf((c.y - top) / maxf(g.y - top, 1.0), 0.0, 1.0)
		var off := (c - face).normalized() * gap * (0.3 + 0.8 * n1(i, 5))
		var a := t - (float(T.melt) + 0.82 * hgt + 0.06 * n1(i, 6))
		if a <= 0.0:
			sh.add(i, c + off, 0.0, Color.WHITE)
			continue
		var hang := 0.36 + 0.10 * n1(i, 7)
		var e := 1.0 - exp(-7.0 * a)
		var out := Vector2((c.x - g.x) * 0.55 + (n1(i, 8) - 0.5) * 22.0, -4.0 - 12.0 * n1(i, 9)) * e
		var rot := (n1(i, 10) - 0.5) * 1.3 * e
		var at := c + off + out
		var fall := a - hang
		if fall <= 0.0:
			sh.add(i, at + Vector2(0, 0.7 * sin(a * 9.0 + i)), rot, Color.WHITE.lerp(Color(1.25, 1.35, 1.35), RBMHeroFx.env(a, 0.0, 0.05, 0.10, 0.3)))
			continue
		var fy := g.y + 2.0 + 14.0 * (n1(i, 11) - 0.35)
		var s: Array = f._fly(fall, 0.0, 780.0, maxf(fy - at.y, 1.0))
		var land := fall - float(s[3])
		var x := at.x + (n1(i, 12) - 0.5) * 46.0 * float(s[1])
		var left := 1.0 - smoothstep(0.10, 0.34, land)
		sh.add(i, Vector2(x, fy - float(s[0])), rot + fall * 5.0 * (n1(i, 13) - 0.5), Color(1, 1, 1, left), 1.0 - 0.45 * smoothstep(0.0, 0.3, land))
		if land >= 0.0 and land < 0.5:
			f.flecks(b, Vector2(x, fy - 1.0), land, 0.42, 5, 600 + i * 7, 120.0, WHITE, CYAN, -PI * 0.5, 2.3, 380.0, 1.1)
			if i % 3 == 0:
				f.pane(gl, Vector2(x + (n1(i, 14) - 0.5) * 60.0 * minf(land, 0.35), fy - 26.0 * land * (1.0 - land * 2.6) * 2.0), 3.0 + 2.0 * n1(i, 15), i, land * 9.0 + i, cos(land * 13.0 + i), GLASS, 1.0 - smoothstep(0.32, 0.5, land))
	# 歯車: 胸からこぼれ、弾んで転がり、床に寝る（残る）
	var fb: RBMHeroFxBatch = f.parts["floor"]
	for i in range(7):
		var a := t - (float(T.melt) + 0.40 + 0.055 * i)
		if a <= 0.0:
			continue
		var r := 4.2 + 3.6 * n1(i, 321)
		var side := -1.0 if i % 2 == 0 else 1.0
		var fy := g.y + 1.0 + 15.0 * n1(i, 322)
		var s: Array = f._fly(a, 60.0 + 70.0 * n1(i, 323), 720.0, fy - (g.y - 48.0))
		var run := 1.0 - exp(-1.7 * float(s[1]))
		var x := g.x + side * (8.0 + (20.0 + 44.0 * n1(i, 324)) * run)
		var lie := smoothstep(0.75, 1.15, a)
		var wob := (1.0 - lie) * 0.0 + lie * exp(-5.0 * maxf(a - 1.0, 0.0)) * sin(a * 24.0) * 0.12
		var flat := lerpf(0.94, 0.34 + wob, lie)
		var at := Vector2(x, fy - float(s[0]) - r * (0.96 * (1.0 - lie) + 0.10 * lie))
		fb.quad(Vector2(x - r, fy - 0.8), Vector2(x + r, fy - 0.8), Vector2(x + r, fy + 1.2), Vector2(x - r, fy + 1.2), Color(0.03, 0.02, 0.02, 0.45), Color(0.03, 0.02, 0.02, 0.45), Color(0.03, 0.02, 0.02, 0.45), Color(0.03, 0.02, 0.02, 0.45))
		f.cog(gl, at, r, 7 + i % 3, side * run * 60.0 / r, flat, BRASS)
	_watch_lying(f, t)

func _after(f: RBMHeroFxBase, t: float) -> void:
	var g := ground()
	var b: RBMHeroFxBatch = f.parts["add"]
	var gl: RBMHeroFxBatch = f.parts["glass"]
	var e := t - float(TA.twelve)
	var su := RBMHeroFx.ramp(t, float(TA.surge), float(TA.twelve))
	f.view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [0.8, 0.42], [float(TA.twelve) - 0.04, 0.62], [float(TA.twelve) + 0.07, 0.16], [TA.gone, 0.42], [TA.end, 0.10]])
	f.view["dim_col"] = Color(0.0, 0.03, 0.06)
	# 空の大時計と、逆に回る歯車。だんだん速く巻き戻り、12時でぴたりと重なる
	var on := RBMHeroFx.ramp(t, float(TA.sky), float(TA.sky) + 0.6)
	var k12 := RBMHeroFx.ramp(t, float(TA.sky), float(TA.twelve))
	var rew := k12 * k12
	var shat := RBMHeroFx.ramp(e, 0.0, 0.085)
	var sc := Vector2(390, 70) + Vector2(0, 50.0 * (1.0 - on))
	for i in range(WHEELS.size()):
		var w: Array = WHEELS[i]
		cx.show_gear(f.parts["wheels"][i], sc + Vector2(w[0]) * (0.75 + 0.25 * on), float(w[1]), {"rot": -TAU * 1.6 * rew * float(w[3]), "fade": on * (1.0 - RBMHeroFx.ramp(e, 0.0, 0.16)), "dark": 0.40 - 0.2 * k12, "glow": 0.30 * k12})
	if on > 0.0 and shat < 1.0:
		cx.show_dial(f.parts["sky"], sc, 140.0, DARK_BRASS.merged({"squash": 0.82, "hour": 4.4 * (1.0 - rew) - TAU * rew, "minute": -TAU * 5.0 * rew, "second": -TAU * 14.0 * rew, "hot_mark": 0.0, "hot_col": Vector3(1., .3, .38), "hot": rew, "glow": 0.25 + 0.6 * k12, "glow_col": Vector3(.5, .92, 1.) if e < 0.0 else Vector3(.92, .98, 1.), "shatter": shat, "fade": 0.92 * on, "dark": 0.40}))
	else:
		(f.parts["sky"] as ColorRect).visible = false
	_sky_cracks(f.parts["cracks"], sc, RBMHeroFx.ramp(t, float(TA.twelve) - 0.55, float(TA.twelve) - 0.05), on * (1.0 - RBMHeroFx.ramp(e, 0.0, 0.04)))
	_motes(f, b, -t * 2.2 if e < 0.0 else -float(TA.twelve) * 2.2, RBMHeroFx.env(t, 0.5, 0.9, float(TA.twelve), float(TA.twelve) + 0.1) * 0.9, CYAN)
	if e < 0.0:
		f.lamp(g, 90.0, 260.0, Color(0.50, 0.90, 1.0), 0.85 * on * (0.55 + 0.45 * k12))
		ally_glow(f, Color("#a0f0ff"), 0.45 * on)
		f.gather(b, g + Vector2(-4, -58), t, 34, 15, 110.0, CYAN, RBMHeroFx.ramp(t, 0.9, 1.5), 1.4, 0.8)
		f.view["shake"] += Vector2(sin(t * 37.0), 0.0) * 1.8 * su * su
		return
	# 12時: 鐘。大時計と給仕長が同時に砕ける
	f.show_kit(f.parts["kit"], g + Vector2(0, 4), 1.95, e, {"life": 1.20, "out": 1.0 - smoothstep(1.15, 1.95, e), "dust": 1.45, "light": 1.05, "heat": 1.0, "cool": 0.55, "start": 0.05, "kick": 0.16, "speed": 1.12, "slab_unit": 1.15})
	f.show_book(f.parts["plume"], g + Vector2(0, -2), 1.35, e, {"speed": 1.40, "start": 0.08, "kick": 0.34, "heat": 1.05 - 0.6 * RBMHeroFx.ramp(e, 0.35, 0.9), "erode": RBMHeroFx.ramp(e, 0.38, 1.05), "light": 1.1})
	f.show_book(f.parts["air"], g + Vector2(2, -72), 1.60, e, {"speed": 1.3, "start": 0.07, "kick": 0.12, "heat": 1.08 - 0.5 * RBMHeroFx.ramp(e, 0.2, 0.6), "erode": RBMHeroFx.ramp(e, 0.26, 0.85), "light": 1.0})
	f.show_wave(f.parts["wave"], g + Vector2(0, 3), e, {"reach": 420.0, "speed": 3.6, "life": 0.80, "lead": 4.0, "trail": 60.0, "squash": 0.25, "power": 1.0})
	f.debris(f.parts["rocks"], null, g, e, 16, 61, {"speed": 210.0, "up": 300.0, "size": 8.0, "life": 1.3, "hot": 0.0, "area": Vector2(38, 10)})
	f.lamp(g, 60.0, 380.0, Color(0.58, 0.93, 1.0), 1.4 * exp(-3.4 * e) + 0.22 * exp(-0.7 * e))
	f.ripple(g, 30.0 + 420.0 * (1.0 - exp(-3.6 * e)), 0.60 * exp(-3.8 * e), Color(0.90, 0.92, 1.0))
	ally_glow(f, Color("#b0f4ff"), exp(-2.4 * e))
	gust(f, e, 1.1, 0.9)
	f.view["shake"] += f.hit_shake(e, 16.0, 65.0, 0.65)
	f.flecks(b, g + Vector2(0, -58), e, 0.95, 70, 331, 560.0, WHITE, CYAN, -PI * 0.5, TAU, 190.0, 1.8)
	f.flecks(b, g + Vector2(0, -58), e, 0.85, 26, 341, 480.0, Color("#ffd0d4"), CRIMSON, -PI * 0.5, TAU, 190.0, 1.8)
	# 給仕長のかけら: 弾け飛び、床で砕けて光になる
	mat.set_shader_parameter("cool", 0.55 + 0.45 * RBMHeroFx.ramp(e, 0.0, 0.2))
	for i in range(sh.pieces.size()):
		var c: Vector2 = sh.pieces[i]["c"]
		var d := (c - (g + Vector2(4, -50))).normalized()
		var v := Vector2(d.x * (70.0 + 190.0 * n1(i, 21)), 110.0 + 230.0 * n1(i, 22) - 60.0 * d.y)
		var fy := g.y - 10.0 + 44.0 * n1(i, 23)
		var s: Array = f._fly(e, v.y, 700.0, maxf(fy - c.y, 1.0))
		var land := e - float(s[3])
		var left := 1.0 - smoothstep(0.14, 0.42, land)
		if left <= 0.0:
			continue
		sh.add(i, Vector2(c.x + v.x * float(s[1]), fy - float(s[0])), e * (n1(i, 24) - 0.5) * 11.0, Color(1, 1, 1, left).lerp(Color(1.5, 1.6, 1.6, left), exp(-9.0 * e)))
		if land >= 0.0 and land < 0.4 and i % 2 == 0:
			f.flecks(b, Vector2(c.x + v.x * float(s[3]), fy), land, 0.36, 4, 700 + i * 5, 110.0, WHITE, CYAN, -PI * 0.5, 2.3, 380.0, 1.1)
	# 大時計のガラスの板と真鍮のかけらが降る。床に刺さる・寝る
	var fb: RBMHeroFxBatch = f.parts["floor"]
	for i in range(58):
		var th := TAU * n1(i, 351)
		var rr := sqrt(n1(i, 352)) * 134.0
		var from := sc + Vector2(cos(th) * rr, sin(th) * rr * 0.82)
		var v := Vector2(cos(th) * (30.0 + 170.0 * n1(i, 353)), 60.0 + 130.0 * n1(i, 354) - 40.0 * sin(th))
		var fy := g.y - 44.0 + 128.0 * n1(i, 355)
		var s: Array = f._fly(e, v.y, 430.0, maxf(fy - from.y, 1.0))
		var fall := float(s[3])
		# 味方の立っている所（左）には落とさない
		if from.x + v.x * fall < 232.0:
			v.x = (232.0 + 60.0 * n1(i, 362) - from.x) / maxf(fall, 0.1)
		var metal := i % 4 == 0
		var face_ := i % 4 == 2
		var size_ := (5.0 + 8.0 * n1(i, 356)) * (0.75 if metal else 1.0) * (1.55 if face_ else 1.0)
		var cols: Array = FACE_COLS if face_ else GLASS
		if metal:
			cols = [DBRASS[1], DBRASS[2], DBRASS[3]]
		if e < fall:
			var q := Vector2(from.x + v.x * e, fy - float(s[0]))
			f.pane(gl, q, size_, i, e * 2.4 * (n1(i, 357) - 0.5) + i, cos(e * (4.0 + 5.0 * n1(i, 358)) + i), cols, 1.0)
			continue
		var land := e - fall
		var x := from.x + v.x * fall
		var fade := 1.0 - smoothstep(float(TA.end) - 1.5 + 0.8 * n1(i, 359), float(TA.end) - 0.5 + 0.4 * n1(i, 359), t)
		if fade <= 0.0:
			continue
		if i % 3 == 1:
			# 刺さる: 斜めに立った三角の板
			var lean := (n1(i, 360) - 0.5) * 0.9
			var up := Vector2(sin(lean), -cos(lean)) * size_ * 1.7
			var wv := Vector2(size_ * 0.42, 0)
			var tr := Vector2(1.0 if land < 0.2 and int(land * 60.0) % 4 < 2 else 0.0, 0)
			fb.quad(Vector2(x - size_ * 0.6, fy - 0.6), Vector2(x + size_ * 0.6, fy - 0.6), Vector2(x + size_ * 0.6, fy + 1.0), Vector2(x - size_ * 0.6, fy + 1.0), Color(0.0, 0.03, 0.05, 0.45 * fade), Color(0.0, 0.03, 0.05, 0.45 * fade), Color(0.0, 0.03, 0.05, 0.45 * fade), Color(0.0, 0.03, 0.05, 0.45 * fade))
			gl.tri(Vector2(x, fy) - wv + tr, Vector2(x, fy) + wv + tr, Vector2(x, fy) + up + tr, Color(cols[0], fade), Color(cols[1], fade), Color(cols[2], fade))
			gl.line(Vector2(x, fy) - wv + tr, Vector2(x, fy) + up + tr, 1.0, Color(cols[1], fade), Color(cols[2], fade))
		else:
			f.pane(gl, Vector2(x, fy), size_, i, i * 1.7, 0.30, cols, fade)
		if land < 0.36:
			f.flecks(b, Vector2(x, fy - 1.0), land, 0.34, 4, 800 + i * 5, 100.0, WHITE, CYAN, -PI * 0.5, 2.4, 380.0, 1.0)
		elif (t * 0.7 + n1(i, 361) * 5.0) - floorf(t * 0.7 + n1(i, 361) * 5.0) < 0.10 and not metal:
			f.twinkle(b, Vector2(x, fy - 2.0), 4.0, Color(WHITE, 0.8 * fade))
	_dial_bits(f, e, t, sc)
	_watch_upright(f, t)

## 大時計のガラスのひび: 針の軸のそばの一点から、折れ曲がりながら縁まで走り、枝分かれする（細かい網の目にはしない）
func _sky_cracks(b: RBMHeroFxBatch, sc: Vector2, k: float, on: float) -> void:
	if k <= 0.0 or on <= 0.02:
		return
	var half := Vector2(116.0, 95.0)
	var o := sc + Vector2(9.0, 22.0)
	var dark_ := Color(0.10, 0.16, 0.20, 0.7 * on)
	var lite := Color(0.94, 1.0, 1.0, on)
	for i in range(11):
		var th := TAU * (float(i) + 0.7 * n1(i, 391)) / 11.0
		var dir := Vector2(cos(th), sin(th))
		var v := dir / half
		var q0 := (o - sc) / half
		var vv := v.dot(v)
		var pv := q0.dot(v)
		var reach := (-pv + sqrt(maxf(pv * pv - vv * (q0.dot(q0) - 1.0), 0.0))) / vv
		var side := Vector2(-dir.y, dir.x)
		var grow := clampf(k * 1.5 - 0.5 * n1(i, 392), 0.0, 1.0)
		var prev := o
		for j in range(7):
			var u0 := float(j) / 7.0
			if grow <= u0:
				break
			var u1 := minf(float(j + 1) / 7.0, grow)
			var bend := (n1(i * 13 + j, 393) - 0.5) * (7.0 + 15.0 * u0) if j < 6 else 0.0
			var q := o + dir * reach * u1 + side * bend
			b.line(prev + Vector2(1, 1), q + Vector2(1, 1), 1.0, dark_, dark_)
			b.line(prev, q, 1.8 - 0.8 * u1, lite, lite)
			if (j == 2 or j == 4) and n1(i * 13 + j, 394) > 0.30:
				var out := clampf((grow - u1) / 0.22, 0.0, 1.0)
				var turn := 0.55 + 0.45 * n1(i * 13 + j, 395)
				var tip := q + dir.rotated(turn if n1(i * 13 + j, 396) < 0.5 else -turn) * (15.0 + 20.0 * n1(i * 13 + j, 397)) * out
				if out > 0.0 and ((tip - sc) / half).length() < 1.0:
					b.line(q, tip, 1.0, lite, Color(lite, 0.35 * on))
			prev = q
	b.dot_px(o, 1.8, lite)

## 大時計の真鍮の縁（弧）と2本の針が、割れた勢いで飛び、回りながら床に落ちる
func _dial_bits(f: RBMHeroFxBase, e: float, t: float, sc: Vector2) -> void:
	var g := ground()
	var gl: RBMHeroFxBatch = f.parts["glass"]
	var fb: RBMHeroFxBatch = f.parts["floor"]
	for i in range(RIM.size() + 2):
		var hand := i - RIM.size()
		var big := hand >= 0
		var th := (float(RIM[i][0]) + float(RIM[i][1])) * 0.5 if not big else -PI * 0.5 + 0.10 * hand
		var from := sc + (Vector2(cos(th) * 134.0, sin(th) * 134.0 * 0.82) if not big else Vector2(0.0, -24.0))
		var v := Vector2(cos(th) * (40.0 + 130.0 * n1(i, 371)), 50.0 + 120.0 * n1(i, 372) - 50.0 * sin(th)) if not big else Vector2(-72.0 if hand == 0 else 96.0, 150.0 + 40.0 * hand)
		var fy := g.y - 34.0 + 112.0 * n1(i, 373) if not big else g.y + 26.0 - 40.0 * hand
		var s: Array = f._fly(e, v.y, 460.0, maxf(fy - from.y, 1.0))
		var fall := float(s[3])
		if from.x + v.x * fall < 236.0:
			v.x = (236.0 + 70.0 * n1(i, 375) - from.x) / maxf(fall, 0.1)
		var land := e - fall
		var fade := 1.0 - smoothstep(float(TA.end) - 1.5 + 0.8 * n1(i, 376), float(TA.end) - 0.5 + 0.4 * n1(i, 376), t)
		if fade <= 0.0:
			continue
		var at := Vector2(from.x + v.x * minf(float(s[1]), fall + 0.12), fy - float(s[0]))
		var spin := minf(e, fall) * (2.0 + 5.0 * n1(i, 374)) * (-1.0 if n1(i, 377) < 0.5 else 1.0)
		var flat := 0.82 if land < 0.0 else lerpf(0.82, 0.34, smoothstep(0.0, 0.18, land))
		if land > 0.0:
			fb.quad(at + Vector2(-13, 0.2), at + Vector2(13, 0.2), at + Vector2(13, 2.4), at + Vector2(-13, 2.4), Color(0, 0, 0, 0.35 * fade), Color(0, 0, 0, 0.35 * fade), Color(0, 0, 0, 0.35 * fade), Color(0, 0, 0, 0.35 * fade))
		if big:
			_hand(gl, at, -PI * 0.5 + spin, flat, 1.0 if hand == 1 else 0.72, fade)
		else:
			_arc_bit(gl, at, float(RIM[i][0]), float(RIM[i][1]), spin, flat, fade, i)

## 縁のかけら1つ。a0〜a1: 元の縁での角の範囲。折れ口は斜め、光の当たる向きの所だけが明るい
func _arc_bit(b: RBMHeroFxBatch, at: Vector2, a0: float, a1: float, spin: float, flat: float, fade: float, seed_: int) -> void:
	var am := (a0 + a1) * 0.5
	var mid := Vector2(cos(am), sin(am)) * 134.0
	var n := maxi(2, ceili((a1 - a0) / 0.11))
	var bands := [[126.5, 128.0, 0.0], [128.0, 132.5, 0.42], [132.5, 134.5, 1.0], [134.5, 139.5, 0.55], [139.5, 141.5, 0.0]]
	for j in range(n):
		var u0 := float(j) / n
		var u1 := float(j + 1) / n
		var g0 := pow(maxf(0.0, cos(lerpf(a0, a1, u0) + spin + 2.1)), 2.0)
		for k in bands:
			var pts := []
			for q in [[u0, 0], [u1, 0], [u1, 1], [u0, 1]]:
				var r := float(k[int(q[1])])
				var slant := ((r - 134.0) / 8.0) * 0.045 * ((n1(seed_, 381) - 0.5) * (1.0 - float(q[0])) + (n1(seed_, 382) - 0.5) * float(q[0])) * 2.0
				var x := lerpf(a0, a1, float(q[0])) + slant
				pts.append(at + (Vector2(cos(x), sin(x)) * r - mid).rotated(spin) * Vector2(1.0, flat))
			var v := float(k[2]) * (0.40 + 0.95 * g0)
			var c: Color = DBRASS[0] if v < 0.02 else (Color(DBRASS[1]).lerp(DBRASS[2], minf(v * 1.6, 1.0)) if v < 0.62 else Color(BRASS[2]).lerp(BRASS[3], clampf((v - 0.62) * 1.7, 0.0, 1.0)))
			b.quad(pts[0], pts[1], pts[2], pts[3], Color(c, fade), Color(c, fade), Color(c, fade), Color(c, fade))

func _hand(b: RBMHeroFxBatch, at: Vector2, ang: float, flat: float, k: float, fade: float) -> void:
	# 大時計の針と同じ形: 根元の太い軸が先へ細り、先の近くに輪がある
	var ln := 96.0 * k
	var root := 5.6 * lerpf(1.0, k, 0.4)
	var ring := Vector2(ln * 0.79, 0.0)
	var rr := 8.6 * lerpf(1.0, k, 0.3)
	var mid := ln * 0.42
	var ax := Vector2.from_angle(ang)
	var ay := Vector2(-ax.y, ax.x)
	var sq := Vector2(1.0, flat)
	for pass_ in [[1.4, Color("#101c28"), Color("#101c28")], [0.0, Color("#457f9f"), Color("#27506c")]]:
		var w := float(pass_[0])
		var ca := Color(pass_[1], fade)
		var cb := Color(pass_[2], fade)
		var cut := [[-ln * 0.15 - w, root + w], [0.0, root + w], [ln * 0.86, root * 0.42 + w], [ln + w * 2.0, 0.35 + w * 0.3]]
		for n in range(3):
			for side in [-1.0, 1.0]:
				var c := ca if side < 0.0 else cb
				var p0 := at + (ax * (float(cut[n][0]) - mid)) * sq
				var p1 := at + (ax * (float(cut[n + 1][0]) - mid)) * sq
				b.quad(p0, p1, p1 + ay * side * float(cut[n + 1][1]) * sq, p0 + ay * side * float(cut[n][1]) * sq, c, c, c, c)
		for n in range(16):
			var d0 := Vector2.from_angle(TAU * n / 16.0)
			var d1 := Vector2.from_angle(TAU * (n + 1) / 16.0)
			var c := ca if d0.y + d1.y < 0.0 else cb
			var q := []
			for v in [d0 * (rr * 0.52 - w), d1 * (rr * 0.52 - w), d1 * (rr + w), d0 * (rr + w)]:
				var u: Vector2 = ring + v - Vector2(mid, 0.0)
				q.append(at + (ax * u.x + ay * u.y) * sq)
			b.quad(q[0], q[1], q[2], q[3], c, c, c, c)
