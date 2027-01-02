extends Control
## 「見本をえらぶ」（2027-01-01）: 左の木の棚に見本のカセット、右に「この見本でわかること」と中身。押すとその見本を写して STEP1 から直せる。
signal chosen(id: String)
signal closed

const Samples := preload("res://src/bossmaker/creator/samples/rbm_sample_bosses.gd")
const K := RBMDesktop.K
const SHELF := Rect2(14, 54, 402, 266)
const PAPER := Rect2(424, 54, 202, 266)
const TILE := Vector2(126, 129)

var _selected := "first"
var _tiles := {}
var _paper: _Paper
var _start: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_meta("world_skip", true)
	var frame := RBMCreatorEntry.ShelfFrame.new()
	frame.position = SHELF.position * K
	frame.size = SHELF.size * K
	add_child(frame)
	var list := Samples.shown()
	for i in list.size():
		var tile := _Tile.new()
		tile.info = list[i]
		tile.name = "Sample_" + str(list[i]["id"])
		RBMMenuUi.accessible_name(tile, tr(str(list[i]["title"])))
		tile.position = (Vector2(12, 4) + Vector2(i % 3, i / 3) * TILE) * K
		tile.size = TILE * K
		tile.pressed.connect(select.bind(str(list[i]["id"])))
		frame.add_child(tile)
		_tiles[str(list[i]["id"])] = tile
	_paper = _Paper.new()
	_paper.position = PAPER.position * K
	_paper.size = PAPER.size * K
	add_child(_paper)
	_start = Button.new()
	_start.name = "SampleStartButton"
	_start.text = tr("この見本から作る")
	_start.icon = RBMDesktop.icon_texture("R", RBMDesktop.INK)
	_start.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	RBMDesktop.icon_beside_text(_start)
	RBMDesktop.style_button(_start, "main")
	_start.set_meta("desktop_styles", true)
	_start.position = (PAPER.position + Vector2(10, 236)) * K
	_start.size = Vector2(182, 24) * K
	_start.pressed.connect(func(): chosen.emit(_selected))
	add_child(_start)
	select(str(list[0]["id"]))

func select(id: String) -> void:
	_selected = id
	for key in _tiles:
		_tiles[key].on = key == id
	_paper.show_sample(Samples.LIST.filter(func(s): return s["id"] == id)[0], Samples.draft(id))

## 棚の1本: カセット（50）と下の値札、角に黄色の「見本」。
class _Tile:
	extends Button
	var info := {}
	var on := false:
		set(v):
			on = v
			queue_redraw()
	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_meta("desktop_styles", true)
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		add_theme_stylebox_override("focus", RBMDesktop.focus_box(Color("fffaf0")))
	func _ready() -> void:
		var cart := RBMCassette.new().setup(str(info["boss"]), tr(str(info["name"])), "HARDCORE" if info.get("hardcore", false) else "SIMPLE", 50)
		cart.position = Vector2(4, 4) * K
		add_child(cart)
		var tag := _Tag.new()
		tag.size = size
		add_child(tag)
	func _draw() -> void:
		if on:
			RBMDesktop.round_rect(self, 0, 0, 124, 108, RBMDesktop.YELLOW, 3)
		RBMDesktop.round_rect(self, 5, 110, 114, 17, Color("fffaf0"), 1)
		RBMDesktop.draw_text(self, 5, 112, tr(str(info["title"])), 12, RBMDesktop.INK, true, HORIZONTAL_ALIGNMENT_CENTER, 114)
		RBMDesktop.rect(self, -4, 128, 130, 4, Color("8a6040"))
		RBMDesktop.rect(self, -4, 128, 130, 1, Color("b5835a"))

class _Tag:
	extends Control
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		var w := maxf(30.0, RBMDesktop.small_width(tr("見本")) + 8.0)
		RBMDesktop.round_rect(self, 3, 3, w, 15, RBMDesktop.INK, 1)
		RBMDesktop.round_rect(self, 4, 4, w - 2, 13, RBMDesktop.YELLOW, 1)
		RBMDesktop.draw_text(self, 3, 6, tr("見本"), 10, RBMDesktop.INK, false, HORIZONTAL_ALIGNMENT_CENTER, w)

