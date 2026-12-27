extends "res://src/bossmaker/visuals/encounter/rbm_defeat_stage_base.gd"
## 異形紳士が倒れる（覚醒前）「最後の一礼」（2026-12-26 作り直し。流れは前の承認済みのまま。2026-12-27 ユーザーの希望で霧の中の赤い目をやめた）:
## 帽子に手をかけ、深く一礼する（薔薇の花びらが数枚、静かに降る）→ 一拍の静けさ → 音も無く、一瞬で深紅の花びらの渦と霧にほどける
## → 帽子が石畳に落ち、花びらが一枚とまる。遠くで鐘。

const SOUNDS := ["enc:gent_bow", "enc:gent_vanish", "enc:gent_bell"]
## 本番の紳士のコマ（motion_frames。要所の絵だけ）。
const FRAMES := ["hat_reach_00", "hat_reach_15", "bow_down_04", "bow_down_08", "bow_down_15"]
const GMotion = preload("res://src/bossmaker/visuals/rbm_gentleman_motion.gd")
const UNIT := 160.0 / 94.0
const ROSE := [Color("#4e0614"), Color("#b0162c"), Color("#ff7a80")]
const ROSE_DARK := [Color("#2c0410"), Color("#7c0e22"), Color("#d83c4c")]
const FOG := ["#12151f", "#1c212e", "#2a3040", "#3b4356", "#525c72", "#717c94", "#9aa5ba"]
const FOGFIRE := ["#1c060c", "#3a0a16", "#641022", "#961a30", "#c22c40", "#e65058", "#ff8c84", "#ffd0c4", "#fff0ea"]
const BOW := 0.42
const VANISH := 1.14
const BELL := 2.05
const HAT := [Vector2(62, 29), Vector2(62, 32), Vector2(68, 33), Vector2(77, 32), Vector2(82, 29), Vector2(82, 26), Vector2(79, 26), Vector2(78, 17), Vector2(70, 17), Vector2(64, 19), Vector2(66, 29)]
var frame := "hat_reach_00"
var hat: Node2D

func duration() -> float:
	return 2.95

func prepare() -> void:
	blow = {"hot": Color("#ffe6de"), "cool": Color("#d02c40"), "light": Color(1.0, 0.72, 0.62), "chips": [], "count": 0, "size": 0.0, "dust": FOG, "spark": 18}

func impact_pose() -> void:
	super.impact_pose()
	frame = ""

func _stand() -> Vector2:
	return home() + Vector2(8, 0)

func build(f: RBMHeroFxBase) -> void:
	f.parts["fog_b"] = f.mist_quad(f.back, FOG, {"grain": Vector2(92, 30), "seed": 2.0, "cover": 0.80})
	f.parts["fog_f"] = f.mist_quad(f.front, FOG, {"grain": Vector2(80, 22), "seed": 5.0, "cover": 0.72})
	f.parts["wisp"] = f.live(f.puff_layer(f.back, FOGFIRE, FOG))
	f.parts["petals"] = f.live(f.pixel_batch(f.front, false))
	hat = f.live(one_shape(f.front, GMotion.texture("hat_reach_00"), HAT, dot(_stand()) - Vector2(72, 112) * UNIT * 0.5, UNIT * 0.5))
	f.parts["petals2"] = f.live(f.pixel_batch(f.front, false))

