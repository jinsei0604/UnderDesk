extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_awakened_base.gd"
## 覚醒後の耐久勝利（2026-12-04 → 2026-12-05 第2版 → 2026-12-05 採用。試作は prototypes/survival_exit_2026-12-03/scripts_awakened/）: 終刻の給仕長（振り子の給仕長の覚醒後）の耐久勝利・覚醒後「ゼンマイが切れる」。表示専用。
## 背中のゼンマイの鍵が回っている → 手をかざして最後に時を止めようとする（青緑の文字盤が手の前に浮かぶ）が、文字盤が欠けて消える
## → 刻む音がだんだん遅く、低くなる（チク…タク……チク………）→ 腕がだらりと下がる
## → 最後の一刻で止まる（鍵も止まる）→ 吹き出し「いやはや見事なお手並み…／素晴らしい幕引きです。」→ 吹き出しが消えると、
## ポーズは変えずに、かすかな最後の音と一緒に色が抜け切って息絶える（2026-12-05 ユーザーの指示。前へ折れるのをやめた）。
## 撃破（大時計が逆回転して砕ける）・覚醒前の耐久（蓋が閉じて隠れる）とは別物: 何も壊れず、ゼンマイが切れて止まる。
## 絵: キーポーズ（awaken 5=立つ、post_all 3=手をかざす、post_single 1=腕を下げる。最後までこのまま）。
## ゼンマイの鍵はこの試作で描く（真鍮色のドット。回転は横幅の伸び縮みではなく、向きごとの形の切り替え）。

const SOUNDS := ["enc:watch_tick", "game:heal_sp", "game:wind_end", "game:ice_end", "game:ui_cursor"]
## 決着の前に読み終えておく物（RBMVictoryPlayer.survival_warm_paths()）
const VFX_PATHS := ["res://assets_bossmaker/battle/clock/motion/awaken/05.png", "res://assets_bossmaker/battle/clock/motion/post_all/03.png", "res://assets_bossmaker/battle/clock/motion/post_single/01.png"]
const RAISE := 0.12
const FAIL := 0.75
const DROP := 1.05
const SAY := 3.0
var DEAD := 3.0
## 刻む時刻（だんだん間が空く）。最後の刻で止まる
const TICKS := [0.15, 0.4, 0.66, 0.94, 1.26, 1.6, 2.0, 2.5]
const TEAL := Color(0.3, 0.95, 0.85)
const BRASS := Color(0.85, 0.66, 0.3)
const BRASS_DARK := Color(0.45, 0.32, 0.14)
## ゼンマイの鍵の付け根（足元から）。姿勢ごと
const KEY_AT := {"awaken/5": Vector2(-2, -120), "post_all/3": Vector2(-2, -120), "post_single/1": Vector2(-2, -120), "post_all/4": Vector2(8, -104)}
var _tex := {}
var _key := "awaken/5"
var _turn := 0

func duration() -> float:
	return DEAD + 1.1

func setup() -> void:
	super.setup()
	say("いやはや見事なお手並み…\n素晴らしい幕引きです。", SAY, TEAL, 13.0, -1.0, 1.0)
	DEAD = line_end() + 0.2
	_key = "awaken/5"

func _pose(key: String) -> Texture2D:
	if not _tex.has(key):
		var parts := key.split("/")
		_tex[key] = load(RBMClockMotion.pose_path(parts[0], int(parts[1])))
	return _tex[key]

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	bs.foot = h
	if t < RAISE:
		_key = "awaken/5"
	elif t < DROP:
		_key = "post_all/3"
	else:
		_key = "post_single/1"
	_turn = 0
	for i in range(TICKS.size()):
		if t >= TICKS[i]:
			_turn = i + 1
		p.at(TICKS[i], "tick%d" % i, func():
			p.sfx.play("enc:watch_tick", -4.0 - 1.5 * i, 0.0, -1.0, 1.0 - 0.06 * i))
	p.at(RAISE, "raise", func(): p.sfx.play("game:heal_sp", -12.0, 0.0, -1.0, 0.8))
	p.at(FAIL, "fail", func(): p.sfx.play("game:ice_end", -10.0, 0.0, -1.0, 0.7))
	p.at(TICKS[-1] + 0.35, "stop", func(): p.sfx.play("game:wind_end", -14.0, 0.0, -1.0, 0.5))
	# 息絶える: ポーズは変えず、最後のかすかな音と一緒に色が抜け切る
	p.at(DEAD, "dead", func(): p.sfx.play("enc:watch_tick", -18.0, 0.0, -1.0, 0.55))
	sag = 0.0
	sputter_aura(t, FAIL, DROP + 0.5)
	drain = 0.3 * smoothstep(DROP, TICKS[-1], t) + 0.6 * smoothstep(DEAD, DEAD + 0.35, t)
	dim = 0.12 * smoothstep(DROP, TICKS[-1], t) + 0.25 * smoothstep(DEAD, DEAD + 0.35, t)
	talk(t)
	line_tip = h + Vector2(-4, -194)
	apply_drain()

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	draw_keypose_sag(ci, _pose(_key), RBMClockMotion.ORIGIN, Vector2(bs.foot), mod, sag_split, sag)

