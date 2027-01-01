class_name RBMCreatorTopChoice
extends Control
## ボス作成の入口の2枚の札（2026-12-21 ユーザー決定「パソコンとカセットの世界」の試作 01）。
## 左=新しいボス戦を作る（緑の作業台に空のカセットとペン）、右=保存したボス戦を編集（木の棚に保存したカセット）。
## 札の全体が押せる Button。札の下にボタンの面（作りはじめる・一覧を開く）。マウスを重ねた札は縁と面が明るくなる。

const AREA_SIZE := Vector2(1200, 564)
const GAP := 40.0
const CARD_SIZE := Vector2(580, 564)
const ART_RECT := Rect2(20, 20, 540, 328)
const NONE := -1
const OUTSIDE := Vector2(-100000, -100000)
const SHELF_SLOTS := 6

## ボタンの面（札の中の「作りはじめる」など）。押すのは札そのもの。lit=1 で明るい面。
class CtaFace:
	extends Control
	var kind := "main"
	var lit := 0.0:
		set(v):
			lit = v
			queue_redraw()
	var label: Label
	func _init(p_kind: String, text: String) -> void:
		name = "CtaStrip"
		kind = p_kind
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		label = Label.new()
		label.name = "CtaLabel"
		label.text = text
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.offset_bottom = -4
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font", RBMDesktop.font_bold())
		label.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
		label.add_theme_color_override("font_color", (RBMDesktop.BUTTON_KINDS[kind] as Array)[3])
		label.set_meta("desktop_styles", true)
		add_child(label)
		label.resized.connect(queue_redraw)
	func _draw() -> void:
		draw_style_box(RBMDesktop.button_box(kind, "hover" if lit > 0.5 else "normal"), Rect2(Vector2.ZERO, size))
		var tw := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x
		var x := (size.x + tw) / 2.0 + 10.0
		RBMDesktop.draw_icon(self, "R", roundf(x / RBMDesktop.K), roundf((size.y / 2.0 - 9.0) / RBMDesktop.K), (RBMDesktop.BUTTON_KINDS[kind] as Array)[3])

## 札（紙の板）。上に絵、題、説明2行、ボタンの面。
class Card:
	extends Button
	var primary := false
	var glow := 0.0
	var art: Control
	var title_label: Label
	var description_label: Label
	var detail_label: Label
	var cta: CtaFace

	func setup(is_primary: bool, title: String, description: String, art_node: Control, cta_text: String) -> void:
		primary = is_primary
		text = ""
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_meta("desktop_styles", true)
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		RBMMenuUi.accessible_name(self, title)
		size = CARD_SIZE
		art = art_node
		art.name = "Art"
		art.position = ART_RECT.position
		art.size = ART_RECT.size
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(art)
		title_label = _label("TitleLabel", title, Rect2(28, 360, 524, 60), RBMDesktop.font_bold(), RBMDesktop.SIZE_BIG, RBMDesktop.INK)
		if RBMDesktop.font_bold().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_BIG).x > title_label.size.x:
			title_label.add_theme_font_size_override("font_size", RBMDesktop.SIZE_MID)
		description_label = _label("DescriptionLabel", description, Rect2(28, 424, 524, 32), RBMDesktop.font_regular(), RBMDesktop.SIZE, RBMDesktop.GRAY)
		detail_label = _label("DetailLabel", "", Rect2(28, 456, 524, 32), RBMDesktop.font_regular(), RBMDesktop.SIZE, RBMDesktop.GRAY)
		cta = CtaFace.new("main" if is_primary else "blue", cta_text)
		cta.position = Vector2(28, 500)
		cta.size = Vector2(524, 48)
		add_child(cta)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _label(node_name: String, value: String, rect: Rect2, font: Font, font_px: int, color: Color) -> Label:
		var l := Label.new()
		l.name = node_name
		l.clip_text = true
		l.position = rect.position
		l.size = rect.size
		# 字は大きさを決めた後に入れる（先に入れると、既定の字体の文字の幅まで枠が広がったまま固まる）
		l.text = value
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", font_px)
		l.add_theme_color_override("font_color", color)
		l.set_meta("desktop_styles", true)
		add_child(l)
		return l

	func set_glow(value: float) -> void:
		glow = value
		cta.lit = value
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(Rect2(r.position + Vector2(6, 8), r.size), Color(0, 0, 0, 0.22))
		draw_style_box(RBMDesktop.paper_box(0.0, RBMDesktop.PAPER_HI if glow > 0.5 else RBMDesktop.PAPER), r)
		if glow > 0.0:
			var c: Color = (RBMDesktop.BUTTON_KINDS["main" if primary else "blue"] as Array)[2]
			draw_rect(r.grow(-3), Color(c, glow), false, 4.0)

