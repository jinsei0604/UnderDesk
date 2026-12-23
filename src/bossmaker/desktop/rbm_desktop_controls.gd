class_name RBMDesktopControls
extends RefCounted

## 2026-12-21「パソコンとカセットの世界」（試作 07〜09）: ボス作成の設定の紙で使う、押して選ぶ部品。
## どれも既存の入力（OptionButton・SpinBox）を「元」にして、その値を見せて・変えるだけの表の部品。
## 元の入力は隠して残す（保存・検証・テストはこれまでどおり元の値を読む）。元の値がプログラムから
## 変わった時も、見えている間は毎フレーム元を見て合わせる（数個の値を比べるだけ）。

## 元の OptionButton の項目を横並びの札で選ぶ（試作 07 の「攻撃｜ATK自己強化｜自己回復」）。
## 選んだ札は color の地に白い字。元で選べない項目（set_item_disabled）は札を隠す。
class OptionSegments:
	extends HBoxContainer
	var option: OptionButton
	var color := RBMDesktop.RED
	var font_px := RBMDesktop.SIZE
	var pad_h := 16.0
	## 札に出す短い字（元の項目の字 → 札の字）。元の字は札のヒントに残す。
	var short_labels := {}
	## 札を並べる順（元の項目の番号）。空なら元の順のまま。
	var order: Array = []
	var _buttons: Array[Button] = []
	var _group := ButtonGroup.new()
	var _items := ""
	var _last_selected := -2
	var _last_disabled := ""

	func _init(p_option: OptionButton, p_color: Color = RBMDesktop.RED, p_font_px: int = RBMDesktop.SIZE, p_pad_h: float = 16.0, p_short_labels: Dictionary = {}, p_order: Array = []) -> void:
		option = p_option
		color = p_color
		font_px = p_font_px
		pad_h = p_pad_h
		short_labels = p_short_labels
		order = p_order
		add_theme_constant_override("separation", 0)
		set_meta("desktop_styles", true)
		_sync()

	func set_color(c: Color) -> void:
		if c == color:
			return
		color = c
		_items = ""
		_last_selected = -2
		_sync()

	## 元の項目（数・文字）が変わったら札を作り直す（条件の比較方法のように、元が項目を入れ替える物もある）。
	func _rebuild() -> void:
		for b in _buttons:
			remove_child(b)
			b.queue_free()
		_buttons.clear()
		for i in range(option.item_count):
			var b := Button.new()
			b.name = "%sSegment_%d" % [option.name, i]
			var full := option.get_item_text(i)
			b.text = str(short_labels.get(full, full))
			if b.text != full:
				b.tooltip_text = full
			b.toggle_mode = true
			b.button_group = _group
			b.focus_mode = Control.FOCUS_ALL
			RBMDesktop.style_seg(b, color, font_px, pad_h)
			b.custom_minimum_size.y = 42
			b.set_meta("desktop_styles", true)
			b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			b.pressed.connect(_on_pressed.bind(i))
			add_child(b)
			_buttons.append(b)
		for i in order:
			if int(i) < _buttons.size():
				move_child(_buttons[int(i)], get_child_count() - 1)
		_last_selected = -2

	func _on_pressed(i: int) -> void:
		if option.selected == i:
			return
		option.select(i)
		option.item_selected.emit(i)
		_sync()

	func _process(_delta: float) -> void:
		if is_visible_in_tree():
			_sync()

	func _sync() -> void:
		var items := ""
		var disabled := ""
		for i in range(option.item_count):
			items += option.get_item_text(i) + "\n"
			disabled += "1" if option.is_item_disabled(i) else "0"
		if items != _items:
			_items = items
			_rebuild()
		if option.selected == _last_selected and disabled == _last_disabled:
			return
		_last_selected = option.selected
		_last_disabled = disabled
		for i in range(_buttons.size()):
			_buttons[i].visible = not option.is_item_disabled(i) or option.selected == i
			_buttons[i].set_pressed_no_signal(option.selected == i)
			RBMDesktop.seg_font(_buttons[i])

