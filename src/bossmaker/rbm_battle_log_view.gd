extends Control
## 戦闘ログの窓の中身（2026-12-14 ユーザーが採用した 04 の C「名前と行動の列をそろえる」）。表示専用。
## ターンごとに水色の帯を置き、左の列に行動した人、右の列に行動、その下に結果を1段下げて並べる。弱点・耐性は札で見せる。
## 行の中身は RBMBattleUiKit.log_window_rows()（今までの文字だけのログと同じ文）。
##
## 長い戦闘では行が何百にもなるので、行ごとに部品を作らず、スクロールの見えている行だけを1つの部品で描く（窓を開いた時に
## 止まらないように）。折り返しが要りそうな長い行だけ、幅を測って高さを決める。

const HudStyle = preload("res://src/bossmaker/rbm_battle_hud_style.gd")

const FONT_SIZE := 15
const ROW := 24.0
const TURN_ROW := 26.0
const TURN_GAP := 8.0
const ACTOR_WIDTH := 170.0
## 名前の列は、出てくる名前に合わせてここまで広がる（2026-12-26: 「無属性・ハンマー使い」や「Neutral Hammer Titan」が「…」で切れていた）
const ACTOR_WIDTH_MAX := 300.0
## 一番長い名前の後ろに足す余白
const ACTOR_ROOM := 10.0
const COLUMN_GAP := 10.0
## 結果の行の印は、名前の列の右端よりこれだけ左から
const RESULT_BACK := 14.0
const RESULT_MARK := 24.0
const TAG_COLORS := {"weak": Color("ffd27a"), "resist": Color("b9c6da"), "boost": Color("ff9a4a"), "heal": Color("86e07a")}

var _rows: Array[Dictionary] = []
## 行が無い時に出す文
var _empty_text := ""
var _tops: PackedFloat32Array = PackedFloat32Array()
var _heights: PackedFloat32Array = PackedFloat32Array()
var _laid_width := -1.0
## 一番新しい行を見せ続けるか（窓を開いた時に入り、上へスクロールすると切れる）
var _follow_end := false
var _short_names: Dictionary = {}
var _name_widths: Dictionary = {}
## 名前の列の幅（_fit_actor_column() が決める）
var _actor_width := ACTOR_WIDTH
## ドット絵の窓の戦闘画面（挑戦・クリアチェック。rbm_battle_hud_pixel.gd）の字と色にする。
var pixel := false:
	set(value):
		if pixel != value:
			pixel = value
			_short_names.clear()
			_name_widths.clear()
			_laid_width = -1.0
			_layout()

func _font() -> Font:
	return RBMBattleHudPixel.small() if pixel else get_theme_default_font()

func _fs() -> int:
	return RBMBattleHudPixel.SMALL_SIZE if pixel else FONT_SIZE

func _row() -> float:
	return 28.0 if pixel else ROW

func _turn_row() -> float:
	return 30.0 if pixel else TURN_ROW

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true
	set_meta("world_skip", true)

func _ready() -> void:
	resized.connect(_layout)
	var bar := _bar()
	if bar != null:
		bar.value_changed.connect(_on_scrolled)
		bar.changed.connect(_on_range_changed)

func _bar() -> VScrollBar:
	var scroll := get_parent() as ScrollContainer
	return scroll.get_v_scroll_bar() if scroll != null else null

func set_rows(rows: Array[Dictionary], empty_text: String, to_end := false) -> void:
	_rows = rows
	_empty_text = empty_text if rows.is_empty() else ""
	if to_end:
		_follow_end = true
	_laid_width = -1.0
	_layout()
	if to_end:
		_go_to_end.call_deferred()

func rows() -> Array[Dictionary]:
	return _rows

## 検証用: 行の上端・高さ（表示には使わない）。
func audit() -> Dictionary:
	return {"rows": _rows.size(), "tops": _tops, "heights": _heights, "total": custom_minimum_size.y, "follow_end": _follow_end}

