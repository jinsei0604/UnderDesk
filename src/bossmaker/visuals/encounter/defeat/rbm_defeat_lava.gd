extends "res://src/bossmaker/visuals/encounter/rbm_defeat_key_base.gd"
## 熔鉱炉の番人／噴界炉の巨神の撃破（2026-12-27 エフェクトだけ作り直した。流れ・時刻・音は 2026-11-14〜16 にユーザーが採用したまま）。
## 覚醒前: 炉の口から溶けた鉄が流れ出て、体の火が消えていく → 冷えて灰色の岩になり、ひびが入って上から崩れ落ちる → 岩の山の割れ目の残り火がゆっくり消える。
## 覚醒後: 体の熱が暴れ出し、足元の床が割れて溶岩が噴く → 体ごと吹き飛ぶ最後の大噴火が天へ抜ける → 冷えた体のかけらが降って岩の山になる。

const T := {"cool": 0.30, "crack": 1.05, "melt": 1.55, "gone": 2.75, "end": 4.60}
const TA := {"surge": 0.30, "erupt": 1.80, "gone": 2.95, "end": 5.20}
const SOUNDS := ["game:lava/defeat", "game:lava/defeat_awakened"]
const VFX_PATHS := ["res://assets_bossmaker/battle/lava/motion/awaken/02.png", "res://assets_bossmaker/battle/lava/motion/post_all/04.png", "res://assets_bossmaker/battle/lava/aura_fields/post_all_4.res", "res://src/bossmaker/visuals/encounter/shaders/rbm_encounter_cool.gdshader"]
const STEAM := ["#4a4546", "#645c5b", "#7f7573", "#9b908c", "#b6aba5", "#cfc5be", "#e6ded7"]
const HOT := Color("#ffe08a")
const ORANGE := Color("#f07a20")
const EMBER := Color("#ff9a24")
const COOL := preload("res://src/bossmaker/visuals/encounter/shaders/rbm_encounter_cool.gdshader")
const CRACKS := [[0.55, 1], [0.80, 2], [1.02, 3], [1.22, 4], [1.40, 5], [1.56, 6], [1.70, 7]]
## 覚醒後: 割れ目から溶岩が噴く [時刻, 横, 縦, 大きさ]
const SPURTS := [[0.82, -58.0, 6.0, 0.52], [1.06, 60.0, 4.0, 0.56], [1.30, -34.0, 15.0, 0.60], [1.52, 38.0, 14.0, 0.68]]
var aw := false
var sh: Node2D
var mat: ShaderMaterial
var mouth := Vector2.ZERO
var base := Vector2.ZERO

func duration() -> float:
	return float((TA if asset.ends_with("_awakened") else T).end)

func prepare() -> void:
	aw = asset.ends_with("_awakened")
	set_key(RBMLavaMotion.pose_path("post_all", 4) if aw else RBMLavaMotion.pose_path("awaken", 2), RBMLavaMotion.ORIGIN)
	blow = {"hot": Color("#fff0b0"), "cool": Color("#ff8a2a"), "light": Color(1.0, 0.62, 0.26), "chips": RBMFxBook.BASALT, "count": 9, "size": 7.0, "dust": RBMFxBook.ASH, "spark": 26}

func begin() -> void:
	super.begin()
	p.sfx.play("game:lava/defeat_awakened" if aw else "game:lava/defeat", 1.0)
	var g := ground()
	mouth = g + (Vector2(0, -17) if aw else Vector2(10, -19))
	base = Vector2(g.x + 2.0, pose_area(0, stand()).end.y * 0.5 - 5.0)
	sh = fx.live(shatter_key(fx.back if aw else fx.front, stand(), 92 if aw else 78, 31))
	sh.side = 2.0
	sh.side_col = Color(0.22, 0.12, 0.14)
	mat = ShaderMaterial.new()
	mat.shader = COOL
	mat.set_shader_parameter("core", key_origin + (mouth - g))
	sh.material = mat