## 元の OptionButton（属性）を丸いシールで選ぶ（試作 07 の「炎 氷 雷 風 無」）。ids は項目の順の属性の ID。
class OptionSeals:
	extends HBoxContainer
	var option: OptionButton
	var _buttons: Array[Button] = []
	var _last := -2

	func _init(p_option: OptionButton, ids: Array) -> void:
		option = p_option
		add_theme_constant_override("separation", 8)
		set_meta("desktop_styles", true)
		var group := ButtonGroup.new()
		for i in range(option.item_count):
			var seal := RBMCreatorStep2Stats.ElementSealButton.new()
			seal.name = "%sSeal_%d" % [option.name, i]
			seal.element = str(RBMDefinitionLoader.ATTRIBUTE_LABELS.get(str(ids[i]) if i < ids.size() else "", "無"))
			seal.text = option.get_item_text(i)
			seal.button_group = group
			seal.tooltip_text = option.get_item_text(i)
			seal.set_meta("desktop_styles", true)
			seal.pressed.connect(_on_pressed.bind(i))
			add_child(seal)
			_buttons.append(seal)
		_sync()

	func _on_pressed(i: int) -> void:
		if option.selected != i:
			option.select(i)
			option.item_selected.emit(i)
		_sync()

	func _process(_delta: float) -> void:
		if is_visible_in_tree():
			_sync()

	func _sync() -> void:
		if option.selected == _last:
			return
		_last = option.selected
		for i in range(_buttons.size()):
			_buttons[i].set_pressed_no_signal(option.selected == i)
			_buttons[i].queue_redraw()

## 元の OptionButton を、説明つきの丸い印の行で選ぶ（試作 08 の「使い方」）。descriptions は項目ごとの右の説明。
class OptionRadioRows:
	extends VBoxContainer
	var option: OptionButton
	var color := RBMDesktop.RED
	var _rows: Array[Button] = []
	var _last := -2

	func _init(p_option: OptionButton, descriptions: Array, p_color: Color = RBMDesktop.RED) -> void:
		option = p_option
		color = p_color
		add_theme_constant_override("separation", 8)
		set_meta("desktop_styles", true)
		var group := ButtonGroup.new()
		for i in range(option.item_count):
			var row := RadioRow.new()
			row.name = "%sRow_%d" % [option.name, i]
			row.title = option.get_item_text(i)
			row.description = str(descriptions[i]) if i < descriptions.size() else ""
			row.color = color
			row.text = row.title
			row.button_group = group
			row.set_meta("desktop_styles", true)
			row.pressed.connect(_on_pressed.bind(i))
			add_child(row)
			_rows.append(row)
		_sync()

	func _on_pressed(i: int) -> void:
		if option.selected != i:
			option.select(i)
			option.item_selected.emit(i)
		_sync()

	func _process(_delta: float) -> void:
		if is_visible_in_tree():
			_sync()

	func _sync() -> void:
		if option.selected == _last:
			return
		_last = option.selected
		for i in range(_rows.size()):
			_rows[i].set_pressed_no_signal(option.selected == i)
			_rows[i].queue_redraw()

