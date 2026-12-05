extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_base.gd"
## 月面の迷子の耐久勝利「迎えのロケット」（2026-12-04 採用。表示専用。戦闘の状態・乱数・保存データには触れない）:
## 手元の端末に迎えの信号が届く（頭の上に電波の輪・ピピッ）→ 空を見上げる → 迎えのロケットが逆噴射しながら右隣へ降りてくる（着地の土煙）
## → 扉が横へ開き、タラップが地面へ伸びる → 宇宙飛行士がロケットの方を向いて歩き、タラップを上って中へ入る（中の暗がりへ消える）
## → タラップが戻り扉が閉まる → 点火（煙が横へ広がる）→ ゆっくり浮いてから一気に空へ（白い煙の尾）→ 空の高い所で小さな光が2回またたく。
## 2026-12-04 ユーザー「頭に通信のマークが出た後、ロケットを呼んで乗って上に帰っていくように」→「ロケットをちゃんとドット絵で作って」。
## ロケットの絵は assets_bossmaker/battle/astronaut/props/rocket_ride.png（宇宙飛行士と同じ配色のドット絵、1ドット = 2px、100×170 ドットの
## コマが扉の開き具合ごとに横へ7つ。元は tools/survival_rocket_art.gd、書き出しは tools/make_survival_rocket.gd）。覚醒後は噴射の色が紫。
## 宇宙飛行士の絵は伸縮しない（歩く時は左右反転して右を向く）。
## ポーズ: 0=立つ 1=端末を見る 2=見上げる

const SOUNDS := ["enc:astro_beep", "enc:astro_radio", "enc:astro_land", "enc:astro_float", "game:fire_move", "game:fire_burst", "enc:sparkle", "enc:watch_tick"]
## 決着の前に読み終えておく物（RBMVictoryPlayer.survival_warm_paths()）
const ROCKET_SHEET := "res://assets_bossmaker/battle/astronaut/props/rocket_ride.png"
const VFX_PATHS := [ROCKET_SHEET]
## ロケットの1コマ（ドット）と扉の開口（ドット。上の角は丸い）。tools/survival_rocket_art.gd と同じ値
const ROCKET_DOTS := Vector2(100, 170)
const DOOR := Rect2i(35, 88, 30, 62)
## タラップの色（ロケットと同じ配色）
const OUTLINE := Color("1b1e2c")
const SLATE := [Color("a8b4c4"), Color("7d8ca0"), Color("59677c"), Color("3c4658")]
const STRIPE := Color("f7a23a")
const SIGNAL := 0.12
const CALL := 0.75
const LAND := 1.35
const DOOR_OPEN := 1.45
const RAMP_OUT := 1.55
const WALK := 1.72
const ENTER := 2.42
const RAMP_IN := 2.58
const DOOR_CLOSE := 2.66
const IGNITE := 2.85
const LIFT := 3.05
const TWINKLE := 4.0
const D := 2.0
## ロケットの画像（ステージの px）
const RW := ROCKET_DOTS.x * 2.0
const RH := ROCKET_DOTS.y * 2.0
## 扉の開き具合の段（0=閉じた … DOOR_STEPS=開いた）
const DOOR_STEPS := 6
var _sheet: Texture2D
var _rocket := Vector2.ZERO
var _door := 0.0
var _ramp := 0.0
var _flame := 0.0
var _trail: Array = []
var _hidden := false
var _fade := 0.0

func duration() -> float:
	return 4.6

func setup() -> void:
	super.setup()
	keep_aura()
	_sheet = load(ROCKET_SHEET) as Texture2D

func _cols() -> Array:
	# 噴射の色（外・中・芯）
	return [Color("8a3cff"), Color("c9a2ff"), Color("f4ecff")] if awake else [Color("e8561e"), Color("ffb23e"), Color("fff6d8")]

## ロケットの着地点（下端の中央。ステージの座標）
func _pad() -> Vector2:
	return home() + Vector2(230, 0)

## 扉の床（開口の下端の中央）
func _door_floor() -> Vector2:
	return _pad() + Vector2(0, (DOOR.end.y - int(ROCKET_DOTS.y)) * 2.0)

## タラップの上端（扉の床の左寄り）と下端（地面）
func _ramp_top() -> Vector2:
	return _door_floor() + Vector2(-24, 0)

