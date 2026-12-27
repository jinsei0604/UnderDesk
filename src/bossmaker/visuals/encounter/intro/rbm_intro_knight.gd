extends "res://src/bossmaker/visuals/encounter/rbm_intro_stage_base.gd"
## 騎士の登場（流れと時刻は案B・第2版のまま。2026-12-27 エフェクトを作り直し）。黒鉄の鎧・紫の布・紫に光る兜のすき間。
## 寄り: 夕日の光の筋の中、剣を地に立てて待つ騎士。兜のすき間に紫の光が走って灯り、紫の炎がもれる。
## 引き: 剣を顔の前に立てて礼をし、刃に紫の炎が根元から切っ先へ燃え上がる → 剣を払って低く構える（炎の弧・砕ける石畳・火花、
## 剣の風で土ぼこりが味方の方へ走る）→ 味方が身構える → 題字。
const SOUNDS := ["enc:knight_step", "enc:knight_visor", "enc:knight_raise", "enc:knight_ring", "enc:knight_swing"]
const PURPLE := Color(0.72, 0.42, 1.0)
const VIOLET := ["#1a0a2c", "#381458", "#5c2690", "#8644c8", "#b070ee", "#d2a2ff", "#ecd2ff", "#fbf2ff", "#ffffff"]
const VMIST := ["#140a20", "#20122e", "#301c42", "#442a5a", "#5d3f74", "#7e5c94", "#a684b8"]
const DUSTC := ["#4a3630", "#614840", "#7a5c50", "#957464", "#b08d7a", "#caa893", "#e2c6b2"]
const FLAME := [Color(0.30, 0.08, 0.62, 0.55), Color(0.62, 0.30, 1.0, 0.65), Color(0.96, 0.86, 1.0, 0.75)]
const VISOR := {0: Vector2(280, 182), 7: Vector2(254, 190), 8: Vector2(246, 222), 9: Vector2(240, 210), 2: Vector2(254, 222), 6: Vector2(232, 226), 3: Vector2(250, 218)}
const BLADE_8 := [Vector2(226, 224), Vector2(226, 104)]
const LIGHT := 0.80
const RAISE := 1.55
const RING := 1.75
const SWING := 2.52
var visor := 0.0
var flare := 0.0

func prepare() -> void:
	super.prepare()
	eye_color = PURPLE

func duration() -> float:
	return 4.5

func visor_point() -> Vector2:
	return px(VISOR.get(int(bs.get("pose", 0)), VISOR[0]), Vector2(bs.foot))

func build(f: RBMHeroFxBase) -> void:
	f.parts["beam"] = f.live(f.pixel_batch(f.back))
	f.parts["slab"] = f.slab_quad(f.back, "slab_slam", VIOLET, RBMFxBook.ROCK)
	f.parts["surge"] = f.book_quad(f.back, "surge", VIOLET, DUSTC, {"halo": 0.0, "seed": 4.0})
	f.parts["dust"] = f.live(f.puff_layer(f.back, VIOLET, DUSTC))
	f.parts["wisps"] = f.live(f.puff_layer(f.front, VIOLET, VMIST))
	f.parts["rocks"] = f.live(f.rock_layer(f.front, RBMFxBook.CASTLESTONE, VIOLET))
	f.parts["slash"] = f.slash_quad(f.front, ["#2a0f4a", "#6a2cb0", "#a060ea", "#d2a2ff", "#f4e4ff", "#ffffff"])
	f.parts["dust_f"] = f.live(f.puff_layer(f.front, VIOLET, DUSTC))
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func extra_top(ci: CanvasItem) -> void:
	if bs.is_empty() or visor <= 0.0:
		return
	var c := visor_point().snapped(Vector2(2, 2))
	var w := roundf(10.0 * clampf(visor * 1.4, 0.0, 1.0) / 2.0) * 2.0
	ci.draw_rect(Rect2(c - Vector2(w * 0.5 + 6, 5), Vector2(w + 12, 10)), Color(PURPLE, 0.18 * visor))
	ci.draw_rect(Rect2(c - Vector2(w * 0.5 + 3, 3), Vector2(w + 6, 6)), Color(PURPLE, 0.34 * visor))
	ci.draw_rect(Rect2(c - Vector2(w * 0.5, 1), Vector2(w, 2)), Color(PURPLE.lightened(0.6), minf(1.0, visor)))
	if flare > 0.0:
		for i in range(4):
			var fl := roundf((16.0 + 13.0 * i) * flare / 2.0) * 2.0
			ci.draw_rect(Rect2(c - Vector2(fl, 1), Vector2(fl * 2, 2)), Color(PURPLE.lightened(0.6 - 0.12 * i), 0.42 * flare))

