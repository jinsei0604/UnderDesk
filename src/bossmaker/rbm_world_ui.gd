extends RefCounted
## Shared adopted UI frames and menu layout. Display only.

const INK := Color("111925")
const PANEL := Color("16202c")
const EDGE := Color("64583f")
const GOLD := Color("b99b60")
const IVORY := Color("e9dfca")
const MUTED := Color("aaa495")
const DIM := Color("626760")
const DANGER := Color("a96658")
var style_cache: Dictionary = {}
var theme_cache: Dictionary = {}
## 部品のクラスごとの「見た目の上書き」の名前（[theme_override_styles/…, theme_override_colors/…]）。walk() が新しい部品の
## 上書きを付け替える時に使う。get_property_list() は1つの部品で約200項目を作るので、新しい部品のたびに呼ぶと重かった
## （行動の演出が終わって操作が戻るコマで、新しい部品約10個に約3.5ms。2026-12-02）。上書きの名前は部品のクラス（Godot の
## 組み込みのクラス）だけで決まるので、クラスごとに1回だけ調べる。付け替える物と値は今までと同じ。
static var _override_paths: Dictionary = {}

static func _theme_override_paths(c: Control) -> Array:
	var key := c.get_class()
	if not _override_paths.has(key):
		var styles: Array[String] = []
		var colors: Array[String] = []
		for prop in c.get_property_list():
			var path := str(prop.name)
			if path.begins_with("theme_override_styles/"):
				styles.append(path)
			elif path.begins_with("theme_override_colors/"):
				colors.append(path)
		_override_paths[key] = [styles, colors]
	return _override_paths[key]

## UI再配色パス(ユーザー確定仕様): 「制作ツール」感の濃紺+シアンを、
## Creator画面(creator_layout()/creator_selection()、およびCreator専用
## ボタン)だけに適用するための専用パレット。GOLD/IVORY/EDGE等の上の定数
## 自体は変更しない——Title/Challenge/TEST BATTLE/ModeChoice等、他画面は
## 引き続きこれまで通りの金/アイボリーの世界観のまま。
const CREATOR_INK := Color("06090d")
const CREATOR_PANEL := Color("0b1015")
const CREATOR_EDGE := Color("2f5b61")
const CREATOR_ACCENT := Color("43efff")
const CREATOR_TEXT := Color("eef5f6")
const CREATOR_MUTED := Color("93a7ac")

func recolor(c: Color) -> Color:
	var colors := {
		"14171d": "101720", "1d2129": "16202c", "383e49": "514a3d",
		"e7e9ed": "e9dfca", "989faa": "aaa495", "60656f": "626760",
		"ba652f": "b99b60", "cd763e": "d1b780", "984f23": "8b754d",
		"252932": "1b2835", "2e3340": "273849", "1b1e25": "101923",
		"191c22": "151c23", "2f343e": "17212b", "3e444f": "273849",
		"252931": "111925", "14161b": "0b121a", "161c27": "16202c",
		"3a4351": "514a3d", "0b0e14": "0b121a", "e9edf3": "e9dfca",
		"93a0b1": "aaa495", "5a6270": "626760", "8b98aa": "a88c59",
		"bac6d6": "d1b780", "454e5c": "64583f", "1b2230": "1b2835",
		"232c3d": "273849", "12161f": "101923", "12151b": "151c23",
		"1d2532": "273849", "0e131a": "101720", "202b3d": "253348",
		"293650": "30435a", "151c29": "111925", "0f263e": "111925"
	}
	var result := Color(str(colors.get(c.to_html(false), c.to_html(false))))
	result.a = c.a
	return result

