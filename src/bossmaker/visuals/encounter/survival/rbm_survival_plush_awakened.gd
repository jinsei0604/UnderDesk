extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_awakened_base.gd"
## 覚醒後の耐久勝利（2026-12-04 → 2026-12-05 第2版 → 2026-12-05 採用。試作は prototypes/survival_exit_2026-12-03/scripts_awakened/）: ぬいぐるみ（覚醒後）の耐久勝利・覚醒後「綿に還る」。表示専用。
## 2026-12-05 ユーザー「目が光ったあと涙を流して、自分を攻撃して、最後は綿の状態になるようにして。
## 攻撃する様子は見えないくらい速いもので、あまり見せなくていい」。
## 赤い目が最後にぎらりと光る（体が赤黒く脈打つ）→ 光が消えて、その赤い目から涙があふれて頬を伝い、足元へ落ちる（体が小さくしゃくり上げる。涙の音はなし）
## → 一瞬（0.12秒）: 爪の白い筋が3本、体を斜めに走る（白く光るだけで、動きはほとんど見せない）
## → 体が裂けて、白い綿が一気に噴き出す（布の切れ端も飛ぶ）。体は消える
## → 綿が舞い落ちて足元に山になり、布の切れ端とボタンの目・光の消えた赤い目がその上に落ちる → 綿の山のまま動かない。
## ポーズ: 0=立つ 4=爪を構える（一瞬だけ）。綿・布・ボタンはこの試作で描く（ドットの丸と板）。

const SOUNDS := ["game:lightning_cast", "enc:musha_slash", "game:neutral_impact_heavy", "game:wind_burst",
	"enc:slime_splat", "game:neutral_staff_tap", "game:wind_end"]
const GLARE := 0.12
const TEARS := 0.8
const STRIKE := 1.95
const BURST := 2.07
const SETTLE := 2.75
const COTTON := Color(0.96, 0.95, 0.92)
const COTTON_SHADE := Color(0.8, 0.78, 0.74)
const PLUSH_RED := Color(0.75, 0.08, 0.12)
const TEAR := Color(0.62, 0.82, 1.0)
## 布の切れ端の色（茶・生成り・青緑のつぎ・リボン）
const CLOTH := [Color("8f5f34"), Color("b7834c"), Color("d8c49c"), Color("4c7472"), Color("6e2c40")]
const BLOBS := 46
const SCRAPS := 12
## 目（足元からのステージの px。左=ボタンの目、右=赤い目）
const EYE_BUTTON := Vector2(-30, -159)
## 赤い目の真ん中（ポーズ0の絵の画素）。戦闘中に画像を読み戻すと止まるので、前もって find_color(0, EYE_COLOR, EYE_TOL, 全体) で数えた値
## （絵を描き直したら数え直す。テストが元の画像で数え直して比べる）
const EYE_COLOR := Color(0.95, 0.15, 0.2)
const EYE_TOL := 0.45
const EYE_RED_0 := Vector2(117.0286, 56.74286)
var _eye := Vector2(-1, -1)
## 綿の丸と布の切れ端（1コマに約150個の形）はまとめて描く（ANGLE で描く PC で1コマ 20 ミリ秒かかっていた。2026-12-25）
const ShapeBatch = preload("res://src/bossmaker/visuals/rbm_shape_batch.gd")
var _batch := ShapeBatch.new()

func duration() -> float:
	return 3.7

func setup() -> void:
	super.setup()
	_eye = EYE_RED_0

