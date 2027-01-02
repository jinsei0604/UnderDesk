class_name RBMDesktopBoard
extends RefCounted
## ボス作成の「行動」の画面の緑の基板（2026-12-21 パソコンとカセットの世界、試作の 06・10 の board・chip・bt・eb）。
## 行動は基板に差したチップ（黒い札の上下に足の点）、指定行動は赤いチップ、覚醒は暗い緑の枠。
## 表示だけの部品。戦闘・保存には触れない。

const GREEN := Color("2f7a4a")
const GREEN_HI := Color("4b9c66")
const GREEN_RULE := Color("57ad70")
const GREEN_DEEP := Color("1e5a36")
const GREEN_LINE := Color("8fd0a0")
const TITLE := Color("eaf7ea")
const TITLE_SHADOW := Color("17402a")
const HINT := Color("a9d8b6")
const CHIP := Color("1f2026")
const CHIP_RED := Color("6b2019")
const CHIP_NAME := Color("fff3dc")
const CHIP_TEXT := Color("b4bac6")
## 裏の基板（覚醒した後の行動、2026-12-30）の色
const BACK := Color("4b3078")
const BACK_HI := Color("7a57ad")
const BACK_RULE := Color("8a66c4")
const BACK_DEEP := Color("2b184a")
const BACK_TITLE := Color("f4ecff")
const BACK_SHADOW := Color("22103d")
const BACK_HINT := Color("cdb8ee")
const BACK_TRACE := Color("60429a")
const GOLD := Color("e0b64a")
const GROOVE := Color("173d29")
const REMOVE := Color("bfe6c8")
## 表の色 → 裏の色（順番に見て、最初に合った物。裏から表へ戻す時は逆に見る）
const BACK_COLORS := [[TITLE, BACK_TITLE], [TITLE_SHADOW, BACK_SHADOW], [HINT, BACK_HINT], [GREEN_RULE, BACK_RULE], [GREEN_DEEP, BACK_DEEP],
	[GREEN_LINE, BACK_RULE], [Color("cfe8d6"), BACK_HINT], [Color("43246a"), Color("26113f")], [GROOVE, BACK_SHADOW]]

## 基板の上の部品（一覧）の色を、裏（紫）か表（緑）に合わせる。チップの黒・赤、紙の札などはどちらの面でも同じ。
static func paint(root: Control, back: bool) -> void:
	for c in root.find_children("*", "Control", true, false):
		if c is Label:
			for key in ["font_color", "font_shadow_color"]:
				if c.has_theme_color_override(key):
					c.add_theme_color_override(key, _side_color(c.get_theme_color(key), back))
		elif c is ColorRect:
			c.color = _side_color(c.color, back)
		elif c is Chip:
			c.color = _side_color(c.color, back)
			c.queue_redraw()
		elif c is UsageBar:
			c.groove = _side_color(c.groove, back)
			c.queue_redraw()
		elif c is RBMTurnMoveHandle:
			c.modulate = Color(1.1, 0.85, 1.25) if back else Color.WHITE
		elif c is Button and c.has_meta("board_remove"):
			c.icon = RBMDesktop.icon_texture("x", Color("dccaf5") if back else REMOVE)
		elif c is PanelContainer and c.has_theme_stylebox_override("panel"):
			var box := c.get_theme_stylebox("panel") as StyleBoxFlat
			if box != null:
				var bg := _side_color(box.bg_color, back)
				var edge := _side_color(box.border_color, back)
				if bg != box.bg_color or edge != box.border_color:
					box = box.duplicate()
					box.bg_color = bg
					box.border_color = edge
					c.add_theme_stylebox_override("panel", box)

static func _side_color(c: Color, back: bool) -> Color:
	for pair in BACK_COLORS:
		if (pair[0 if back else 1] as Color).is_equal_approx(c):
			return pair[1 if back else 0]
	return c