func build(f: RBMHeroFxBase) -> void:
	if aw:
		add_aura(f, RBMLavaSunAura.new())
		f.parts["slab"] = f.slab_quad(f.back, "slab_up")
		f.parts["shadow"] = f.live(f.pixel_batch(f.back, false))
		f.parts["pool"] = f.live(RBMFxLiquid.make(f.back, RBMHeroFx.pal(RBMFxBook.MAGMA), {"shine": 0.5, "glow": 0.9}))
		f.parts["boom"] = f.book_quad(f.back, "burst_a", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 4.0, "halo": 0.9})
		f.parts["col_b"] = f.book_quad(f.back, "column_back", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 1.0, "halo": 0.6})
		f.parts["wave"] = f.wave_quad(f.back, ["#3a1408", "#8a2c0c", "#e06a1c", "#ffb84e", "#fff0c0"], {"seed": 3.0, "gaps": 0.5})
		var jb: Array = []
		var jf: Array = []
		for i in range(SPURTS.size()):
			jb.append(f.book_quad(f.back, "splash_a_back" if i % 2 == 0 else "splash_b_back", RBMFxBook.MAGMA, RBMFxBook.ASH, {"seed": 11.0 + i, "halo": 0.4, "warp": 0.0, "grain": 0.03}))
			jf.append(f.book_quad(f.front, "splash_a_front" if i % 2 == 0 else "splash_b_front", RBMFxBook.MAGMA, RBMFxBook.ASH, {"seed": 11.0 + i, "halo": 0.0, "warp": 0.0, "grain": 0.03}))
		f.parts["jets_b"] = jb
		f.parts["jets_f"] = jf
	else:
		f.parts["pool"] = f.live(RBMFxLiquid.make(f.back, RBMHeroFx.pal(RBMFxBook.MAGMA), {"shine": 0.5, "glow": 0.9}))
	f.parts["steam_b"] = f.live(f.puff_layer(f.back, RBMFxBook.FIRE, STEAM))
	f.parts["rocks_b"] = f.live(f.rock_layer(f.back, RBMFxBook.BASALT, RBMFxBook.FIRE))
	if aw:
		f.parts["col_f"] = f.book_quad(f.front, "column_front", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 1.0, "halo": 0.0})
		f.parts["splash"] = f.book_quad(f.front, "splash_b_front", RBMFxBook.MAGMA, RBMFxBook.ASH, {"seed": 6.0, "halo": 0.3, "warp": 0.0, "grain": 0.03})
	f.parts["liquid"] = f.live(RBMFxLiquid.make(f.front, RBMHeroFx.pal(RBMFxBook.MAGMA)))
	f.parts["dust"] = f.live(f.puff_layer(f.front, RBMFxBook.FIRE, RBMFxBook.ASH))
	f.parts["rocks"] = f.live(f.rock_layer(f.front, RBMFxBook.BASALT, RBMFxBook.FIRE))
	f.parts["steam"] = f.live(f.puff_layer(f.front, RBMFxBook.FIRE, STEAM))
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func act(t: float, _dt: float) -> void:
	bs.foot = stand()
	if aw:
		var su := RBMHeroFx.ramp(t, float(TA.surge), float(TA.erupt))
		body["heat"] = 0.55 * su * (0.8 + 0.2 * sin(t * 12.0))
		body["heat_low"] = 0.35
		body["heat_y"] = mouth.y * 2.0 - 60.0
		body["heat_col"] = Vector3(1.5, 0.85, 0.34)
		bs.foot = stand() + Vector2(sin(t * 61.0), 0).snapped(Vector2.ONE) * (2.0 if su > 0.35 else 0.0)
		aura_power = (1.0 + 0.7 * su) * (1.0 - smoothstep(float(TA.erupt), float(TA.erupt) + 0.12, t))
		gone = t >= float(TA.erupt) + 0.07
		p.at(float(TA.erupt), "erupt", func(): p.camera.shake(12, 0.7))
	else:
		# 本体と同じ絵を、割れる欠片の組で最初から描く（冷える・ひびが入る・崩れるまでを1つの絵で続ける）
		gone = t >= 0.02
		p.at(2.05, "fall", func(): p.camera.shake(4, 0.5))