func _layout() -> void:
	if is_equal_approx(size.x, _laid_width) or size.x <= 0.0:
		queue_redraw()
		return
	_laid_width = size.x
	var font := _font()
	_fit_actor_column(font)
	_tops.resize(_rows.size())
	_heights.resize(_rows.size())
	var y := 0.0
	for i in _rows.size():
		var row := _rows[i]
		var h := _row()
		if row["type"] == "turn":
			if i > 0:
				y += TURN_GAP
			h = _turn_row()
		else:
			var text := str(row["text"])
			var width := _text_width(row)
			# 全部が全角でも収まる長さなら測らない
			if text.length() * _fs() > width:
				h = maxf(_row(), font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, _fs()).y + 4.0)
		_tops[i] = y
		_heights[i] = h
		y += h
	custom_minimum_size.y = maxf(y + 4.0, _row())
	queue_redraw()

## 名前の列を、出てくる名前の中で一番長い物に合わせて広げる（同じ名前は1回だけ測る）。長すぎる名前は ACTOR_WIDTH_MAX で止めて「…」で切る。
func _fit_actor_column(font: Font) -> void:
	var widest := 0.0
	for row in _rows:
		if row["type"] != "action":
			continue
		var actor := str(row["actor"])
		if not _name_widths.has(actor):
			_name_widths[actor] = font.get_string_size(actor, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs()).x
		widest = maxf(widest, _name_widths[actor])
	var limit := maxf(ACTOR_WIDTH, minf(ACTOR_WIDTH_MAX, size.x * 0.4))
	var width := clampf(ceilf((widest + ACTOR_ROOM) * 0.5) * 2.0, ACTOR_WIDTH, limit)
	if not is_equal_approx(width, _actor_width):
		_actor_width = width
		_short_names.clear()

func _result_indent() -> float:
	return _actor_width - RESULT_BACK

func _text_width(row: Dictionary) -> float:
	var left := _actor_width + COLUMN_GAP if row["type"] == "action" else _result_indent() + RESULT_MARK
	return maxf(80.0, size.x - left - 8.0)

func _go_to_end() -> void:
	var bar := _bar()
	if bar != null and _follow_end:
		(get_parent() as ScrollContainer).scroll_vertical = int(bar.max_value)

func _on_range_changed() -> void:
	if _follow_end:
		_go_to_end()
	queue_redraw()

func _on_scrolled(value: float) -> void:
	var bar := _bar()
	_follow_end = _follow_end and (bar.max_value - bar.page <= 0.0 or value >= bar.max_value - bar.page - 2.0)
	queue_redraw()

