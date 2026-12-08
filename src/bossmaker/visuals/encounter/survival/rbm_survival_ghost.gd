extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_base.gd"
## 宵闇の亡霊の耐久勝利「夜明けに影へ逃げ込む」（2026-12-04 採用。表示専用。戦闘の状態・乱数・保存データには触れない）:
## 宵闇が明けていく（右の地平から暖かい光が差し、光の筋が伸びる）→ 亡霊が光に驚いて両手を上げる → 身を縮めて顔を隠す
## → 足元の自分の影へ吸い込まれるように沈む → 影だけが地面を滑って右の奥へ逃げていく（くすくす笑う声）→ 朝の光が残る。
## 撃破（叫んで薄れ、上へほどけて目の光が最後に消える）とは逆に、消えずに影になって逃げる。耐え抜いた＝夜を明かした。
## ポーズ: 0=漂う 9=驚いて両手を上げる 10=身を縮める

const SOUNDS := ["enc:ghost_flicker", "enc:ghost_shriek", "enc:ghost_whisper", "enc:sparkle"]
const DAWN := 0.15
const STARTLE := 0.55
const SHRINK := 0.82
const SINK := 1.05
const SLIDE := 1.38
const SHADE := Color(0.07, 0.03, 0.1)
var _dawn := 0.0
var _shadow_x := 0.0
var veil: Node2D
## 戦闘の背景の絵（夜明けで、背景そのものを明るく暖かい色へ。2026-12-04 ユーザー「背景ごと明るく」）
## 2026-12-07 ユーザー「背景の明るさが明るくないからもっと明るく。朝くらい」: 12-06 から背景の動きのシェーダーが modulate を
## 捨てていて効いていなかった（rbm_battle_background_anim.gdshader で直した）。そのうえで朝の明るさへ上げた（前は 2.15, 1.85, 1.45）。
var _bg: CanvasItem
var _bg_modulate := Color.WHITE
const DAY := Color(3.3, 3.0, 2.55)

func duration() -> float:
	return 2.7

func setup() -> void:
	super.setup()
	veil = p._layer("SurvivalDawn", 0, -1)
	veil.draw_fn = _draw_dawn
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	veil.material = m
	p.stage.add_child(veil)
	_bg = p.stage.find_child("FullScreenBattleBackground", true, false) as CanvasItem
	if is_instance_valid(_bg):
		_bg_modulate = _bg.modulate

func _cleanup() -> void:
	super._cleanup()
	# 背景の色は元へ戻す（やり直し・次へ進む時。cancel() で勝利の層が消える時に呼ばれる）
	if is_instance_valid(_bg):
		_bg.modulate = _bg_modulate
	if is_instance_valid(veil):
		veil.queue_free()

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	_dawn = smoothstep(DAWN, 1.3, t)
	if is_instance_valid(veil):
		veil.queue_redraw()
	if is_instance_valid(_bg):
		_bg.modulate = _bg_modulate * Color.WHITE.lerp(DAY, _dawn)
	p.at(DAWN, "dawn", func(): p.sfx.play("enc:sparkle", -12.0, 0.0, -1.0, 0.7))
	p.at(STARTLE, "shriek", func(): p.sfx.play("enc:ghost_shriek", -9.0, 0.0, 0.5, 1.2))
	p.at(SINK, "flicker", func(): p.sfx.play("enc:ghost_flicker", -6.0))
	p.at(SLIDE + 0.1, "giggle", func(): p.sfx.play("enc:ghost_whisper", -6.0, 0.0, -1.0, 1.15))
	var bob := roundf(3.0 * sin(t * 5.0) / 2.0) * 2.0
	if t < STARTLE:
		bs.pose = 0
		bs.foot = h + Vector2(0, bob)
	elif t < SHRINK:
		bs.pose = 9
		var j := 6.0 * (1.0 - smoothstep(STARTLE, STARTLE + 0.2, t))
		bs.foot = h + Vector2(6, -6.0 - roundf(j / 2.0) * 2.0)
	else:
		bs.pose = 10
		var tremble := 2.0 if int(t * 30.0) % 2 == 0 else -2.0
		bs.foot = h + Vector2(8 + (tremble if t < SINK else 0.0), 0)
	if t >= SINK:
		bs.ground = h.y
		sink = roundf(300.0 * ease_in((t - SINK) / 0.32) / 2.0) * 2.0
	if t >= SINK + 0.32:
		gone = true
	_shadow_x = 0.0 if t < SLIDE else 2400.0 * pow(t - SLIDE, 1.6)