func step(f: RBMHeroFxBase, t: float) -> void:
	if aw:
		_after(f, t)
	else:
		_before(f, t)

## 湯気の噴き出し（細く勢いよく出て、先がふくらみ、上へ曲がりながらほどける）
func _jet(pf: RBMFxSprites, k: int, o: Vector2, dir: Vector2, a: float, life: float, power: float) -> void:
	for j in range(13):
		var i := (j * 5) % 13
		var b := a - life * i / 13.0
		var u := b / 0.95
		if u <= 0.0 or u >= 1.0:
			continue
		var go := 1.0 - exp(-3.6 * b)
		var w := power * (1.0 - 0.45 * i / 13.0)
		var at := o + dir * 44.0 * go * w + Vector2(3.0 * sin(b * 4.0 + k * 2.0 + i * 0.5), -30.0 * u * u)
		fx.plume_puff(pf, at, (13.0 + 27.0 * sqrt(u)) * w, u, k * 17 + i, (dir * exp(-3.2 * b) + Vector2(0, -0.55) * u).normalized(), 1.0, 0.94)

func pf_puff(pf: RBMFxSprites, at: Vector2, size_: float, u: float, i: int, fade: float) -> void:
	fx.book_puff(pf, at, size_, u, i, 0.0, 1.0, fade)

