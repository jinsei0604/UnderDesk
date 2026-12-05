extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_base.gd"
## 岩窟の番人の耐久勝利「番人は眠りにつく」（2026-12-04 採用。表示専用。戦闘の状態・乱数・保存データには触れない）:
## 両腕を広げて道を開ける（挑戦者を認める。目が二度ゆっくり光る）→ ずしりとしゃがみ込み、両手を地につく → 足元から石像に変わっていく（色が抜け、境目に白い石の粉がきらめく）
## → 頭まで石になり、目の光が消える → 足元から苔が這い上がり、斜めの光が差す。石像はそのまま戦場に残る（倒れない・崩れない）。
## 撃破（崩れて地面に沈む）とは逆に、形を保ったまま動かなくなる。
## ポーズ: 9=両腕を広げる 5=しゃがんで両手を地につく

const SOUNDS := ["enc:golem_eyes", "enc:golem_rumble", "enc:golem_crack", "enc:golem_pebbles", "enc:golem_windup"]
const EYE := Color(1.0, 0.82, 0.35)
const STONE := Color(1.3, 1.26, 1.18)
const MOSS := [Color("3f6b34"), Color("56873f"), Color("74a64c"), Color("9cc766")]
const OPEN := 0.25
const CROUCH := 1.0
const PET0 := 1.2
const PET1 := 2.4
var eye := 1.0
var front_y := INF
var moss := 0.0
var light := 0.0

func duration() -> float:
	return 3.3

## 目の光の位置（ポーズの画像の画素）。EYE_COLOR・EYE_TOL・EYE_REGION の find_color() の結果を前もって数えた値（2026-12-04）。
## 戦闘中に10万画素を数えると1ポーズ約11ms止まるため（決着のコマ・しゃがむコマ）。絵を変えたら test_rbm_survival_exit が数え直して知らせる。
const EYE_COLOR := Color(0.95, 0.8, 0.42)
const EYE_TOL := 0.38
const EYE_REGION := Rect2(60, 60, 400, 260)
const EYES := {0: Vector2(229.5, 213.5), 9: Vector2(247.5, 232.16667), 5: Vector2(227.5, 302.83334)}
var _eyes := {}
func _eye(pose: int) -> Vector2:
	if EYES.has(pose):
		return EYES[pose]
	if not _eyes.has(pose):
		_eyes[pose] = find_color(pose, EYE_COLOR, EYE_TOL, EYE_REGION)
	return _eyes[pose]

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	var r := Sprites.pose_rect(asset, 0, h)
	bs.pose = 0 if t < OPEN else (9 if t < CROUCH else 5)
	# 目が二度ゆっくり光る → 石になって消える
	var pulse := maxf(0.0, sin(clampf((t - OPEN) / 0.45, 0.0, 1.0) * PI)) + maxf(0.0, sin(clampf((t - OPEN - 0.45) / 0.4, 0.0, 1.0) * PI)) * 0.7
	eye = 1.0 + 1.4 * pulse
	if t > PET1 - 0.25:
		eye *= 1.0 - smoothstep(PET1 - 0.25, PET1 + 0.15, t)
	p.at(OPEN, "open", func(): p.sfx.play("enc:golem_windup", -8.0, 0.0, 0.5))
	p.at(OPEN + 0.05, "eyes", func(): p.sfx.play("enc:golem_eyes", -6.0))
	bs.foot = h
	p.at(CROUCH, "settle", func():
		p.sfx.play("enc:golem_rumble", -6.0, 0.0, 0.6)
		p.camera.shake(3, 0.25)
		p.fx_back.puff(h + Vector2(-70, 0), 9, 60, Color(0.62, 0.56, 0.58, 0.6), 0.8)
		p.fx_back.puff(h + Vector2(60, 0), 9, 60, Color(0.62, 0.56, 0.58, 0.6), 0.8))
	r = Sprites.pose_rect(asset, int(bs.pose), h)
	# 足元から石になっていく
	var q := smoothstep(PET0, PET1, t)
	front_y = lerpf(h.y + 4.0, r.position.y - 6.0, q) if t >= PET0 else INF
	p.at(PET0, "stone", func():
		p.sfx.play("enc:golem_rumble", -8.0, 0.0, 1.4)
		p.sfx.play("enc:golem_crack", -12.0, 0.0, -1.0, 0.85))
	for k in [1.55, 1.9, 2.2]:
		p.at(k, "flake%s" % k, func():
			p.sfx.play("enc:golem_pebbles", -16.0, 0.0, 0.5)
			p.fx.rocks(Vector2(h.x + p.fx.rng.randf_range(-40, 40), front_y), 3, Color(0.7, 0.68, 0.66), 0.35, 0.7, h.y + 4))
	p.at(PET1, "done", func():
		p.sfx.play("enc:golem_crack", -6.0, 0.0, -1.0, 0.7)
		p.camera.shake(2, 0.25)
		p.fx.rocks(r.position + Vector2(r.size.x * 0.25, 30), 4, Color(0.72, 0.7, 0.68), 0.4, 0.8, h.y + 4)
		p.fx.rocks(r.position + Vector2(r.size.x * 0.8, 40), 3, Color(0.72, 0.7, 0.68), 0.4, 0.8, h.y + 4))
	moss = smoothstep(PET1 - 0.1, 3.1, t)
	light = smoothstep(2.4, 3.1, t)