func frame(fill: Color, edge: Color, padding: Vector4 = Vector4(16, 8, 16, 8), thin := false) -> StyleBoxTexture:
	var key := str([fill, edge, padding, thin])
	if style_cache.has(key): return style_cache[key]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	var depth := Color("090e14")
	if thin:
		img.fill(edge)
		img.fill_rect(Rect2i(1, 1, 14, 14), fill)
	else:
		img.fill_rect(Rect2i(2, 0, 12, 16), depth)
		img.fill_rect(Rect2i(0, 2, 16, 12), depth)
		img.fill_rect(Rect2i(2, 1, 12, 13), edge)
		img.fill_rect(Rect2i(1, 2, 14, 12), edge)
		img.fill_rect(Rect2i(2, 3, 12, 11), fill)
		img.fill_rect(Rect2i(3, 2, 10, 12), fill)
		img.fill_rect(Rect2i(3, 3, 10, 1), Color(fill).lightened(0.05))
		img.fill_rect(Rect2i(3, 13, 10, 1), depth)
	var s := StyleBoxTexture.new()
	s.texture = ImageTexture.create_from_image(img)
	for side in range(4):
		s.set_texture_margin(side, 1 if thin else 4)
		s.set_content_margin(side, padding[side])
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style_cache[key] = s
	return s

func convert_style(original: StyleBox) -> StyleBox:
	if not original is StyleBoxFlat: return original
	var old: StyleBoxFlat = original
	if old.bg_color.a == 0.0 and old.border_color.a == 0.0: return old
	if old.bg_color.a == 0.0 and old.get_border_width(SIDE_LEFT) == 0: return old
	var pad := Vector4(old.get_content_margin(SIDE_LEFT), old.get_content_margin(SIDE_TOP), old.get_content_margin(SIDE_RIGHT), old.get_content_margin(SIDE_BOTTOM))
	var fill := recolor(old.bg_color)
	var edge := recolor(old.border_color)
	if old.get_border_width(SIDE_LEFT) == 0: edge = fill.darkened(0.22)
	var thin := pad.y < 4 or not old.draw_center
	var result := frame(fill, edge, pad, thin).duplicate() as StyleBoxTexture
	result.draw_center = old.draw_center
	return result

func menu_frame(fill: Color, edge := GOLD, padding := Vector4(24,16,24,16)) -> StyleBoxTexture:
	# 32-pixel nine-slice with two-pixel steps; only large menu choices use this rim.
	var img := Image.create(32,32,false,Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	for y in range(32):
		for x in range(32):
			var d := mini(mini(x,31-x),mini(y,31-y))
			var corner := mini(x,31-x) + mini(y,31-y)
			if corner < 6: continue
			var c := fill
			if d < 2 or corner < 8: c = Color("090e14")
			elif d < 4 or corner < 10: c = edge.darkened(0.3)
			elif d == 5: c = Color("3b4040")
			img.set_pixel(x,y,c)
	for xy in [Vector2i(4,4),Vector2i(26,4),Vector2i(4,26),Vector2i(26,26)]:
		img.fill_rect(Rect2i(xy,Vector2i(2,2)),edge)
	var s := StyleBoxTexture.new()
	s.texture = ImageTexture.create_from_image(img)
	for side in range(4):
		s.set_texture_margin(side,10)
		s.set_content_margin(side,padding[side])
	return s

func convert_theme(original: Theme) -> Theme:
	var key := original.get_instance_id()
	if theme_cache.has(key): return theme_cache[key]
	var result := original.duplicate() as Theme
	for type in result.get_type_list():
		for item in result.get_stylebox_list(type):
			result.set_stylebox(item, type, convert_style(result.get_stylebox(item, type)))
		for item in result.get_color_list(type):
			result.set_color(item, type, recolor(result.get_color(item, type)))
	for type in ["CheckBox", "CheckButton"]:
		for state in ["checked", "checked_disabled", "on", "on_disabled"]: result.set_icon(state, type, icon("check", GOLD))
		for state in ["unchecked", "unchecked_disabled", "off", "off_disabled"]: result.set_icon(state, type, icon("empty", DIM))
	result.set_icon("arrow", "OptionButton", icon("down", MUTED))
	for type in ["HScrollBar", "VScrollBar"]:
		result.set_stylebox("scroll", type, frame(Color("0b121a"), Color("28313a"), Vector4.ZERO, true))
		for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
			result.set_stylebox(state, type, frame(EDGE, GOLD if state != "grabber" else EDGE, Vector4(3, 3, 3, 3), true))
	result.set_icon("grabber", "HSlider", icon("slider", GOLD))
	result.set_icon("grabber_highlight", "HSlider", icon("slider", IVORY))
	theme_cache[key] = result
	return result

func icon(kind: String, color := GOLD) -> ImageTexture:
	var img := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	var pixels: Array = []
	match kind:
		"right": pixels = [[4,2],[4,3],[5,3],[4,4],[5,4],[6,4],[4,5],[5,5],[4,6]]
		"left": pixels = [[4,2],[4,3],[3,3],[4,4],[3,4],[2,4],[4,5],[3,5],[4,6]]
		"down": pixels = [[1,2],[2,2],[3,2],[4,2],[5,2],[2,3],[3,3],[4,3],[3,4]]
		"check": pixels = [[1,3],[2,4],[3,3],[4,2],[5,1]]
		"slider": pixels = [[2,0],[3,0],[4,0],[2,1],[4,1],[2,2],[4,2],[2,3],[4,3],[2,4],[4,4],[2,5],[4,5],[2,6],[3,6],[4,6]]
		"empty": pixels = [[1,1],[2,1],[3,1],[4,1],[5,1],[1,2],[5,2],[1,3],[5,3],[1,4],[5,4],[1,5],[2,5],[3,5],[4,5],[5,5]]
	for p in pixels: img.fill_rect(Rect2i(p[0]*2, p[1]*2, 2, 2), color)
	return ImageTexture.create_from_image(img)

func button_style(b: Button, primary := false, destructive := false) -> void:
	var rim := DANGER if destructive else (GOLD if primary else EDGE)
	b.add_theme_stylebox_override("normal", frame(Color("253348") if primary else PANEL, rim))
	b.add_theme_stylebox_override("hover", frame(Color("273849"), DANGER if destructive else GOLD))
	b.add_theme_stylebox_override("pressed", frame(INK, GOLD))
	b.add_theme_stylebox_override("hover_pressed", frame(INK, GOLD))
	b.add_theme_stylebox_override("disabled", frame(Color("151c23"), Color("383c3c")))
	var focus := frame(Color.TRANSPARENT, GOLD, Vector4(16,8,16,8), true).duplicate() as StyleBoxTexture
	focus.draw_center = false
	b.add_theme_stylebox_override("focus", focus)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, Color("deb2a4") if destructive else IVORY)
	b.add_theme_color_override("font_disabled_color", DIM)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