func _before(f: RBMHeroFxBase, t: float) -> void:
	var g := base
	var b: RBMHeroFxBatch = f.parts["add"]
	var pool: RBMFxLiquid = f.parts["pool"]
	var lq: RBMFxLiquid = f.parts["liquid"]
	var pf: RBMFxSprites = f.parts["steam"]
	var pb: RBMFxSprites = f.parts["steam_b"]
	var co := RBMHeroFx.ramp(t, float(T.cool), float(T.melt))
	var a := t - float(T.melt)
	f.view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [T.crack, 0.30], [T.gone, 0.34], [T.end, 0.06]])
	f.view["dim_col"] = Color(0.035, 0.02, 0.03)
	mat.set_shader_parameter("cool", co)
	mat.set_shader_parameter("ember", (0.75 + 0.25 * sin(t * 3.2)) * RBMHeroFx.key(t, [[0.0, 1.0], [T.crack, 0.75], [T.gone, 0.95], [3.4, 0.62], [T.end, 0.16]]))
	# 体（欠片の組）: 冷えて震え、ひびが開き、上から崩れる
	var gap := 1.0 * smoothstep(float(T.crack), float(T.crack) + 0.12, t) + 0.8 * smoothstep(1.32, 1.42, t)
	if a <= 0.0:
		var tr := roundf(sin(t * 52.0)) * (1.0 if t > float(T.cool) and int(t * 7.0) % 2 == 0 or t > 1.32 else 0.0)
		for i in range(sh.pieces.size()):
			var c: Vector2 = sh.pieces[i]["c"]
			sh.add(i, c + (c - mouth).normalized() * gap * (0.4 + 0.9 * n1(i, 5)) + Vector2(tr, 0), (n1(i, 6) - 0.5) * 0.10 * gap)
	else:
		rubble(f, sh, g, a - 0.84, f.parts["dust"], {"wait": -0.84, "loose": 0.12, "up": 16.0, "grav": 640.0, "wide": 0.96, "mound": 36.0, "span": 58.0, "spin": 2.4, "puff": 0.55})
		f.debris(f.parts["rocks"], null, g, a - 0.35, 12, 71, {"speed": 110.0, "up": 60.0, "size": 7.0, "life": 1.6, "hot": 0.5, "glow": 0.3, "y0": 46.0, "area": Vector2(30, 6)})
		for i in range(26):
			var u := (a - 0.30 - 0.85 * n1(i, 91)) / (0.7 + 0.3 * n1(i, 92))
			if u <= 0.0 or u >= 1.0:
				continue
			var side := -1.0 if i % 2 == 0 else 1.0
			f.book_puff(f.parts["dust"], g + Vector2(side * (24.0 + 46.0 * sqrt(u) * (0.4 + n1(i, 93))), 4.0 - 9.0 * u - 8.0 * n1(i, 94)), (15.0 + 15.0 * n1(i, 95)) * (0.5 + 0.7 * sqrt(u)), 0.16 + 0.80 * u, i, 0.0, 1.05, 0.72)
	# 炉の口から溶けた鉄が流れ出て、床に広がり、ふちから冷えて黒い皮になる
	var flow_end := 1.45
	if t < flow_end + 0.35:
		for i in range(24):
			var born := 0.10 + (flow_end - 0.10) * i / 24.0
			var s := t - born
			var fall := sqrt(2.0 * maxf(g.y + 4.0 - mouth.y, 1.0) / 260.0)
			if s < 0.0 or s > fall:
				continue
			var y := mouth.y + 5.0 + 130.0 * s * s
			lq.add(Vector2(mouth.x + (n1(i, 101) - 0.5) * 6.0 + 1.5 * sin(born * 9.0), y), 5.6 * (1.0 - 0.45 * born / flow_end), 1.0 - 0.35 * born / flow_end, 0.0, Vector2(0, 7.0 * s))
	for i in range(58):
		var ring := sqrt((i + 0.5) / 58.0)
		var th := i * 2.39996
		var arrive := 0.36 + 0.95 * ring
		var s := t - arrive
		if s <= 0.0:
			continue
		var r := 66.0 * ring
		var at := Vector2(mouth.x - 2.0 + cos(th) * r, g.y + 5.0 + sin(th) * r * 0.24)
		# 冷えても平らな黒い円にならないように、皮の濃さと残る熱を粒ごとに変える
		var crust := minf(clampf(s * 0.62 + 0.55 * ring - 0.10 + 0.25 * sin(i * 2.7 + t * 0.7), 0.0, 1.0), 0.50 + 0.16 * n1(i, 113))
		var heat := maxf(clampf(1.0 - 0.42 * s, 0.0, 1.0), (0.12 + 0.30 * n1(i, 114)) * (1.0 - 0.45 * smoothstep(2.2, 4.0, t)))
		pool.add(at, (8.2 + 3.0 * n1(i, 111)) * smoothstep(0.0, 0.22, s), heat, crust, Vector2.ZERO, 0.42)
		if i % 4 == 0 and s < 0.9:
			pf_puff(pb, at + Vector2(3.0 * sin(s * 5.0 + i), -5.0 - 24.0 * s), 19.0 + 13.0 * s, 0.10 + 0.40 * s, i, 0.7 * (1.0 - smoothstep(0.2, 0.9, s)))
	pool.soften(1.0 - smoothstep(float(T.end) - 1.2, float(T.end) - 0.1, t))
	# 冷える体から湯気が勢いよく抜ける
	_jet(pb, 0, mouth + Vector2(20, -56), Vector2(0.10, -1.0), t - 0.34, 0.90, 1.25)
	_jet(pf, 1, mouth + Vector2(-34, -30), Vector2(-0.92, -0.42), t - 0.62, 0.45, 0.95)
	_jet(pf, 2, mouth + Vector2(40, -26), Vector2(0.95, -0.36), t - 0.88, 0.45, 1.0)
	_jet(pf, 3, mouth + Vector2(-8, -44), Vector2(-0.45, -0.95), t - 1.10, 0.40, 0.95)
	# ひびが入る音に合わせて、かけらと火の粉
	for k in range(3):
		var cr: float = t - (float(T.crack) + [0.0, 0.14, 0.30][k])
		var o: Vector2 = mouth + [Vector2(-22, -34), Vector2(30, -18), Vector2(2, -62)][k]
		f.debris(f.parts["rocks"], null, Vector2(o.x, g.y), cr, 5, 161 + k * 7, {"speed": 80.0, "up": 70.0, "size": 5.0, "life": 1.2, "hot": 0.8, "glow": 0.4, "y0": g.y - o.y, "area": Vector2(5, 3)})
		f.flecks(b, o, cr, 0.45, 9, 171 + k * 5, 150.0, HOT, ORANGE, -PI * 0.5, 2.6, 260.0, 1.3)
		f.view["shake"] += f.hit_shake(cr, 3.0, 72.0, 0.18)
	# 明かり: 炉の火から床の鉄へ、そして残り火へ
	var pool_l := smoothstep(0.35, 0.8, t) * (1.0 - smoothstep(1.2, 3.6, t))
	f.lamp(g + Vector2(4, 2), 30.0, 170.0, ORANGE, 0.62 * (1.0 - 0.8 * co) + 0.62 * pool_l + 0.16 * (1.0 - smoothstep(3.0, float(T.end), t)))
	ally_glow(f, Color("#ffb070"), 0.35 * (1.0 - co) + 0.18 * pool_l)
	f.embers(b, Rect2(g.x - 46, g.y - 60, 92, 62), t, 26, 9, 44.0, EMBER, 0.9 * (1.0 - 0.6 * co) * (1.0 - smoothstep(3.0, 4.2, t)), 1.4, 7.0)
	# 岩の山: 割れ目の残り火と、細くなっていく湯気
	if a > 0.9:
		var r2 := a - 0.9
		var left := 1.0 - smoothstep(0.6, 2.05, r2)
		for j in range(17):
			var i := (j * 5) % 17
			var born := 1.5 * i / 17.0
			var u := (r2 - born) / 1.25
			if u <= 0.0 or u >= 1.0:
				continue
			var thin := 1.0 - 0.45 * born / 1.5
			f.plume_puff(pf, g + Vector2(-2.0 + 5.0 * sin(u * 4.2 + born * 1.4) + 18.0 * u * u, -24.0 - 66.0 * u), (12.0 + 20.0 * sqrt(u)) * thin, u, i, Vector2.UP, 1.0, 0.86 * thin)
		f.embers(b, Rect2(g.x - 34, g.y - 30, 68, 32), t, 9, 19, 30.0, EMBER, left, 1.2, 5.0)

