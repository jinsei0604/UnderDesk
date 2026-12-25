extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_awakened_base.gd"
## 覚醒後の耐久勝利（2026-12-04 → 2026-12-05 第3版 → 2026-12-05 採用。試作は prototypes/survival_exit_2026-12-03/scripts_awakened/）: 月面の迷子の耐久勝利・覚醒後「ブラックホールに消える」。表示専用。
## 2026-12-05 ユーザー「ブラックホールの力を使って、自分の体を覆いつくして消えるようにして」。
## 両手を左右に開く → 両手を寄せると、胸の前に小さな黒い点が生まれ、光の筋が吸い込まれ始める（2026-12-05 ユーザー「亀裂はいらない」で裂け目をやめた）
## → 胸の前の黒い点がふくらみ、降着円盤（斜めの光の輪）と
## 吸い込まれる光の筋をまとって、宇宙飛行士の体を覆いつくす（体は横にずれる帯になって引き込まれ、暗くなる）
## → 体を飲み込んだブラックホールが閉じて点になり、小さな光と輪を残して消える（技の爆発はしない）→ その場には何も残らない。
## 見た目は本番の rbm_astronaut_vfx.gd の _blackhole の色と形（低解像度の1px＝ステージの2px）。
## ポーズ: 0=立つ 3=両手を左右に開く 4=両手を寄せる 5=重力の井戸を支える

const SOUNDS := ["game:astronaut/blackhole", "enc:crt_off", "game:wind_end", "enc:astro_float"]
const SPLIT := 0.12
const DOT := 0.45
const GROW := 0.9
const FULL := 1.65
const CLOSE := 2.05
const GONE := 2.3
const R_MAX := 74.0
## 体の真ん中（足元から）
const CORE := Vector2(-6, -60)
var _r := 0.0
var _pull := 0.0
## にじみ・輪・弧はまとめて描く（1つずつ描くと ANGLE で描く PC で重い。2026-12-25）
const ShapeBatch = preload("res://src/bossmaker/visuals/rbm_shape_batch.gd")
var _batch := ShapeBatch.new()

func duration() -> float:
	return 3.2

static func ink(hex: String, a: float = 1.0) -> Color:
	var c := Color(hex)
	c.a = clampf(a, 0.0, 1.0)
	return c

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	bs.foot = h
	if t < SPLIT:
		bs.pose = 0
	elif t < DOT:
		bs.pose = 3
	elif t < GROW:
		bs.pose = 4
	else:
		bs.pose = 5
	var c := h + CORE
	p.at(DOT, "dot", func():
		p.sfx.play("game:astronaut/blackhole", 0.0, 2.05, 0.3)
		p.sfx.play("enc:astro_float", -14.0, 0.0, -1.0, 0.8))
	p.at(GROW, "grow", func():
		p.sfx.play("game:astronaut/blackhole", 0.0, 2.9, 1.35)
		p.sfx.play("enc:astro_float", -12.0, 0.0, -1.0, 0.6))
	p.at(GONE, "gone", func():
		p.sfx.play("enc:crt_off", -6.0, 0.0, -1.0, 0.8)
		p.sfx.play("game:wind_end", -10.0, 0.0, -1.0, 0.7)
		p.camera.shake(2, 0.2)
		p.fx.shock(c, 6, 70, 0.35, ink("adbcf9", 0.7), 3.0, 1.0)
		p.fx.motes(Rect2(c.x - 50, c.y - 40, 100, 80), 10, ink("dfeaff", 0.8), Vector2(0, -6), 2.2))
	# 黒い点の大きさ: 生まれる（小さく脈打つ）→ ふくらんで体を覆う → 閉じて点になる
	if t < GROW:
		_r = (4.0 + 2.0 * sin((t - DOT) * 30.0)) * smoothstep(DOT, DOT + 0.15, t)
	elif t < FULL:
		_r = lerpf(4.0 + 2.0 * sin((GROW - DOT) * 30.0), R_MAX, smoothstep(GROW, FULL, t))
	elif t < CLOSE:
		_r = R_MAX + 2.0 * sin((t - FULL) * 20.0)
	elif t < GONE:
		_r = R_MAX * (1.0 - smoothstep(CLOSE, GONE, t))
	else:
		_r = 0.0
	_pull = smoothstep(GROW, FULL - 0.1, t)
	if t > GROW and t < CLOSE:
		var s := 2.0 * smoothstep(GROW, FULL, t)
		p.camera._offset += Vector2(sin(t * 145.0), cos(t * 173.0) * 0.67).snapped(Vector2(1, 1)) * s
		p.camera.apply()
	fade_aura(1.0 - smoothstep(GROW, FULL - 0.2, t))
	drain = 0.4 * _pull
	dim = 0.5 * _pull