## button_style()のCreator専用版——同じframe()9-sliceの仕組みをそのまま
## 使い、GOLD/EDGE/PANELの代わりにCREATOR_ACCENT/CREATOR_EDGE/CREATOR_PANEL
## を使うだけ。他画面のbutton_style()呼び出しには一切影響しない。
func creator_button_style(b: Button, primary := false, destructive := false) -> void:
	var rim := DANGER if destructive else (CREATOR_ACCENT if primary else CREATOR_EDGE)
	b.add_theme_stylebox_override("normal", frame(Color("102a2e") if primary else CREATOR_PANEL, rim))
	b.add_theme_stylebox_override("hover", frame(Color("123338"), DANGER if destructive else CREATOR_ACCENT))
	b.add_theme_stylebox_override("pressed", frame(CREATOR_INK, CREATOR_ACCENT))
	b.add_theme_stylebox_override("hover_pressed", frame(CREATOR_INK, CREATOR_ACCENT))
	b.add_theme_stylebox_override("disabled", frame(Color("0a0d10"), Color("2a3336")))
	var focus := frame(Color.TRANSPARENT, CREATOR_ACCENT, Vector4(16,8,16,8), true).duplicate() as StyleBoxTexture
	focus.draw_center = false
	b.add_theme_stylebox_override("focus", focus)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, Color("deb2a4") if destructive else CREATOR_TEXT)
	b.add_theme_color_override("font_disabled_color", DIM)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