class RadioRow:
	extends Button
	var title := ""
	var description := ""
	var color := RBMDesktop.RED
	func _init() -> void:
		toggle_mode = true
		focus_mode = Control.FOCUS_ALL
		custom_minimum_size = Vector2(0, 50)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clip_text = true
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_meta("desktop_styles", true)
		var empty := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, empty)
		add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
			add_theme_color_override(key, Color(0, 0, 0, 0))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		resized.connect(_fit)

	## 名前と説明が横に並びきらない時（英語など）は、説明を名前の下へ回して行を高くする。
	func _stacked() -> bool:
		if description.is_empty() or size.x <= 1.0:
			return false
		var title_w := RBMDesktop.font_bold().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x
		var desc_w := RBMDesktop.font_small().get_string_size(description, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x
		return title_w > size.x * 0.5 - 52 or desc_w > size.x * 0.44 - 12

	func _fit() -> void:
		var want := 66.0 if _stacked() else 50.0
		if custom_minimum_size.y != want:
			custom_minimum_size.y = want
		queue_redraw()

	func _draw() -> void:
		var on := button_pressed
		var fill := color if on else (RBMDesktop.PAPER_HI if is_hovered() else RBMDesktop.FIELD)
		draw_rect(Rect2(Vector2.ZERO, size), RBMDesktop.PAPER_LINE if not on else color.darkened(0.3))
		draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), fill)
		var cy := size.y / 2.0
		draw_circle(Vector2(26, cy), 10, Color.WHITE if on else RBMDesktop.PAPER_LINE)
		draw_circle(Vector2(26, cy), 7, color if on else RBMDesktop.FIELD)
		if on:
			draw_circle(Vector2(26, cy), 4, Color.WHITE)
		var f := RBMDesktop.font_bold() if on else RBMDesktop.font_regular()
		var ink := Color.WHITE if on else RBMDesktop.INK
		var asc := f.get_ascent(RBMDesktop.SIZE)
		if _stacked():
			var fs2 := RBMDesktop.font_small()
			draw_string(f, Vector2(48, 8 + asc), title, HORIZONTAL_ALIGNMENT_LEFT, size.x - 60, RBMDesktop.SIZE, ink)
			draw_string(fs2, Vector2(48, 8 + f.get_height(RBMDesktop.SIZE) + 2 + fs2.get_ascent(RBMDesktop.SIZE_SMALL)), description, HORIZONTAL_ALIGNMENT_LEFT, size.x - 60, RBMDesktop.SIZE_SMALL, Color(1, 1, 1, 0.92) if on else RBMDesktop.GRAY)
			return
		draw_string(f, Vector2(48, cy - f.get_height(RBMDesktop.SIZE) / 2.0 + asc), title, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.5 - 52, RBMDesktop.SIZE, ink)
		if not description.is_empty():
			var fs := RBMDesktop.font_small()
			var asc2 := fs.get_ascent(RBMDesktop.SIZE_SMALL)
			draw_string(fs, Vector2(size.x * 0.56, cy - fs.get_height(RBMDesktop.SIZE_SMALL) / 2.0 + asc2), description, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.44 - 12, RBMDesktop.SIZE_SMALL, Color(1, 1, 1, 0.92) if on else RBMDesktop.GRAY)

## 元の SpinBox（ターン）を 1〜count のマスで選ぶ（試作 08 の「使うターン」）。count より大きい値は数字の欄で決める。
class TurnGrid:
	extends HBoxContainer
	var spin: SpinBox
	var color := RBMDesktop.RED
	var _cells: Array[Button] = []
	var _last := -1

	func _init(p_spin: SpinBox, count: int = 11, p_color: Color = RBMDesktop.RED) -> void:
		spin = p_spin
		color = p_color
		add_theme_constant_override("separation", 4)
		set_meta("desktop_styles", true)
		for n in range(1, count + 1):
			var cell := Button.new()
			cell.name = "%sCell_%d" % [spin.name, n]
			cell.text = str(n)
			cell.toggle_mode = true
			cell.custom_minimum_size = Vector2(54, 56)
			cell.focus_mode = Control.FOCUS_ALL
			cell.set_meta("seg_font", true)  # 数字はドットの字のまま（押すたびに太い字へ付け替えさせない）
			RBMDesktop.style_seg(cell, color, RBMDesktop.SIZE_MID, 4.0)
			cell.add_theme_font_override("font", RBMDesktop.dot_font())
			cell.add_theme_font_size_override("font_size", RBMDesktop.DOT_SIZE * 2)
			cell.set_meta("desktop_styles", true)
			cell.pressed.connect(_on_pressed.bind(n))
			add_child(cell)
			_cells.append(cell)
		_sync()

	func _on_pressed(n: int) -> void:
		spin.value = n
		_last = -1  # 選んでいるマスをもう一度押すと印が外れるので、必ず付け直す
		_sync()

	func _process(_delta: float) -> void:
		if is_visible_in_tree():
			_sync()

	func _sync() -> void:
		var v := int(spin.value)
		if v == _last:
			return
		_last = v
		for i in range(_cells.size()):
			_cells[i].set_pressed_no_signal(i + 1 == v)

## 設定の紙の後ろの暗い幕。画面全体を覆って紙の外のボタンを押せなくするが、紙の所は押した先へ通す。
## top_level の部品は、重なりの見た目（z_index）に関係なくほかの部品より先に矢印を受け取るため、
## 通さないと、手前に見えている紙のボタンが1つも押せない。
class SheetDim:
	extends ColorRect
	var _holes: Array = []

	func setup(holes: Array) -> SheetDim:
		_holes = holes
		return self

	func _has_point(point: Vector2) -> bool:
		if not Rect2(Vector2.ZERO, size).has_point(point):
			return false
		var at := get_global_transform() * point
		for hole in _holes:
			if is_instance_valid(hole) and (hole as Control).is_visible_in_tree() and (hole as Control).get_global_rect().has_point(at):
				return false
		return true