## 左の絵: 緑の作業台（格子）に、まだ何も貼っていないカセットとペン。
class NewArt:
	extends Control
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var cart := RBMCassette.new().setup("", "", "SIMPLE", 75)
		cart.position = Vector2(100, 8)
		add_child(cart)
		var pen := PenMark.new()
		pen.position = Vector2(244, 120)
		add_child(pen)
	func _draw() -> void:
		var w := size.x / RBMDesktop.K
		var h := size.y / RBMDesktop.K
		RBMDesktop.rect(self, 0, 0, w, h, Color("5f8f7c"))
		var seed := 7
		for i in int(w * h / 90.0):
			seed = (seed * 1103515245 + 12345) & 0x7fffffff
			var sx := float(seed % int(w - 4.0))
			seed = (seed * 1103515245 + 12345) & 0x7fffffff
			var sy := float(seed % int(h))
			RBMDesktop.rect(self, sx, sy, 1 + (seed >> 8) % 4, 1, Color("57846f") if (seed >> 4) % 2 == 0 else Color("6a9a86"))
		var x := 14.0
		while x < w:
			RBMDesktop.rect(self, x, 0, 1, h, Color("6f9d8a"))
			x += 14.0
		var y := 14.0
		while y < h:
			RBMDesktop.rect(self, 0, y, w, 1, Color("6f9d8a"))
			y += 14.0

class PenMark:
	extends Control
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		RBMDesktop.draw_icon(self, "pen", 0, 0, RBMDesktop.INK, 3, Color("e2a52c"), Color("e8c79a"))

## 右の絵: 木の棚に、最近直したカセット（最大6本、上の段から）。
class ShelfArt:
	extends Control
	var _carts: Array[RBMCassette] = []
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		for i in SHELF_SLOTS:
			var cart := RBMCassette.new()
			cart.cart_size = 36
			cart.position = Vector2((6 + (i % 3) * 88) * RBMDesktop.K, (5 + (i / 3) * 80) * RBMDesktop.K)
			cart.visible = false
			add_child(cart)
			_carts.append(cart)
	func set_entries(entries: Array) -> void:
		for i in SHELF_SLOTS:
			var cart := _carts[i]
			cart.visible = i < entries.size()
			if cart.visible:
				var e: Dictionary = entries[i]
				cart.boss_id = RBMVisualAssets.boss_asset(str(e.get("appearance_id", "")))
				cart.boss_name = str(e.get("boss_name", ""))
				cart.mode = "HARDCORE" if str(e.get("creator_mode", "")) == RBMCreatorDraft.CREATOR_MODE_ADVANCED else "SIMPLE"
	func _draw() -> void:
		var w := size.x / RBMDesktop.K
		var h := size.y / RBMDesktop.K
		RBMDesktop.rect(self, 0, 0, w, h, Color("6b4a32"))
		var seed := 9
		var py := 0.0
		var row := 0
		while py < h:
			var ph := minf(54.0, h - py)
			RBMDesktop.rect(self, 0, py, w, 1, Color("80593f"))
			for i in int(w * ph / 90.0):
				seed = (seed * 1103515245 + 12345) & 0x7fffffff
				var gx := float(seed % int(w))
				seed = (seed * 1103515245 + 12345) & 0x7fffffff
				var gy := py + 2.0 + float(seed % int(maxf(1.0, ph - 4.0)))
				var gw := 8.0 + float((seed >> 6) % 40)
				RBMDesktop.rect(self, gx, gy, minf(gw, w - gx), 1, Color("573a26") if (seed >> 3) % 5 < 3 else Color("80593f"))
			RBMDesktop.rect(self, 0, py + ph - 1, w, 1, Color("2e1f14"))
			var jx := float((row * 137 + 60) % int(w))
			RBMDesktop.rect(self, jx, py, 1, ph, Color("2e1f14"))
			RBMDesktop.rect(self, jx + 1, py, 1, ph, Color("80593f"))
			py += 54.0
			row += 1
		RBMDesktop.rect(self, 0, 0, w, h, Color(24 / 255.0, 12 / 255.0, 6 / 255.0, 0.35))
		for sy in [80.0, 160.0]:
			RBMDesktop.rect(self, 0, sy, w, 4, Color("8a6040"))
			RBMDesktop.rect(self, 0, sy, w, 1, Color("b5835a"))