func advance(t: float, dt: float) -> void:
	age = t
	var h := home()
	bs.foot = h
	bs.pose = 4 if t >= STRIKE and t < BURST else 0
	p.at(GLARE, "glare", func(): p.sfx.play("game:lightning_cast", -10.0, 0.0, 0.8, 0.55))
	# 涙のしずくが頬の下から落ちる（光った赤い目の側だけ。2026-12-05 ユーザー「涙の音は入れなくていい」で音はなし）
	for i in range(4):
		p.at(TEARS + 0.3 + 0.24 * i, "drip%d" % i, func():
			var chin := _eye_red() + Vector2(-4 + 8 * (i % 2), 46)
			p.fx.drops(chin, 2, Color(TEAR, 0.9), 0.25, h.y - 2, 0.15))
	p.at(STRIKE, "strike", func():
		p.sfx.play("enc:musha_slash", -6.0, 0.0, -1.0, 1.35)
		p.sfx.play("game:neutral_impact_heavy", -8.0, 0.0, -1.0, 0.8))
	p.at(BURST, "burst", func():
		p.sfx.play("game:wind_burst", -6.0, 0.0, -1.0, 0.8)
		p.sfx.play("enc:slime_splat", -10.0, 0.0, -1.0, 0.6)
		p.camera.shake(3, 0.3)
		for k in range(6):
			p.fx.puff(h + Vector2(-60 + 24 * k, -40 - 100.0 * n1(k, 4)), 8, 60, Color(COTTON, 0.95), 0.6, 0.5, 1.2)
		p.fx.motes(Rect2(h.x - 110, h.y - 200, 220, 160), 24, Color(COTTON, 0.9), Vector2(0, 26), 2.8))
	p.at(SETTLE - 0.2, "tap1", func(): p.sfx.play("game:neutral_staff_tap", -14.0, 0.0, -1.0, 2.3))
	p.at(SETTLE - 0.08, "tap2", func(): p.sfx.play("game:neutral_staff_tap", -16.0, 0.0, -1.0, 2.0))
	p.at(SETTLE + 0.3, "last", func(): p.sfx.play("game:wind_end", -14.0, 0.0, -1.0, 0.6))
	if t > SETTLE and t < SETTLE + 0.8 and int(t * 5.0) != int((t - dt) * 5.0):
		p.fx.motes(Rect2(h.x - 70, h.y - 110, 140, 60), 2, Color(COTTON, 0.8), Vector2(0, 16), 2.4)
	# 最後にぎらりと光る（赤黒く脈打つ）→ 裂ける瞬間は白く光る
	flare_col = PLUSH_RED
	flare = 0.0
	if t > GLARE and t < TEARS:
		flare = 0.3 * smoothstep(GLARE, GLARE + 0.2, t) * (0.5 + 0.5 * sin((t - GLARE) * 18.0)) * (1.0 - smoothstep(TEARS - 0.2, TEARS, t))
	if t >= STRIKE and t < BURST:
		flare_col = Color(1, 1, 1)
		flare = 0.85
	fade_aura(1.0 if t < TEARS else (1.0 - smoothstep(TEARS, TEARS + 0.4, t)) * (1.0 if t < BURST else 0.0))
	# しゃくり上げる（上の帯を 2px 上下）
	var r := Sprites.pose_rect(asset, 0, h)
	sag_split = r.position.y + r.size.y * 0.6
	sag = 2.0 if t > TEARS + 0.2 and t < STRIKE and fposmod(t - TEARS, 0.5) < 0.18 else 0.0
	drain = 0.15 * smoothstep(TEARS, STRIKE, t)
	dim = 0.0
	apply_drain()

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	if age >= BURST:
		return
	super.draw_sprite(ci, mod)

func _eye_red() -> Vector2:
	return canvas_to_stage(_eye) if _eye.x >= 0.0 else home() + Vector2(5, -157)

## 綿のかたまり i: [今の位置, 半径]。体の中から噴き出し → 舞い上がって → 足元の山へ落ちる。
func _blob(i: int, t: float) -> Array:
	var h := home()
	var rad := 6.0 + 2.0 * floorf(n1(i, 1) * 5.0)
	# 山の中の最後の場所（下ほど広い）
	var row := n1(i, 2)
	var spread := 92.0 * (1.0 - 0.75 * row)
	var end := h + Vector2((n1(i, 3) * 2.0 - 1.0) * spread, -rad + 2.0 - 48.0 * row)
	var start := h + Vector2((n1(i, 4) - 0.5) * 110.0, -30.0 - 150.0 * n1(i, 5))
	var a := clampf((t - BURST) / (SETTLE - BURST - 0.1 * n1(i, 6)), 0.0, 1.0)
	# 外へ飛び出す勢い → 落ちる
	var out := (start - (h + Vector2(0, -100))).normalized() * (60.0 + 60.0 * n1(i, 7))
	var mid := start + out + Vector2(0, -40.0 * n1(i, 8))
	var q := ease_out(a)
	var pos := (1.0 - q) * (1.0 - q) * start + 2.0 * (1.0 - q) * q * mid + q * q * end
	return [pos, rad * (0.5 + 0.5 * smoothstep(0.0, 0.15, a))]

func _draw_cotton() -> void:
	if age < BURST:
		return
	# 奥（上の段）から手前（下の段）の順に描く
	var order: Array = []
	for i in range(BLOBS):
		order.append(i)
	order.sort_custom(func(a, b): return n1(a, 2) > n1(b, 2))
	for i in order:
		var b: Array = _blob(i, age)
		var c: Vector2 = Vector2(b[0]).snapped(Vector2(2, 2))
		var rr: float = roundf(float(b[1]) / 2.0) * 2.0
		_batch.circle(c + Vector2(2, 2), rr, COTTON_SHADE)
		_batch.circle(c, rr, COTTON)
		_batch.rect(Rect2(c + Vector2(-rr * 0.5, -rr * 0.5).snapped(Vector2(2, 2)), Vector2(2, 2)), Color(1, 1, 1, 0.9))