## 右の紙: 題・わかること3つ・中身（数字と行動）。
class _Paper:
	extends Control
	var info := {}
	var d: RBMCreatorDraft
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func show_sample(p_info: Dictionary, p_draft: RBMCreatorDraft) -> void:
		info = p_info
		d = p_draft
		queue_redraw()
	func _draw() -> void:
		if d == null:
			return
		var w := size.x / K
		RBMDesktop.rect(self, 3, 4, w, size.y / K, Color(0, 0, 0, 0.22))
		draw_style_box(RBMDesktop.paper_box(0.0), Rect2(Vector2.ZERO, size))
		var hard: bool = info.get("hardcore", false)
		var color: Color = (RBMDesktop.MODE_COLORS["HARDCORE" if hard else "SIMPLE"] as Array)[0]
		RBMDesktop.rect(self, 2, 2, w - 4, 5, RBMDesktop.YELLOW)
		var mode := "HARDCORE" if hard else "SIMPLE"
		var mw := RBMDesktop.font_small().get_string_size(mode, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x / K + 10
		# 大きい字で右の SIMPLE の札に当たる長い題（英語）は、ふつうの大きさで
		var title := tr(str(info["title"]))
		var big := RBMDesktop.text_width(title, true) * 1.5 <= w - 12 - mw - 16
		RBMDesktop.draw_text(self, 12, 14 if big else 17, title, 18 if big else 12, RBMDesktop.INK, true)
		RBMDesktop.rect(self, w - 12 - mw, 16, mw, 14, color)
		RBMDesktop.draw_text(self, w - 12 - mw, 18, mode, 10, Color.WHITE, false, HORIZONTAL_ALIGNMENT_CENTER, mw)
		RBMDesktop.draw_text(self, 12, 38, tr("この見本でわかること"), 10, RBMDesktop.GRAY)
		RBMDesktop.round_rect(self, 10, 51, w - 20, 58, Color("fff2c4"), 1)
		var y := 56.0
		for n in info["notes"]:
			RBMDesktop.draw_icon(self, "R", 16, y + 1, Color("c9a22c"))
			RBMDesktop.draw_text(self, 26, y, RBMDesktop.fit_text(tr(str(n)), w - 40, 12), 12, RBMDesktop.INK)
			y += 17.0
		RBMDesktop.draw_text(self, 12, 118, tr("中身"), 10, RBMDesktop.GRAY)
		var stats := [["HP", _n(d.hp)], ["ATK", _n(d.atk)], ["SPD", _n(d.spd)]]
		var cw := (w - 20 - 8) / 3.0
		for i in 3:
			var x := 10.0 + i * (cw + 4)
			RBMDesktop.round_rect(self, x, 131, floorf(cw), 26, Color("e8dec6"), 1)
			RBMDesktop.draw_text(self, x + 5, 133, stats[i][0], 10, RBMDesktop.GRAY)
			RBMDesktop.draw_text(self, x, 143, stats[i][1], 12, RBMDesktop.INK, true, HORIZONTAL_ALIGNMENT_RIGHT, floorf(cw) - 5)
		y = 163.0
		var kw := 28.0
		for k in [tr("単体", "chip"), tr("全体"), tr("強化"), tr("回復")]:
			kw = maxf(kw, RBMDesktop.small_width(k) + 6.0)
		for s in d.skills.slice(0, 4):
			var back := d.awakened_normal_action_percentages.has(s["skill_id"])
			var kind := tr("単体", "chip") if s.get("target", "") == "single" else tr("全体")
			if s["type"] == "atk_self_buff":
				kind = tr("強化")
			elif s["type"] == "self_heal":
				kind = tr("回復")
			RBMDesktop.rect(self, 10, y, kw, 13, Color("43246a") if back else (RBMDesktop.BLUE if s["type"] == "attack" else RBMDesktop.GREEN))
			RBMDesktop.draw_text(self, 10, y + 1, kind, 10, Color.WHITE, false, HORIZONTAL_ALIGNMENT_CENTER, kw)
			RBMDesktop.draw_text(self, 16 + kw, y, str(s["name"]), 12, RBMDesktop.INK)
			if back:
				RBMDesktop.draw_text(self, 44, y + 1, tr("覚醒後"), 10, Color("7a4fb0"), false, HORIZONTAL_ALIGNMENT_RIGHT, w - 56)
			y += 17.0
	static func _n(v: int) -> String:
		var t := str(v)
		return t if t.length() <= 3 else t.left(-3) + "," + t.right(3)
