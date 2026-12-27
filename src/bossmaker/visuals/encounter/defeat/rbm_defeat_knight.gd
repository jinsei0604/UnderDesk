extends "res://src/bossmaker/visuals/encounter/rbm_defeat_stage_base.gd"
## 騎士が倒れる「剣だけが残る」（2026-12-27 ユーザーの指示: 全身が消える・炎は出さない・剣だけを残す）: よろめき、剣を地に突き立てて
## 体を支える（石畳が割れる・火花）→ 鎧の継ぎ目と兜の奥に紫の光が走り、ゆらいで、ふっと消える
## → 力を失った体が、頭から足元へ細かい塵になって崩れ、風に流されて消える → 突き立った剣だけが立っている（夕日が刃を走る）。

const SOUNDS := ["enc:knight_plant", "enc:knight_fade", "enc:knight_visor", "enc:knight_ring", "enc:musha_wind"]
const VIOLET := ["#1a0a2c", "#381458", "#5c2690", "#8644c8", "#b070ee", "#d2a2ff", "#ecd2ff", "#fbf2ff", "#ffffff"]
const DUSTC := ["#4a3630", "#614840", "#7a5c50", "#957464", "#b08d7a", "#caa893", "#e2c6b2"]
const ASHC := ["#2c2832", "#3b3641", "#4d4752", "#625b65", "#7a727b", "#968c92", "#b5aaab"]
const SUN := Color("#ffdca0")
const PLATE := ["#15101c", "#231b2c", "#352b40", "#4a3f56", "#635870", "#83788e", "#aca2b4"]
const SWORD := [Rect2(184, 316, 60, 20), Rect2(196, 332, 34, 132)]
# 剣の柄（元の絵では手で隠れている所）。絵の画素（元の絵の 4 画素）ごとの点
const GRIP := [
	"..kkk..",
	".kabbk.",
	"kabbbck",
	"kbbbcck",
	".kbcck.",
	".kkkkk.",
	".kwvuk.",
	".kvvuk.",
	".kkkkk.",
	".kwvuk.",
	".kvvuk.",
	".kkkkk.",
	".kwvuk.",
	".kvvuk.",
]
const GRIP_COLS := {"k": Color("#0b0810"), "a": Color("#e2ded8"), "b": Color("#a5a1aa"), "c": Color("#6d6878"), "w": Color("#8a5aa6"), "v": Color("#5e3a7a"), "u": Color("#3a2350")}
const GRIP_AT := Rect2(198, 260, 28, 56)
const PLANT := 0.30
## 紫の光が消える → 体が塵になり始める → 体が無くなる → 光が刃を走る
const DARKEN := 0.98
const FADE := 1.10
const GONE := 1.86
const GLINT := 2.12
const POSE := 6
var visor := 1.0
var grip: Node2D
## 塵の粒: 元の絵の画素を写した [場所（ドット）, 色, 崩れる時刻, 番号]
var grains: Array = []

func duration() -> float:
	return 2.85

func prepare() -> void:
	blow = {"hot": Color("#fffaf0"), "cool": Color("#ffb060"), "light": Color(1.0, 0.86, 0.7), "chips": PLATE, "count": 8, "size": 5.0, "dust": DUSTC, "spark": 30, "glare": 0.45}

func _stand() -> Vector2:
	return home() + Vector2(18, 0)

func build(f: RBMHeroFxBase) -> void:
	var foot := _stand()
	var r := Sprites.pose_rect(asset, POSE, foot)
	make_cracks(POSE, foot, r.position + r.size * Vector2(0.52, 0.36), 6, 46.0, 14, 0.12)
	f.parts["slab"] = f.slab_quad(f.back, "slab_slam", VIOLET, RBMFxBook.ROCK)
	f.parts["puffs"] = f.live(f.puff_layer(f.back, VIOLET, DUSTC))
	f.parts["ash_b"] = f.live(f.puff_layer(f.back, VIOLET, ASHC))
	var unit := float(Sprites.meta(asset).scale) * 0.5
	grip = f.live(one_shape(f.back, f.pixel_art(GRIP, GRIP_COLS), [Vector2.ZERO, Vector2(7, 0), Vector2(7, 14), Vector2(0, 14)], Sprites.origin(asset, foot) * 0.5 + GRIP_AT.position * unit, 4.0 * unit))
	f.parts["ash_f"] = f.live(f.puff_layer(f.front, VIOLET, ASHC))
	f.parts["grain"] = f.live(f.pixel_batch(f.front, false))
	f.parts["add"] = f.live(f.pixel_batch(f.front))
	_sample_grains(foot, r)

