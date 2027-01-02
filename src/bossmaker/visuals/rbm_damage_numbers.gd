extends Node2D
## 命中した相手の上に出るダメージ・回復の数字（全員・全部の技で共通の部品）。表示専用。
## ステージの impact（命中が確定した瞬間）で、その出来事の結果（ダメージ・回復・SP回復・カウンターの反撃）を読んで出すだけ。
## 戦闘の状態・乱数・次の行動・演出の時間には触れない。演出の終わりを待たせない（数字が出ている間も次の行動へ進める）。
##
## 動き（2026-10-22 の参考動画「跳ねるダメージ数字」の結論の値をこの画面の大きさに合わせたもの）:
## 数字を1桁ずつ、左の桁から STAGGER ずつ遅らせて跳ねさせる（波のように見える）。1桁の跳ね方は HOP の間に
## 「上がる時は減速 → 落ちる時は加速 → 着地 → 高さの 0.32 倍だけもう一度跳ねる → 着地」。最後の桁が跳ね終わってから
## HOLD だけ揃って見せ、FADE で消える。
## 桁は小さなドット絵の数字（1度だけ作って使い回す）を NEAREST で拡大して描く。毎フレーム作る物は無い。

const STAGGER := 0.055
const HOP := 0.62
const HOP_HEIGHT := 26.0
const HOLD := 0.9
const FADE := 0.26
## ドット絵の数字の1画素の大きさ（画面の座標で）。
const PIXEL := 3.0
const GLYPH_W := 6
const GLYPH_H := 8
## 桁の送り（ドット絵の画素で）。縁取り1画素ずつが隣と重なり、塗りは重ならない。
const ADVANCE := 7
## 同じ相手に続けて当たった時、前の数字を上へずらす量。
const STACK_STEP := 30.0
## 何回も当たる攻撃（2026-10-23 ユーザーの決定）: 当たるたびに、その回の分を小さな数字で出し、最後の一撃で合計を
## いつもの大きさで出す（小さな数字を全部足すと合計になる。分け方はステージの begin_multi_hit()）。小さな数字は
## 短く跳ねてすぐ消える（続けて当たると前の数字を少し上へ押し上げる）。
const SMALL_PIXEL := 2.0
const SMALL_STAGGER := 0.03
const SMALL_HOP := 0.42
const SMALL_HOP_HEIGHT := 12.0
const SMALL_HOLD := 0.2
const SMALL_FADE := 0.18
const SMALL_STACK_STEP := 18.0
## 最後の一撃で、その回の小さな数字を出してから合計を出すまでの間（合計が出た時に、それまでの数字を上へ押し上げる）。
const TOTAL_DELAY := 0.18
## 画面の上下の、HUD がかぶる帯（数字をこの内側へ収める）。
const SAFE_TOP := 64.0
const SAFE_BOTTOM := 176.0
const SAFE_SIDE := 12.0

const OUTLINE := Color("120c1c")
const SHADOW := Color(0.04, 0.02, 0.08, 0.55)
## 種類ごとの塗り（上の明るい色 → 下の色）。弱点は参考動画のクリティカルと同じ黄色。
const PALETTES := {
	"damage": [Color("ffffff"), Color("d6dbe8")],
	"weak": [Color("fff27a"), Color("f5a623")],
	"resist": [Color("c3cede"), Color("7f8ca3")],
	"heal": [Color("c8ffb0"), Color("49c96a")],
	"sp": [Color("bdf0ff"), Color("48a6f2")],
}
## 攻撃力の強化（2027-01-01 ユーザー）: 文字は出さず、上向きの山形の印を、体のまわりに何個か、強化の演出に合わせて下から順にのぼらせる。
## 倍率はログと、ボスの欄の下の札に残る。[横の位置（体の幅の割合）, 始まりの高さ（体の高さの割合、0 = 足もと）, 始まる秒, 1ドットの大きさ]
const RISERS := [[-0.56, 0.10, 0.00, 4.0], [0.50, 0.04, 0.07, 3.0], [-0.30, 0.34, 0.16, 3.0], [0.62, 0.36, 0.22, 4.0], [-0.66, 0.52, 0.32, 3.0], [0.30, 0.58, 0.38, 3.0],
	[-0.46, 0.18, 0.50, 3.0], [0.56, 0.16, 0.56, 4.0], [0.02, 0.66, 0.46, 3.0]]
