extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_base.gd"
## ぬいぐるみの耐久勝利「糸に引かれて帰る」（2026-12-04 採用。表示専用。戦闘の状態・乱数・保存データには触れない）:
## 首をかしげて上を見る → 上から糸の付いた大きな縫い針が降りてきて、頭の後ろにちくりと縫い留める
## → 糸がぴんと張り、ぬいぐるみが持ち上げられる（足がぶらぶら、左右に小さく揺れる）→ そのまま上へ引き上げられて見えなくなる
## → 取れたボタンが一つだけ落ちてきて、床で二回はねて止まる。撃破（布がほどけて崩れる）とは逆に、持ち主の所へ帰っていく。
## 覚醒後は黒い糸・黒い針。絵: 戦闘の12ポーズ（0=立つ・11=首をかしげる）。

const SOUNDS := ["enc:sparkle", "game:ice_impact_light", "game:wind_move", "game:neutral_staff_tap", "game:ui_cursor"]
const TILT := 0.15
const NEEDLE := 0.4
const STITCH := 0.85
const TUG := 1.1
const LIFT := 1.3
const BUTTON := 2.05
var _top := Vector2.ZERO
var _lift := 0.0

func duration() -> float:
	return 2.95

func _cols() -> Array:
	return [Color("#c83a3a"), Color("#e8e8f0"), Color("#9aa0b0")] if not awake else [Color("#2a0c14"), Color("#3a3440"), Color("#1a1620")]

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	bs.pose = 0 if t < TILT else 11
	var r := Sprites.pose_rect(asset, 11, h)
	_top = Vector2(r.position.x + r.size.x * 0.5, r.position.y + 8.0)
	if t < TUG:
		bs.foot = h
		_lift = 0.0
	else:
		var x := t - TUG
		var tug := 6.0 * sin(clampf(x / 0.2, 0.0, 1.0) * PI) if x < 0.2 else 0.0
		var up := 0.0 if t < LIFT else 30.0 * (t - LIFT) + 700.0 * pow(t - LIFT, 2.0)
		_lift = tug + up
		var sway := roundf(8.0 * sin((t - TUG) * 9.0) * clampf((t - TUG) / 0.3, 0.0, 1.0) / 2.0) * 2.0
		bs.foot = (h + Vector2(sway, -_lift)).round()
	p.at(NEEDLE, "needle", func(): p.sfx.play("enc:sparkle", -10.0, 0.0, -1.0, 1.4))
	p.at(STITCH, "stitch", func():
		p.sfx.play("game:ice_impact_light", -10.0, 0.0, 0.2, 1.8)
		p.camera.shake(1, 0.1))
	p.at(TUG, "tug", func(): p.sfx.play("game:wind_move", -10.0, 0.0, 0.5, 1.3))
	p.at(LIFT, "lift", func(): p.sfx.play("game:wind_move", -8.0, 0.0, -1.0, 0.9))
	p.at(BUTTON + 0.42, "b1", func(): p.sfx.play("game:neutral_staff_tap", -6.0, 0.0, -1.0, 1.8))
	p.at(BUTTON + 0.68, "b2", func(): p.sfx.play("game:neutral_staff_tap", -12.0, 0.0, -1.0, 2.0))
	if bs.foot.y < -60.0:
		gone = true

## 針の先（頭の後ろ）の今の位置。降りてくる間は上から、留めた後はぬいぐるみと一緒に動く。
func _needle_tip() -> Vector2:
	var stitch_at := _top + Vector2(10, 6)
	if age < STITCH:
		var q := clampf((age - NEEDLE) / (STITCH - NEEDLE), 0.0, 1.0)
		var e := 1.0 - (1.0 - q) * (1.0 - q)
		return Vector2(stitch_at.x + 40.0 * (1.0 - e), lerpf(-80.0, stitch_at.y, e))
	return stitch_at + (Vector2(bs.foot) - home())