func _draw_body(ci: CanvasItem) -> void:
	var h := home()
	# 足元の影（沈む時に広がり、沈んだ後は地面を右へ滑って逃げる。通った跡が少し残る）
	var grow := smoothstep(SHRINK, SINK + 0.1, age)
	var rx := 46.0 + 30.0 * grow
	var ry := 9.0 + 4.0 * grow
	var cx := h.x + 8.0 + _shadow_x
	var a := 0.35 + 0.5 * grow
	if age >= SLIDE:
		var trail := 1.0 - smoothstep(SLIDE, SLIDE + 0.8, age)
		ci.draw_rect(Rect2(Vector2(h.x + 8.0, h.y - 3.0).snapped(Vector2(2, 2)), Vector2(maxf(0.0, _shadow_x), 4)), Color(SHADE, 0.35 * trail))
	if cx < 1500.0:
		var wob := 4.0 * sin(age * 18.0)
		for i in range(3):
			var pts := PackedVector2Array()
			var kx := rx * (1.0 - 0.22 * i) + (wob if age > SLIDE else 0.0)
			var ky := ry * (1.0 - 0.22 * i)
			for s in range(24):
				var ang := TAU * s / 24.0
				pts.append(Vector2(cx + cos(ang) * kx, h.y - 1.0 + sin(ang) * ky).snapped(Vector2(2, 2)))
			ci.draw_colored_polygon(pts, Color(SHADE, a * (0.35 + 0.3 * i)))
		# 影の中の目（逃げる間だけ、ちらりと光る）
		if age > SLIDE - 0.1 and age < SLIDE + 0.8:
			for s in [-1.0, 1.0]:
				ci.draw_rect(Rect2(Vector2(cx + s * 7.0 - 2.0, h.y - 4.0).snapped(Vector2(2, 2)), Vector2(4, 2)), Color(1.0, 0.75, 0.35, 0.9))
	super._draw_body(ci)

## 夜明けの光（背景の上・キャラの下、足し算の光）: 右上の窓から朝日の筋が差し込み、床に光だまりができ、光の中にちりが舞う。
func _draw_dawn(ci: CanvasItem) -> void:
	if _dawn <= 0.0:
		return
	var warm := Color(1.0, 0.78, 0.45)
	# 朝の空気（画面全体に淡い暖かい光を足す）
	ci.draw_rect(Rect2(-40, -40, 1360, 800), Color(1.0, 0.85, 0.6, 0.07 * _dawn))
	# 光の筋（窓から斜めに差し込む。根元が明るく先は薄い）
	for k in range(5):
		var w0 := 18.0 + 8.0 * n1(k, 1)
		var a0 := Vector2(1180.0 - 150.0 * k, -40.0)
		var a1 := Vector2(760.0 - 190.0 * k, 600.0)
		var nx := Vector2(w0, 0)
		var f := _dawn * (0.75 + 0.25 * sin(age * 1.3 + k * 1.7))
		ci.draw_polygon(PackedVector2Array([a0 - nx, a0 + nx, a1 + nx * 3.0, a1 - nx * 3.0]),
			PackedColorArray([Color(warm, 0.16 * f), Color(warm, 0.16 * f), Color(warm, 0.0), Color(warm, 0.0)]))
		# 床の光だまり
		var pool := a0.lerp(a1, 0.82)
		var pts := PackedVector2Array()
		for s in range(20):
			var ang := TAU * s / 20.0
			pts.append(pool + Vector2(cos(ang) * w0 * 3.2, sin(ang) * 10.0))
		ci.draw_colored_polygon(pts, Color(warm, 0.08 * f))
	# 光の中のちり
	for i in range(60):
		var k := i % 5
		var a0 := Vector2(1180.0 - 150.0 * k, -40.0)
		var a1 := Vector2(760.0 - 190.0 * k, 600.0)
		var q := fposmod(n1(i, 2) + age * (0.02 + 0.03 * n1(i, 3)), 1.0)
		var pos := a0.lerp(a1, q) + Vector2((n1(i, 4) - 0.5) * 40.0 * (1.0 + q), 0)
		var tw := 0.5 + 0.5 * sin(age * 4.0 + i)
		ci.draw_rect(Rect2(pos.snapped(Vector2(2, 2)), Vector2(2, 2)), Color(1.0, 0.95, 0.8, 0.5 * tw * _dawn))
