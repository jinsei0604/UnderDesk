extends Node2D
## 2026-12-26 単体・全体の斬撃・墨・土けむりは rbm_musha_fx.gd が描く（動き・時刻・音・当たりは前と同じ）
## 朽ちた機械武者の前面VFX(納刀の時の眼の光・強化回復の機構)。
## 承認済み試作のfront.gdの描画をそのまま移植したもの——数値・発火時刻は変更して
## いない。画像で描いた飛び道具は無く、頂点は2px単位に丸めアンチエイリアス無し。
## 表示専用: 対象位置(確定済みの実際の足元)と経過時間を受け取って描くだけ。
const Motion = preload("res://src/bossmaker/visuals/rbm_musha_motion.gd")

var kind := "single"
var age := 0.0
var color := Color.WHITE
## 対象の胴の中心(ステージ座標)。単体は1点、全体は対象の数だけ。
var hits: Array[Vector2] = []
var home := Vector2.ZERO
## 覚醒後は眼が既に点灯(細い赤線)しているため、再点灯の赤い単眼は描かない。
var awakened := false

func advance(t: float) -> void:
	age = t
	queue_redraw()

func poly(points: Array, c: Color) -> void:
	var p := PackedVector2Array()
	for point in points:
		p.append(Vector2(point).snapped(Vector2(2, 2)))
	if not Geometry2D.triangulate_polygon(p).is_empty():
		draw_colored_polygon(p, c)

func slash(at: Vector2, angle: float, length: float, width: float, c: Color) -> void:
	var d := Vector2(cos(angle), sin(angle))
	var n := Vector2(-d.y, d.x)
	poly([at - d * length * .5, at + n * width, at + d * length * .5, at - n * width * .7], c)

func ring(p: Vector2, r: Vector2, c: Color, w: float) -> void:
	var points := PackedVector2Array()
	for i in range(65):
		var a := i * TAU / 64.0
		points.append((p + Vector2(cos(a) * r.x, sin(a) * r.y)).snapped(Vector2(2, 2)))
	draw_polyline(points, c, w, false)

func _draw() -> void:
	var t := age
	var c := color
	if kind == "single":
		if not hits.is_empty() and t >= Motion.SINGLE_FINAL and t < 2.84:
			slash(home - Vector2(0, 102), 0, 18, 2, Color.WHITE)
	elif kind != "all":
		var core := home + Vector2(-13, -103)
		if t >= .95 and t < 2.35:
			var q := (t - .95) / 1.4
			for i in range(5):
				var a := i * TAU / 5.0 + sin(q * PI) * .30
				var p := core + Vector2(cos(a), sin(a)) * 7
				draw_rect(Rect2(p.snapped(Vector2(2, 2)), Vector2(3, 3)), Color(.42, .43, .48))
			for i in range(9):
				var phase := fposmod(q * 2 + i * .177, 1.0)
				var p := core + Vector2(sin(i * 4.7) * phase * 32, -phase * 24)
				var col := c
				col.a = sin(phase * PI) * .85
				slash(p, -1.2, 5, 1, col)
		if not awakened and t >= Motion.SUPPORT_RELIGHT and t < 2.65:
			draw_rect(Rect2(home + Vector2(-22, -151), Vector2(3, 4)), Color(1, .02, .02))
		var ring_age := t - Motion.SUPPORT_RELIGHT
		if ring_age >= 0.0 and ring_age < .7:
			var col := c
			col.a = (1.0 - ring_age / .7) * .7
			ring(home - Vector2(0, 3), Vector2(36 + ring_age * 36, 9 + ring_age * 9), col, 2)