func _ramp_bottom() -> Vector2:
	return Vector2(_ramp_top().x - 92.0, _pad().y)

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	p.at(SIGNAL, "beep", func(): p.sfx.play("enc:astro_beep", -6.0))
	p.at(SIGNAL + 0.3, "beep2", func(): p.sfx.play("enc:astro_beep", -6.0, 0.0, -1.0, 1.2))
	p.at(SIGNAL + 0.48, "radio", func(): p.sfx.play("enc:astro_radio", -10.0, 0.0, 0.6))
	p.at(CALL, "descend", func(): p.sfx.play("game:fire_move", -8.0, 0.0, 0.8, 0.8))
	p.at(LAND, "land", func():
		p.sfx.play("enc:astro_land", -4.0)
		p.camera.shake(2, 0.25)
		p.fx_back.puff(_pad() + Vector2(-82, 0), 10, 60, Color(0.75, 0.75, 0.78, 0.7), 1.0, 0.5)
		p.fx_back.puff(_pad() + Vector2(82, 0), 10, 60, Color(0.75, 0.75, 0.78, 0.7), 1.0, 0.5))
	p.at(DOOR_OPEN, "door", func(): p.sfx.play("enc:watch_tick", -6.0, 0.0, -1.0, 0.6))
	p.at(RAMP_OUT, "ramp", func(): p.sfx.play("enc:watch_tick", -9.0, 0.0, -1.0, 0.8))
	p.at(DOOR_CLOSE, "close", func(): p.sfx.play("enc:watch_tick", -4.0, 0.0, -1.0, 0.5))
	p.at(IGNITE, "ignite", func():
		p.sfx.play("game:fire_burst", -6.0, 0.0, -1.0, 0.8)
		p.fx_back.puff(_pad() + Vector2(-60, 0), 12, 90, Color(0.8, 0.8, 0.82, 0.75), 1.3, 0.5)
		p.fx_back.puff(_pad() + Vector2(60, 0), 12, 90, Color(0.8, 0.8, 0.82, 0.75), 1.3, 0.5))
	p.at(LIFT, "lift", func():
		p.sfx.play("enc:astro_float", -6.0)
		p.camera.shake(3, 0.4)
		p.fx_back.puff(_pad() + Vector2(-90, 0), 12, 80, Color(0.8, 0.8, 0.82, 0.7), 1.3, 0.5)
		p.fx_back.puff(_pad() + Vector2(90, 0), 12, 80, Color(0.8, 0.8, 0.82, 0.7), 1.3, 0.5))
	p.at(TWINKLE, "twinkle", func(): p.sfx.play("enc:sparkle", -10.0, 0.0, -1.0, 1.4))
	if awake:
		fade_aura(1.0 - smoothstep(WALK, ENTER, t))
	# 宇宙飛行士: 端末を見る → 見上げる → ロケットの方を向いて歩き、タラップを上って中へ
	flip = false
	_fade = 0.0
	if t < SIGNAL:
		bs.pose = 0 if not awake else 1
		bs.foot = h
	elif t < CALL:
		bs.pose = 1 if not awake else (7 if int(t / 0.16) % 2 == 0 else 9)
		bs.foot = h
	elif t < WALK:
		bs.pose = 2 if not awake else 0
		bs.foot = h
	else:
		bs.pose = 0
		flip = true
		var path := [h, _ramp_bottom(), _ramp_top(), _door_floor()]
		var lens := [path[0].distance_to(path[1]), path[1].distance_to(path[2]), path[2].distance_to(path[3])]
		var total: float = lens[0] + lens[1] + lens[2]
		var s := clampf((t - WALK) / (ENTER - WALK), 0.0, 1.0) * total
		var foot: Vector2 = path[3]
		for i in range(3):
			if s <= lens[i]:
				foot = (path[i] as Vector2).lerp(path[i + 1], s / maxf(lens[i], 0.001))
				break
			s -= lens[i]
		# 歩く上下（2px）
		var bob := -D if (t < ENTER and int((t - WALK) / 0.09) % 2 == 1) else 0.0
		bs.foot = (foot + Vector2(0, bob)).round()
		_fade = smoothstep(ENTER, ENTER + 0.16, t)
		_hidden = _fade >= 1.0
	# ロケット: 上から逆噴射で降りる → 着地 → 噴射して上がる
	if t < CALL:
		_rocket = Vector2(_pad().x, -40.0)
		_flame = 0.0
	elif t < LAND:
		var q := (t - CALL) / (LAND - CALL)
		var e := 1.0 - pow(1.0 - q, 3.0)
		_rocket = Vector2(_pad().x, lerpf(-40.0, _pad().y, e)).round()
		_flame = 0.75 * (1.0 - q * 0.6)
	elif t < LIFT:
		_rocket = _pad()
		_flame = 0.35 * (1.0 - smoothstep(LAND, LAND + 0.12, t))
		if t > IGNITE:
			_flame = 0.25 + 0.4 * smoothstep(IGNITE, LIFT, t)
			# 点火の震え
			_rocket.x += D if int(t * 30.0) % 2 == 0 else 0.0
	else:
		var x := t - LIFT
		_rocket = Vector2(_pad().x, _pad().y - (20.0 * x + 900.0 * x * x)).round()
		_flame = minf(1.0, 0.65 + x * 1.2)
		if int(x * 30.0) >= _trail.size() and _trail.size() < 60:
			_trail.append([_rocket + Vector2(0, -6), t])
	_door = smoothstep(DOOR_OPEN, DOOR_OPEN + 0.16, t) * (1.0 - smoothstep(DOOR_CLOSE, DOOR_CLOSE + 0.14, t))
	_ramp = smoothstep(RAMP_OUT, RAMP_OUT + 0.15, t) * (1.0 - smoothstep(RAMP_IN, RAMP_IN + 0.1, t))
	gone = _hidden

