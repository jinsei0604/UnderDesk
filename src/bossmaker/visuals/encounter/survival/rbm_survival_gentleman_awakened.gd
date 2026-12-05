extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_awakened_base.gd"
## 覚醒後の耐久勝利（2026-12-04 → 2026-12-05 第2版 → 2026-12-05 採用。試作は prototypes/survival_exit_2026-12-03/scripts_awakened/）: 霧の紳士の耐久勝利・覚醒後「弾切れ」。表示専用。
## 銃を相手へ向けて引き金を引く → カチッ（弾が出ない）、もう一度カチッ（腕が震える）→ 腕が下がり、二丁の銃が手から落ちる（床で乾いた音）
## → 立ったまま吹き出し「……」→ 吹き出しが消えると、赤い目の光が消え、そのまま動かなくなる。霧が晴れていく。
## 2026-12-05 ユーザー「吹き出しを出して『……』を入れたあとに、お辞儀だけしないようにして」でお辞儀（帽子を取る・頭を垂れる）をやめた。
## 絵: 本番の紳士のコマ（覚醒後の姿の legacy_dual_idle・legacy_dual_aim・legacy_idle）。
## 落ちる銃は legacy_aim の銃の部分を切り出した物（伸縮・回転しない）。

const SOUNDS := ["enc:gent_cock", "game:neutral_staff_tap", "enc:gent_eyes", "game:wind_end", "game:ui_cursor"]
const GMotion = preload("res://src/bossmaker/visuals/rbm_gentleman_motion.gd")
const FRAMES := ["legacy_dual_idle", "legacy_dual_aim", "legacy_idle", "legacy_aim"]
## 決着の前に読み終えておく物（RBMVictoryPlayer.survival_warm_paths()）（覚醒後の素材 ID では FRAMES からコマの絵を引けないので、コマの絵も書く）
const VFX_PATHS := ["res://assets_bossmaker/battle/gentleman/motion_frames/legacy_dual_idle.png", "res://assets_bossmaker/battle/gentleman/motion_frames/legacy_dual_aim.png", "res://assets_bossmaker/battle/gentleman/motion_frames/legacy_idle.png", "res://assets_bossmaker/battle/gentleman/motion_frames/legacy_aim.png"]
const UNIT := 160.0 / 94.0
const AIM := 0.12
const CLICK1 := 0.45
const CLICK2 := 0.8
const LOWER := 1.1
const DROP := 1.3
const LAND := 1.56
const SAY := 1.85
var OUT := 2.2
## 銃の絵（legacy_aim の中の範囲、コマの画素）と、落ち始める位置（legacy_dual_idle の両手、足元からのコマの画素）
const GUN_RECT := Rect2(21, 35, 18, 9)
const HANDS := [Vector2(-17, -39), Vector2(16, -37)]
const MUZZLE := Vector2(-38, -72)
var frame := "legacy_dual_idle"

func duration() -> float:
	return OUT + 1.2

func setup() -> void:
	super.setup()
	# 「……」はゆっくり（1文字 0.45秒）
	say("……", SAY, Color(0.85, 0.1, 0.15), 2.2, 1.0, 0.7)
	OUT = line_end() + 0.15

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	bs.foot = h
	bs.pose = 0
	if t < AIM:
		frame = "legacy_dual_idle"
	elif t < LOWER:
		frame = "legacy_dual_aim"
		# 2回目の空振りの後、腕が震える
		if t > CLICK2 and t < LOWER:
			bs.foot = h + Vector2(2.0 * float(int(t * 30.0) % 2), 0)
	elif t < DROP:
		frame = "legacy_dual_idle"
	else:
		frame = "legacy_idle"
	p.at(CLICK1, "click1", func():
		p.sfx.play("enc:gent_cock", -4.0, 0.0, 0.25, 1.4)
		p.fx.wisps(_muzzle(), 2, Color(0.7, 0.7, 0.72, 0.5), 2.0, 20.0, 0.6))
	p.at(CLICK2, "click2", func():
		p.sfx.play("enc:gent_cock", -5.0, 0.0, 0.25, 1.3)
		p.fx.wisps(_muzzle(), 2, Color(0.7, 0.7, 0.72, 0.4), 2.0, 16.0, 0.5))
	p.at(LAND, "clatter1", func():
		p.sfx.play("game:neutral_staff_tap", -8.0, 0.0, -1.0, 1.9)
		p.fx_back.puff(h + Vector2(-30, 0), 4, 20, Color(0.5, 0.5, 0.52, 0.5), 0.3, 0.3, 0.6))
	p.at(LAND + 0.07, "clatter2", func():
		p.sfx.play("game:neutral_staff_tap", -10.0, 0.0, -1.0, 1.7)
		p.fx_back.puff(h + Vector2(28, 0), 4, 20, Color(0.5, 0.5, 0.52, 0.5), 0.3, 0.3, 0.6))
	p.at(OUT, "out", func():
		p.sfx.play("enc:gent_eyes", -14.0, 0.0, -1.0, 0.6)
		p.sfx.play("game:wind_end", -12.0, 0.0, -1.0, 0.7))
	sputter_aura(t, LOWER, LAND + 0.2)
	drain = 0.2 * smoothstep(LOWER, LAND + 0.3, t) + 0.3 * smoothstep(OUT, OUT + 0.5, t)
	dim = 0.1 * smoothstep(LOWER, LAND + 0.3, t) + 0.2 * smoothstep(OUT, OUT + 0.5, t)
	talk(t)
	line_tip = h + Vector2(2, -170)
	apply_drain()
	# 霧が晴れていく（最後に足元から薄い霧が流れる）
	if t > OUT and int(t * 4.0) != int((t - _dt) * 4.0):
		p.fx_back.wisps(h + Vector2(10, -10), 2, Color(0.7, 0.72, 0.78, 0.25), 40.0, 14.0, 1.6)