const RISE_TIME := 0.78
## 演出（10）より手前、戦闘の窓より後ろ
const RISE_Z := 11
const RISE_HEIGHT := 78.0
const UP_COLORS := [Color("fff0a8"), Color("ffb13c"), Color("ef5a2a")]
const DOWN_COLORS := [Color("dbe8ff"), Color("86b0f4"), Color("4a6ccc")]
## 色だけに頼らないための小さな添え書き（戦闘の文字の欄と同じ言葉・翻訳）。HUD と同じ字体で描く。
const TAGS := {"weak": "弱点！", "resist": "耐性！"}
const TAG_SIZE := 18

const GLYPHS := {
	"0": [".####.", "##..##", "##..##", "##..##", "##..##", "##..##", "##..##", ".####."],
	"1": ["..##..", ".###..", "####..", "..##..", "..##..", "..##..", "..##..", "######"],
	"2": [".####.", "##..##", "....##", "...##.", "..##..", ".##...", "##....", "######"],
	"3": [".####.", "##..##", "....##", "..###.", "....##", "....##", "##..##", ".####."],
	"4": ["...##.", "..###.", ".####.", "##.##.", "##.##.", "######", "...##.", "...##."],
	"5": ["######", "##....", "##....", "#####.", "....##", "....##", "##..##", ".####."],
	"6": [".####.", "##..##", "##....", "#####.", "##..##", "##..##", "##..##", ".####."],
	"7": ["######", "##..##", "....##", "...##.", "..##..", "..##..", "..##..", "..##.."],
	"8": [".####.", "##..##", "##..##", ".####.", "##..##", "##..##", "##..##", ".####."],
	"9": [".####.", "##..##", "##..##", "##..##", ".#####", "....##", "##..##", ".####."],
	"+": ["......", "..##..", "..##..", "######", "######", "..##..", "..##..", "......"],
	"S": [".####.", "##..##", "##....", ".####.", "....##", "....##", "##..##", ".####."],
	"P": ["#####.", "##..##", "##..##", "##..##", "#####.", "##....", "##....", "##...."],
}

## 種類と文字 → 縁取り・影つきの小さな画像。全部の数字で共有する（最初に使った時に1度だけ作る）。
static var _glyph_cache: Dictionary = {}

var stage: Control
## 表示の速さ（ステージの set_motion_speed() と同じ値。勝利演出のとどめのスローで数字も遅くなる）。
var time_scale := 1.0
var _numbers: Array[Dictionary] = []
var _risers: Array[Dictionary] = []
## 強化の印だけを描く面。数字（120）と違い、戦闘の窓（HUD）の後ろに出して字を隠さない。
var _rise_layer: Node2D
var _font: Font

func _ready() -> void:
	z_index = 120
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rise_layer = Node2D.new()
	_rise_layer.name = "BoostMarks"
	_rise_layer.z_as_relative = false
	_rise_layer.z_index = RISE_Z
	_rise_layer.draw.connect(_draw_risers)
	add_child(_rise_layer)
	set_process(false)

## 添え書きの字体（ステージに効いているテーマの字体＝HUD の日本語・英語と同じ）。
func _tag_font() -> Font:
	if _font == null:
		_font = stage.get_theme_default_font() if is_instance_valid(stage) else ThemeDB.fallback_font
	return _font