func act(t: float, _dt: float) -> void:
	var home: Vector2 = p.boss_foot()
	open_from_list(t)
	fade_in(t, 0.36, 0.3)
	bars(t, 0.30)
	if t < 1.35:
		bs = {"pose": 7, "foot": home, "mod": Color(0.35, 0.33, 0.42), "rim": Color(0.6, 0.45, 0.9, 0.7), "rim_off": Vector2(-2, -2)}
		p.camera.cut(2, visor_point() + Vector2(-30, 40))
		dark_bg = 0.76
		ally_tint(Color(0.18, 0.18, 0.26))
		visor = 0.0
		flare = 0.0
		if t >= LIGHT:
			visor = ease_out((t - LIGHT) / 0.25)
			flare = 1.0 - clampf((t - LIGHT) / 0.35, 0.0, 1.0)
		p.se(0.36, "enc:knight_step", -6.0)
		p.se(LIGHT, "enc:knight_visor", -2.0)
		return
	p.at(1.35, "cut2", func(): p.camera.cut(1, Vector2(640, 360)))
	flare = 0.0
	var lift := smoothstep(1.35, 1.55, t)
	dark_bg = 0.76 * (1.0 - lift) + 0.30 * lift * (1.0 - smoothstep(SWING + 0.2, 3.9, t))
	ally_tint(Color(0.18, 0.18, 0.26).lerp(Color(0.9, 0.9, 0.95), lift))
	visor = 1.0
	bs = {"pose": 7, "foot": home, "mod": Color(0.35, 0.33, 0.42).lerp(Color.WHITE, lift)}
	if t >= RAISE:
		bs.pose = 8
	p.se(RAISE, "enc:knight_raise", -3.0)
	p.se(RING, "enc:knight_ring", -1.0)
	if t >= 2.40:
		bs.pose = 9
	if t >= SWING:
		bs.pose = 2
	p.at(SWING, "swing", func():
		p.sfx.play("enc:knight_swing", 0.0)
		p.camera.shake(3, 0.25))
	p.at(SWING + 0.03, "brace", func(): allies_brace(true, 4.0))
	p.at(3.6, "relax", func(): allies_brace(false))
	title_card(t, 2.80, PURPLE)

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(p.boss_foot())
	var b: RBMHeroFxBatch = f.parts["add"]
	var ws: RBMFxSprites = f.parts["wisps"]
	var out := tail(t)
	var purple := Color(0.34, 0.30, 1.0)
	# 夕日の光の筋と、その中を漂うちり
	var sun := (1.0 - 0.45 * smoothstep(1.35, 1.6, t)) * out
	beam(f.parts["beam"], Vector2(g.x + 96, -8), g + Vector2(4, 4), 22.0, 46.0, Color(1.0, 0.66, 0.42, 0.20 * sun), t, 0.55)
	motes(f.parts["beam"], Rect2(g.x - 60, 60, 170, g.y - 60), t, 34, 11, Color(1.0, 0.84, 0.66, 0.55 * sun))
	f.lamp(g, 40.0, 110.0, Color(1.0, 0.62, 0.36), 0.18 * sun)
	# 兜のすき間からもれる紫の炎
	var lit := smoothstep(LIGHT, LIGHT + 0.25, t) * out
	var vp := dot(visor_point())
	var burst := exp(-3.5 * maxf(t - LIGHT, 0.0))
	flame_edge(b, vp + Vector2(2, 0), vp + Vector2(7.0 + 3.0 * burst, -5.0 - 11.0 * burst), 2.0 + 1.8 * burst, t, 0.9 * lit, FLAME, 1.0)
	flame_edge(b, vp + Vector2(-3, 0), vp + Vector2(0.0 + 2.0 * burst, -5.0 - 8.0 * burst), 1.5 + 1.4 * burst, t + 0.4, 0.75 * lit, FLAME, 4.0)
	f.lamp(g, 62.0, 120.0, purple, (0.06 + 0.24 * burst) * lit * (0.88 + 0.12 * sin(t * 27.0)))
	f.flecks(b, vp, t - LIGHT, 0.7, 18, 13, 120.0, Color("#ffffff"), Color("#8644c8"), -PI * 0.35, PI * 1.1, -30.0, 1.2)
	# 礼: 刃に紫の炎が根元から切っ先へ
	var k := smoothstep(RING, RING + 0.30, t) * (1.0 - smoothstep(2.38, 2.44, t))
	if t >= RAISE and k > 0.0 and int(bs.pose) == 8:
		var lo := dot(px(BLADE_8[0], Vector2(bs.foot)))
		var hi := dot(px(BLADE_8[1], Vector2(bs.foot)))
		var tip := lo.lerp(hi, k)
		b.line(lo, tip, 1.0, Color(0.9, 0.75, 1.0, 0.75), Color(1, 1, 1, 0.95))
		flame_edge(b, lo + Vector2(0, 2), tip + Vector2(0, -16.0 * k), 9.0 * minf(1.0, k * 2.0), t, 1.0, FLAME, 2.0, 0.6)
		for i in range(10):
			var u := fposmod(t * (1.8 + 0.6 * n1(i, 21)) + n1(i, 22), 1.0)
			f.fire_puff(ws, lo.lerp(tip, n1(i, 23)) + Vector2((n1(i, 24) - 0.5) * 14.0 + 4.0 * sin(t * 7.0 + i), -26.0 * u), (9.0 + 6.0 * n1(i, 25)) * (1.0 - 0.4 * u), 0.10 + 0.72 * u, i, 1.0 * (1.0 - u), 1.0, k)
		if k > 0.92:
			f.twinkle(b, hi, 10.0 * RBMHeroFx.env(t, RING + 0.27, RING + 0.34, RING + 0.40, RING + 0.58), Color(0.95, 0.86, 1.0))
	f.lamp(g, 62.0, 150.0, purple, 0.20 * k)
	ally_glow(f, Color("#c89aff"), 0.65 * k)
	f.embers(b, Rect2(g.x - 46, g.y - 30, 92, 30), t, 20, 51, 80.0, Color("#c890ff"), k, 1.3, 7.0)
	# 剣を払う: 炎の弧、砕ける石畳、味方の方へ走る土ぼこり
	var a := t - SWING
	if a < 0.0:
		return
	var c0 := g + Vector2(-9, -40)
	f.show_slash(f.parts["slash"], [[c0, 50.0, 13.0, -PI * 0.30, -PI * 1.24], [c0 + Vector2(1, 2), 41.0, 5.0, -PI * 0.42, -PI * 1.18]], a, {"life": 0.46, "hold": 0.10, "draw": 0.05})
	var hit := g + Vector2(-55, -1)
	floor_slab(f.parts["slab"], hit, a - 0.03, 1.18, {"speed": 1.4, "start": 0.03, "unit": 0.52, "heat": 0.35 * exp(-5.0 * a), "lit": Color(0.34, 0.14, 0.6) * exp(-5.0 * a)})
	f.debris(f.parts["rocks"], null, hit, a - 0.03, 14, 31, {"speed": 95.0, "up": 170.0, "size": 5.4, "life": 1.1, "hot": 0.0, "area": Vector2(12, 4)})
	f.flecks(b, hit + Vector2(0, -2), a - 0.03, 0.55, 36, 41, 300.0, Color("#ffffff"), Color("#ffb060"), -PI * 0.72, PI * 0.8, 380.0, 1.4)
	f.flecks(b, hit + Vector2(0, -4), a - 0.03, 0.8, 26, 47, 210.0, Color("#ffffff"), Color("#9a58e0"), -PI * 0.6, PI * 1.0, 60.0, 1.4)
	for i in range(18):
		var u := (a - 0.04 - 0.10 * n1(i, 61)) / (0.45 + 0.35 * n1(i, 62))
		if u <= 0.0 or u >= 1.0:
			continue
		var th := lerpf(-PI * 0.34, -PI * 1.20, float(i) / 18.0)
		var q := c0 + Vector2.from_angle(th) * (48.0 + 9.0 * u)
		f.fire_puff(ws, q + Vector2(0, -12.0 * u), (9.0 + 7.0 * n1(i, 63)) * (1.0 - 0.35 * u), 0.12 + 0.8 * u, i, 1.2 * (1.0 - u), 1.0, 0.95)
	f.show_book(f.parts["surge"], hit + Vector2(26, 8), 0.40, a - 0.03, {"speed": 1.25, "start": 0.05, "heat": 0.45 * exp(-5.0 * a), "stretch": Vector2(1.28, 0.62), "erode": smoothstep(0.10, 0.66, a), "fade": 0.86 - 0.40 * smoothstep(0.10, 0.60, a), "light": 0.95})
	dust_run(f.parts["dust_f"], hit + Vector2(4, 4), a - 0.03, 16, 71, 46.0, 10.0, 6.0, 0.85, 7.0)
	f.lamp(hit, 14.0, 170.0, purple, 0.55 * exp(-6.0 * a))
	f.view["shake"] += f.hit_shake(a, 13.0, 80.0, 0.35)
	gust(f, a, 0.55)
	ally_glow(f, Color("#c89aff"), 0.75 * exp(-5.0 * a))
	f.embers(b, Rect2(hit.x - 30, hit.y - 14, 90, 16), t, 14, 81, 40.0, Color("#b070ee"), RBMHeroFx.env(a, 0.1, 0.4, 1.2, 1.9), 1.2, 6.0)