func _after(f: RBMHeroFxBase, t: float) -> void:
	var g := base
	var c := g + Vector2(0, -2)
	var b: RBMHeroFxBatch = f.parts["add"]
	var pool: RBMFxLiquid = f.parts["pool"]
	var lq: RBMFxLiquid = f.parts["liquid"]
	var pf: RBMFxSprites = f.parts["dust"]
	var sb: RBMHeroFxBatch = f.parts["shadow"]
	var ae := t - float(TA.erupt)
	var su := RBMHeroFx.ramp(t, float(TA.surge), float(TA.erupt))
	var cool := RBMHeroFx.ramp(ae, 0.8, 2.6)
	var out := 1.0 - RBMHeroFx.ramp(t, float(TA.end) - 0.55, float(TA.end) - 0.05)
	f.view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [0.8, 0.36], [float(TA.erupt) - 0.04, 0.60], [float(TA.erupt) + 0.08, 0.20], [TA.gone, 0.36], [TA.end, 0.06]])
	f.view["dim_col"] = Color(0.06, 0.015, 0.0)
	# 床が段々に割れて浮き上がり、溶岩がのぞく
	var frame := -1.0
	var since := 9.0
	for q in CRACKS:
		if t >= float(q[0]):
			frame = float(q[1])
			since = t - float(q[0])
		f.view["shake"] += f.hit_shake(t - float(q[0]), 3.0, 60.0, 0.15)
	if ae >= 0.0:
		frame = minf(7.0 + ae * 30.0, 29.0)
	if frame >= 0.0:
		f.show_slab(f.parts["slab"], c, 0.0, {"fade": out, "heat": 1.0 - 0.75 * cool, "unit": 1.05, "lit": Color(1.0, 0.45, 0.14) * (0.4 + 0.8 * su if ae < 0.0 else 0.9 * exp(-1.4 * ae) + 0.15)})
		if (f.parts["slab"] as ColorRect).visible:
			f.sp(f.parts["slab"], {"frame": floorf(frame)})
		if ae < 0.0:
			f.debris(f.parts["rocks_b"], null, c, since, 8 + int(frame), 40 + int(frame) * 7, {"speed": 120.0, "up": 140.0 + 18.0 * frame, "size": 7.0, "life": 0.8, "hot": 0.9, "shadow": sb, "area": Vector2(50, 8)})
	var well := RBMHeroFx.ramp(t, 0.60, float(TA.erupt))
	if well > 0.0:
		for i in range(40):
			var ring := sqrt((i + 0.5) / 40.0)
			var th := i * 2.39996 + t * (1.4 - ring) * (1.0 - 0.8 * cool)
			var d := 58.0 * ring * (0.45 + 0.55 * well)
			pool.add(c + Vector2(cos(th) * d * 1.2, sin(th) * d * 0.32 + 3.0), (6.0 + 5.0 * well) * (0.8 + 0.4 * n1(i, 7)), clampf((1.0 - 0.70 * cool) * (0.76 + 0.24 * sin(t * 3.0 + i)), 0.0, 1.0), 0.3 + 0.4 * sin(t * 1.6 + i * 1.3) + 0.45 * cool, Vector2.ZERO, 0.45)
	pool.soften(out)
	# 割れ目から溶岩が噴く
	for i in range(SPURTS.size()):
		var jt := t - float(SPURTS[i][0])
		var at := c + Vector2(float(SPURTS[i][1]), float(SPURTS[i][2]))
		var k := float(SPURTS[i][3])
		var o := {"speed": 1.35, "start": 0.04, "heat": 1.06 - 0.7 * RBMHeroFx.ramp(jt, 0.35, 0.8), "light": 0.7, "erode": RBMHeroFx.ramp(jt, 0.40, 0.85), "flip": i % 2 == 1}
		f.show_book(f.parts["jets_b"][i], at, k, jt, o)
		f.show_book(f.parts["jets_f"][i], at + Vector2(0, 3), k * 0.92, jt, o)
		f.drops(lq, at + Vector2(0, -5), jt, 14, 31 + i * 9, {"speed": 330.0, "size": 4.2, "life": 0.95, "spread": PI * 0.7, "area": Vector2(8, 3), "floor": at.y + 10.0})
		f.view["shake"] += f.hit_shake(jt, 4.0 + i, 70.0, 0.22)
		f.lamp(at, 18.0, 70.0, EMBER, 0.55 * exp(-4.5 * maxf(jt, 0.0)) * float(jt >= 0.0))
	if ae < 0.0:
		f.gather(b, mouth, t, 40, 15, 120.0, HOT, RBMHeroFx.ramp(t, 0.7, 1.3), 1.4, 0.7)
		f.view["shake"] += Vector2(sin(t * 33.0), cos(t * 27.0) * 0.6) * (0.4 + 1.8 * su * su)
		f.embers(b, Rect2(g.x - 70, g.y - 110, 140, 112), t, 44, 9, 95.0, EMBER, su, 1.6, 8.0)
		# 煙突から噴き出す炎まじりの煙
		var ex: RBMFxSprites = f.parts["steam_b"]
		for i in range(36):
			var born := 0.35 + 1.45 * i / 36.0
			var u := (t - born) / 0.75
			if u <= 0.0 or u >= 1.0:
				continue
			var ch: Vector2 = ground() + (Vector2(34, -96) if i % 2 == 0 else Vector2(4, -86))
			f.fire_puff(ex, ch + Vector2(16.0 * u * u + 5.0 * sin(u * 5.0 + i), -56.0 * u), (10.0 + 20.0 * u) * (0.6 + 0.5 * su), 0.06 + 0.88 * u, i, 1.25 * su - 1.1 * u, 0.8, 0.9)
	f.lamp(g, 26.0, 190.0 + 170.0 * exp(-3.0 * maxf(ae, 0.0)) * float(ae >= 0.0), Color(1.0, 0.56, 0.2), (0.35 + 0.75 * su) if ae < 0.0 else 1.5 * exp(-2.4 * ae) + 0.55 * exp(-0.8 * ae) * out)
	ally_glow(f, Color("#ff9a50"), 0.5 * su if ae < 0.0 else exp(-1.6 * ae))
	if ae >= 0.0:
		_erupt(f, c, ae, b, lq, sb)
	# 吹き飛んだ体のかけら: 高く上がり、冷えながら降って、岩の山になる
	if t >= float(TA.erupt) + 0.05:
		var k := ae - 0.05
		mat.set_shader_parameter("cool", RBMHeroFx.ramp(k, 0.30, 1.35))
		mat.set_shader_parameter("heat", 0.9 * exp(-2.6 * k))
		mat.set_shader_parameter("ember", (0.78 + 0.22 * sin(t * 3.1)) * (1.0 - 0.85 * RBMHeroFx.ramp(t, 3.4, float(TA.end) - 0.1)))
		rubble(f, sh, g, k, pf, {"wait": 0.0, "loose": 0.10, "up": 235.0, "grav": 700.0, "hop": 0.13, "wide": 1.05, "mound": 34.0, "span": 62.0, "spin": 9.0, "puff": 0.6})
		if k > 1.3:
			var left := 1.0 - smoothstep(1.5, 3.2, k)
			f.embers(b, Rect2(g.x - 40, g.y - 30, 80, 34), t, 14, 19, 34.0, EMBER, left, 1.3, 6.0)