func _draw_body(ci: CanvasItem) -> void:
	# ゼンマイの鍵（体の後ろから出る）
	var at: Vector2 = home() + Vector2(KEY_AT.get(_key, Vector2(16, -120))) + Vector2(0, roundf(sag / 2.0) * 2.0)
	at = at.snapped(Vector2(2, 2))
	var col := BRASS.lerp(Color(0.5, 0.46, 0.4), 0.5 * drain)
	ci.draw_rect(Rect2(at, Vector2(14, 4)), BRASS_DARK)
	ci.draw_rect(Rect2(at + Vector2(0, 0), Vector2(14, 2)), col)
	# 鍵のつまみ（向きを4通りに切り替える: 横・斜め・縦・斜め）
	var o := at + Vector2(14, 2)
	match _turn % 4:
		0:
			_loop(ci, o + Vector2(0, -12), Vector2(8, 10), col)
			_loop(ci, o + Vector2(0, 2), Vector2(8, 10), col)
		1:
			_loop(ci, o + Vector2(0, -8), Vector2(6, 16), col)
		2:
			_loop(ci, o + Vector2(0, -6), Vector2(16, 6), col)
			_loop(ci, o + Vector2(0, -6), Vector2(4, 6), col)
		3:
			_loop(ci, o + Vector2(0, -8), Vector2(4, 16), col)
	super._draw_body(ci)

func _loop(ci: CanvasItem, pos: Vector2, size: Vector2, col: Color) -> void:
	ci.draw_rect(Rect2(pos, size), BRASS_DARK)
	ci.draw_rect(Rect2(pos + Vector2(2, 2), size - Vector2(4, 4)).abs(), col)
	if size.x > 6 and size.y > 6:
		ci.draw_rect(Rect2(pos + Vector2(4, 4), size - Vector2(8, 8)).abs(), Color(0.12, 0.1, 0.08, 0.9))

func draw_top(ci: CanvasItem) -> void:
	# 手の前に浮かぶ青緑の文字盤（時を止めようとする → 欠けて消える）
	var a := age - RAISE
	if a > 0.0 and age < FAIL + 0.3:
		var hand := home() + Vector2(-56, -150)
		var k := smoothstep(0.0, 0.2, a)
		var broken := smoothstep(FAIL - 0.15, FAIL + 0.3, age)
		if flicker(age, broken * 0.7, 5) > 0.0:
			var r := 22.0
			var segs := 24
			for s in range(segs):
				# 欠ける: 先の方の目盛りから消える
				if float(s) / segs < broken:
					continue
				var ang := TAU * s / segs - PI / 2.0
				var q := hand + Vector2(cos(ang), sin(ang)) * r
				ci.draw_rect(Rect2(q.snapped(Vector2(2, 2)), Vector2(2, 2) if s % 6 != 0 else Vector2(4, 4)), Color(TEAL, 0.85 * k * (1.0 - broken)))
			var hand_ang := -PI / 2.0 + age * 2.0 * (1.0 - broken)
			ci.draw_line(hand.snapped(Vector2(2, 2)), (hand + Vector2(cos(hand_ang), sin(hand_ang)) * 14.0).snapped(Vector2(2, 2)), Color(TEAL, 0.9 * k * (1.0 - broken)), 2.0)
			glow(ci, hand, 30.0, Color(TEAL, 0.08 * k * (1.0 - broken)))