## 1つの出来事（ログの entry）の結果を、命中した相手ごとに出す。skill はその行動の技（通常攻撃は空）。
## part: "all"（全部）/ "hits"（カウンターの前: ボスの攻撃が当たった仲間だけ。防いだ人・反撃は出さない）
##       / "reflected"（カウンターの反撃が当たった時: ボスへの反撃のダメージだけ）。
## rest: 何回も当たる攻撃の最後の一撃 {相手のキー: まだ出していない分}。その相手には、まず残りの分を小さな数字で出し、
##       TOTAL_DELAY 後に合計を出す。
func show_entry(entry: Dictionary, skill: Dictionary, battle: Variant, part := "all", rest: Dictionary = {}) -> void:
	if bool(entry.get("failed", false)):
		return
	var action := str(entry.get("action", ""))
	if not action in ["attack", "skill", "awakening"]:
		return
	var batch: Array[Dictionary] = []
	var boost := RBMBattleUiKit.boost_of(entry, skill)
	if not boost.is_empty() and _risers.is_empty() and is_instance_valid(stage) and stage._visuals.has(str(entry.get("actor", ""))):
		show_boost(str(entry["actor"]), float(boost["multiplier"]) >= 1.0)
	if action == "awakening":
		_add(batch, "boss", int(entry.get("heal_amount", 0)), "heal")
		_place(batch)
		return
	if entry.has("hits"):
		var hits: Dictionary = entry["hits"]
		for uid in hits:
			var hit: Dictionary = hits[uid] if hits[uid] is Dictionary else {"target": uid, "amount": hits[uid]}
			_add_hit(batch, hit, skill, battle, part)
	elif entry.has("healed"):
		var healed: Dictionary = entry["healed"]
		for uid in healed:
			_add(batch, str(uid), int(healed[uid]), "heal")
	elif entry.has("recovered"):
		var recovered: Dictionary = entry["recovered"]
		for uid in recovered:
			_add(batch, str(uid), int(recovered[uid]), "sp")
	elif entry.has("amount") or entry.has("reflected"):
		var target := str(entry.get("target", entry.get("actor", "boss")))
		var label := "ダメージ" if action == "attack" else str(RBMBattleUiKit.AMOUNT_UNIT_BY_EFFECT.get(str(skill.get("effect", "")), "ダメージ"))
		if label == "回復":
			_add(batch, target, int(entry.get("amount", 0)), "heal")
		elif label == "SP回復":
			_add(batch, target, int(entry.get("amount", 0)), "sp")
		else:
			_add_hit(batch, entry, skill, battle, part)
	if not rest.is_empty():
		var with_rest: Array[Dictionary] = []
		for n in batch:
			if rest.has(n["key"]) and n["kind"] in ["damage", "weak", "resist"]:
				if int(rest[n["key"]]) > 0:
					with_rest.append({"key": n["key"], "text": str(int(rest[n["key"]])), "kind": n["kind"], "small": true})
				n["delay"] = TOTAL_DELAY
			with_rest.append(n)
		batch = with_rest
	_place(batch)

## 何回も当たる攻撃の途中の1回（その回の分を小さな数字で出す）。kind は hit_kind() の値。
func show_part(key: String, amount: int, kind: String) -> void:
	var batch: Array[Dictionary] = []
	_add(batch, key, amount, kind)
	for n in batch:
		n["small"] = true
	_place(batch)

## 攻撃が当たった相手の数字の色（弱点・耐性・通常）。
func hit_kind(key: String, skill: Dictionary, battle: Variant) -> String:
	var unit = _unit(battle, key)
	if unit != null and not skill.is_empty():
		match RBMBattleUiKit.attribute_hit_kind(skill, unit):
			"weak": return "weak"
			"resist": return "resist"
	return "damage"

## 1人への攻撃。カウンターで防いだ時は、防いだ側には出さず、ボスへの反撃のダメージだけを出す。
func _add_hit(batch: Array[Dictionary], hit: Dictionary, skill: Dictionary, battle: Variant, part := "all") -> void:
	if bool(hit.get("blocked", false)):
		if hit.has("reflected") and part != "hits":
			_add(batch, "boss", int(hit["reflected"]), "damage")
		return
	if part == "reflected":
		return
	var target := str(hit.get("target", "boss"))
	_add(batch, target, int(hit.get("amount", 0)), hit_kind(target, skill, battle))

func _add(batch: Array[Dictionary], key: String, amount: int, kind: String) -> void:
	if amount <= 0 and kind in ["heal", "sp"]:
		return
	if not is_instance_valid(stage) or not stage._visuals.has(key):
		return
	var text := str(maxi(amount, 0))
	if kind == "heal":
		text = "+" + text
	elif kind == "sp":
		text = "SP+" + text
	batch.append({"key": key, "text": text, "kind": kind})