func _draw_body(ci: CanvasItem) -> void:
	if bs.is_empty():
		return
	# 石になっていない上の部分（そのまま）
	draw_sprite_band(ci, Color.WHITE, -INF, front_y)

func _draw_flat(_ci: CanvasItem) -> void:
	pass

## 石になった下の部分（色を抜く）
func _draw_dissolve(ci: CanvasItem) -> void:
	if bs.is_empty() or front_y == INF:
		return
	p.shader(p.boss_dissolve, "threshold", 0.0)
	p.shader(p.boss_dissolve, "desat", 1.0)
	p.shader(p.boss_dissolve, "rise", 0.0)
	draw_sprite_band(ci, STONE, front_y, INF)

func draw_top(ci: CanvasItem) -> void:
	if bs.is_empty():
		return
	var D := 2.0
	# 石になる境目: 白い石の粉のきらめき
	if front_y != INF and age < PET1 + 0.1:
		var cy := stage_to_canvas(Vector2(0, front_y)).y
		for i in range(70):
			var cx := 120.0 + 280.0 * n1(i, int(age * 12.0))
			var cc := Vector2(cx, cy + 6.0 * (n1(i, 3) - 0.5))
			if not opaque_at(cc):
				continue
			var at := canvas_to_stage(cc).snapped(Vector2(D, D))
			var a := 0.5 + 0.5 * n1(i, int(age * 20.0) + 7)
			ci.draw_rect(Rect2(at, Vector2(D, D)), Color(1.0, 0.98, 0.92, a))
	# 目の光
	if eye > 0.01:
		var ec := _eye(int(bs.pose))
		for e in ([ec + Vector2(-11, 0), ec + Vector2(11, 0)] if ec.x >= 0.0 else []):
			var c := canvas_to_stage(e)
			var k := clampf(eye, 0.0, 2.4)
			ci.draw_rect(Rect2(c - Vector2(9, 5), Vector2(18, 10)), Color(EYE, 0.10 * k))
			ci.draw_rect(Rect2(c - Vector2(5, 3), Vector2(10, 6)), Color(EYE, 0.22 * k))
			ci.draw_rect(Rect2((c - Vector2(3, 1)).snapped(Vector2(D, D)), Vector2(6, 2)), Color(1.0, 0.95, 0.7, minf(1.0, 0.55 * k)))
	# 苔（足元から這い上がる。絵の不透明な所だけ）
	if moss > 0.0:
		var top := 460.0 - 120.0 * moss
		for i in range(260):
			var cc := Vector2(130.0 + 250.0 * n1(i, 11), 460.0 - 160.0 * pow(n1(i, 12), 1.6))
			if cc.y < top or not opaque_at(cc):
				continue
			var grow := clampf((cc.y - top) / 26.0, 0.0, 1.0)
			var col: Color = MOSS[int(n1(i, 13) * 4.0) % 4]
			var at := canvas_to_stage(cc).snapped(Vector2(D, D))
			ci.draw_rect(Rect2(at, Vector2(D * (1.0 + float(n1(i, 14) > 0.4)), D * (1.0 + float(n1(i, 15) > 0.6)))), Color(col, grow))
	# 斜めに差す光（左上から）
	if light > 0.0:
		var rr := Sprites.pose_rect(asset, 0, home())
		var c := rr.get_center() + Vector2(0, -20)
		for k in range(5):
			var w := 34.0 - 5.0 * k
			var a0 := c + Vector2(-260 + 12 * k, -320)
			var a1 := c + Vector2(40 + 12 * k, 140)
			var n := (a1 - a0).normalized().orthogonal() * w
			ci.draw_colored_polygon(PackedVector2Array([a0 - n, a0 + n, a1 + n, a1 - n]), Color(1.0, 0.95, 0.8, 0.035 * light))
