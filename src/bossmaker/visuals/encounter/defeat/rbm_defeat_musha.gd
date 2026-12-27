extends "res://src/bossmaker/visuals/encounter/rbm_defeat_stage_base.gd"
## 朽ちた機械武者が倒れる「一閃、墨に散る」（2026-12-27 作り直し）: 居合の構えのまま止まる（風が止み、竹の葉が舞う）
## → 胴を一筋の光が走る → 静寂。単眼が消え、上の体が切り口に沿ってわずかにずれる → 切り口から墨が噴き出し、体が墨になって風に散る
## → 笠だけが宙に残り、ゆっくり落ちて地に着く（墨は地面に残らない）。
## 絵は本番のコマ描画（rbm_musha_frames.gd）の覚醒前のコマ（p0=居合の構え）。

const SOUNDS := ["enc:musha_wind", "enc:musha_slash", "enc:musha_ink_burst"]
const FRAMES := ["p0"]
const Frames = preload("res://src/bossmaker/visuals/rbm_musha_frames.gd")
const STEEL := ["#1a2234", "#3c4d6e", "#7f96ba", "#c2d4ea", "#f0f7ff", "#ffffff"]
const INKF := ["#04050a", "#080b12", "#0d111b", "#141a27", "#1f2839", "#33405a", "#566a8a", "#93a7c2", "#dfeaf6"]
const INKS := ["#030407", "#06080d", "#0a0d14", "#10141e", "#19202d", "#28324a", "#44546f"]
const CUT := 0.40
const BURST := 0.98
## 切り口（足元からの相対、ステージ px）と向き
const CUT_AT := Vector2(-6, -88)
const CUT_ANGLE := -0.36
## 笠の形（コマの絵の画素）
const HAT := [Vector2(187, 133), Vector2(190, 139), Vector2(211, 138), Vector2(213, 130), Vector2(230, 124), Vector2(238, 128), Vector2(250, 130), Vector2(262, 126), Vector2(268, 121), Vector2(266, 117), Vector2(242, 108), Vector2(225, 99), Vector2(216, 100), Vector2(205, 112)]
var hat: Node2D
var eye_on := true

func duration() -> float:
	return 2.95

func prepare() -> void:
	blow = {"hot": Color("#ffffff"), "cool": Color("#9fb4d0"), "light": Color(0.80, 0.88, 1.0), "chips": [], "count": 0, "size": 0.0, "dust": ["#2a2420", "#3a322c", "#4c423a", "#61554a", "#796b5e", "#938476", "#b0a192"], "spark": 26}

func impact_pose() -> void:
	(p.stage.get("_visuals")["boss"] as Control).visible = false
	bs = {"fr": "p0", "foot": home() + Vector2(8, 0)}

func chest_point() -> Vector2:
	return home() + Vector2(-6, -100)

func final_advance(t: float, dt: float) -> void:
	super.final_advance(t, dt)
	bs.foot = home() + Vector2(8, 0)

func _stand() -> Vector2:
	return home() + Vector2(8, 0)