## 立っている絵の画素から、塵の粒を拾っておく（剣の所は拾わない）
func _sample_grains(foot: Vector2, r: Rect2) -> void:
	grains.clear()
	var img := pose_image(POSE)
	if img == null:
		return
	var k := float(Sprites.meta(asset).scale)
	var o := Sprites.origin(asset, foot)
	var box: Array = Sprites.meta(asset).poses[POSE]["bbox"]
	var step := 6
	var i := 0
	for y in range(int(box[1]), int(box[1]) + int(box[3]), step):
		for x in range(int(box[0]), int(box[0]) + int(box[2]), step):
			i += 1
			var q := Vector2(x, y) + Vector2(n1(i, 71), n1(i, 72)) * float(step)
			if q.x >= img.get_width() or q.y >= img.get_height():
				continue
			var c := img.get_pixel(int(q.x), int(q.y))
			if c.a < 0.5 or (SWORD[0] as Rect2).has_point(q) or (SWORD[1] as Rect2).has_point(q):
				continue
			var at := o + q * k
			var d := clampf((at.y - r.position.y) / r.size.y, 0.0, 1.0)
			c = c.lerp(Color("#a89ea6"), 0.26 if c.get_luminance() < 0.16 else 0.12)
			grains.append([at * 0.5, c, lerpf(FADE, GONE, clampf(0.80 * d + 0.20 * n1(i, 73), 0.0, 1.0) * 0.94), i])

func act(t: float, _dt: float) -> void:
	p.at(PLANT, "plant", func():
		p.sfx.play("enc:knight_plant", 0.0)
		p.camera.shake(4, 0.3))
	p.at(PLANT + 0.35, "leak", func(): p.sfx.play("enc:knight_visor", -6.0))
	p.at(FADE - 0.06, "fade", func():
		p.sfx.play("enc:knight_fade", 1.0)
		p.camera.shake(2, 0.3))
	p.at(FADE + 0.02, "wind", func(): p.sfx.play("enc:musha_wind", -5.0, 0.30, 1.2, 1.1))
	p.at(GLINT, "ring", func(): p.sfx.play("enc:knight_ring", -6.0, 0.0, 0.8, 1.15))
	visor = 1.0 + 0.35 * sin(t * 37.0) * smoothstep(PLANT, DARKEN, t) + 0.6 * smoothstep(DARKEN - 0.25, DARKEN - 0.05, t)
	visor *= 1.0 - smoothstep(DARKEN, DARKEN + 0.12, t)
	if t < PLANT:
		bs.pose = 11
		bs.foot = _stand() + Vector2(roundf(4.0 * sin(PI * t / PLANT)) * 2.0, 0)
	else:
		bs.pose = POSE
		bs.foot = _stand()
		if t > PLANT + 0.2 and t < DARKEN:
			bs.foot.x += 2.0 if int(t / 0.05) % 2 == 0 else 0.0
	fit_cracks()
	var r := body_rect()
	body["crack"] = smoothstep(PLANT + 0.10, DARKEN - 0.10, t)
	body["crack_glow"] = (0.8 + 0.2 * sin(t * 29.0) + 0.4 * smoothstep(DARKEN - 0.3, DARKEN, t)) * (1.0 - smoothstep(DARKEN, DARKEN + 0.14, t))
	body["crack_hot"] = Vector3(0.98, 0.90, 1.0)
	body["crack_warm"] = Vector3(0.72, 0.36, 1.0)
	body["crack_dark"] = Vector3(0.03, 0.01, 0.06)
	body["desat"] = 0.75 * smoothstep(DARKEN, FADE + 0.2, t)
	body["pal"] = hexes(["#f2e8e2", "#c4bab9", "#8d8488", "#5e5760", "#3f3944"])
	body["char_k"] = 0.55
	body["burn"] = RBMHeroFx.ramp(t, FADE, GONE)
	body["burn_from"] = Vector2(r.get_center().x, r.position.y)
	body["burn_axis"] = Vector2(0, 1)
	body["burn_reach"] = r.size.y
	body["burn_dir"] = 0.80
	body["burn_grain"] = 0.16
	body["widths"] = Vector4(0.010, 0.030, 0.070, 0.16)
	gone = t > GONE + 0.02