func _draw_body(ci: CanvasItem) -> void:
	var cols := _cols()
	# 煙の尾（古い所から薄れて広がる）
	for tr in _trail:
		var a := age - float(tr[1])
		var f := 1.0 - clampf(a / 1.4, 0.0, 1.0)
		if f <= 0.0:
			continue
		var c: Vector2 = Vector2(tr[0]) + Vector2(0, 10.0 * a)
		ci.draw_circle(c.snapped(Vector2(D, D)), roundf(10.0 + 20.0 * a), Color(0.92, 0.94, 1.0, 0.2 * f))
	if _rocket.y > -40.0:
		_draw_flame(ci, _rocket + Vector2(0, -10), cols)
		var step := clampi(int(round(_door * DOOR_STEPS)), 0, DOOR_STEPS)
		ci.draw_texture_rect_region(_sheet, Rect2((_rocket - Vector2(RW * 0.5, RH)).round(), Vector2(RW, RH)), Rect2(ROCKET_DOTS.x * step, 0, ROCKET_DOTS.x, ROCKET_DOTS.y))
	if _ramp > 0.0:
		_draw_ramp(ci)
	# 宇宙飛行士（乗り込むと中の暗がりへ消える）
	if not _hidden and not bs.is_empty():
		var dark := Color(0.08, 0.09, 0.15)
		draw_sprite(ci, Color(Color.WHITE.lerp(dark, _fade), 1.0 - _fade * _fade))