func _unit(battle: Variant, key: String) -> Variant:
	if not battle is RBMBattle:
		return null
	if key == "boss":
		return battle.boss
	return RBMBattleUiKit.unit_by_id(battle, int(key))

## 相手の上（ボスは胸、味方は頭の上）に置き、画面の内側へ収める。同じ瞬間の数字どうしが重なる時は上へずらす
## （同じ相手の数字どうしは、下の「前の数字を上げる」で並ぶので比べない）。
## 同じ相手にまだ前の数字が出ていれば、前の数字を1段上げる（新しい数字はいつも同じ高さに出る）。遅れて出る数字
## （何回も当たる攻撃の合計）は、見え始めた時に上げる。
func _place(batch: Array[Dictionary]) -> void:
	if batch.is_empty():
		return
	var placed: Array[Dictionary] = []
	for n in batch:
		var key: String = n["key"]
		var small := bool(n.get("small", false))
		n["px"] = SMALL_PIXEL if small else PIXEL
		n["stagger"] = SMALL_STAGGER if small else STAGGER
		n["hop"] = SMALL_HOP if small else HOP
		n["hop_h"] = SMALL_HOP_HEIGHT if small else HOP_HEIGHT
		n["fade"] = SMALL_FADE if small else FADE
		n["step"] = SMALL_STACK_STEP if small else STACK_STEP
		var px: float = n["px"]
		var delay := float(n.get("delay", 0.0))
		n["pending"] = delay > 0.0
		if delay <= 0.0:
			_lift_others(key, float(n["step"]), n)
		var digits_width: float = _text_width(n["text"], px)
		# 添え書き（弱点！など）は数字の左に置く（跳ねる数字とぶつからない）。全体の真ん中を相手に合わせる。小さな数字には付けない。
		n["tag_w"] = ceilf(_tag_font().get_string_size(tr(TAGS[n["kind"]]), HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE).x) + 6.0 if TAGS.has(n["kind"]) and not small else 0.0
		var width: float = digits_width + n["tag_w"]
		var anchor := _anchor(key)
		var top_room: float = float(n["hop_h"]) + GLYPH_H * px
		var x := clampf(anchor.x - width * 0.5, SAFE_SIDE, maxf(SAFE_SIDE, stage.size.x - SAFE_SIDE - width))
		var y := clampf(anchor.y, SAFE_TOP + top_room, maxf(SAFE_TOP + top_room, stage.size.y - SAFE_BOTTOM))
		var rect := Rect2(x, y - GLYPH_H * px, width, GLYPH_H * px)
		for _try in range(4):
			var hit := false
			for other in placed:
				if other["key"] != key and (other["rect"] as Rect2).grow(2.0).intersects(rect):
					hit = true
					break
			if not hit or rect.position.y - STACK_STEP < SAFE_TOP + HOP_HEIGHT:
				break
			rect.position.y -= STACK_STEP
		placed.append({"key": key, "rect": rect})
		n["origin"] = Vector2(rect.position.x + n["tag_w"], rect.end.y).round()
		n["age"] = -delay
		n["stack"] = 0.0
		n["lift"] = 0.0
		n["life"] = (n["text"].length() - 1) * float(n["stagger"]) + float(n["hop"]) + (SMALL_HOLD if small else HOLD) + float(n["fade"])
		_numbers.append(n)
	set_process(true)
	queue_redraw()

## 同じ相手に出ている他の数字を、新しい数字の分だけ上げる。
func _lift_others(key: String, step: float, except: Dictionary) -> void:
	for old in _numbers:
		if old["key"] == key and not is_same(old, except):
			old["stack"] = float(old["stack"]) + step

func _anchor(key: String) -> Vector2:
	var visual: Control = stage._visuals[key]
	if key != "boss" and visual.has_method("visible_rect"):
		var bounds: Rect2 = visual.call("visible_rect")
		if bounds.size != Vector2.ZERO:
			return Vector2(visual.position.x + bounds.get_center().x, visual.position.y + bounds.position.y - 4.0)
	return stage._chest(key) - Vector2(0, 8)

func _text_width(text: String, px := PIXEL) -> float:
	return ((text.length() - 1) * ADVANCE + GLYPH_W) * px