func visor_point(c: Vector2 = Vector2(214, 196)) -> Vector2:
	return canvas_to_stage(c + Vector2(0, 38))

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(_stand())
	var tip := dot(Sprites.origin(asset, _stand()) + Vector2(210, 460) * float(Sprites.meta(asset).scale))
	var purple := Color(0.34, 0.30, 1.0)
	var pf: RBMFxSprites = f.parts["puffs"]
	var b: RBMHeroFxBatch = f.parts["add"]
	f.view["dim"] = 0.36 * RBMHeroFx.env(t, PLANT + 0.1, DARKEN - 0.1, DARKEN + 0.05, DARKEN + 0.35)
	f.view["dim_col"] = Color(0.05, 0.02, 0.09)
	# 剣を突き立てる: 石畳が割れて、火花と土煙
	var ap := t - PLANT
	f.show_slab(f.parts["slab"], tip + Vector2(2, 0), ap, {"speed": 1.4, "start": 0.03, "unit": 0.40, "heat": 0.0})
	f.flecks(b, tip, ap, 0.45, 30, 11, 260.0, Color("#ffffff"), Color("#ffb060"), -PI * 0.5, PI * 1.1, 420.0, 1.3)
	for i in range(14):
		var u := (ap - 0.02 * n1(i, 12)) / (0.45 + 0.3 * n1(i, 13))
		if u <= 0.0 or u >= 1.0:
			continue
		var side := -1.0 if i % 2 == 0 else 1.0
		f.book_puff(pf, tip + Vector2(side * (8.0 + 30.0 * (1.0 - exp(-5.0 * ap)) * (0.4 + 0.6 * n1(i, 14))), 3.0 - 6.0 * n1(i, 15) - 6.0 * u), (9.0 + 8.0 * n1(i, 16)) * (0.5 + 0.7 * sqrt(u)), 0.2 + 0.76 * u, i, 0.0, 0.95, 0.9)
	# 継ぎ目の紫の光: 床と味方をかすかに照らし、ふっと消える
	var leak := smoothstep(PLANT + 0.15, DARKEN, t) * (1.0 - smoothstep(DARKEN, DARKEN + 0.14, t))
	f.lamp(g, 44.0, 130.0, purple, leak * 0.75 * (0.88 + 0.12 * sin(t * 31.0)))
	ally_glow(f, Color("#c89aff"), 0.40 * leak)
	if t >= FADE - 0.02:
		grip.add(0, grip.pieces[0]["c"])
		_dust(f, g, t)

## 体が、頭から足元へ細かい塵になって崩れ、波打つ帯になって、風で右の空へ流れていく
func _dust(f: RBMHeroFxBase, g: Vector2, t: float) -> void:
	var r := body_rect(POSE)
	var top := r.position.y * 0.5
	var high := r.size.y * 0.5
	# うすい塵の煙（粒の帯の中をうめる）
	var back: RBMFxSprites = f.parts["ash_b"]
	for i in range(34):
		var k := (float(i) + n1(i, 91)) / 34.0
		var a := t - lerpf(FADE, GONE, k)
		var u := a / (0.70 + 0.40 * n1(i, 92))
		if u <= 0.0 or u >= 1.0:
			continue
		var from := Vector2(g.x + 30.0 * (n1(i, 94) - 0.5), top + high * k * 0.92)
		f.book_puff(back, from + _blow(from, a, 0.55 + 0.5 * n1(i, 93), n1(i, 95)), (18.0 + 14.0 * n1(i, 97)) * (0.5 + 0.9 * sqrt(u)), 0.24 + 0.70 * u, i, 0.0, 1.0, 0.36 * minf(1.0, u * 6.0))
	# 塵の粒: 元の絵の色のまま。速くなるほど風の向きへ筋を引き、夕日を受けた粒が時々光る
	var gb: RBMHeroFxBatch = f.parts["grain"]
	var b: RBMHeroFxBatch = f.parts["add"]
	for e in grains:
		var i: int = e[3]
		var a: float = t - float(e[2])
		var life := 0.65 + 0.60 * n1(i, 81)
		if a <= 0.0 or a >= life:
			continue
		var u := a / life
		var w := 0.45 + 0.75 * n1(i, 82)
		var from: Vector2 = e[0]
		var at := from + _blow(from, a, w, n1(i, 84))
		var c: Color = e[1]
		c.a = 1.0 - smoothstep(0.60, 1.0, u)
		var long := minf(5.0, 9.0 * a * a * w)
		var thick := 2.0 if u < 0.40 and i % 3 != 0 else 1.0
		if long > 1.5:
			var tail_c := Color(c, 0.0)
			gb.line(at - Vector2(long, -0.16 * long), at, thick, tail_c, c)
		else:
			gb.dot_px(at, thick, c)
		if i % 17 == 3:
			b.dot_px(at, 1.0, Color(SUN, 0.95 * c.a * maxf(0.0, sin(a * 11.0 + i))))
	# 風に吹かれて、足元の砂ぼこりも低く走る
	var front: RBMFxSprites = f.parts["ash_f"]
	for i in range(16):
		var a := t - FADE - 0.10 - 0.55 * n1(i, 101)
		var u := a / (0.55 + 0.35 * n1(i, 102))
		if u <= 0.0 or u >= 1.0:
			continue
		f.book_puff(front if i % 5 == 0 else back, g + Vector2(-20.0 + 44.0 * n1(i, 103) + (60.0 * a + 120.0 * a * a) * (0.6 + 0.6 * n1(i, 104)), 5.0 - 5.0 * n1(i, 105) - 5.0 * u), (12.0 + 10.0 * n1(i, 106)) * (0.45 + 0.8 * sqrt(u)), 0.24 + 0.72 * u, i + 5, 0.0, 0.95, 0.42)