func _muzzle() -> Vector2:
	return (Vector2(bs.foot) + MUZZLE * UNIT).round()

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	ci.draw_set_transform(Vector2(bs.foot).round(), 0.0, Vector2(UNIT, UNIT))
	ci.draw_texture(GMotion.texture(frame), Vector2(-72, -112), mod)
	# 赤い目の光が消える（うなだれた後）
	var off := smoothstep(OUT, OUT + 0.45, age) * (0.6 + 0.4 * flicker(age, 0.5, 9) if age < OUT + 0.45 else 1.0) if age > OUT else 0.0
	if off > 0.0:
		for e in _eye_pixels(frame):
			ci.draw_rect(Rect2(Vector2(e) - Vector2(72, 112), Vector2(1, 1)), Color(0.05, 0.02, 0.04, off * mod.a))
	ci.draw_set_transform(Vector2.ZERO)

## コマの中の赤い目の画素（目の光が消えるのは legacy_idle の時だけ）。戦闘中に画像を読み戻すと止まるので、
## 前もって count_eyes() で数えた値を使う（絵を描き直したら数え直す。テストが元の画像で数え直して比べる）。
const EYES := {"legacy_idle": [Vector2(67, 29), Vector2(71, 29), Vector2(68, 54), Vector2(75, 57)]}

func _eye_pixels(name: String) -> Array:
	return EYES.get(name, [])

## コマの画像の上の方（0〜59行）の赤い画素を数える（テスト・数え直し用。戦闘中には呼ばない）。
static func count_eyes(img: Image) -> Array:
	var out: Array = []
	for y in range(0, 60):
		for x in range(img.get_width()):
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and c.r > 0.6 and c.g < 0.35 and c.b < 0.4:
				out.append(Vector2(x, y))
	return out

func _draw_body(ci: CanvasItem) -> void:
	if bs.is_empty():
		return
	draw_sprite(ci, body_col())
	# 手から落ちる二丁の銃（床で小さくはねて止まる）
	if age > DROP:
		var tex := GMotion.texture("legacy_aim")
		var gy := home().y
		for i in range(2):
			var start: Vector2 = home() + Vector2(HANDS[i]) * UNIT
			var a := age - DROP - 0.05 * i
			if a < 0.0:
				continue
			var y := start.y + 0.5 * 1800.0 * a * a
			var x := start.x + (-14.0 if i == 0 else 12.0) * minf(a, 0.3)
			var land := LAND - DROP + 0.05 * i
			if a > land:
				var b := a - land
				y = gy - 8.0 * maxf(0.0, sin(PI * b / 0.16)) * float(b < 0.16)
				x = start.x + (-14.0 if i == 0 else 12.0) * 0.3 + (-6.0 if i == 0 else 6.0) * minf(b, 0.16) / 0.16
			var size := GUN_RECT.size * UNIT
			var at := Vector2(x - size.x * 0.5, minf(y, gy) - size.y).round()
			ci.draw_texture_rect_region(tex, Rect2(at, size), GUN_RECT, body_col())
