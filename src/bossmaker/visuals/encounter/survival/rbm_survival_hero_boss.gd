extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_base.gd"
## ヒーローの耐久勝利「次の空へ」（2026-12-04 採用。表示専用。戦闘の状態・乱数・保存データには触れない）:
## 拳を胸に当てて相手をたたえる（胸の灯がひときわ明るく光る）→ 低く身をかがめる（足元に光が集まる）
## → 足元の噴射で跳び上がり、光の尾を引いて左上の空へ一直線に飛び去る（2026-12-04 ユーザー「同じ角度のまま左上へ」）（地面に衝撃の輪と土煙）→ 空の高い所で光が一度またたく。
## 撃破（力尽きて片膝をつき、光の粒になって昇る）とは逆に、自分の力で飛び立つ。覚醒後は黒紅の姿・黒紅の炎の尾。
## 絵: 本番の正式モーションのコマ（cels.png）。覚醒前 normal→blade0（拳を胸に）→step0（かがむ）→step1（跳ぶ）、
## 覚醒後 omega→step3→step4。伸縮・回転しない。

const SOUNDS := ["game:buff_atk", "game:fire_cast", "game:fire_burst", "game:wind_burst", "enc:sparkle", "game:lightning_cast"]
const Motion = preload("res://src/bossmaker/visuals/hero_boss/rbm_hero_boss_motion.gd")
## 決着の前に読み終えておく物（RBMVictoryPlayer.survival_warm_paths()）
const VFX_PATHS := ["res://assets_bossmaker/battle/hero_boss/motion/cels.png"]
const SALUTE := 0.18
const CROUCH := 1.05
const JUMP := 1.38
const TWINKLE := 2.25
var cel := "normal"
var _sheet: Texture2D
var _trail: Array = []

func duration() -> float:
	return 2.95

func setup() -> void:
	super.setup()
	_sheet = load(Motion.SHEET_PATH) as Texture2D
	keep_aura()

func _cols() -> Array:
	return [Color("#fff1c8"), Color("#ff9f29"), Color("#4dbbf6")] if not awake else [Color("#ffb0a0"), Color("#ed274c"), Color("#3a0f33")]

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	var stand := "omega" if awake else "normal"
	if t < SALUTE:
		cel = stand
		bs.foot = h
	elif t < CROUCH:
		cel = "blade0" if not awake else "omega"
		bs.foot = h
	elif t < JUMP:
		cel = "step0" if not awake else "step3"
		bs.foot = h
	else:
		cel = "step1" if not awake else "step4"
		var x := t - JUMP
		bs.foot = (h + Vector2(-(260.0 * x + 500.0 * x * x), -(500.0 * x + 1500.0 * x * x))).round()
		if _trail.size() < 40 and int(x * 60.0) >= _trail.size():
			_trail.append(Vector2(bs.foot) + Vector2(0, -60))
	p.at(SALUTE, "salute", func(): p.sfx.play("game:buff_atk", -8.0, 0.0, -1.0, 1.1))
	p.at(CROUCH, "crouch", func(): p.sfx.play("game:fire_cast" if not awake else "game:lightning_cast", -8.0))
	p.at(JUMP, "jump", func():
		p.sfx.play("game:fire_burst", -4.0, 0.0, -1.0, 1.2)
		p.sfx.play("game:wind_burst", -8.0)
		p.camera.shake(3, 0.3)
		p.fx_back.puff(h + Vector2(-50, 0), 10, 70, Color(0.7, 0.68, 0.66, 0.7), 1.1, 0.5)
		p.fx_back.puff(h + Vector2(50, 0), 10, 70, Color(0.7, 0.68, 0.66, 0.7), 1.1, 0.5)
		p.fx.shock(h + Vector2(0, -2), 10, 120, 0.45, Color(_cols()[1], 0.7), 4.0, 0.3))
	p.at(TWINKLE, "twinkle", func(): p.sfx.play("enc:sparkle", -9.0, 0.0, -1.0, 1.2))
	if awake:
		fade_aura(1.0 - smoothstep(JUMP, JUMP + 0.15, t))
	if bs.foot.y < -140.0:
		gone = true

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	# コマの範囲は本番のヒーローと同じ読み込み（exposures.json を1回だけ読んで使い回す）
	var r := Motion.rect(cel)
	var size := r.size * 2.0
	var foot: Vector2 = Vector2(bs.foot).round()
	ci.draw_texture_rect_region(_sheet, Rect2(foot - Vector2(size.x * 0.5, size.y), size), r, mod)

func _draw_body(ci: CanvasItem) -> void:
	var cols := _cols()
	# 光の尾（跳んだ後。古い所から細く薄く）
	if age > JUMP:
		for i in range(_trail.size() - 1):
			var a: Vector2 = _trail[i]
			var b: Vector2 = _trail[i + 1]
			var f := float(i) / maxf(1.0, _trail.size()) * (1.0 - smoothstep(JUMP + 0.6, JUMP + 1.4, age))
			ci.draw_line(a, b, Color(cols[2] if not awake else cols[1], 0.35 * f), 14.0 * f + 2.0)
			ci.draw_line(a, b, Color(cols[0], 0.8 * f), 4.0 * f + 1.0)
	if gone or bs.is_empty():
		return
	draw_sprite(ci, Color.WHITE)
	# 足元の噴射（かがんで溜める間は小さく、跳ぶと長く）
	if age > CROUCH:
		var foot: Vector2 = Vector2(bs.foot)
		var k := 0.4 if age < JUMP else 1.0
		var flick := 0.8 + 0.2 * n1(int(age * 40.0), 2)
		for s in [-1.0, 1.0]:
			var o := foot + Vector2(s * 14.0, -2.0)
			var len := 34.0 * k * flick
			ci.draw_rect(Rect2((o + Vector2(-5, 0)).snapped(Vector2(2, 2)), Vector2(10, len).snapped(Vector2(2, 2))), Color(cols[1], 0.85))
			ci.draw_rect(Rect2((o + Vector2(-3, 0)).snapped(Vector2(2, 2)), Vector2(6, len * 0.55).snapped(Vector2(2, 2))), Color(cols[0], 0.95))

func draw_top(ci: CanvasItem) -> void:
	var cols := _cols()
	# 拳を胸に当てた時、胸の灯がひときわ明るく光る
	if age > SALUTE and age < CROUCH:
		var k := sin(PI * clampf((age - SALUTE) / 0.6, 0.0, 1.0))
		var c := home() + Vector2(0, -136)
		ci.draw_circle(c, 26.0 * k, Color(cols[1], 0.18 * k))
		ci.draw_circle(c, 12.0 * k, Color(cols[0], 0.35 * k))
	# かがんだ時、足元に光が集まる
	if age > CROUCH and age < JUMP:
		var q := (age - CROUCH) / (JUMP - CROUCH)
		for i in range(10):
			var ang := TAU * i / 10.0
			var r := 70.0 * (1.0 - q)
			var at := (home() + Vector2(cos(ang) * r, -6.0 + sin(ang) * r * 0.3)).snapped(Vector2(2, 2))
			ci.draw_rect(Rect2(at, Vector2(4, 2)), Color(cols[0], 0.8 * q))
	# 空の高い所で光が一度またたく
	var a2 := age - TWINKLE
	if a2 > 0.0 and a2 < 0.5:
		var k2 := sin(PI * a2 / 0.5)
		var c2 := Vector2(home().x - 300.0, 46.0)
		ci.draw_circle(c2, 12.0 * k2, Color(cols[1], 0.3 * k2))
		ci.draw_circle(c2, 5.0 * k2, Color(cols[0], 0.7 * k2))
