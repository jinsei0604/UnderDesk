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

## 基板（角に金のねじ、細かな点の模様）。親いっぱいに広がる。
class Board:
	extends Control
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
		RBMDesktop.round_rect(self, 0, 0, w, h, GREEN, 3)
		RBMDesktop.rect(self, 3, 0, w - 6, 2, GREEN_HI)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var count := int(w * h / 90.0)
		for i in range(count):
			var c := Color("2b7044") if rng.randf() < 0.5 else Color("358351")
			RBMDesktop.rect(self, floorf(2 + rng.randf() * (w - 6)), floorf(3 + rng.randf() * (h - 7)), 1 + floorf(rng.randf() * 4), 1, c)
		for p in [Vector2(7, 7), Vector2(w - 8, 7), Vector2(7, h - 8), Vector2(w - 8, h - 8)]:
			RBMDesktop.disc(self, p.x, p.y, 3, Color("e0b64a"))
			RBMDesktop.disc(self, p.x, p.y, 1, Color("1e2a22"))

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
	column.add_theme_constant_override("separation", -2)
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
	b.icon = RBMDesktop.icon_texture("x", Color("bfe6c8"))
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
	func _init() -> void:
		custom_minimum_size = Vector2(120, 16)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_meta("desktop_styles", true)
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("173d29"))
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