## タラップ: 扉の床から地面へ斜めに伸びる板（2px の格子。上面が明るく、手すり付き）
func _draw_ramp(ci: CanvasItem) -> void:
	var top := _ramp_top()
	var bot := top.lerp(_ramp_bottom(), _ramp)
	var n := int(absf(top.x - bot.x) / D)
	var outline := OUTLINE
	var sl: Array = SLATE
	for i in range(n + 1):
		var u := float(i) / maxf(n, 1)
		var q := top.lerp(bot, u).snapped(Vector2(D, D))
		ci.draw_rect(Rect2(q + Vector2(0, -D), Vector2(D, D)), outline)
		ci.draw_rect(Rect2(q, Vector2(D, D)), sl[0])
		ci.draw_rect(Rect2(q + Vector2(0, D), Vector2(D, D * 2)), sl[2])
		ci.draw_rect(Rect2(q + Vector2(0, D * 3), Vector2(D, D)), sl[3])
		ci.draw_rect(Rect2(q + Vector2(0, D * 4), Vector2(D, D)), outline)
		# 段の滑り止め（6ドットごと）
		if i % 6 == 3:
			ci.draw_rect(Rect2(q, Vector2(D, D)), STRIPE)
	# 手すり（上端と途中の柱、柱をつなぐ線）
	var posts: Array = []
	for u in [0.06, 0.5, 0.94]:
		if u > _ramp:
			continue
		var q := top.lerp(_ramp_bottom(), u).snapped(Vector2(D, D))
		posts.append(q)
		ci.draw_rect(Rect2(q + Vector2(-D, -26), Vector2(D * 3, 24)), outline)
		ci.draw_rect(Rect2(q + Vector2(0, -24), Vector2(D, 22)), sl[2])
	for k in range(posts.size() - 1):
		var a: Vector2 = posts[k] + Vector2(0, -24)
		var b: Vector2 = posts[k + 1] + Vector2(0, -24)
		var m := int(absf(a.x - b.x) / D)
		for i in range(m + 1):
			ci.draw_rect(Rect2(a.lerp(b, float(i) / maxf(m, 1)).snapped(Vector2(D, D)), Vector2(D, D)), sl[1])

## 噴射の炎（ノズルの下。外・中・芯の3層、行ごとにゆらぐ）
func _draw_flame(ci: CanvasItem, top: Vector2, cols: Array) -> void:
	if _flame <= 0.0:
		return
	var frame := int(age * 30.0)
	var length := (24.0 + 120.0 * _flame) * (0.9 + 0.1 * n1(frame, 3))
	var w0 := 12.0 + 12.0 * _flame
	var rows := int(length / D)
	# 地面と炎の根元の光
	ci.draw_circle(top + Vector2(0, length * 0.35), roundf(30.0 + 40.0 * _flame), Color(cols[0], 0.14))
	for i in range(rows):
		var u := float(i) / rows
		var jitter := (n1(i, frame) - 0.5) * 4.0 * u
		var hw := roundf(w0 * pow(1.0 - u, 0.8) / D) * D
		if hw <= 0.0:
			continue
		var y := top.y + i * D
		var x := top.x + roundf(jitter / D) * D
		ci.draw_rect(Rect2(Vector2(x - hw, y), Vector2(hw * 2.0, D)), Color(cols[0], 0.95))
		var h2 := roundf(hw * 0.62 / D) * D
		if h2 > 0.0 and u < 0.8:
			ci.draw_rect(Rect2(Vector2(x - h2, y), Vector2(h2 * 2.0, D)), cols[1])
		var h3 := roundf(hw * 0.3 / D) * D
		if h3 > 0.0 and u < 0.45:
			ci.draw_rect(Rect2(Vector2(x - h3, y), Vector2(h3 * 2.0, D)), cols[2])

func draw_top(ci: CanvasItem) -> void:
	# 迎えの信号（頭の上の電波の輪）
	if age > SIGNAL and age < CALL + 0.2:
		var r := Sprites.pose_rect(asset, int(bs.get("pose", 1)), home())
		var c := Vector2(r.get_center().x + 6.0, r.position.y - 10.0)
		for i in range(3):
			var a := fmod(age - SIGNAL + i * 0.18, 0.54)
			var rad := 6.0 + 34.0 * a
			var f := 1.0 - a / 0.54
			for s in range(10):
				var ang := -PI * 0.5 - 0.7 + 1.4 * s / 9.0
				ci.draw_rect(Rect2((c + Vector2(cos(ang), sin(ang)) * rad).snapped(Vector2(D, D)), Vector2(D, D)), Color(0.55, 0.95, 1.0, 0.9 * f))
	# 空の高い所で光が2回またたく
	var a2 := age - TWINKLE
	if a2 > 0.0 and a2 < 0.6:
		var k := maxf(0.0, sin(a2 / 0.3 * PI))
		var c2 := Vector2(_pad().x + 30.0, 60.0)
		ci.draw_circle(c2, 10.0 * k, Color(_cols()[0], 0.35 * k))
		ci.draw_circle(c2, 5.0 * k, Color(1, 1, 1, 0.5 * k))
		ci.draw_rect(Rect2((c2 - Vector2(2, 2)).snapped(Vector2(D, D)), Vector2(4, 4)), Color(1, 1, 1, k))