## 風: はじめはほどけるようにゆっくり、すぐに速く。隣どうしの粒が同じ波に乗る
func _blow(from: Vector2, a: float, w: float, r: float) -> Vector2:
	var x := 10.0 * a * w + 250.0 * a * a * w
	return Vector2(x, -(10.0 + 34.0 * r) * a - 30.0 * a * a * r + 9.0 * sin(x * 0.035 + from.y * 0.045 - a * 2.0) * smoothstep(0.1, 0.6, a))

func draw_top(ci: CanvasItem) -> void:
	if age >= FADE - 0.02:
		_draw_sword(ci)
	if gone or bs.is_empty() or visor <= 0.03 or int(bs.pose) != POSE or age > FADE:
		return
	var c := visor_point().snapped(Vector2(2, 2))
	var k := clampf(visor, 0.0, 1.8)
	ci.draw_rect(Rect2(c - Vector2(12, 5), Vector2(22, 10)), Color(0.55, 0.22, 0.95, 0.26 * minf(k, 1.4)))
	ci.draw_rect(Rect2(c - Vector2(8, 3), Vector2(16, 6)), Color(0.75, 0.45, 1.0, 0.45 * minf(k, 1.4)))
	ci.draw_rect(Rect2(c - Vector2(6, 1), Vector2(12, 2)), Color(0.97, 0.90, 1.0, minf(1.0, k)))

func _draw_sword(ci: CanvasItem) -> void:
	for r in SWORD:
		draw_part(ci, POSE, _stand(), r)
	var a := age - GLINT
	if a < 0.0 or a > 0.5:
		return
	var k := float(Sprites.meta(asset).scale)
	var o := Sprites.origin(asset, _stand())
	var y := lerpf(456.0, 326.0, a / 0.5)
	var at := (o + Vector2(206, y) * k).snapped(Vector2(2, 2))
	var s := sin(PI * a / 0.5)
	ci.draw_rect(Rect2(at + Vector2(-6, -4), Vector2(18, 8)), Color(1.0, 0.82, 0.5, 0.45 * s))
	ci.draw_rect(Rect2(at + Vector2(-6, -2), Vector2(18, 4)), Color(1.0, 0.97, 0.86, 0.95 * s))
	if a > 0.36:
		var u := (a - 0.36) / 0.14
		var c := (o + Vector2(190, 322) * k).snapped(Vector2(2, 2))
		var ln := roundf(8.0 * sin(PI * u)) * 2.0
		ci.draw_rect(Rect2(c - Vector2(ln, 0), Vector2(ln * 2 + 2, 2)), Color(1, 0.96, 0.85, 1))
		ci.draw_rect(Rect2(c - Vector2(0, ln), Vector2(2, ln * 2 + 2)), Color(1, 0.96, 0.85, 1))