func build(f: RBMHeroFxBase) -> void:
	f.parts["ink_b"] = f.book_quad(f.back, "air_b", INKF, INKS, {"halo": 0.0, "seed": 3.0})
	f.parts["wind"] = f.live(f.puff_layer(f.back, INKF, INKS))
	f.parts["cut"] = f.cut_quad(f.front, STEEL, {"glow_col": Vector3(0.75, 0.86, 1.0)})
	f.parts["ink"] = f.live(RBMFxLiquid.make(f.front, hexes(INKF), {"glow": 0.0, "thresh": 0.15}))
	f.parts["puffs"] = f.live(f.puff_layer(f.front, INKF, INKS))
	var wisp: Array = []
	for i in range(5):
		wisp.append(f.book_quad(f.back if i % 2 == 1 else f.front, "flame", INKF, INKS, {"halo": 0.0, "seed": 5.0 + i * 2.0}))
	f.parts["wisp"] = wisp
	hat = f.live(one_shape(f.front, Frames.texture("musha_frames/p0.png"), HAT, dot(_stand()) - Vector2(240, 280) * 0.5, 0.5))
	f.parts["leaves"] = f.live(f.pixel_batch(f.front, false))
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func act(t: float, _dt: float) -> void:
	p.at(0.02, "wind", func(): p.sfx.play("enc:musha_wind", -8.0, 0.0, 1.6))
	p.at(CUT, "slash", func():
		p.sfx.play("enc:musha_slash", 1.0)
		p.camera.shake(2, 0.12))
	p.at(BURST, "ink", func():
		p.sfx.play("enc:musha_ink_burst", 1.0)
		p.camera.shake(4, 0.35))
	bs.fr = "p0"
	bs.foot = _stand()
	eye_on = t < CUT + 0.10 or (t < CUT + 0.42 and int((t - CUT) / 0.055) % 3 == 0)
	var d := Vector2.from_angle(CUT_ANGLE)
	var n := Vector2(-d.y, d.x)
	var a := t - CUT
	var common := {"split_n": n, "split_d": CUT_AT.dot(n), "pal": hexes(["#dfeaf6", "#566a8a", "#141a27", "#080b12", "#04050a"]), "char_k": 1.0,
		"dark": 0.55 * smoothstep(BURST - 0.12, BURST, t), "dark_col": Vector3(0.02, 0.025, 0.04),
		"burn": smoothstep(BURST - 0.02, BURST + 0.24, t), "burn_from": CUT_AT, "burn_reach": 110.0, "burn_dir": 0.6, "burn_grain": 0.11, "widths": Vector4(0.012, 0.035, 0.10, 0.34)}
	body.merge(common, true)
	body["split_side"] = 1.0 if a > 0.0 else 0.0
	var slip := 10.0 * pow(clampf((a - 0.16) / (BURST - CUT - 0.16), 0.0, 1.0), 2.2)
	if a > 0.0 and t < BURST + 0.26:
		soul = {"foot": _stand() - d * slip}
		soul_body.merge(common, true)
		soul_body["split_side"] = -1.0
	else:
		soul = {}
	gone = t > BURST + 0.26

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	var s := Frames.state("p0", Vector2(bs.foot))
	Frames.draw(ci, s, mod)
	if not eye_on and soul.is_empty():
		_cover_eye(ci, Vector2(bs.foot))

func draw_soul(ci: CanvasItem, foot: Vector2, mod: Color) -> void:
	Frames.draw(ci, Frames.state("p0", foot), mod)
	if not eye_on:
		_cover_eye(ci, foot)