var new_card: Card
var edit_card: Card
var selected := NONE
var _pointer := OUTSIDE
var _shelf: ShelfArt
## 保存したボス戦の数の文（編集の札の説明の1行目・2行目）
var _count_label: Label
var _last_label: Label

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = AREA_SIZE

func _ready() -> void:
	new_card = Card.new()
	new_card.name = "NewBossButton"
	add_child(new_card)
	new_card.setup(true, tr("新しいボス戦を作る"), tr("空のカセットに、ボスを組み込みます。"), NewArt.new(), tr("作りはじめる"))
	new_card.detail_label.text = tr("SIMPLE と HARDCORE から選べます。") if RBMEdition.allows_creator_mode(RBMCreatorDraft.CREATOR_MODE_ADVANCED) else tr("SIMPLE で作れます。")  # 体験版で作れるのは SIMPLE だけ
	new_card.detail_label.name = "ModeNoteLabel"

	_shelf = ShelfArt.new()
	edit_card = Card.new()
	edit_card.name = "EditSavedBossButton"
	add_child(edit_card)
	edit_card.setup(false, tr("保存したボス戦を編集"), "", _shelf, tr("一覧を開く"))
	_count_label = edit_card.description_label
	_count_label.name = "SavedCountLabel"
	_last_label = edit_card.detail_label
	_last_label.name = "SavedLastEditedLabel"
	edit_card.position = Vector2(CARD_SIZE.x + GAP, 0)
	set_counts({})

	for i in range(2):
		var card: Card = [new_card, edit_card][i]
		card.focus_entered.connect(select.bind(i))
		card.focus_exited.connect(_on_card_focus_exited, CONNECT_DEFERRED)
	visibility_changed.connect(_on_visibility_changed)
	set_process_input(is_visible_in_tree())

## 保存したボス戦の数と、最近直したカセット（_counts_of の結果: total・recent・last_name・last_unix_time）。
func set_counts(counts: Dictionary) -> void:
	var total := int(counts.get("total", 0))
	_shelf.set_entries(counts.get("recent", []))
	if total == 0:
		_count_label.text = tr("保存したボス戦はまだありません。")
		_last_label.text = tr("作ったカセットはここに並びます。")
		return
	_count_label.text = RBMPlural.fix(tr("カセットが %d本 あります。") % total)
	var last_name := str(counts.get("last_name", ""))
	var when := int(counts.get("last_unix_time", 0))
	if last_name == "" or when <= 0:
		_last_label.text = ""
		return
	var d := Time.get_datetime_dict_from_unix_time(when + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)
	var format := tr("最後に直したのは「%s」 %d/%d")
	_last_label.text = format % [last_name, int(d.month), int(d.day)]
	# 長い名前は名前の終わりを「…」にして、日付まで1行に収める（枠の幅で切ると、日付の方が消える）
	var font := _last_label.get_theme_font("font")
	var font_size := _last_label.get_theme_font_size("font_size")
	while last_name.length() > 1 and font.get_string_size(_last_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > _last_label.size.x:
		last_name = last_name.left(last_name.length() - 1)
		_last_label.text = format % [last_name.strip_edges(false, true) + "…", int(d.month), int(d.day)]

## 札を明るくする（マウスを重ねた・キーボードで選んだ札）。
func select(index: int, _instant: bool = false) -> void:
	selected = index
	if new_card == null:
		return
	new_card.set_glow(1.0 if index == 0 else 0.0)
	edit_card.set_glow(1.0 if index == 1 else 0.0)

func _focused_card() -> int:
	if new_card.has_focus():
		return 0
	if edit_card.has_focus():
		return 1
	return NONE

func _card_at(at: Vector2) -> int:
	if new_card.get_global_rect().has_point(at):
		return 0
	if edit_card.get_global_rect().has_point(at):
		return 1
	return NONE

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		pointer_moved((event as InputEventMouseMotion).position)

func pointer_moved(at: Vector2) -> void:
	_pointer = at
	var hit := _card_at(at)
	select(hit if hit != NONE else _focused_card())

func _on_card_focus_exited() -> void:
	if _focused_card() != NONE:
		return
	select(_card_at(_pointer))

func _on_visibility_changed() -> void:
	set_process_input(is_visible_in_tree())
	if not is_visible_in_tree():
		_pointer = OUTSIDE
		select(NONE, true)