func _draw_body(ci: CanvasItem) -> void:
	var D := 2.0
	var cols := _cols()
	if not gone and not bs.is_empty():
		draw_sprite(ci, Color.WHITE)
	# 糸と縫い針
	if age > NEEDLE and not gone:
		var tip := _needle_tip()
		var slack := 0.0 if age > TUG else 1.0
		var top := Vector2(tip.x + 30.0 * slack, -40.0)
		var steps := 24
		var prev := top
		for i in range(1, steps + 1):
			var u := float(i) / steps
			var q := top.lerp(tip + Vector2(-2, -26), u) + Vector2(10.0 * slack * sin(u * PI), 0)
			ci.draw_line(prev.round(), q.round(), cols[0], 3.0)
			prev = q
		# 針（太い銀の棒・頭に糸の穴。留めた後は先が頭の後ろに隠れる）
		var head := tip + Vector2(-2, -48)
		ci.draw_rect(Rect2((head + Vector2(-4, 0)).snapped(Vector2(D, D)), Vector2(8, 44)), Color(0.12, 0.12, 0.16))
		ci.draw_rect(Rect2((head + Vector2(-2, 2)).snapped(Vector2(D, D)), Vector2(4, 42)), cols[1])
		ci.draw_rect(Rect2((head + Vector2(0, 2)).snapped(Vector2(D, D)), Vector2(2, 42)), cols[2])
		ci.draw_rect(Rect2((head + Vector2(-2, 4)).snapped(Vector2(D, D)), Vector2(4, 6)), Color(0.1, 0.1, 0.12))
		if age < STITCH:
			ci.draw_rect(Rect2((tip + Vector2(-2, -6)).snapped(Vector2(D, D)), Vector2(4, 6)), cols[1])
			ci.draw_rect(Rect2((tip + Vector2(0, 0)).snapped(Vector2(D, D)), Vector2(2, 4)), cols[2])
	# 取れたボタンが落ちてきて、二回はねて止まる
	var b := age - BUTTON
	if b > 0.0:
		var x := home().x + 24.0
		var y: float
		var g := home().y - 6.0
		if b < 0.42:
			y = lerpf(-20.0, g, (b / 0.42) * (b / 0.42))
		elif b < 0.68:
			var u := (b - 0.42) / 0.26
			y = g - 26.0 * 4.0 * u * (1.0 - u)
			x += 14.0 * u
		elif b < 0.84:
			var u2 := (b - 0.68) / 0.16
			y = g - 8.0 * 4.0 * u2 * (1.0 - u2)
			x += 14.0 + 6.0 * u2
		else:
			y = g
			x += 20.0
		var c := Vector2(x, y).snapped(Vector2(D, D))
		var a := 1.0 - smoothstep(2.4, 3.2, b)
		ci.draw_rect(Rect2(c + Vector2(-6, -4), Vector2(12, 8)), Color(0.12, 0.1, 0.12, a))
		ci.draw_rect(Rect2(c + Vector2(-4, -6), Vector2(8, 12)), Color(0.12, 0.1, 0.12, a))
		ci.draw_rect(Rect2(c + Vector2(-4, -4), Vector2(8, 8)), Color(0.32, 0.26, 0.3, a))
		ci.draw_rect(Rect2(c + Vector2(-2, -2), Vector2(2, 2)), Color(0.08, 0.06, 0.08, a))
		ci.draw_rect(Rect2(c + Vector2(2, -2), Vector2(2, 2)), Color(0.08, 0.06, 0.08, a))
		ci.draw_rect(Rect2(c + Vector2(-2, 2), Vector2(2, 2)), Color(0.08, 0.06, 0.08, a))
		ci.draw_rect(Rect2(c + Vector2(2, 2), Vector2(2, 2)), Color(0.08, 0.06, 0.08, a))
		ci.draw_rect(Rect2(c + Vector2(-4, -6), Vector2(4, 2)), Color(0.55, 0.5, 0.55, 0.8 * a))