func act(t: float, _dt: float) -> void:
	p.at(0.05, "cloth", func(): p.sfx.play("enc:gent_bow", -3.0))
	p.at(VANISH, "vanish", func(): p.sfx.play("enc:gent_vanish", 0.0))
	p.at(BELL, "bell", func(): p.sfx.play("enc:gent_bell", -8.0, 0.0, 2.2))
	bs.foot = _stand()
	if t < BOW:
		frame = GMotion.key_pose("hat_reach_%02d" % clampi(int(t / BOW * 16.0), 0, 15))
	elif t < BOW + 0.46:
		frame = GMotion.key_pose("bow_down_%02d" % clampi(int((t - BOW) / 0.46 * 16.0), 0, 15))
	else:
		frame = "bow_down_15"
	# 絵の座標（足元からの相対、絵の画素）で燃え広がらせる
	body["cell_px"] = 1.0
	body["pal"] = hexes(["#ffd0c4", "#ff6a68", "#c01c34", "#4e0614", "#1a0408"])
	body["burn"] = smoothstep(VANISH - 0.03, VANISH + 0.26, t)
	body["burn_from"] = Vector2(-22, -24)
	body["burn_reach"] = 74.0
	body["burn_dir"] = 0.6
	body["burn_grain"] = 0.12
	body["widths"] = Vector4(0.03, 0.08, 0.14, 0.26)
	gone = t > VANISH + 0.28

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	var foot: Vector2 = Vector2(bs.foot)
	if frame.is_empty():
		Sprites.draw(ci, asset, int(bs.get("pose", 11)), foot, mod)
		return
	ci.draw_set_transform(foot.round(), 0.0, Vector2(UNIT, UNIT))
	ci.draw_texture(GMotion.texture(frame), Vector2(-72, -112), mod)
	ci.draw_set_transform(Vector2.ZERO)

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(_stand())
	var a := t - VANISH
	var red := Color(1.0, 0.26, 0.30)
	var pb: RBMHeroFxBatch = f.parts["petals"]
	var wisp: RBMFxSprites = f.parts["wisp"]
	f.view["dim"] = 0.42 * RBMHeroFx.env(t, 0.10, VANISH - 0.25, VANISH + 0.7, VANISH + 1.35)
	f.view["dim_col"] = Color(0.01, 0.01, 0.04)
	# 前ぶれ: 花びらが数枚、上から静かに降ってくる
	for i in range(12):
		var s := t - 0.10 - 0.85 * n1(i, 11)
		if s <= 0.0:
			continue
		var y := g.y - 128.0 + 30.0 * n1(i, 12) + (46.0 + 18.0 * n1(i, 13)) * s
		var x := g.x + (n1(i, 14) - 0.5) * 110.0 + 9.0 * sin(s * 3.2 + i)
		if a > 0.0:
			x += 170.0 * a * a
			y -= 60.0 * a * a
		var fade := minf(1.0, s * 5.0) * (1.0 - smoothstep(g.y - 4.0, g.y + 6.0, y)) * (1.0 - smoothstep(0.35, 0.75, a))
		f.leaf(pb, Vector2(x, y), 3.4, 2.4, 0.9 * sin(s * 3.2 + i) + i, 0.25 + 0.75 * absf(sin(s * 4.6 + i)), ROSE if i % 3 != 0 else ROSE_DARK, fade)
	# 石畳の霧: お辞儀の間に低く集まり、ほどけた瞬間に内側から赤く照らされて広がり、帽子を残して晴れていく
	var pow_ := 0.62 * smoothstep(0.05, VANISH, t) + 0.55 * RBMHeroFx.env(a, 0.0, 0.25, 0.75, 1.55)
	pow_ *= 1.0 - smoothstep(VANISH + 1.05, duration() + 0.25, t)
	var glow := Vector3(0.62, 0.07, 0.10) * (exp(-3.2 * a) if a >= 0.0 else 0.0)
	var wide := 250.0 + 60.0 * smoothstep(0.0, 0.8, a)
	f.show_mist(f.parts["fog_b"], Rect2(g.x - wide, g.y - 58.0 - 16.0 * smoothstep(0.0, 0.5, a), wide * 2.0, 76.0 + 16.0 * smoothstep(0.0, 0.5, a)), t, pow_, {"lit": glow, "lit_at": Vector3(g.x, g.y - 16.0, 130.0)})
	f.show_mist(f.parts["fog_f"], Rect2(g.x - wide, g.y - 10.0, wide * 2.0, 46.0), t + 4.0, pow_ * 0.9, {"lit": glow, "lit_at": Vector3(g.x, g.y, 120.0)})
	if a < 0.0:
		return
	# 一瞬でほどける: 花びらの渦。体のあった所から、らせんを描いて広がり、風に乗って右上へ流れる
	for i in range(150):
		var s := a - 0.10 * n1(i, 21)
		var life := 0.85 + 0.85 * n1(i, 22)
		if s <= 0.0 or s >= life:
			continue
		var u := s / life
		var h := n1(i, 23)
		var spin := TAU * n1(i, 24) + (7.0 - 3.0 * h) * (1.0 - exp(-2.2 * s)) * 1.5
		var rad := (10.0 + 62.0 * n1(i, 25)) * (1.0 - exp(-5.0 * s))
		var drift := Vector2(70.0 + 120.0 * n1(i, 26), -36.0 - 40.0 * h) * pow(s, 1.7)
		var pos := g + Vector2(cos(spin) * rad, -8.0 - 74.0 * h - 26.0 * s + sin(spin) * rad * 0.32) + drift
		var near := sin(spin) > 0.0
		var sz := (3.6 if near else 2.8) * (0.8 + 0.5 * n1(i, 27))
		f.leaf(pb if not near else f.parts["petals2"], pos, sz, sz * 0.72, spin * 1.3 + i, 0.20 + 0.80 * absf(sin(s * (6.0 + 4.0 * n1(i, 28)) + i)), ROSE if near else ROSE_DARK, 1.0 - smoothstep(0.62, 1.0, u))
	f.lamp(g, 34.0, 170.0, red, 0.55 * exp(-4.5 * a))
	ally_glow(f, Color("#ff9088"), 0.45 * exp(-5.0 * a))
	gust(f, a, 0.18, 0.7)
	# 体のあった所に、煙が一筋だけ立ちのぼる
	for i in range(16):
		var s := a - 0.05 - 0.40 * n1(i, 31)
		var u := s / (0.65 + 0.45 * n1(i, 32))
		if u <= 0.0 or u >= 1.0:
			continue
		var at := g + Vector2((n1(i, 33) - 0.5) * 30.0 + 34.0 * u * u, -10.0 - 34.0 * n1(i, 34) - 46.0 * u)
		f.book_puff(wisp, at, (11.0 + 10.0 * n1(i, 36)) * (0.5 + 0.7 * sqrt(u)), 0.24 + 0.72 * u, i, 0.0, 0.62, 0.72)
	_hat(f, g, a)