func _process(delta: float) -> void:
	var step := delta * time_scale
	for i in range(_numbers.size() - 1, -1, -1):
		var n: Dictionary = _numbers[i]
		n["age"] = float(n["age"]) + step
		if bool(n["pending"]) and float(n["age"]) >= 0.0:
			n["pending"] = false
			_lift_others(n["key"], float(n["step"]), n)
		n["lift"] = lerpf(float(n["lift"]), float(n["stack"]), minf(1.0, delta * 32.0))
		if float(n["age"]) >= float(n["life"]):
			_numbers.remove_at(i)
	for i in range(_risers.size() - 1, -1, -1):
		_risers[i]["age"] = float(_risers[i]["age"]) + step
		if float(_risers[i]["age"]) >= RISE_TIME:
			_risers.remove_at(i)
	if _numbers.is_empty() and _risers.is_empty():
		set_process(false)
	queue_redraw()

## 1桁の跳ね（0〜1 の進み → 上方向の量）。上がる時は減速、落ちる時は加速、着地後にもう一度小さく跳ねる。
static func hop_offset(p: float) -> float:
	if p <= 0.0 or p >= 0.74:
		return 0.0
	if p < 0.24:
		var a := p / 0.24
		return HOP_HEIGHT * (1.0 - (1.0 - a) * (1.0 - a))
	if p < 0.46:
		var b := (p - 0.24) / 0.22
		return HOP_HEIGHT * (1.0 - b * b)
	if p < 0.60:
		var c := (p - 0.46) / 0.14
		return HOP_HEIGHT * 0.32 * (1.0 - (1.0 - c) * (1.0 - c))
	var d := (p - 0.60) / 0.14
	return HOP_HEIGHT * 0.32 * (1.0 - d * d)

func _draw() -> void:
	_rise_layer.queue_redraw()
	for n in _numbers:
		var age: float = n["age"]
		if age < 0.0:
			continue
		var text: String = n["text"]
		var px: float = n["px"]
		var alpha := clampf((float(n["life"]) - age) / float(n["fade"]), 0.0, 1.0)
		var origin: Vector2 = n["origin"] - Vector2(0, roundf(float(n["lift"])))
		var glyph_size := Vector2(GLYPH_W + 2, GLYPH_H + 3) * px
		var hop_scale: float = float(n["hop_h"]) / HOP_HEIGHT
		for i in range(text.length()):
			var local := age - i * float(n["stagger"])
			if local < 0.0:
				break
			var appear := clampf(local / 0.04, 0.0, 1.0)
			var y := origin.y - GLYPH_H * px - px - roundf(hop_offset(local / float(n["hop"])) * hop_scale)
			var pos := Vector2(origin.x + (i * ADVANCE - 1) * px, y)
			draw_texture_rect(_glyph(text[i], n["kind"]), Rect2(pos, glyph_size), false, Color(1, 1, 1, alpha * appear))
		if TAGS.has(n["kind"]) and float(n["tag_w"]) > 0.0:
			var tag: String = tr(TAGS[n["kind"]])
			var color: Color = PALETTES[n["kind"]][0]
			color.a = alpha * clampf(age / 0.08, 0.0, 1.0)
			var outline := OUTLINE
			outline.a = color.a
			var at := Vector2(origin.x - float(n["tag_w"]), origin.y - 3.0)
			draw_string_outline(_tag_font(), at, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE, 6, outline)
			draw_string(_tag_font(), at, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE, color)

## 強化の印を出す。up=false は弱くなる時（上から下へ・青）。
func show_boost(key: String, up: bool) -> void:
	var body := _body(key)
	for r: Array in RISERS:
		var at := Vector2(body.get_center().x + float(r[0]) * body.size.x, body.end.y - float(r[1]) * body.size.y)
		if not up:
			at.y -= RISE_HEIGHT
		_risers.append({"at": at, "age": -float(r[2]), "px": float(r[3]), "up": up})
	set_process(true)
	queue_redraw()