## UI再配色パス: creator_mode=trueの時だけ、Confirm/Save/Remove/Delete/
## Discard等の汎用パターンマッチによる自動ボタン再配色をbutton_style()
## ではなくcreator_button_style()(Creator専用シアン)で行う——既定値
## falseのため、他画面(Title/Challenge/ModeChoice)からの既存呼び出しは
## すべて無改修のまま従来のGOLD配色を維持する。RBMCreatorMain._refresh_
## world_ui()だけがtrueを渡す。
func walk(node: Node, creator_mode: bool = false) -> void:
	## 挑戦ハブ・ボス戦作成の入口・作成方法の選択・保存したボス戦の一覧（2026-10 刷新、
	## RBMMenuUi）は紺＋水色の見た目を自分で持つ。金への再配色・枠の差し替えを受けない。
	if node.has_meta("world_skip"):
		return
	## UI再配色パス: TEST BATTLE/Clear Check/保存/外見選択ピッカーは
	## RBMCreatorMainの子として一時的にreparentされる(既存仕様)ため、単純に
	## 「RBMCreatorMain配下=creator_mode」にすると巻き込んでしまう——
	## ユーザー指示「TEST BATTLE等まで意図せず金→シアンへ変えない」に従い、
	## これらのルートに付けたworld_gold_zoneメタを見つけたら、その配下
	## だけ強制的に既存の金配色(creator_mode=false)へ戻す。
	if node.has_meta("world_gold_zone"):
		creator_mode = false
	if node is Control:
		var c: Control = node
		c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if c.theme != null and not c.has_meta("world_theme"):
			c.theme = convert_theme(c.theme)
			c.set_meta("world_theme", true)
		if not c.has_meta("world_styles"):
			var paths := _theme_override_paths(c)
			for path in paths[0]:
				if c.get(path) is StyleBox:
					c.set(path, convert_style(c.get(path)))
			for path in paths[1]:
				if c.get(path) is Color:
					c.set(path, recolor(c.get(path)))
			c.set_meta("world_styles", true)
		if c is ColorRect:
			c.color = Color("101720") if str(c.name) == "RootBackground" else recolor(c.color)
		if c is Label and c.text == "▶" and not c.has_meta("world_cursor"):
			c.text = " "
			c.custom_minimum_size.x = 14
			var arrow := TextureRect.new()
			arrow.texture = icon("right")
			arrow.position = Vector2(0,2)
			arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.add_child(arrow)
			c.set_meta("world_cursor",true)
		if c is Button and not c.has_meta("world_semantic"):
			var b: Button = c
			var key := str(b.name)
			if key in ["SkillListBackButton","TargetPickerBackButton"]:
				b.text = tr("戻る")
				b.icon = icon("left", CREATOR_ACCENT if creator_mode else GOLD)
				b.custom_minimum_size = Vector2(150,44)
				b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				b.add_theme_font_size_override("font_size",16)
				creator_button_style(b) if creator_mode else button_style(b)
				b.get_parent().move_child(b,b.get_parent().get_child_count()-1)
			if key.begins_with("Remove") or key.begins_with("Delete") or "Discard" in key:
				creator_button_style(b, false, true) if creator_mode else button_style(b, false, true)
			elif key.begins_with("Confirm") or key.begins_with("Save"):
				creator_button_style(b, true) if creator_mode else button_style(b, true)
			if b.toggle_mode and b.button_pressed:
				b.add_theme_stylebox_override("pressed", frame(Color("102a2e"), CREATOR_ACCENT) if creator_mode else frame(Color("253348"), GOLD))
			c.set_meta("world_semantic", true)
		if c is HBoxContainer: order_confirmation(c)
	for child in node.get_children(): walk(child, creator_mode)

func order_confirmation(row: HBoxContainer) -> void:
	if row.has_meta("world_ordered"): return
	var yes: Button = null
	var cancel: Button = null
	for child in row.get_children():
		if child is Button:
			if str(child.name).begins_with("Confirm") or str(child.name) == "ExitConfirmSaveButton": yes = child
			if "Cancel" in str(child.name): cancel = child
	if yes != null and cancel != null:
		row.move_child(cancel, row.get_child_count()-1)
		row.move_child(yes, row.get_child_count()-1)
		row.alignment = BoxContainer.ALIGNMENT_END
		row.set_meta("world_ordered", true)

func panel(parent: Control, rect: Rect2, menu := false) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.add_theme_stylebox_override("panel", menu_frame(INK) if menu else frame(INK, EDGE, Vector4.ZERO))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p

