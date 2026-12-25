extends Control
## 戦場の上に出る「技の名前の帯」（2026-12-14 ユーザーが採用した 02 の C「戦場の上に技の名前の帯」＋動き「属性が走る」）。
## 前の「最新の行動と結果」の欄の代わり。行動が始まった瞬間に帯が走り込み、命中の前に抜けて消える。ダメージ・弱点は相手の上の
## 数字（rbm_damage_numbers.gd）、細かい結果は戦闘ログで読む。
##
## 表示専用: presenter の entry_started（行動の始まり）と entry_impact（命中）を読むだけ。演出の終わりを待たせないので、
## 戦闘の時間は長くならない。戦闘の状態・戦闘の乱数には触れない（粒の散り方はこの部品の中の乱数だけで決める）。
##
## 属性ごとに色と動きを変える（2026-12-14 ユーザー「属性ごとに特徴があったほうがいい」。味方もボスも同じ決まり）:
##   炎  帯の上の線が燃え、火の粉が上へ舞い上がる
##   氷  帯の下の線につららが伸び、結晶が静かに降る
##   雷  稲妻が帯の上下の線をギザギザに走り、短い火花が残る
##   風  長い筋が帯を追い越して横へ流れる
##   無  石のかけらが弾けて、重さで落ちる（帯もわずかに沈む）
##   属性の無い行動（通常攻撃・防御・回復・強化など）  水色の光が線の上をすっと走るだけ（小さく静かに）
## 味方の行動は左から、ボスの行動は右から（ボスの立っている側から）走り込む。

const HudStyle = preload("res://src/bossmaker/rbm_battle_hud_style.gd")
const Palette = preload("res://src/bossmaker/visuals/rbm_attribute_vfx_palette.gd")
const ShapeBatch = preload("res://src/bossmaker/visuals/rbm_shape_batch.gd")

## 帯の場所（1280×720 の論理座標。ボスの欄・行動順の下、ステージの上の空いた所）
const BAND := Rect2(340, 104, 600, 64)
const NAME_SIZE := 24
const NAME_SIZE_MIN := 16
const ACTOR_SIZE := 13
const FILL := Color(0.02, 0.05, 0.09, 0.86)
## 動きの時間（秒）。見本（2026-12-14）で見せた値と同じ: 走り込み0.24秒、0.82秒で抜け始め、0.2秒で消える。
const ENTER := 0.24
const HOLD := 0.82
const LEAVE := 0.2
## 命中が HOLD より早い行動（通常攻撃・防御など）は、命中した時に抜け始める。ただし読める長さ（これ）は残す。
const MIN_READ := 0.5
## 「まだ〇〇は倒れない…！！」のように、行動ではなく文だけの出来事が残る時間
const MESSAGE_HOLD := 1.35
## 炎の舌の間隔（px）
const FLAME_STEP := 15.0

var actor_label: Label
var name_label: Label
## ドット絵の窓の戦闘画面（挑戦・クリアチェック。rbm_battle_hud_pixel.gd）の字と地の色にする。動き・時間・粒は同じ。
var pixel := false

var _content: Dictionary = {}
var _age := -1.0
var _leave_at := -1.0
## 進む向き（味方 = 1: 左から右へ。ボス = -1: 右から左へ）
var _dir := 1.0
var _kind := ""
var _color := HudStyle.CYAN
var _bits: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
## 多角形と折れ線はまとめて描く（氷のつららは1コマに130個ほど。1つずつ描くと ANGLE で1コマ30ミリ秒かかった）。
var _batch := ShapeBatch.new()

func _init() -> void:
	name = "SkillBanner"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_meta("world_skip", true)
	actor_label = _label("SkillBannerActor", ACTOR_SIZE, HudStyle.MUTED)
	name_label = _label("SkillBannerName", NAME_SIZE, HudStyle.TEXT)

func _ready() -> void:
	set_process(false)

func set_pixel(on: bool) -> void:
	pixel = on
	if pixel:
		RBMBattleHudPixel.label(actor_label, RBMBattleHudPixel.small(), RBMBattleHudPixel.SMALL_SIZE, RBMBattleHudPixel.LIGHT)
		RBMBattleHudPixel.label(name_label, RBMBattleHudPixel.jp(), RBMBattleHudPixel.JP_SIZE, RBMBattleHudPixel.WHITE)