## その人の体の見えている所（画面の座標）。
func _body(key: String) -> Rect2:
	var visual: Control = stage._visuals[key]
	if visual.has_method("visible_rect"):
		var r: Rect2 = visual.call("visible_rect")
		if r.size.x > 4.0:
			return Rect2(visual.position + r.position, r.size)
	var chest: Vector2 = stage._chest(key)
	return Rect2(chest - Vector2(80, 80), Vector2(160, 170))

func _draw_risers() -> void:
	for r in _risers:
		var age: float = r["age"]
		if age < 0.0:
			continue
		var k := age / RISE_TIME
		var px: float = r["px"]
		var moved := RISE_HEIGHT * (1.0 - (1.0 - k) * (1.0 - k))
		var at: Vector2 = r["at"]
		var pos := Vector2(at.x, at.y - moved if r["up"] else at.y + moved)
		pos = (pos / px).round() * px
		var alpha := clampf(k / 0.1, 0.0, 1.0) * (1.0 - smoothstep(0.72, 1.0, k))
		var colors: Array = UP_COLORS if r["up"] else DOWN_COLORS
		for i in 2:
			_chevron(pos + Vector2(0, (1 - i) * 5.0 * px), px, bool(r["up"]), colors, alpha)

## 山形の印（幅 11 ドット・太さ 3 ドット、上が明るい3色、まわりに暗い縁）。
func _chevron(at: Vector2, px: float, up: bool, colors: Array, alpha: float) -> void:
	for x in range(-6, 7):
		var y := absi(x) if up else -absi(x)
		var p := at + Vector2(x, y) * px
		if absi(x) == 6:
			_rise_layer.draw_rect(Rect2(p + Vector2(0, -px if up else px), Vector2(px, px * 3.0)), Color(OUTLINE, alpha))
			continue
		_rise_layer.draw_rect(Rect2(p - Vector2(0, px), Vector2(px, px * 5.0)), Color(OUTLINE, alpha))
		for l in 3:
			_rise_layer.draw_rect(Rect2(p + Vector2(0, l * px), Vector2(px, px)), Color(colors[l if up else 2 - l], alpha))

## 今出ている数字を消す（戦闘を出た・別の戦闘になった・画面が隠れた時）。
func clear() -> void:
	_numbers.clear()
	_risers.clear()
	time_scale = 1.0
	set_process(false)
	queue_redraw()

func active_count() -> int:
	return _numbers.size()

## 検証用: 今出ている数字の位置と文字（表示には使わない）。
func audit() -> Array:
	var out: Array = []
	for n in _numbers:
		out.append({"key": n["key"], "text": n["text"], "kind": n["kind"], "origin": n["origin"], "age": n["age"], "lift": n["lift"], "stack": n["stack"],
			"small": bool(n.get("small", false)), "pending": bool(n["pending"])})
	return out

static func _glyph(ch: String, kind: String) -> ImageTexture:
	var cache_key := kind + ":" + ch
	if _glyph_cache.has(cache_key):
		return _glyph_cache[cache_key]
	var rows: Array = GLYPHS.get(ch, GLYPHS["0"])
	var palette: Array = PALETTES.get(kind, PALETTES["damage"])
	var w := GLYPH_W + 2
	var h := GLYPH_H + 3
	var image := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var fill := func(x: int, y: int) -> bool:
		return y >= 0 and y < GLYPH_H and x >= 0 and x < GLYPH_W and str(rows[y])[x] == "#"
	for y in range(h):
		for x in range(w):
			var gx := x - 1
			var gy := y - 1
			if fill.call(gx, gy):
				var t := clampf(float(gy) / float(GLYPH_H - 1), 0.0, 1.0)
				image.set_pixel(x, y, (palette[0] as Color).lerp(palette[1], snappedf(t, 0.34)))
				continue
			var near := false
			for oy in [-1, 0, 1]:
				for ox in [-1, 0, 1]:
					if fill.call(gx + ox, gy + oy):
						near = true
			if near:
				image.set_pixel(x, y, OUTLINE)
			elif fill.call(gx, gy - 2) or fill.call(gx - 1, gy - 2) or fill.call(gx + 1, gy - 2):
				image.set_pixel(x, y, SHADOW)
	var texture := ImageTexture.create_from_image(image)
	_glyph_cache[cache_key] = texture
	return texture