## 単眼が消えた時は、赤い画素の上を暗い色で覆う
func _cover_eye(ci: CanvasItem, foot: Vector2) -> void:
	ci.draw_rect(Rect2(foot + Vector2(218, 128) - Vector2(240, 280), Vector2(4, 6)), Color(0.05, 0.04, 0.05))

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(_stand())
	var c := g + CUT_AT * 0.5
	var d := Vector2.from_angle(CUT_ANGLE)
	var a := t - CUT
	var e := t - BURST
	var pf: RBMFxSprites = f.parts["puffs"]
	var wf: RBMFxSprites = f.parts["wind"]
	var ink: RBMFxLiquid = f.parts["ink"]
	var b: RBMHeroFxBatch = f.parts["add"]
	f.view["dim"] = 0.40 * RBMHeroFx.env(t, 0.0, CUT - 0.05, BURST + 0.10, BURST + 0.80)
	f.view["dim_col"] = Color(0.01, 0.015, 0.05)
	# 一筋の光。長さは体の幅よりずっと長く、引き終わると細い線だけが残って、体を光らせる
	var q: ColorRect = f.parts["cut"]
	f.show_cut(q, c + d * 150.0, c - d * 150.0, 5.0, a, {"life": 0.62, "draw": 0.05, "hold": 0.10, "open": 0.0, "t0": 0.5, "t1": 0.5, "thin": 1.0})
	f.lamp(g, 40.0, 230.0, Color(0.52, 0.76, 1.0), 0.85 * exp(-8.0 * a) if a >= 0.0 else 0.0)
	f.flecks(b, c, a, 0.5, 26, 11, 420.0, Color("#ffffff"), Color("#8fb0dc"), CUT_ANGLE + PI, 0.5, 60.0, 1.3)
	f.flecks(b, c, a, 0.5, 14, 13, 300.0, Color("#ffffff"), Color("#8fb0dc"), CUT_ANGLE, 0.4, 60.0, 1.2)
	ally_glow(f, Color("#cfe0ff"), 0.7 * exp(-7.0 * a) if a >= 0.0 else 0.0)
	# 切り口からにじむ墨
	if a > 0.12 and e < 0.05:
		for i in range(7):
			var u := fposmod((a - 0.12) * 2.6 + n1(i, 21), 1.0)
			var at := c + d * (n1(i, 22) - 0.5) * 40.0
			ink.add(at + Vector2(0, 26.0 * u * u), 1.9 * (1.0 - u) * smoothstep(0.12, 0.3, a), 0.30, 0.0, Vector2(0, 7.0 * u))
	# 墨が噴き出し、風に散る
	if e >= 0.0:
		f.show_book(f.parts["ink_b"], c + Vector2(8.0 * e * 10.0, 2.0 - 8.0 * e), 0.86, e, {"speed": 1.5, "start": 0.05, "kick": 0.08, "heat": 0.55, "light": 0.95, "erode": smoothstep(0.16, 0.62, e)})
		var od := {"speed": 520.0, "size": 5.4, "life": 0.72, "grav": 420.0, "spread": 0.9, "area": Vector2(10, 5), "floor": g.y - 2.0, "stretch": 0.026}
		_jet(ink, c, d, e, 34, 31, od)
		_jet(ink, c, -d, e, 34, 37, od)
		f.drops(ink, c + Vector2(0, -6), e, 30, 41, {"speed": 380.0, "size": 4.6, "life": 0.7, "grav": 460.0, "spread": PI * 1.4, "area": Vector2(12, 16), "floor": g.y - 2.0, "stretch": 0.022})
		f.view["shake"] += f.hit_shake(e, 10.0, 85.0, 0.35)
		gust(f, e, 0.45, 0.7)
		_wisps(f, g, e)
		for i in range(30):
			var s0 := 0.02 + 0.22 * n1(i, 51)
			var u := (e - s0) / (0.70 + 0.55 * n1(i, 52))
			if u <= 0.0 or u >= 1.0:
				continue
			var from := g + Vector2((n1(i, 53) - 0.5) * 50.0, -4.0 - 80.0 * n1(i, 54))
			var go := 1.0 - pow(1.0 - u, 2.0)
			var at := from + Vector2(135.0 * go + 26.0 * n1(i, 55), -34.0 * go * (0.3 + n1(i, 56)) + 7.0 * sin(u * 6.0 + i))
			f.book_puff(pf if i % 2 == 0 else wf, at, (17.0 + 13.0 * n1(i, 57)) * (0.8 + 0.4 * u), 0.14 + 0.44 * u, i, 0.0, 0.95, 0.95 * (1.0 - smoothstep(0.40, 0.95, u)))
	_leaves(f, t)
	_hat(f, g, e)

## 風に引かれて流れる墨の帯。右へ細く伸びて、夜に溶ける
func _wisps(f: RBMHeroFxBase, g: Vector2, e: float) -> void:
	for i in range(5):
		var q: ColorRect = f.parts["wisp"][i]
		var u := (e - 0.05 - 0.07 * i) / (0.80 + 0.25 * n1(i, 91))
		if u <= 0.0 or u >= 1.0:
			q.visible = false
			continue
		var at := _wisp(g, i, u)
		var dir := (_wisp(g, i, minf(u + 0.02, 1.0)) - _wisp(g, i, maxf(u - 0.02, 0.0))).normalized()
		f.show_flame(q, at, dir, lerpf(0.52, 0.30, u), e + i * 0.3, {"heat": 0.5, "light": 1.0, "erode": smoothstep(0.35, 1.0, u), "phase": 7.0 * i, "tail": 1.0})

func _wisp(g: Vector2, i: int, u: float) -> Vector2:
	var go := 1.0 - pow(1.0 - u, 1.8)
	return g + Vector2((n1(i, 93) - 0.6) * 30.0, -12.0 - 17.0 * i) + Vector2((150.0 + 50.0 * n1(i, 94)) * go, -30.0 * go * (0.3 + n1(i, 95)) + 7.0 * sin(u * 6.0 + i * 1.7) * u)