func _erupt(f: RBMHeroFxBase, c: Vector2, ae: float, b: RBMHeroFxBatch, lq: RBMFxLiquid, sb: RBMHeroFxBatch) -> void:
	f.show_book(f.parts["boom"], c + Vector2(0, 4), 2.05, ae, {"speed": 1.1, "start": 0.08, "kick": 0.14, "heat": 1.0 - 0.6 * RBMHeroFx.ramp(ae, 0.4, 1.0), "erode": RBMHeroFx.ramp(ae, 0.55, 1.35), "light": 0.9, "under": Vector3(0.6, 0.2, 0.05) * exp(-1.6 * ae)})
	f.show_book(f.parts["splash"], c + Vector2(0, 8), 1.45, ae, {"speed": 1.05, "start": 0.05, "heat": 1.06 - 0.75 * RBMHeroFx.ramp(ae, 0.45, 0.9), "light": 0.6, "erode": RBMHeroFx.ramp(ae, 0.6, 1.0)})
	# 噴火の柱: 画面の上まで届き、止まると下から浮き上がって天へ抜けていく
	var lift := 260.0 * pow(RBMHeroFx.ramp(ae, 0.85, 2.0), 1.6)
	var sim := {"speed": 1.30, "start": 0.08, "kick": 0.40, "light": 0.92, "lit": Vector3(1.0, 0.58, 0.20), "lit_k": 0.45 * exp(-1.0 * ae), "under": Vector3(0.6, 0.2, 0.05) * exp(-0.8 * ae), "stretch": Vector2(1.05, 1.0)}
	var cb := sim.duplicate()
	cb["erode"] = RBMHeroFx.ramp(ae, 0.95, 2.1)
	cb["heat"] = 1.05 - 0.55 * RBMHeroFx.ramp(ae, 0.8, 1.6)
	f.show_book(f.parts["col_b"], c + Vector2(0, -2.0 - lift), 1.80, ae, cb)
	var cf := sim.duplicate()
	cf["erode"] = RBMHeroFx.ramp(ae, 0.40, 1.0)
	cf["heat"] = 1.08 - 0.6 * RBMHeroFx.ramp(ae, 0.35, 0.9)
	f.show_book(f.parts["col_f"], c + Vector2(0, 6.0 - lift), 1.68, ae, cf)
	f.show_wave(f.parts["wave"], c + Vector2(0, 3), ae, {"reach": 450.0, "speed": 4.0, "life": 0.68, "lead": 4.0, "trail": 44.0, "squash": 0.25, "power": 1.0})
	f.debris(f.parts["rocks"], f.parts["dust"], c, ae, 16, 63, {"speed": 230.0, "up": 500.0, "size": 13.0, "life": 2.2, "trail": 0.34, "shadow": sb, "glow": 0.5})
	f.debris(f.parts["rocks_b"], f.parts["dust"], c + Vector2(0, -8), ae, 14, 83, {"speed": 260.0, "up": 580.0, "size": 11.0, "life": 2.3, "trail": 0.30, "shadow": sb, "glow": 0.4})
	f.drops(lq, c + Vector2(0, -8), ae, 56, 61, {"speed": 620.0, "size": 6.5, "life": 1.5, "spread": PI * 0.95, "area": Vector2(46, 14), "floor": c.y + 60.0})
	f.stains(f.parts["pool"], c + Vector2(0, -8), ae, 56, 61, {"speed": 620.0, "size": 6.5, "spread": PI * 0.95, "area": Vector2(46, 14), "floor": c.y + 34.0, "stay": 1.6, "depth": 26.0})
	f.flecks(b, c + Vector2(0, -40), ae, 1.0, 80, 331, 620.0, HOT, ORANGE, -PI * 0.5, TAU, 220.0, 2.0)
	f.ripple(c, 40.0 + 420.0 * (1.0 - exp(-3.4 * ae)), 0.7 * exp(-3.6 * ae))
	gust(f, ae, 1.3, 1.0)
	f.view["shake"] += f.hit_shake(ae, 20.0, 56.0, 0.8)
	# 灰と火の粉が降る
	f.embers(b, Rect2(-20, 60, 680, 280), ae, 90, 49, 120.0, ORANGE, RBMHeroFx.env(ae, 0.3, 0.6, 1.8, 2.6), 1.3, 18.0)
	var ash: RBMFxSprites = f.parts["steam"]
	for i in range(44):
		var born := 0.5 + 1.9 * n1(i, 351)
		var s := ae - born
		var fy := 150.0 + 170.0 * n1(i, 352)
		var y := -14.0 + (70.0 + 50.0 * n1(i, 353)) * s
		if s <= 0.0 or y > fy:
			continue
		f.book_puff(ash, Vector2(660.0 * n1(i, 354) + 14.0 * sin(s * 1.7 + i), y), 5.0 + 4.0 * n1(i, 355), 0.45, i, 0.0, 0.62, 0.75)
	# 冷える火口から立つ湯気
	for k in range(3):
		for j in range(17):
			var i := (j * 5) % 17
			var born := 1.20 + 0.22 * k + 1.75 * i / 17.0
			var u := (ae - born) / 1.15
			if u <= 0.0 or u >= 1.0:
				continue
			var thin := (1.0 - 0.40 * i / 17.0) * (1.0 if k == 1 else 0.78)
			f.plume_puff(ash, c + Vector2(-36.0 + 35.0 * k + 5.0 * sin(u * 4.0 + born * 1.5 + k * 2.0) + (20.0 - 4.0 * k) * u * u, (-22.0 if k == 1 else -13.0) - (66.0 if k == 1 else 52.0) * u), (12.0 + 19.0 * sqrt(u)) * thin, u, i + k * 17, Vector2.UP, 1.0, 0.86 * thin)