## 体: 引き込まれる時は、帯（8px）ごとに横へずれて中心へ寄る。黒い円に覆われた後は描かない。
func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	if age >= FULL + 0.1:
		return
	if _pull <= 0.01:
		super.draw_sprite(ci, mod)
		return
	var tex := Sprites.texture(asset, int(bs.pose))
	if tex == null:
		return
	var m := Sprites.meta(asset)
	var s: float = m.scale
	var foot: Vector2 = Vector2(bs.foot).round()
	var o := Sprites.origin(asset, foot)
	var size: Vector2 = Vector2(m.canvas) * s
	var cy := home().y + CORE.y
	var band := 8.0
	var y := 0.0
	var i := 0
	while y < size.y:
		var bh := minf(band, size.y - y)
		var sy := o.y + y + bh * 0.5
		var dx := roundf(sin(float(i) * 0.9 + age * 18.0) * 10.0 * _pull / 2.0) * 2.0
		var dy := roundf((cy - sy) * 0.3 * _pull / 2.0) * 2.0
		ci.draw_texture_rect_region(tex, Rect2(Vector2(o.x + dx, o.y + y + dy), Vector2(size.x, bh)), Rect2(0, y / s, m.canvas.x, bh / s), mod)
		y += band
		i += 1

func _draw_flat(ci: CanvasItem) -> void:
	# 引き込まれるほど暗い紫の影になる
	if _pull <= 0.01 or bs.is_empty():
		return
	p.shader(p.boss_flat, "flat_color", Color(0.1, 0.04, 0.2))
	draw_sprite(ci, Color(1, 1, 1, 0.7 * _pull))

func _disk(c: Vector2, a: float, r: float) -> Vector2:
	return c + Vector2(cos(a) * r * 2.3, sin(a) * r * 0.36).rotated(-0.16)

func _poly(pts: PackedVector2Array, col: Color) -> void:
	if col.a <= 0.003 or pts.size() < 2:
		return
	_batch.polyline(pts, col, 2.0)

func draw_top(ci: CanvasItem) -> void:
	var c := (home() + CORE).snapped(Vector2(2, 2))
	if _r <= 0.5:
		# 閉じた後: 小さな光が瞬いて消える
		var a := age - GONE
		if a > 0.0 and a < 0.9:
			var k := 1.0 - a / 0.9
			var rr := roundf((4.0 + 10.0 * (1.0 - smoothstep(0.0, 0.25, a))) / 2.0) * 2.0
			ci.draw_rect(Rect2(c - Vector2(rr, 1), Vector2(rr * 2.0, 2)), ink("dfeaff", k))
			ci.draw_rect(Rect2(c - Vector2(1, rr), Vector2(2, rr * 2.0)), ink("dfeaff", k))
		return
	var r := _r
	var formation := smoothstep(GROW, GROW + 0.4, age) * (1.0 - smoothstep(CLOSE, GONE, age) * 0.5)
	# 光のにじみ → 降着円盤の輪 → 縁 → 黒い円 → 手前の光の弧
	for i in range(8, 0, -1):
		_batch.circle(c, r * 2.6 * float(i) / 8.0, ink("4b367f", 0.8 * formation * 0.045))
	for layer in range(9):
		var pts := PackedVector2Array()
		for j in range(97):
			pts.append(_disk(c, j * TAU / 96.0, r * (1.0 + layer * 0.018)).snapped(Vector2(2, 2)))
		_poly(pts, ink("6859b0" if layer % 2 else "adbcf9", (0.17 + layer * 0.045) * formation))
	_batch.circle(c, r * 1.15, ink("4a3c82", 0.7))
	_batch.circle(c, r, ink("010006"))
	for k in range(5):
		var pts := PackedVector2Array()
		for j in range(34):
			var a := j * PI / 33.0 + age * 1.8 + k * 0.25
			pts.append(_disk(c, a, r * (1.03 + k * 0.024)).snapped(Vector2(2, 2)))
		_poly(pts, ink("d7e5ff", formation * 0.48))
	_batch.flush(ci)
	# 吸い込まれる光の筋（黒い点が生まれた時から細く始まり、ふくらむと強くなる）
	if age > DOT and age < CLOSE + 0.1:
		var force := _pull
		var born := 0.45 * smoothstep(DOT, GROW, age) + 0.55 * smoothstep(GROW, GROW + 0.4, age)
		for k in range(70):
			if age < GROW and k % 2 == 1:
				continue
			var q := fposmod(n1(k, 1) + (age - DOT) * (0.25 + force * 1.8), 1.0)
			var rad := (r + 20.0 + n1(k, 2) * 200.0) * pow(1.0 - q, 1.35) + r * 0.9
			var a := k * 2.399 + q * (1.0 + force * 3.0)
			var cur := c + Vector2(cos(a) * rad, sin(a) * rad * 0.65)
			var prev := c + Vector2(cos(a - 0.09) * rad * (1.04 + force * 0.1), sin(a - 0.09) * rad * 0.65 * (1.04 + force * 0.1))
			var al := born * sin(q * PI)
			ci.draw_line(prev.snapped(Vector2(2, 2)), cur.snapped(Vector2(2, 2)), ink("b8a0fb", al), 2.0 if k % 4 else 4.0)