## 元の倍率の SpinBox（1.0＝100%）を、％の数字で見せて変える欄（試作 07 の「ATK倍率 70%」）。
## 数の欄の矢印を、数字の欄のとなりの白い箱にする（試作 05・07・09・11: 上と下に分かれた箱）。
static func arrow_box(spin: SpinBox, width: int = 30) -> void:
	for part in ["up", "down"]:
		for state in ["", "_hovered", "_pressed", "_disabled"]:
			spin.add_theme_stylebox_override(part + "_background" + state, _arrow_part(part == "up", state))
	spin.add_theme_constant_override("buttons_width", width)
	spin.add_theme_constant_override("set_min_buttons_width_from_icons", 0)
	spin.add_theme_constant_override("buttons_vertical_separation", 0)
	spin.add_theme_constant_override("field_and_buttons_separation", 6)

static var _arrow_parts := {}

static func _arrow_part(top: bool, state: String) -> StyleBoxFlat:
	var key := "%s|%s" % [top, state]
	if _arrow_parts.has(key):
		return _arrow_parts[key]
	var s := StyleBoxFlat.new()
	s.bg_color = Color("d8ccae") if state == "_pressed" else (Color("fff3cf") if state == "_hovered" else RBMDesktop.FIELD)
	s.border_color = RBMDesktop.INK
	s.set_border_width_all(2)
	if not top:
		s.border_width_top = 0
	s.anti_aliasing = false
	_arrow_parts[key] = s
	return s

## 数の欄の単位（％・倍）を、数字の右に小さく出す（試作 07 の「70%」）。値の字には混ぜない。
static func unit_text(spin: SpinBox) -> String:
	var label := spin.get_line_edit().get_node_or_null("UnitLabel") as Label
	return label.text if label != null else ""

static func unit(spin: SpinBox, text: String) -> void:
	spin.suffix = ""
	var edit := spin.get_line_edit()
	var label := edit.get_node_or_null("UnitLabel") as Label
	if label == null:
		label = Label.new()
		label.name = "UnitLabel"
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		edit.add_child(label)
	label.text = text
	RBMDesktop.style_label(label, RBMDesktop.GRAY, false, true)
	label.set_meta("desktop_styles", true)
	var w := ceilf(RBMDesktop.font_small().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x)
	label.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	label.offset_left = -w - 8.0
	label.offset_right = -8.0
	label.offset_top = 0.0
	label.offset_bottom = 0.0
	for state in ["normal", "focus", "read_only"]:
		var box := RBMDesktop.inset_box(RBMDesktop.FIELD if state != "read_only" else RBMDesktop.PAPER_CELL, 10.0, 2.0).duplicate() as StyleBoxTexture
		box.content_margin_right = w + 12.0
		edit.add_theme_stylebox_override(state, box)

## 「×」だけのボタン（試作 09・11 の行の右の端）。元の字はヒントに残す。
## 「既存から選ぶ」「新しく作る」の2枚の大きな札を左右に並べ、下の端に「やめる」を置く（SIMPLE と HARDCORE で同じ）。
static func choice_cards(view: BoxContainer, pick: Button, create: Button, cancel: Button) -> void:
	view.add_theme_constant_override("separation", 12)
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	view.add_child(gap)
	view.move_child(gap, pick.get_index())
	var row := HBoxContainer.new()
	row.name = "AddChoiceCards"
	row.add_theme_constant_override("separation", 20)
	view.add_child(row)
	view.move_child(row, pick.get_index())
	for pair in [[pick, "book"], [create, "pen"]]:
		var b := pair[0] as Button
		b.reparent(row, false)
		RBMDesktop.style_button(b, "sub")
		b.custom_minimum_size = Vector2(0, 148)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		# 絵は2倍で上に、文字は下に（ボタンの文字の位置は枠の上の余白で下げる）
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var box := b.get_theme_stylebox(state).duplicate() as StyleBox
			box.content_margin_top = 72
			box.content_margin_bottom = 14
			b.add_theme_stylebox_override(state, box)
		var icon_name: String = pair[1]
		b.draw.connect(func():
			var s := RBMDesktop.icon_size(icon_name)
			var at := Vector2(floorf((b.size.x / 2.0 - s.x * 2.0) / 2.0), 16.0)
			RBMDesktop.draw_icon(b, icon_name, at.x, at.y, RBMDesktop.INK if not b.disabled else RBMDesktop.GRAY, 2, Color("e2a52c"), Color("e8c79a")))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = 1.0
	sheet_cancel(view, cancel)
	mark(row)

