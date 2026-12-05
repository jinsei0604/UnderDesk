extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_awakened_base.gd"
## 覚醒後の耐久勝利（2026-12-04 → 2026-12-05 第2版 → 2026-12-05 採用。試作は prototypes/survival_exit_2026-12-03/scripts_awakened/）: 喪華のカラー女王（白磁のカラーの覚醒後）の耐久勝利・覚醒後「しおれる」。表示専用。
## ドレスを大きく広げ、最後の花びらの渦を巻き上げる → 渦の勢いが尽きて、花びらがはらはらと真下へ落ちる
## → 立ち姿に戻って吹き出し「私もいつか…／誰かの記憶に咲けるかしら…」（2026-12-05 ユーザーの指示。しおれる前に）
## → 吹き出しが消えると、うなだれるポーズ（post_single 2）に変わり、乾いた茶色に枯れていく（帯はずらさない）（色があせて、乾いた花の色になる）→ ドレスからも花びらがこぼれ、
## 足元に散った花びらの中で、しおれたまま動かない。撃破（大輪が枯れて弾ける）・覚醒前の耐久（花に沈んで眠る）とは別物。
## 絵: キーポーズ（awaken 5=立つ、post_all 3=ドレスを広げる、post_single 2=うなだれる）。

const SOUNDS := ["game:wind_cast", "game:heal_sp", "game:wind_end", "game:wind_move", "game:ui_cursor"]
## 決着の前に読み終えておく物（RBMVictoryPlayer.survival_warm_paths()）
const VFX_PATHS := ["res://assets_bossmaker/battle/flower/motion/awaken/05.png", "res://assets_bossmaker/battle/flower/motion/post_all/03.png", "res://assets_bossmaker/battle/flower/motion/post_single/02.png"]
const BLOOM := 0.12
const SPENT := 0.8
const STAND := 1.1
const SAY := 1.35
var DROOP := 1.1
var WILT := 1.55
const PETALS := 34
const PETAL_COLS := [Color("#8a1a3a"), Color("#c04a6a"), Color("#e6b8c4"), Color("#5a0f2a")]
var _tex := {}
var _key := "awaken/5"
var _landed := {}

func duration() -> float:
	return WILT + 1.5

func setup() -> void:
	super.setup()
	say("私もいつか…\n誰かの記憶に咲けるかしら…", SAY, Color(0.85, 0.3, 0.55), 12.0, -1.0, 1.15)
	DROOP = line_end() + 0.1
	WILT = DROOP + 0.45
	_key = "awaken/5"

func _pose(key: String) -> Texture2D:
	if not _tex.has(key):
		var parts := key.split("/")
		_tex[key] = load(RBMFlowerMotion.pose_path(parts[0], int(parts[1])))
	return _tex[key]

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	bs.foot = h
	if t < BLOOM:
		_key = "awaken/5"
	elif t < STAND:
		_key = "post_all/3"
	elif t < DROOP:
		_key = "awaken/5"
	else:
		_key = "post_single/2"
	p.at(BLOOM, "bloom", func():
		p.sfx.play("game:wind_cast", -8.0, 0.0, -1.0, 0.8)
		p.sfx.play("game:heal_sp", -12.0, 0.0, -1.0, 0.7))
	p.at(SPENT, "spent", func(): p.sfx.play("game:wind_end", -9.0, 0.0, -1.0, 0.6))
	p.at(WILT, "wilt", func():
		p.sfx.play("game:wind_move", -14.0, 0.0, 0.6, 0.5)
		p.fx_back.puff(h + Vector2(-30, 0), 5, 30, Color(0.55, 0.45, 0.45, 0.45), 0.3, 0.2, 0.8))
	flare_col = Color(0.85, 0.2, 0.45)
	flare = 0.18 * smoothstep(BLOOM, BLOOM + 0.2, t) * (1.0 - smoothstep(SPENT - 0.2, SPENT, t))
	sputter_aura(t, SPENT, STAND + 0.3)
	drain = 0.2 * smoothstep(SPENT, STAND + 0.3, t) + 0.4 * smoothstep(DROOP, WILT + 0.6, t)
	dim = 0.08 * smoothstep(SPENT, STAND + 0.3, t) + 0.14 * smoothstep(DROOP, WILT + 0.6, t)
	talk(t)
	line_tip = h + Vector2(-10, -200)
	apply_drain()
	# 前へ折れたあと、さらに少し沈む
	sag_split = h.y - 70.0
	# 2026-12-05 ユーザー「上半身と下半身が分かれて見えて変」で帯のずらし（sag）をやめた。うなだれるポーズのまま、乾いた茶色に枯れる
	sag = 0.0
	if t > DROOP:
		flare_col = Color(0.42, 0.3, 0.19)
		flare = 0.34 * smoothstep(DROOP, WILT + 0.7, t)

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	draw_keypose_sag(ci, _pose(_key), RBMFlowerMotion.ORIGIN, Vector2(bs.foot), mod, sag_split, sag)

## 花びら i の位置（渦で舞い上がる → 勢いが尽きて真下へ落ちる → 地面に散って残る）
func _petal(i: int, t: float) -> Vector2:
	var h := home()
	var a0 := TAU * n1(i, 1)
	var rad := 60.0 + 50.0 * n1(i, 2)
	var start := BLOOM + 0.25 * n1(i, 3)
	var u := clampf(t - start, 0.0, SPENT - start)
	var ang := a0 + u * (5.0 + 2.0 * n1(i, 4))
	var y_up := 40.0 + 140.0 * ease_out(u / (SPENT - BLOOM)) * (0.6 + 0.4 * n1(i, 5))
	var pos := h + Vector2(cos(ang) * rad, -y_up + sin(ang) * rad * 0.25)
	if t > SPENT:
		var f := t - SPENT - 0.15 * n1(i, 6)
		if f > 0.0:
			var fall := 90.0 * f + 140.0 * f * f
			pos += Vector2(sin(f * 5.0 + i) * 10.0, fall)
	pos.y = minf(pos.y, h.y - 2.0 - 6.0 * n1(i, 7))
	return pos

func draw_top(ci: CanvasItem) -> void:
	if age < BLOOM:
		return
	var appear := smoothstep(BLOOM, BLOOM + 0.25, age)
	for i in range(PETALS):
		var q := _petal(i, age)
		var col: Color = PETAL_COLS[i % PETAL_COLS.size()]
		# 地面に落ちた花びらは色があせる
		var on_ground := q.y >= home().y - 9.0 and age > SPENT + 0.2
		if on_ground:
			col = col.lerp(Color(0.45, 0.38, 0.36), 0.5)
		var flat := on_ground or int(age * 10.0 + i) % 2 == 0
		var sz := Vector2(8, 4) if flat else Vector2(6, 6)
		ci.draw_rect(Rect2(q.snapped(Vector2(2, 2)), sz), Color(col, 0.95 * appear))
	# しおれた後、ドレスから花びらがこぼれる
	var a := age - WILT
	if a > 0.0:
		for j in range(6):
			var s := 0.25 * j + 0.1 * n1(j, 9)
			var f := a - s
			if f <= 0.0:
				continue
			var x := home().x - 30.0 + 60.0 * n1(j, 10) + sin(f * 4.0 + j) * 8.0
			var y := minf(home().y - 60.0 + 40.0 * f + 120.0 * f * f, home().y - 2.0 - 4.0 * n1(j, 11))
			ci.draw_rect(Rect2(Vector2(x, y).snapped(Vector2(2, 2)), Vector2(6, 2)), Color(PETAL_COLS[j % 4].lerp(Color(0.45, 0.38, 0.36), 0.4), 0.9))