func creator_layout(main: RBMCreatorMain) -> void:
	if not main.has_meta("world_layout"):
		main.set_meta("world_layout", true)
		var column: VBoxContainer = main._header.get_parent()
		column.offset_left = 24
		column.offset_right = -24
		column.offset_top = 18
		column.offset_bottom = -24
		## UI再配色パス: 承認済みプレビュー基準のヘッダー高さへ底上げ。
		main._header.custom_minimum_size.y = 60
		var progress := ProgressStrip.new()
		progress.name = "WorldProgressStrip"
		progress.creator = main
		main._header.add_child(progress)
		progress.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var exit: Button = main.find_child("ExitCreatorButton", true, false)
		var exit_row := exit.get_parent() as Control
		exit.reparent(main._nav_row)
		exit_row.hide()
		exit.text = tr("作成を終了")
		creator_button_style(exit)
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		main._nav_row.add_child(spacer)
		main._nav_row.move_child(main._back_button, 0)
		main._nav_row.move_child(exit, 1)
		main._nav_row.move_child(spacer, 2)
		main._nav_row.move_child(main._next_button, main._nav_row.get_child_count()-1)
		main._nav_row.add_theme_constant_override("separation", 12)
		main._back_button.text = tr("戻る")
		main._back_button.icon = icon("left", CREATOR_ACCENT)
		main._back_button.custom_minimum_size = Vector2(150, 44)
		main._next_button.text = tr("次へ")
		main._next_button.icon = icon("right", CREATOR_TEXT)
		main._next_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		main._next_button.custom_minimum_size = Vector2(150, 44)
		creator_button_style(main._back_button)
		creator_button_style(main._next_button, true)
		# 上の帯の「ガイド」（2026-12-09）も下の「戻る」「作成を終了」と同じ見た目に。
		creator_button_style(main._guide_button)
		main._guide_button.add_theme_font_size_override("font_size", 16)
		# The existing top STEP label remains the sole progress count.
		# Keep left step navigation and right live profile, as in the adopted layout.
		center_exit_dialog(main)
		var summary: Control = main._step_views[4]
		var summary_back: Button = summary.find_child("BackButton",true,false)
		summary_back.text = tr("戻る")
		summary_back.icon = icon("left", CREATOR_ACCENT)
		summary_back.custom_minimum_size = Vector2(150,44)
		summary_back.add_theme_font_size_override("font_size",16)
		creator_button_style(summary_back)
		var summary_back_to_list: Button = summary.find_child("BackToCreatorListButton",true,false)
		summary_back_to_list.icon = icon("left", CREATOR_ACCENT)
		summary_back_to_list.custom_minimum_size = Vector2(150,44)
		summary_back_to_list.add_theme_font_size_override("font_size",16)
		creator_button_style(summary_back_to_list)
		for key in ["SaveButton","PublishOnlineButton"]:
			var b: Button = summary.find_child(key,true,false)
			b.custom_minimum_size = Vector2(120,44)
			creator_button_style(b,true)
		# Reserve a visible gap above the global footer while retaining the existing scroll.
		main._nav_row.add_theme_constant_override("separation",12)
		# STEP4（攻略パーティ）は 2026-10-17 に作り直し、余白は画面自身が持つ（以前の部品が無い時は何もしない）。
		var party_step: Control = main._step_views[3]
		var party_margin := party_step.find_child("PartyStepMargin",true,false) as MarginContainer
		if party_margin != null:
			party_margin.add_theme_constant_override("margin_top",16)
		var party_column := party_step.find_child("PartyStepColumn",true,false) as VBoxContainer
		if party_column != null:
			party_column.add_theme_constant_override("separation",8)
	# Refresh rebuilds some controls. Common conversion is applied after each refresh.
	main._header.get_node("WorldProgressStrip").queue_redraw()
	if main.current_step == main.summary_step(): summary_layout(main._step_views[4])  # 最終確認のビューはいつも index 4（HARDCORE は6STEP目）