## 切り口の向きへ細く噴く墨
func _jet(ink: RBMFxLiquid, o: Vector2, dir: Vector2, age_: float, n: int, seed_: int, opt: Dictionary) -> void:
	for k in range(n):
		var a := age_ - 0.10 * n1(k, seed_ + 7)
		var li := float(opt["life"]) * (0.5 + 0.5 * n1(k, seed_))
		if a <= 0.0 or a > li:
			continue
		var v := dir.rotated((n1(k, seed_ + 1) - 0.5) * float(opt["spread"])) * float(opt["speed"]) * (0.2 + 0.85 * n1(k, seed_ + 2))
		var pos := o + Vector2((n1(k, seed_ + 3) - 0.5) * 24.0, (n1(k, seed_ + 4) - 0.5) * 10.0) + v * (1.0 - exp(-2.6 * a)) / 2.6 + Vector2(0, 0.5 * float(opt["grav"]) * a * a)
		if pos.y > float(opt["floor"]):
			continue
		var u := a / li
		ink.add(pos, float(opt["size"]) * (0.35 + 0.9 * pow(n1(k, seed_ + 5), 2.0)) * (1.0 - u * u), 0.55 - 0.3 * u, 0.0, (v * exp(-2.6 * a) + Vector2(0, float(opt["grav"]) * a)) * float(opt["stretch"]))

## 笠: 噴き出した墨にあおられて舞い上がり、揺れながら落ちて、地に着く
func _hat(f: RBMHeroFxBase, g: Vector2, e: float) -> void:
	if e < 0.0:
		return
	var c: Vector2 = hat.pieces[0]["c"]
	var rest := Vector2(g.x + 12.0, g.y - 5.0)
	var up := 34.0 * (1.0 - exp(-7.0 * e))
	var fall := maxf(0.0, e - 0.24)
	var y := c.y - up + 66.0 * fall * minf(1.0, fall * 1.8)
	var land := y >= rest.y
	var sway := sin(e * 5.4)
	var near := smoothstep(rest.y - 26.0, rest.y, y)
	var x := lerpf(c.x, rest.x, smoothstep(0.0, 1.35, e)) + 9.0 * sway * (1.0 - near) * smoothstep(0.0, 0.3, e)
	var rot := 0.32 * cos(e * 5.4) * (1.0 - near) * smoothstep(0.0, 0.25, e)
	var pos := Vector2(x, minf(y, rest.y))
	var b: RBMHeroFxBatch = f.parts["leaves"]
	var w := lerpf(8.0, 19.0, smoothstep(60.0, 0.0, rest.y - pos.y))
	var sh := Color(0.02, 0.015, 0.02, 0.5)
	b.quad(Vector2(pos.x - w, g.y + 1), Vector2(pos.x + w, g.y + 1), Vector2(pos.x + w - 3, g.y + 3), Vector2(pos.x - w + 3, g.y + 3), sh, sh, sh, sh)
	hat.add(0, pos if not land else pos.round(), rot if not land else 0.0)
	f.lamp(Vector2(rest.x, g.y), 14.0, 74.0, Color(0.42, 0.68, 1.0), 0.30 * smoothstep(0.9, 1.5, e))

func _leaves(f: RBMHeroFxBase, t: float) -> void:
	var b: RBMHeroFxBatch = f.parts["leaves"]
	var cols := [Color("#24401c"), Color("#5d8a32"), Color("#a9cf62")]
	for i in range(16):
		var a := t + 0.35 - 2.6 * n1(i, 71)
		if a <= 0.0:
			continue
		var still := smoothstep(CUT - 0.05, CUT, t) * (1.0 - smoothstep(BURST - 0.02, BURST + 0.05, t))
		# 斬られてから噴き出すまでの静けさの間は、葉もほとんど止まって見える
		var held := minf(maxf(t - CUT, 0.0), BURST - CUT) * 0.86
		a -= held
		var x := -30.0 + 700.0 * n1(i, 72) + 92.0 * a + 8.0 * sin(a * 3.0 + i)
		var y := 60.0 + 90.0 * n1(i, 73) + (34.0 + 26.0 * n1(i, 74)) * a + 5.0 * sin(a * 4.4 + i * 2.0)
		if x > 660.0 or y > 330.0:
			continue
		f.leaf(b, Vector2(x, y), 4.2, 1.6, 0.5 + 0.9 * sin(a * (3.4 + n1(i, 75)) + i), 0.35 + 0.65 * absf(sin(a * 5.0 + i * 1.3)), cols, minf(1.0, a * 4.0) * (1.0 - 0.1 * still))