func _label(node_name: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.name = node_name
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	HudStyle.label(l, font_size, color)
	add_child(l)
	return l

## 1つの出来事（ログの entry）から、帯に出す中身を決める。出さない出来事は空。
## kind: "FIRE" / "ICE" / "LIGHTNING" / "WIND" / "NEUTRAL" / ""（属性の無い行動）。message: 文だけ（動きの向き・属性なし）。
## 覚醒（ボス・味方）は専用の演出があるので出さない。行動しなかった・覚醒が解けた・耐久成功（勝利の演出が文字を出す）も出さない。
static func content_for(entry: Dictionary, battle: RBMBattle) -> Dictionary:
	if battle == null:
		return {}
	var action := str(entry.get("action", ""))
	var is_boss := str(entry.get("actor", "")) == "boss"
	if action == "endure" or bool(entry.get("failed", false)):
		var described := RBMBattleUiKit.describe_entry(entry, battle)
		return {"actor": str(described["actor_name"]), "name": str(described["headline"]), "kind": "", "is_boss": is_boss, "message": true}
	if not action in ["attack", "defend", "skill"] or entry.has("awakening_multiplier"):
		return {}
	var skill := {}
	if action == "skill":
		skill = RBMBattleUiKit.find_skill_for_actor(entry.get("actor"), str(entry.get("skill_id", "")), battle)
	return {
		"actor": actor_name(entry.get("actor"), battle),
		"name": str(RBMBattleUiKit.describe_entry(entry, battle)["headline"]),
		"kind": attribute_kind(skill),
		"is_boss": is_boss,
		"message": false,
	}

## 帯の動きと色を決める属性。攻撃とカウンターの構えだけが属性を持つ（回復・強化などは持たない扱い）。
static func attribute_kind(skill: Dictionary) -> String:
	if not str(skill.get("effect", "")) in ["damage", "counter_stance"]:
		return ""
	var attribute := str(skill.get("attribute", "NEUTRAL"))
	return attribute if Palette.COLORS.has(attribute) else "NEUTRAL"

## 帯の上の小さな名前。味方はカードと同じ短い名前（「勇者」）、ボスは名前そのまま。
static func actor_name(actor: Variant, battle: RBMBattle) -> String:
	if str(actor) == "boss":
		return battle.boss.display_name
	var unit := RBMBattleUiKit.unit_by_id(battle, int(actor))
	return RBMPartyRosterKit.card_name(unit.character_id, unit.display_name) if unit != null else ""

static func color_for(kind: String) -> Color:
	return HudStyle.CYAN if kind.is_empty() else Palette.color_for(kind)

func show_entry(entry: Dictionary, battle: RBMBattle) -> void:
	var content := content_for(entry, battle)
	if content.is_empty():
		# 覚醒の演出などが始まった時は、前の帯を残さない
		leave()
		return
	_content = content
	_kind = str(content["kind"])
	_color = color_for(_kind)
	_dir = -1.0 if bool(content["is_boss"]) else 1.0
	_age = 0.0
	_leave_at = MESSAGE_HOLD if bool(content["message"]) else HOLD
	HudStyle.label(actor_label, ACTOR_SIZE, HudStyle.BOSS_NAME if bool(content["is_boss"]) else HudStyle.MUTED)
	actor_label.text = str(content["actor"])
	name_label.text = str(content["name"])
	_fit_name()
	actor_label.size = Vector2(BAND.size.x - 40, 24 if pixel else 20)
	name_label.size = Vector2(BAND.size.x - 40, 38)
	_make_bits()
	visible = true
	set_process(true)
	_place_labels()
	queue_redraw()

## 命中した。まだ帯が残っていれば抜け始める（読める長さは残す）。
func on_impact() -> void:
	if _age >= 0.0 and not bool(_content.get("message", false)):
		_leave_at = minf(_leave_at, maxf(_age, MIN_READ))

## 行動の演出が終わった・別の演出が始まった: 読める長さだけ残して抜ける。
func leave() -> void:
	if _age >= 0.0:
		_leave_at = minf(_leave_at, maxf(_age, MIN_READ))

## すぐ消す（やり直し・戦闘を出た時）。
func cancel() -> void:
	_age = -1.0
	_bits.clear()
	_content = {}
	visible = false
	set_process(false)

func is_showing() -> bool:
	return _age >= 0.0

## 検証用: 今の帯の中身と時刻（表示には使わない）。
func audit() -> Dictionary:
	var out := _content.duplicate()
	out.merge({"age": _age, "leave_at": _leave_at, "color": _color, "bits": _bits.size(), "name_size": name_label.get_theme_font_size("font_size")})
	return out

func _fit_name() -> void:
	if pixel:
		RBMBattleHudPixel.fit(name_label, BAND.size.x - 48.0, RBMBattleHudPixel.WHITE)
		return
	var font := name_label.get_theme_font("font")
	var width := BAND.size.x - 48.0
	var font_size := NAME_SIZE
	while font_size > NAME_SIZE_MIN and font.get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		font_size -= 1
	HudStyle.label(name_label, font_size, HudStyle.TEXT)

func _process(delta: float) -> void:
	# 2倍速の時も、帯は読める速さ（1倍）で動かす。命中すれば抜けるので、戦闘を待たせない。
	_advance(delta / maxf(1.0, Engine.time_scale))

func _advance(step: float) -> void:
	if _age < 0.0:
		return
	_age += step
	if _age >= _leave_at + LEAVE + 0.03 and _age >= _bits_end():
		cancel()
		return
	_place_labels()
	queue_redraw()

func _bits_end() -> float:
	# 粒は帯が抜けてからも少しだけ残ってよいが、帯より長くは残さない
	return _leave_at + LEAVE + 0.03

# ---------------------------------------------------------------------------
# 帯と文字の動き（見本と同じ曲線）

static func _out(t: float) -> float:
	return 1.0 if t >= 1.0 else (0.0 if t <= 0.0 else 1.0 - pow(2.0, -10.0 * t))

static func _in(t: float) -> float:
	return pow(clampf(t, 0.0, 1.0), 2.6)

## 帯の横のずれ（-は来た側）。
func _band_x() -> float:
	var x := -_dir * BAND.size.x * 2.1 * (1.0 - _out(_age / ENTER))
	if _age > _leave_at:
		x += _dir * BAND.size.x * 2.4 * _in((_age - _leave_at) / LEAVE)
	return x

func _place_labels() -> void:
	var w := BAND.size.x
	var actor_k := _out((_age - 0.04) / 0.3)
	var actor_x := -_dir * w * 2.6 * (1.0 - actor_k)
	# 名前は走り込んだ後も、止まらずに少しだけ流れ続ける
	var k := _out((_age - 0.02) / 0.82)
	var name_x := lerpf(-2.6, -0.015, k / 0.7) if k < 0.7 else lerpf(-0.015, 0.015, (k - 0.7) / 0.3)
	name_x *= _dir * w
	if _age > _leave_at:
		actor_x += _dir * w * 2.4 * _in((_age - _leave_at - 0.015) / LEAVE)
		name_x += _dir * w * 2.4 * _in((_age - _leave_at - 0.03) / LEAVE)
	var sink := _sink()
	var alone := actor_label.text.is_empty()
	actor_label.position = _snap(Vector2(BAND.position.x + 20 + actor_x, BAND.position.y + (2 if pixel else 4) + sink))
	name_label.position = _snap(Vector2(BAND.position.x + 20 + name_x, BAND.position.y + (13 if alone else 22) + sink))
	actor_label.modulate.a = clampf(actor_k * 1.4, 0.0, 1.0)
	name_label.modulate.a = clampf(k * 1.6, 0.0, 1.0)

## 無属性: 帯が着いた時にわずかに沈んで戻る（重さ）。
## ドット絵の窓の時は1ドット（2px）単位に置く（字のドットがそろう）。
func _snap(p: Vector2) -> Vector2:
	return p.snapped(Vector2(2, 2)) if pixel else p.round()

func _sink() -> float:
	if _kind != "NEUTRAL":
		return 0.0
	var t := (_age - 0.16) / 0.22
	return roundf(5.0 * sin(clampf(t, 0.0, 1.0) * PI)) if t > 0.0 and t < 1.0 else 0.0

# ---------------------------------------------------------------------------
# 属性の粒（位置・速さは始まりに一度だけ決める）

func _make_bits() -> void:
	_bits.clear()
	if bool(_content.get("message", false)):
		return
	var w := BAND.size.x
	var h := BAND.size.y
	match _kind:
		"FIRE":
			for i in 56:
				var x := _rng.randf() * w
				# 文字に重ならないよう、上の線のあたりから出す
				_bits.append({"x": x, "y": _rng.randf_range(-8.0, 12.0), "t0": _arrive(x) + _rng.randf_range(0.0, 0.3), "life": _rng.randf_range(0.4, 0.7),
					"vx": _rng.randf_range(10.0, 60.0), "vy": -_rng.randf_range(70.0, 140.0), "s": float([5, 6, 8, 4][i % 4]), "sway": _rng.randf() * TAU, "c": i % 3})
		"ICE":
			for i in 34:
				var x := _rng.randf() * w
				_bits.append({"x": x, "y": _rng.randf_range(h * 0.7, h + 10.0), "t0": _arrive(x) + _rng.randf_range(0.0, 0.3), "life": _rng.randf_range(0.6, 0.95),
					"vx": _rng.randf_range(-6.0, 12.0), "vy": _rng.randf_range(40.0, 76.0), "s": _rng.randf_range(4.0, 9.0), "sway": _rng.randf() * TAU, "c": i % 3})
			for i in 34:
				# 下の線に伸びるつらら（大小をまぜる）と、上の線の小さな霜の結晶
				var x := (i + _rng.randf_range(0.15, 0.85)) * w / 34.0
				var big := i % 3 == 0
				_bits.append({"spike": 1.0, "x": x, "t0": _arrive(x), "len": _rng.randf_range(20.0, 34.0) if big else _rng.randf_range(8.0, 18.0), "half": _rng.randf_range(5.0, 7.0) if big else _rng.randf_range(3.0, 4.5), "c": i % 3})
				if i % 2 == 0:
					_bits.append({"spike": -1.0, "x": x + 8.0, "t0": _arrive(x) + 0.04, "len": _rng.randf_range(5.0, 12.0), "half": _rng.randf_range(3.0, 5.0), "c": i % 4})
		"LIGHTNING":
			for i in 14:
				var x := _rng.randf() * w
				_bits.append({"x": x, "y": 0.0 if i % 2 else h, "t0": _arrive(x) + _rng.randf_range(0.02, 0.45), "life": _rng.randf_range(0.1, 0.2),
					"ang": _rng.randf_range(-1.0, 1.0), "len": _rng.randf_range(12.0, 26.0), "c": i % 3})
		"WIND":
			for i in 26:
				_bits.append({"y": _rng.randf_range(-16.0, h + 16.0), "t0": _rng.randf_range(0.0, 0.4), "life": _rng.randf_range(0.34, 0.5),
					"len": _rng.randf_range(90.0, 260.0), "bend": _rng.randf_range(-12.0, 12.0), "th": float([5, 3, 4, 3][i % 4]), "c": i % 3})
		"NEUTRAL":
			for i in 34:
				var x := _rng.randf_range(0.04, 0.96) * w
				_bits.append({"x": x, "y": h - 4.0, "t0": _arrive(x) * 0.5 + 0.06, "life": _rng.randf_range(0.5, 0.68),
					"vx": _rng.randf_range(-60.0, 120.0), "vy": -_rng.randf_range(50.0, 135.0), "s": float([6, 9, 7, 14][i % 4]), "c": i % 3,
					"turn": _rng.randf_range(-9.0, 9.0), "sway": _rng.randf() * TAU})

## 帯の左端から x の所へ、走り込む先端が着く時刻（来た側から順に出す）。
func _arrive(x: float) -> float:
	var along := x if _dir > 0.0 else BAND.size.x - x
	return 0.1 + along / BAND.size.x * 0.24

func _draw() -> void:
	if _age < 0.0:
		return
	var x := _band_x()
	var sink := _sink()
	var r := Rect2(BAND.position + Vector2(roundf(x), sink), BAND.size)
	_draw_band(r)
	# 粒は帯の場所に残し、帯が抜ける時に一緒に薄くする
	var fade := 1.0 - clampf((_age - _leave_at) / (LEAVE * 0.8), 0.0, 1.0)
	if fade <= 0.0:
		return
	match _kind:
		"FIRE": _draw_fire(fade, r)
		"ICE": _draw_ice(fade, r)
		"LIGHTNING": _draw_lightning(fade, r)
		"WIND": _draw_wind(fade)
		"NEUTRAL": _draw_stones(fade)
		_: _draw_glint(fade, r)
	_batch.flush(self)

func _draw_band(r: Rect2) -> void:
	# 両端は薄くして、戦場に溶かす
	var edge := 70.0
	# 地の色に属性の色を少しだけ混ぜる
	var base := Color(0.03, 0.06, 0.22, 0.9) if pixel else FILL
	var fill := Color(base.lerp(_color, 0.13), base.a)
	var clear := Color(fill, 0.0)
	draw_rect(Rect2(r.position.x + edge, r.position.y, r.size.x - edge * 2.0, r.size.y), fill)
	# 四角（中央）と多角形（両端）は重ならないので、多角形は最後にまとめて描いてよい
	for side in 2:
		var x0 := r.position.x if side == 0 else r.end.x
		var x1 := x0 + (edge if side == 0 else -edge)
		_batch.polygon_colors(PackedVector2Array([Vector2(x0, r.position.y), Vector2(x1, r.position.y), Vector2(x1, r.end.y), Vector2(x0, r.end.y)]),
			PackedColorArray([clear, fill, fill, clear]))
	for y in [r.position.y, r.end.y - 2.0]:
		var solid := Color(_color, 0.95)
		var none := Color(_color, 0.0)
		draw_rect(Rect2(r.position.x + edge, y, r.size.x - edge * 2.0, 2.0), solid)
		_batch.polygon_colors(PackedVector2Array([Vector2(r.position.x, y), Vector2(r.position.x + edge, y), Vector2(r.position.x + edge, y + 2.0), Vector2(r.position.x, y + 2.0)]), PackedColorArray([none, solid, solid, none]))
		_batch.polygon_colors(PackedVector2Array([Vector2(r.end.x, y), Vector2(r.end.x - edge, y), Vector2(r.end.x - edge, y + 2.0), Vector2(r.end.x, y + 2.0)]), PackedColorArray([none, solid, solid, none]))
	_batch.flush(self)

## 粒の今の割合（0〜1）。まだ出ていない・もう消えた時は -1。
func _life(bit: Dictionary) -> float:
	var t := (_age - float(bit["t0"])) / float(bit.get("life", 1.0))
	return t if t >= 0.0 and t < 1.0 else -1.0

func _draw_fire(fade: float, r: Rect2) -> void:
	# 帯の上の線が燃える: 先のとがった炎の舌を並べ、1つずつ別の速さで伸び縮みさせる。3px ごとの列で描く（ドット絵の炎）。
	# 根元は黄色、中は橙、先は属性の赤
	var column := 3.0
	var count := int(r.size.x / column)
	for i in count:
		var x := i * column
		var lit := clampf((_age - _arrive(x) + 0.04) / 0.12, 0.0, 1.0)
		if lit <= 0.0:
			continue
		var side := clampf(minf(x, r.size.x - x) / 60.0, 0.0, 1.0)
		var height := 3.0
		var near := int(x / FLAME_STEP)
		for k in range(near - 1, near + 2):
			var seed_k := float(posmod(k * 37, 11)) / 11.0
			var center := (k + 0.5) * FLAME_STEP + sin(_age * 11.0 + seed_k * 19.0) * 3.0
			var half := 8.0 + seed_k * 6.0
			var reach := (14.0 + 22.0 * seed_k) * (0.62 + 0.38 * sin(_age * (17.0 + 9.0 * seed_k) + seed_k * 40.0))
			height = maxf(height, reach * pow(maxf(0.0, 1.0 - absf(x - center) / half), 1.3))
		var tall := snappedf(height * lit * side, 3.0)
		if tall < 3.0:
			continue
		var left := r.position.x + x
		var base := r.position.y + 1.0
		draw_rect(Rect2(left, base - tall, column, tall), Color(_color, 0.9 * fade))
		draw_rect(Rect2(left, base - snappedf(tall * 0.62, 3.0), column, snappedf(tall * 0.62, 3.0)), Color(1.0, 0.55, 0.2, 0.95 * fade))
		draw_rect(Rect2(left, base - snappedf(tall * 0.3, 3.0), column, snappedf(tall * 0.3, 3.0)), Color(1.0, 0.88, 0.5, fade))
	for bit in _bits:
		var t := _life(bit)
		if t < 0.0:
			continue
		var s := _age - float(bit["t0"])
		var at := BAND.position + Vector2(float(bit["x"]) + _dir * float(bit["vx"]) * s + sin(s * 9.0 + float(bit["sway"])) * 4.0, float(bit["y"]) + float(bit["vy"]) * s)
		# 白い芯 → 黄 → 属性の赤。上がるほど小さくなる
		var c: Color = [Color("fff3c4"), Color("ffb347"), _color][int(bit["c"])]
		c = c.lerp(_color, t)
		c.a = fade * (minf(1.0, t / 0.12) if t < 0.12 else 1.0 - pow(t, 2.4))
		var size_now := maxf(2.0, roundf(float(bit["s"]) * (1.0 - t * 0.5)))
		draw_rect(Rect2(at.round(), Vector2(size_now, size_now)), c)

func _draw_ice(fade: float, r: Rect2) -> void:
	for bit in _bits:
		if bit.has("spike"):
			var g := clampf((_age - float(bit["t0"])) / 0.16, 0.0, 1.0)
			if g <= 0.0:
				continue
			var tip := float(bit["len"]) * _out(g)
			var half := float(bit["half"])
			var x := r.position.x + float(bit["x"])
			var edge_fade := clampf(minf(float(bit["x"]), BAND.size.x - float(bit["x"])) / 70.0, 0.0, 1.0)
			var c: Color = _color if int(bit["c"]) else Color("dff1ff")
			# 下向き（spike = 1）はつらら、上向き（-1）は霜の結晶。左半分を明るくして氷の面を出す
			var way := float(bit["spike"])
			var root := r.end.y - 1.0 if way > 0.0 else r.position.y + 1.0
			var alpha := 0.95 * fade * edge_fade
			if alpha <= 0.0 or tip < 1.0:
				continue
			_batch.polygon(PackedVector2Array([Vector2(x - half, root), Vector2(x + half, root), Vector2(x, root + tip * way)]), Color(c.lerp(_color, 0.35), alpha))
			_batch.polygon(PackedVector2Array([Vector2(x - half, root), Vector2(x, root), Vector2(x, root + tip * way)]), Color(0.93, 0.98, 1.0, alpha))
			continue
		var t := _life(bit)
		if t < 0.0:
			continue
		var s := _age - float(bit["t0"])
		var at := BAND.position + Vector2(float(bit["x"]) + _dir * float(bit["vx"]) * s + sin(s * 4.0 + float(bit["sway"])) * 5.0, float(bit["y"]) + float(bit["vy"]) * s)
		at = at.round()
		# ゆっくり回って光る菱形の結晶
		var twinkle := 0.65 + 0.35 * sin(s * 16.0 + float(bit["sway"]))
		var c: Color = Color("eef8ff") if int(bit["c"]) == 0 else _color.lerp(Color("bfe2ff"), 0.35)
		c.a = fade * twinkle * (minf(1.0, t / 0.15) if t < 0.15 else 1.0 - t * t)
		var tall := float(bit["s"])
		var wide := maxf(1.0, tall * absf(cos(s * 5.0 + float(bit["sway"]))) * 0.7)
		_batch.polygon(PackedVector2Array([at + Vector2(0, -tall), at + Vector2(wide, 0), at + Vector2(0, tall), at + Vector2(-wide, 0)]), c)

func _draw_lightning(fade: float, r: Rect2) -> void:
	# 稲妻の先端が帯の上下の線を走り、通った所に少しだけ残る。形は0.05秒ごとに変わる（明滅は弱く、回数も少なく）
	var head := clampf((_age - 0.08) / 0.26, 0.0, 1.0)
	var residue := 1.0 - clampf((_age - 0.36) / 0.4, 0.0, 1.0)
	if head > 0.0 and residue > 0.0:
		var frame := int(_age / 0.05)
		for line in 2:
			var y := r.position.y + 1.0 if line == 0 else r.end.y - 1.0
			var points := PackedVector2Array()
			var count := 25
			for i in count:
				var k := float(i) / (count - 1)
				if k > head:
					break
				var px := r.position.x + (k if _dir > 0.0 else 1.0 - k) * r.size.x
				var jag := (float(hash(Vector3i(i, frame, line)) % 1000) / 999.0 - 0.5) * 2.0
				points.append(Vector2(px, y + (0.0 if i == 0 else jag * 9.0)).round())
			if points.size() >= 2:
				var a := fade * residue
				_batch.polyline(points, Color(_color, 0.4 * a), 7.0)
				_batch.polyline(points, Color(_color, 0.95 * a), 3.0)
				_batch.polyline(points, Color("fffbe0", a), 1.0)
	for bit in _bits:
		var t := _life(bit)
		if t < 0.0:
			continue
		var out := -1.0 if float(bit["y"]) < 1.0 else 1.0
		var at := Vector2(r.position.x + float(bit["x"]), r.position.y + float(bit["y"]))
		var step := Vector2(float(bit["ang"]) * 0.6, out) * float(bit["len"]) / 3.0
		var zig := Vector2(4.0, 0.0)
		var spark := PackedVector2Array([at, at + step + zig, at + step * 2.0 - zig, at + step * 3.0])
		_batch.polyline(spark, Color(_color if int(bit["c"]) else Color("fffbe0"), fade * (1.0 - t)), 2.0)

func _draw_wind(fade: float) -> void:
	for bit in _bits:
		var t := _life(bit)
		if t < 0.0:
			continue
		# 帯の左の外から右の外まで、筋が帯を追い越して流れる（ボスの時は逆向き）
		var travel := lerpf(-0.25, 1.3, 1.0 - pow(1.0 - t, 1.6)) * BAND.size.x
		var length := float(bit["len"]) * sin(clampf(t, 0.02, 0.98) * PI)
		var a := fade * sin(t * PI) * (0.95 if int(bit["c"]) else 0.6)
		var c := _color.lerp(Color.WHITE, 0.55 if int(bit["c"]) == 0 else 0.15)
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		for i in 7:
			var k := float(i) / 6.0
			var along := travel - length * (1.0 - k)
			var px := along if _dir > 0.0 else BAND.size.x - along
			points.append(BAND.position + Vector2(px, float(bit["y"]) + sin(k * PI) * float(bit["bend"])))
			colors.append(Color(c, a * k))
		_batch.polyline_colors(points, colors, float(bit["th"]))

func _draw_stones(fade: float) -> void:
	for bit in _bits:
		var t := _life(bit)
		if t < 0.0:
			continue
		var s := _age - float(bit["t0"])
		var at := BAND.position + Vector2(float(bit["x"]) + _dir * float(bit["vx"]) * s, float(bit["y"]) + float(bit["vy"]) * s + 520.0 * s * s)
		var c: Color = [Color("e4e7ec"), _color, Color("80858f")][int(bit["c"])]
		c.a = fade * (1.0 - pow(t, 3.0))
		# 角ばった石（5角形）。回りながら落ち、下側は暗い面
		var half := float(bit["s"]) * 0.5
		var angle := float(bit["sway"]) + s * float(bit["turn"])
		var outer := PackedVector2Array()
		var shade := PackedVector2Array()
		for i in 5:
			var a := angle + i * TAU / 5.0
			var reach := half * (1.0 if i % 2 == 0 else 0.78)
			outer.append(at + Vector2(cos(a), sin(a) * 0.85) * reach)
			shade.append(at + Vector2(0, half * 0.28) + Vector2(cos(a), sin(a) * 0.6) * reach * 0.72)
		_batch.polygon(outer, c)
		_batch.polygon(shade, Color(c.darkened(0.42), c.a))

## 属性の無い行動: 光が上下の線の上を1回だけ走る。
func _draw_glint(fade: float, r: Rect2) -> void:
	var t := clampf((_age - 0.16) / 0.42, 0.0, 1.0)
	if t <= 0.0 or t >= 1.0 or bool(_content.get("message", false)):
		return
	var head := lerpf(-0.1, 1.1, t) * r.size.x
	var length := 110.0
	for line in 2:
		var y := r.position.y + 1.0 if line == 0 else r.end.y - 1.0
		for i in 2:
			var from := clampf(head - length * (0.5 - i * 0.5), 0.0, r.size.x)
			var to := clampf(head - length * (0.0 - i * 0.5), 0.0, r.size.x)
			if to <= from:
				continue
			var a0 := 0.0 if i == 0 else 1.0
			var x0 := r.position.x + (from if _dir > 0.0 else r.size.x - from)
			var x1 := r.position.x + (to if _dir > 0.0 else r.size.x - to)
			_batch.polyline_colors(PackedVector2Array([Vector2(x0, y), Vector2(x1, y)]), PackedColorArray([Color(1, 1, 1, a0 * fade * sin(t * PI)), Color(1, 1, 1, (1.0 - a0) * fade * sin(t * PI))]), 2.0)