## 紙の下の端の「やめる」。
static func sheet_cancel(view: BoxContainer, cancel: Button) -> void:
	var space := Control.new()
	space.name = "BottomSpacer"
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(space)
	view.move_child(space, cancel.get_index())
	cancel.text = view.tr("やめる")
	RBMDesktop.style_button(cancel, "sub")
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cancel.custom_minimum_size = Vector2(144, 48)
	mark(cancel)

static func cross_button(b: Button) -> void:
	if b.text != "":
		b.tooltip_text = b.text
	b.text = ""
	b.icon = RBMDesktop.icon_texture("x", RBMDesktop.GRAY)
	b.theme_type_variation = ""
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.45, 0.35, 0.2, 0.16 if state == "hover" else (0.28 if state in ["pressed", "hover_pressed"] else 0.0))
		box.set_corner_radius_all(2)
		b.add_theme_stylebox_override(state, box)
	b.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(32, 32)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mark(b)

static func percent_mirror(source: SpinBox, node_name: String) -> SpinBox:
	var mirror := SpinBox.new()
	mirror.name = node_name
	mirror.min_value = roundf(source.min_value * 100.0)
	mirror.max_value = roundf(source.max_value * 100.0)
	mirror.step = 1.0
	mirror.suffix = "%"
	mirror.value = roundf(source.value * 100.0)
	var syncing := [false]
	mirror.value_changed.connect(func(v: float) -> void:
		if syncing[0]:
			return
		syncing[0] = true
		source.value = v / 100.0
		syncing[0] = false)
	source.value_changed.connect(func(v: float) -> void:
		if syncing[0]:
			return
		syncing[0] = true
		mirror.set_value_no_signal(roundf(v * 100.0))
		mirror.get_line_edit().text = "%d%s" % [int(roundf(v * 100.0)), mirror.suffix]
		syncing[0] = false)
	return mirror

## node とその下をすべて「見た目は決めてある」とする（ボス作成の画面の置き換え RBMDesktopCreator.walk() が触らない）。
static func mark(node: Node) -> void:
	node.set_meta("desktop_styles", true)
	if node is CanvasItem:
		(node as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for child in node.get_children():
		mark(child)

## 設定の紙の「行の見出し」（試作 07 の左の太字。幅をそろえる）。
static func row_caption(label: Label, width: float = 150.0) -> void:
	label.custom_minimum_size.x = width
	RBMDesktop.style_label(label, RBMDesktop.INK, true)
	label.set_meta("desktop_styles", true)

## チップのすぐ下に置く説明の字（チップの足と影が字の上に重ならないように、上を空ける）。
static func under_chip(label: Label) -> void:
	var pad := StyleBoxEmpty.new()
	pad.content_margin_top = 8
	label.add_theme_stylebox_override("normal", pad)

## 紙の上の帯の見出し（試作 07 は緑、08 は赤、09 は紫）。帯は紙の端まで伸ばして描く。
static func band(label: Label, fill: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = fill.lightened(0.18)
	box.border_width_top = 2
	box.expand_margin_left = 24
	box.expand_margin_right = 26
	box.expand_margin_top = 14
	box.content_margin_top = 6
	box.content_margin_bottom = 12
	label.add_theme_stylebox_override("normal", box)
	label.add_theme_font_override("font", RBMDesktop.font_bold())
	label.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.theme_type_variation = ""
	label.set_meta("desktop_styles", true)

const BAND_GREEN := Color("4f8f4f")
const BAND_RED := Color("a8372c")
const BAND_PURPLE := Color("4a2a6a")
## 覚醒の札（押されている方）と小見出しの線（試作 09）
const SEG_PURPLE := Color("79569a")
## ターンの条件の札（試作 11）
const SEG_GREEN := Color("4d8a4a")