func _draw() -> void:
	var font := _font()
	var baseline := roundf((_row() - font.get_height(_fs())) * 0.5 + font.get_ascent(_fs()))
	if _rows.is_empty():
		_line(font, Vector2(0, baseline), _empty_text, RBMBattleHudPixel.LIGHT if pixel else HudStyle.MUTED)
		return
	if _tops.size() != _rows.size():
		return
	var scroll := get_parent() as ScrollContainer
	var from := float(scroll.scroll_vertical) - _row() if scroll != null else 0.0
	var to := from + (scroll.size.y if scroll != null else size.y) + _row() * 2.0
	for i in range(maxi(0, _tops.bsearch(from) - 1), _rows.size()):
		if _tops[i] > to:
			break
		if _tops[i] + _heights[i] < from:
			continue
		var row := _rows[i]
		var y := _tops[i]
		match str(row["type"]):
			"turn" when pixel:
				draw_rect(Rect2(0, y, size.x, _turn_row()), Color(RBMBattleHudPixel.DARK, 0.45))
				RBMBattleHudPixel.draw_dots(self, Vector2(0, y + _turn_row() - 2.0), size.x, Color(RBMBattleHudPixel.LIGHT, 0.6))
				var digits := RBMBattleHudPixel.digits()
				RBMBattleHudPixel.draw_text(self, digits, Vector2(12, y + 8 + 14), "TURN %d" % int(row["turn"]), RBMBattleHudPixel.DIGIT_SIZE, RBMBattleHudPixel.YELLOW)
			"turn":
				draw_rect(Rect2(0, y, size.x, _turn_row()), Color(HudStyle.CYAN, 0.08))
				draw_rect(Rect2(0, y, 3, _turn_row()), Color(HudStyle.CYAN, 0.6))
				var number := HudStyle.number_font()
				draw_string(number, Vector2(12, y + roundf((_turn_row() - number.get_height(13)) * 0.5 + number.get_ascent(13))), "TURN %d" % int(row["turn"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, HudStyle.CYAN)
			"action":
				var who: Color = HudStyle.BOSS_NAME if bool(row["is_boss"]) else HudStyle.CYAN.lerp(HudStyle.TEXT, 0.45)
				if pixel:
					who = RBMBattleHudPixel.BOSS_TEXT if bool(row["is_boss"]) else RBMBattleHudPixel.SP_CAPTION
				var actor := str(row["actor"])
				# 話し手の無い文（「まだ〇〇は倒れない…！！」など）は、左の端から
				var x := 0.0 if actor.is_empty() else _actor_width + COLUMN_GAP
				if not actor.is_empty():
					_line(font, Vector2(0, y + baseline), _short(font, actor), who)
				_draw_text(font, Vector2(x, y + baseline), str(row["text"]), _text_width(row), _heights[i])
			"result":
				var indent := _result_indent()
				var at := Vector2(indent, y + baseline)
				var c := Vector2(indent + 6.0, y + _row() * 0.5)
				if pixel:
					RBMBattleHudPixel.draw_cursor(self, (c + Vector2(-2, 0)).snapped(Vector2(2, 2)), RBMBattleHudPixel.LIGHT)
				else:
					draw_colored_polygon(PackedVector2Array([c + Vector2(-3, -4), c + Vector2(3, 0), c + Vector2(-3, 4)]), HudStyle.CYAN_DIM.lightened(0.3))
				var tag := str(row["tag"])
				if tag.is_empty():
					_draw_text(font, at + Vector2(RESULT_MARK, 0), str(row["text"]), _text_width(row), _heights[i])
				else:
					var color: Color = TAG_COLORS[tag]
					var word := str(row["text"]).trim_suffix("！").trim_suffix("!")
					if pixel:
						var pw := ceilf(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs()).x)
						var pill := Rect2(indent + RESULT_MARK, y + 2, pw + 16, _row() - 4)
						draw_rect(pill, Color(color, 0.16))
						draw_rect(pill, color, false, 2.0)
						_line(font, Vector2(pill.position.x + 8, y + baseline), word, color)
					else:
						var w := ceilf(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
						draw_style_box(HudStyle.pill(Color(color, 0.12), Color(color, 0.6)), Rect2(indent + RESULT_MARK, y + 2, w + 18, _row() - 5))
						draw_string(font, Vector2(indent + RESULT_MARK + 9, y + 1 + roundf((_row() - 5 - font.get_height(12)) * 0.5 + font.get_ascent(12))), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)

func _draw_text(font: Font, at: Vector2, text: String, width: float, height: float) -> void:
	var color := RBMBattleHudPixel.WHITE if pixel else HudStyle.TEXT
	if height > _row():
		if pixel:
			draw_multiline_string(font, at + Vector2(2, 2), text, HORIZONTAL_ALIGNMENT_LEFT, width, _fs(), -1, RBMBattleHudPixel.DARK)
		draw_multiline_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, width, _fs(), -1, color)
	else:
		_line(font, at, text, color)

## 1行（ドット絵の窓の時は1ドットの影つき）。
func _line(font: Font, at: Vector2, text: String, color: Color) -> void:
	if pixel:
		draw_string(font, at + Vector2(2, 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(), RBMBattleHudPixel.DARK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(), color)

## 名前の列に入りきらない長い名前は「…」で切る（1つの名前につき1回だけ測る）。
func _short(font: Font, actor: String) -> String:
	if actor.length() * _fs() <= _actor_width:
		return actor
	if not _short_names.has(actor):
		var text := actor
		while text.length() > 1 and font.get_string_size(text + ("…" if text != actor else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, _fs()).x > _actor_width:
			text = text.substr(0, text.length() - 1)
		_short_names[actor] = text if text == actor else text + "…"
	return _short_names[actor]