## 基板（角に金のねじ、細かな点の模様）。親いっぱいに広がる。back = 裏（紫。銅の線とはんだの点が見える）。
class Board:
	extends Control
	var back := false:
		set(v):
			if back != v:
				back = v
				queue_redraw()
	func _init() -> void:
		name = "DesktopBoard"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		offset_right = -6
		offset_bottom = -8
		resized.connect(queue_redraw)
	func _draw() -> void:
		var w := floorf(size.x / 2.0)
		var h := floorf(size.y / 2.0)
		RBMDesktop.round_rect(self, 3, 4, w, h, Color(0, 0, 0, 0.35), 3)
		if back:
			_draw_back(w, h)
			return
		RBMDesktop.round_rect(self, 0, 0, w, h, GREEN, 3)
		RBMDesktop.rect(self, 3, 0, w - 6, 2, GREEN_HI)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var count := int(w * h / 90.0)
		for i in range(count):
			var c := Color("2b7044") if rng.randf() < 0.5 else Color("358351")
			RBMDesktop.rect(self, floorf(2 + rng.randf() * (w - 6)), floorf(3 + rng.randf() * (h - 7)), 1 + floorf(rng.randf() * 4), 1, c)
		for p in [Vector2(7, 7), Vector2(w - 8, 7), Vector2(7, h - 8), Vector2(w - 8, h - 8)]:
			RBMDesktop.disc(self, p.x, p.y, 3, GOLD)
			RBMDesktop.disc(self, p.x, p.y, 1, Color("1e2a22"))
	func _draw_back(w: float, h: float) -> void:
		RBMDesktop.round_rect(self, 0, 0, w, h, BACK, 3)
		RBMDesktop.rect(self, 3, 0, w - 6, 2, BACK_HI)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for i in range(int(w * h / 110.0)):
			var c := Color("44296f") if rng.randf() < 0.5 else Color("543787")
			RBMDesktop.rect(self, floorf(2 + rng.randf() * (w - 6)), floorf(3 + rng.randf() * (h - 7)), 1 + floorf(rng.randf() * 4), 1, c)
		# 銅の線（まっすぐと 45 度）と、はんだの点
		for t in [[[6, 40], [6, 120], [14, 128], [14, h - 30]], [[8, 60], [8, 104], [20, 116], [20, h - 14], [60, h - 14]], [[w - 7, 30], [w - 7, 110], [w - 15, 118], [w - 15, h - 40]],
				[[w - 11, 60], [w - 11, 96], [w - 24, 109], [w - 24, h - 12], [w - 110, h - 12]], [[130, 5], [w - 60, 5]], [[60, h - 8], [150, h - 8], [156, h - 14], [w - 140, h - 14]]]:
			for k in range(t.size() - 1):
				_trace(Vector2(t[k][0], t[k][1]), Vector2(t[k + 1][0], t[k + 1][1]))
			for e in [t[0], t[t.size() - 1]]:
				RBMDesktop.disc(self, e[0], e[1], 3, Color("7d5cb4"))
				RBMDesktop.disc(self, e[0], e[1], 1, Color("d9d3e6"))
		for p in [Vector2(7, 7), Vector2(w - 8, 7), Vector2(7, h - 8), Vector2(w - 8, h - 8)]:
			RBMDesktop.disc(self, p.x, p.y, 3, GOLD)
			RBMDesktop.disc(self, p.x, p.y, 1, Color("1c1230"))
	func _trace(a: Vector2, b: Vector2) -> void:
		if a.x == b.x or a.y == b.y:
			RBMDesktop.rect(self, minf(a.x, b.x), minf(a.y, b.y), absf(b.x - a.x) + 1, absf(b.y - a.y) + 1, BACK_TRACE)
			return
		var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
		for i in n + 1:
			var p := a.lerp(b, float(i) / n).round()
			RBMDesktop.rect(self, p.x, p.y, 1, 1, BACK_TRACE)