## 布の切れ端・ボタン: 噴き出して、山の上に落ちる
func _draw_scraps() -> void:
	if age < BURST:
		return
	var h := home()
	for i in range(SCRAPS + 2):
		var a := clampf((age - BURST) / (SETTLE - BURST + 0.05 * n1(i, 9)), 0.0, 1.0)
		var start := h + Vector2((n1(i, 10) - 0.5) * 120.0, -40.0 - 140.0 * n1(i, 11))
		var land_x := (n1(i, 12) * 2.0 - 1.0) * 70.0 * (0.6 if i >= SCRAPS else 1.0)
		var top := 48.0 * (1.0 - pow(absf(land_x) / 92.0, 2.0)) * (0.85 if i < SCRAPS else 1.0)
		var end := h + Vector2(land_x, -top - 4.0)
		var mid := start + (start - (h + Vector2(0, -100))).normalized() * 90.0 + Vector2(0, -60)
		var q := ease_out(a)
		var pos := ((1.0 - q) * (1.0 - q) * start + 2.0 * (1.0 - q) * q * mid + q * q * end).snapped(Vector2(2, 2))
		if i < SCRAPS:
			var col: Color = CLOTH[i % CLOTH.size()]
			# 舞う間は向きが変わる（横長・縦長の切り替え）、落ちたら横に寝る
			var flat := a >= 1.0 or int(age * 14.0 + i) % 2 == 0
			var sz := Vector2(14, 6) if flat else Vector2(8, 10)
			_batch.rect(Rect2(pos, sz), col.darkened(0.25))
			_batch.rect(Rect2(pos, sz - Vector2(2, 2)), col)
		elif i == SCRAPS:
			# ボタンの目
			_batch.circle(pos, 8.0, Color(0.16, 0.2, 0.24))
			_batch.circle(pos, 6.0, Color(0.28, 0.34, 0.38))
			for d in [Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2)]:
				_batch.rect(Rect2(pos + d - Vector2(1, 1), Vector2(2, 2)), Color(0.1, 0.12, 0.14))
		else:
			# 光の消えた赤い目
			var k := smoothstep(BURST, SETTLE + 0.4, age)
			_batch.circle(pos, 6.0, Color(0.2, 0.06, 0.08))
			_batch.circle(pos, 4.0, Color(0.9, 0.15, 0.2).lerp(Color(0.32, 0.12, 0.14), k))
			_batch.rect(Rect2(pos + Vector2(-2, -2), Vector2(2, 2)), Color(1, 1, 1, 0.6 * (1.0 - k)))

func draw_top(ci: CanvasItem) -> void:
	var h := home()
	_draw_cotton()
	_draw_scraps()
	_batch.flush(ci)
	if age >= BURST:
		return
	var red := _eye_red()
	# 最後にぎらりと光る赤い目
	if age > GLARE and age < TEARS + 0.3:
		var k := smoothstep(GLARE, GLARE + 0.15, age) * (1.0 - smoothstep(TEARS, TEARS + 0.3, age))
		glow(ci, red, 20.0 * k, Color(1.0, 0.15, 0.2, 0.25 * k))
		glow(ci, red, 7.0 * k, Color(1.0, 0.6, 0.6, 0.6 * k))
	# 涙: 光った赤い目だけから。目の下にたまって、頬を伝って流れる（2本）。ボタンの目は泣かない（2026-12-05 ユーザーの指示）
	if age > TEARS:
		var a := age - TEARS
		for e in [red]:
			var well := smoothstep(0.0, 0.25, a)
			ci.draw_rect(Rect2((Vector2(e) + Vector2(-6, 8)).snapped(Vector2(2, 2)), Vector2(12, 2)), Color(TEAR, 0.8 * well))
			var ln := 34.0 * smoothstep(0.15, 0.9, a)
			if ln >= 2.0:
				for side in [-4.0, 4.0]:
					var x0: Vector2 = (Vector2(e) + Vector2(side, 10)).snapped(Vector2(2, 2))
					ci.draw_rect(Rect2(x0, Vector2(2, roundf(ln / 2.0) * 2.0)), Color(TEAR, 0.75))
					# 流れ落ちるしずく
					var d := fposmod(a * 1.6 + (0.3 if side > 0 else 0.0), 1.0)
					ci.draw_rect(Rect2(x0 + Vector2(-1, roundf(ln * d / 2.0) * 2.0), Vector2(4, 4)), Color(0.85, 0.94, 1.0, 0.9))
	# 一瞬の爪の筋（白く光る3本。0.12秒だけ）
	if age >= STRIKE and age < BURST:
		var f := 1.0 - (age - STRIKE) / (BURST - STRIKE)
		var r := Sprites.pose_rect(asset, 0, h)
		for k in range(3):
			var off := Vector2(-30 + 30 * k, 0)
			var a0 := (Vector2(r.position.x + 30, r.position.y + 50) + off).snapped(Vector2(2, 2))
			var a1 := (Vector2(r.end.x - 40, r.end.y - 30) + off).snapped(Vector2(2, 2))
			ci.draw_line(a0, a1, Color(1, 1, 1, 0.35 * f), 10.0)
			ci.draw_line(a0, a1, Color(1, 1, 1, f), 4.0)