func summary_layout(summary: RBMCreatorStep7Summary) -> void:
	var content: VBoxContainer = summary._content
	if content.find_child("WorldSummaryColumns",true,false) != null: return
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var parts := {}
	for c in content.get_children():
		if c is HSeparator:
			content.remove_child(c)
			c.queue_free()
		else: parts[str(c.name)] = c
	var columns := HBoxContainer.new()
	columns.name = "WorldSummaryColumns"
	columns.add_theme_constant_override("separation",24)
	content.add_child(columns)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 360
	left.add_theme_constant_override("separation",22)
	columns.add_child(left)
	## UI再配色パス: STEP5(最終確認)もCreator画面の一部のため、他のSTEPと
	## 同じCreator専用シアンで統一する。
	for key in ["CreationContentSection","TestBattleSection","ClearCheckSection"]:
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel",frame(CREATOR_PANEL,CREATOR_EDGE,Vector4(16,16,16,16)))
		left.add_child(box)
		parts[key].reparent(box)
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_stylebox_override("panel",frame(CREATOR_PANEL,CREATOR_EDGE,Vector4(20,16,20,16)))
	columns.add_child(right)
	var settings: Control = parts["ChallengeSettingsSection"]
	settings.reparent(right)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",6)
	settings.add_child(grid)
	for c in settings.get_children():
		if c is CheckBox:
			c.reparent(grid)
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL

## UI再配色パス: Creatorヘッダー内の進捗ドットもCreator専用シアンで統一。
class ProgressStrip:
	extends Control
	var creator: RBMCreatorMain
	func _ready() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		# 線は左端の小さな菱形（HeaderBar が描く）の右から引く。前は菱形の真ん中を横切り、上下の三角「⬍」に見えていた（2026-12-11）
		draw_rect(Rect2(10,size.y-2,size.x-10,2),Color("1c3236"))
		for i in range(creator.step_count()):
			var at := Vector2(size.x-260+i*20,12)
			draw_rect(Rect2(at,Vector2(12,12)),Color("43efff") if i+1 == creator.current_step else Color("2f5b61"))
			if i+1 != creator.current_step: draw_rect(Rect2(at+Vector2(2,2),Vector2(8,8)),Color("06090d"))

## UI再配色パス: Creator画面の左STEPナビだけGOLD/IVORY/MUTEDではなく
## CREATOR_ACCENT/CREATOR_TEXT/CREATOR_MUTEDを使う——Challenge等、他の
## icon()/font_color呼び出しには一切触れない。
func creator_selection(main: RBMCreatorMain) -> void:
	for i in range(main._step_nav_column._rows.size()):
		var item: Dictionary = main._step_nav_column._rows[i]
		var b: Button = item.button
		var current := i+1 == main.current_step
		b.icon = icon("right", CREATOR_ACCENT) if current else null
		b.add_theme_color_override("font_color",CREATOR_TEXT if current else CREATOR_MUTED)
		(item.accent as ColorRect).color = CREATOR_ACCENT if current else Color.TRANSPARENT

func center_exit_dialog(main: RBMCreatorMain) -> void:
	var p: PanelContainer = main._exit_confirm_panel
	var overlay := Control.new()
	overlay.name = "WorldExitDialogOverlay"
	main.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.02,0.03,0.05,0.78)
	overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.reparent(overlay)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.offset_left = -300
	p.offset_top = -122
	p.offset_right = 300
	p.offset_bottom = 122
	## UI再配色パス: このダイアログはCreator画面からしか開けないため、
	## Creator専用のシアンで統一する。
	p.add_theme_stylebox_override("panel", menu_frame(CREATOR_INK, CREATOR_ACCENT, Vector4(28,24,28,24)))
	var col: VBoxContainer = p.find_child("ExitConfirmColumn", true, false)
	col.add_theme_constant_override("separation", 24)
	var title := Label.new()
	title.text = tr("変更内容を保存しますか？")
	title.add_theme_font_size_override("font_size", 24)
	col.add_child(title)
	col.move_child(title, 0)
	var row := (p.find_child("ExitConfirmSaveButton", true, false) as Button).get_parent() as HBoxContainer
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_END
	for b in row.get_children():
		if b is Button: b.size_flags_vertical = Control.SIZE_SHRINK_END
	overlay.visible = p.visible
	p.visibility_changed.connect(func(): overlay.visible = p.visible)