## 基板の下から出ている、もう片方の面の札（押すと裏返る）。front_side = 札が表（緑、「表に戻す」）か。
class FlipTab:
	extends Button
	const ARROW := ["...XXXXX...", "..XXXXXXX..", ".XX.....XX.", "XX.......XX", "XX.........", "XX......X..", "XX.....XXX.", ".XX...XXXXX", "..XX...XXX.", "...XX..XXX.", "....XXXXX..", ".....XXX..."]
	## 基板の後ろに隠れる上の高さ（字と、選んでいる時の枠はその下に描く）
	const HIDDEN := 12.0
	var front_side := false:
		set(v):
			front_side = v
			tooltip_text = "%s %s" % [_title(), _hint()]
			queue_redraw()
	func _init() -> void:
		name = "FlipTab"
		size = Vector2(392, 68)
		custom_minimum_size = size
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		set_meta("desktop_styles", true)
		set_meta("rbm_press_sound", "")  # 音は裏返る動きの方で鳴らす
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		front_side = false
	## 見えている所だけが押せる（基板の後ろに隠れた上のはしは押せない）
	func _has_point(point: Vector2) -> bool:
		return Rect2(0, HIDDEN, size.x, size.y - HIDDEN).has_point(point)
	func _title() -> String:
		return TranslationServer.translate("表に戻す") if front_side else TranslationServer.translate("裏返す")
	func _hint() -> String:
		return TranslationServer.translate("覚醒前の行動") if front_side else TranslationServer.translate("覚醒後の行動")
	func _draw() -> void:
		var w := floorf(size.x / 2.0)
		var h := floorf(size.y / 2.0)
		var base := GREEN if front_side else BACK
		var edge := GREEN_HI if front_side else BACK_HI
		RBMDesktop.round_rect(self, 2, 3, w, h, Color(0, 0, 0, 0.35), 3)
		RBMDesktop.round_rect(self, 0, 0, w, h, base.lightened(0.1) if is_hovered() or has_focus(true) else base, 3)
		RBMDesktop.rect(self, 3, h - 2, w - 6, 2, base.darkened(0.3))
		RBMDesktop.rect(self, 1, 9, 1, h - 13, edge)
		RBMDesktop.rect(self, w - 2, 9, 1, h - 13, edge)
		for y in ARROW.size():
			for x in 11:
				if ARROW[y][x] == "X":
					RBMDesktop.rect(self, 11 + x, 14 + y, 1, 1, Color("ffd76a"))
		var title := _title()
		RBMDesktop.draw_text(self, 28, 13, title, 12, Color("fffaf0"), true)
		RBMDesktop.draw_text(self, 28 + RBMDesktop.text_width(title, true) + 8, 14, _hint(), 10, HINT if front_side else BACK_HINT)
		if has_focus(true):
			draw_style_box(RBMDesktop.focus_box_inside(Color("ffe38a")), Rect2(4, HIDDEN + 4, size.x - 8, size.y - HIDDEN - 8))

## チップ（行動1つ）。中に置いた字の邪魔をしないよう、絵は _draw だけで描く。
## icon: 左の四角に描く印（"flame" などの名前、属性なら属性の印）。color: 札の色。
class Chip:
	extends PanelContainer
	var color := CHIP
	var icon := "sword"
	var icon_color := CHIP_NAME
	var element := ""
	## HARDCORE の並び（試作 10・11 の one）: 足の点と印の四角の無い平らな札。何段も積むので、足があると段の間が点だらけになる。
	var plain := false:
		set(v):
			plain = v
			(get_theme_stylebox("panel") as StyleBoxEmpty).content_margin_left = 38 if v else 62
			queue_redraw()
	var hot := false:
		set(v):
			hot = v
			queue_redraw()
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_meta("desktop_styles", true)
		var pad := StyleBoxEmpty.new()
		pad.content_margin_left = 62
		pad.content_margin_right = 12
		pad.content_margin_top = 6
		pad.content_margin_bottom = 6
		add_theme_stylebox_override("panel", pad)
		custom_minimum_size = Vector2(0, 60)
		resized.connect(queue_redraw)
	func _draw() -> void:
		var w := floorf(size.x / 2.0)
		var h := floorf(size.y / 2.0)
		if not plain:
			for i in range(int(floorf((w - 10) / 10.0))):
				RBMDesktop.rect(self, 6 + i * 10, -3, 4, 3, Color("c9ced6"))
				RBMDesktop.rect(self, 6 + i * 10, h, 4, 3, Color("9aa0aa"))
			RBMDesktop.rect(self, 2, 4, w, h, Color(0, 0, 0, 0.35))
		RBMDesktop.round_rect(self, 0, 0, w, h, color.lightened(0.08) if hot else color, 1)
		RBMDesktop.rect(self, 1, 0, w - 2, 1, Color(1, 1, 1, 0.25))
		var by := floorf((h - 20) / 2.0)
		var cx := 10.0 if plain else 15.0  # 印の真ん中
		if not plain:
			RBMDesktop.round_rect(self, 5, by, 20, 20, Color(1, 1, 1, 0.12), 1)
		if element != "":
			RBMDesktop.element_icon(self, element, cx - 5, by + 5)
		else:
			var s := RBMDesktop.icon_size(icon)
			RBMDesktop.draw_icon(self, icon, cx - floorf(s.x / 2.0), by + 10 - floorf(s.y / 2.0), icon_color)