func _hat(f: RBMHeroFxBase, g: Vector2, a: float) -> void:
	var from := g + Vector2(-21, -20) * UNIT * 0.5
	var rest := Vector2(g.x - 12.0, g.y - 5.5)
	var land := 1.02
	var u := clampf(a / land, 0.0, 1.0)
	var y := lerpf(from.y, rest.y, u * u) - 46.0 * 4.0 * u * (1.0 - u) * 0.55
	var x := lerpf(from.x, rest.x, u) + 5.0 * sin(u * 7.0) * (1.0 - u)
	var rot := lerpf(PI * 0.86, TAU, 1.0 - pow(1.0 - u, 1.6))
	var bounce := 0.0
	var c := a - land
	if c > 0.0 and c < 0.20:
		bounce = 4.0 * 3.0 * (c / 0.20) * (1.0 - c / 0.20)
	hat.add(0, Vector2(x, y - bounce), rot if u < 1.0 else TAU, Color.WHITE)
	p.at(VANISH + land, "hatland", func(): p.sfx.play("enc:gent_bow", -12.0, 0.0, 0.25, 0.8))
	# 残った帽子に月明かりが落ちる
	f.lamp(Vector2(rest.x, g.y), 14.0, 74.0, Color(0.62, 0.74, 1.0), 0.46 * smoothstep(land - 0.25, land + 0.45, a))
	# 最後に花びらが一枚、つばにとまる
	var s := a - 0.55
	if s > 0.0:
		var v := minf(s / 0.95, 1.0)
		var at := Vector2(rest.x + 5.0 + 9.0 * sin(v * 6.0) * (1.0 - v), lerpf(g.y - 92.0, rest.y + 1.0, v))
		f.leaf(f.parts["petals2"], at, 3.4, 2.4, lerpf(2.2 * sin(v * 9.0), 0.25, v), lerpf(0.25 + 0.75 * absf(sin(v * 11.0)), 0.9, v), ROSE, minf(1.0, s * 5.0))