## 設定の紙の一番上の「この行動」のチップの中身（試作 07・08）: 太い名前（name_label）の下に、薄い小さな字の性能。性能の Label を返す。
static func summary_lines(chip: Chip, name_label: Label, detail_name: String) -> Label:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", RBMDesktop.tight(-2))
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(column)
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	RBMDesktop.style_label(name_label, CHIP_NAME, true)
	var detail := Label.new()
	detail.name = detail_name
	detail.clip_text = true
	detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	RBMDesktop.style_label(detail, CHIP_TEXT, false, true)
	name_label.reparent(column, false)
	column.add_child(detail)
	for l in [name_label, detail]:
		(l as Label).set_meta("desktop_styles", true)
	return detail

## 基板の見出し（白い太字に影、右に薄い緑の説明）。
static func title_row(parent: Control, title: String, hint: String, title_name: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = title_name + "Row"
	row.add_theme_constant_override("separation", 20)
	parent.add_child(row)
	var label := Label.new()
	label.name = title_name
	label.text = title
	label.add_theme_font_override("font", RBMDesktop.font_bold())
	label.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	label.add_theme_color_override("font_color", TITLE)
	label.add_theme_color_override("font_shadow_color", TITLE_SHADOW)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.set_meta("desktop_styles", true)
	row.add_child(label)
	if hint != "":
		var sub := Label.new()
		sub.name = title_name + "Hint"
		sub.text = hint
		sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sub.clip_text = true
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		RBMDesktop.style_label(sub, HINT, false, true)
		sub.set_meta("desktop_styles", true)
		row.add_child(sub)
	return row

## 基板の区切りの線。
static func rule(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = GREEN_RULE
	line.custom_minimum_size = Vector2(0, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.set_meta("desktop_styles", true)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 4)
	pad.add_theme_constant_override("margin_bottom", 4)
	pad.set_meta("desktop_styles", true)
	pad.add_child(line)
	parent.add_child(pad)

## 鉛筆の小さなボタン（試作の eb、22×20）。
static func edit_button(node_name: String) -> Button:
	var b := Button.new()
	b.name = node_name
	b.custom_minimum_size = Vector2(44, 40)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_ALL
	b.tooltip_text = TranslationServer.translate("編集")
	b.icon = RBMDesktop.icon_texture("pen", RBMDesktop.INK, Color("e2a52c"), Color("e8c79a"))
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for key in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(key, Color.WHITE)
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, RBMDesktop.button_box("sub", state, 0.0))
	b.add_theme_stylebox_override("hover_pressed", RBMDesktop.button_box("sub", "pressed", 0.0))
	b.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
	b.set_meta("desktop_styles", true)
	return b

## ×（消す）の小さなボタン。
static func remove_button(node_name: String) -> Button:
	var b := Button.new()
	b.name = node_name
	b.flat = true
	b.custom_minimum_size = Vector2(40, 40)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = TranslationServer.translate("削除")
	b.icon = RBMDesktop.icon_texture("x", REMOVE)
	b.set_meta("board_remove", true)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_color_override("icon_normal_color", Color.WHITE)
	b.add_theme_color_override("icon_focus_color", Color.WHITE)
	b.add_theme_color_override("icon_hover_color", Color("ffffff"))
	b.add_theme_color_override("icon_pressed_color", Color("ffd0c8"))
	b.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, empty)
	b.set_meta("desktop_styles", true)
	return b

## 使用率の短いバー（試作の 60×8）。
class UsageBar:
	extends Control
	var value := 0.0
	var fill := Color("a9cf6a")
	var groove := GROOVE
	func _init() -> void:
		custom_minimum_size = Vector2(120, 16)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_meta("desktop_styles", true)
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), groove)
		draw_rect(Rect2(2, 2, roundf((size.x - 4) * clampf(value / 100.0, 0.0, 1.0)), size.y - 4), fill)

## 行動の左の印（属性があれば属性、なければ種類）。
static func skill_icon(skill: Dictionary) -> Dictionary:
	var attribute := str(skill.get("attribute", "NEUTRAL"))
	if str(skill.get("type", "")) == "attack" and attribute != "NEUTRAL" and attribute != "":
		return {"element": str(RBMDefinitionLoader.ATTRIBUTE_LABELS.get(attribute, ""))}
	match str(skill.get("type", "")):
		"self_heal":
			return {"icon": "heal"}
		"atk_self_buff":
			return {"icon": "shield"}
	return {"icon": "sword"}
