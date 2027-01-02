class_name RBMTitleBox
extends Control
## 会員証の箱（2026-12-25 ユーザーが決めた称号の一覧）: 手に入れた称号の小さな会員証が15枚並ぶ赤い箱。選んで「会員証につける」。
## まだの称号は暗くて「？？？」。全部倒した時の特別な称号は、右上の横長の札。称号の名前は日本語と英語のどちらでも出せる。
## 寸法は案の絵（640×360 のドット）の2倍。表示と選ぶ所だけ（記録は RBMAuthorRecord、保存は使う側）。
## 箱が2つ以上ある時（RBMAuthorChallenges.BOXES）は「つぎの箱」「まえの箱」が出る。

## 会員証につける（空 = はずす）
signal chosen(id: String)
signal language_chosen(language: String)
signal close_requested

const MetalText := preload("res://src/bossmaker/author/fx/rbm_metal_text.gd")
const M := preload("res://src/bossmaker/challenge/rbm_menu_ui.gd")
const K := RBMDesktop.K
const ART := "res://assets_bossmaker/ui/author/"
const COLUMNS := 5
const CARD_AT := Vector2(38, 74)
const CARD_STEP := Vector2(114, 76)
const CARD_SIZE := Vector2(108, 70)
const PLATE := Rect2(350, 38, 250, 34)
const TAN := Color("c9a35a")
const LIGHT := Color("ffe9a6")

var owned: Array = []
var worn := ""
## 選んでいる言語（"ja"・"en"・空 = 画面の言語と同じ）
var language := ""
var selected := ""
var page := 0
var _cards: Control
var _wear: Button
var _head: RBMMetalText
var _picture: TextureRect
var _sides: Array[Button] = []
var _proof: Label
var _languages: Dictionary = {}

static func create(p_owned: Array, p_worn: String, p_language: String) -> RBMTitleBox:
	var out := RBMTitleBox.new()
	out.owned = p_owned
	out.worn = p_worn
	out.language = p_language
	return out

func _init() -> void:
	name = "TitlePicker"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _ready() -> void:
	selected = worn if not worn.is_empty() else (str(owned[0]) if not owned.is_empty() else "")
	for i in RBMAuthorChallenges.boxes().size():
		if _ids(i).has(selected) or selected == RBMAuthorChallenges.SECRET: # 裏ボスの称号は最後の箱
			page = i
	var picture := TextureRect.new()
	picture.name = "TitleBoxPicture"
	picture.texture = load(ART + "title_box.png")
	picture.position = Vector2(20, 26) * K
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = Vector2(600, 318) * K
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	var head := MetalText.new()
	head.name = "TitleBoxHead"
	head.setup(tr("会員証の箱"), 12, 2)
	_head = head
	_picture = picture
	head.position = Vector2(44, 44) * K
	add_child(head)
	_cards = Control.new()
	_cards.name = "TitleBoxCards"
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards.draw.connect(_draw_count)
	add_child(_cards)
	_proof = Label.new()
	_proof.name = "TitleProof"
	_proof.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_proof.position = Vector2(48, 306) * K
	_proof.size = Vector2(232, 24) * K
	_proof.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_proof.clip_text = true
	_proof.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_proof)
	# 中国語の画面の時だけ、中国語の称号も選べる（日本語・英語の画面では今までどおり2つ）
	var three := TranslationServer.get_locale().begins_with("zh")
	for q: Array in [["zh", "中文", 286.0, 32.0], ["ja", "日本語", 320.0, 42.0], ["en", "EN", 364.0, 28.0]] if three else [["ja", "日本語", 286.0, 48.0], ["en", "English", 336.0, 54.0]]:
		var b := _button("TitleLanguage_%s" % q[0], q[1], Rect2(q[2], 307, q[3], 22))
		b.tooltip_text = tr("称号の言語")
		M.accessible_name(b, "%s %s" % [tr("称号の言語"), q[1]])
		b.pressed.connect(_choose_language.bind(q[0]))
		_languages[q[0]] = b
	_button("TitlePickerCancelButton", tr("とじる"), Rect2(396, 307, 54, 22)).pressed.connect(close_requested.emit)
	_wear = _button("TitleWearButton", "", Rect2(454, 307, 132, 22))
	RBMBlackCard.style_main_button(_wear)
	_wear.pressed.connect(func(): chosen.emit("" if selected == worn else selected))
	if RBMAuthorChallenges.boxes().size() > 1:
		var many := RBMAuthorChallenges.boxes().size()
		var side_w := 90.0 if TranslationServer.get_locale().begins_with("en") else 82.0
		for i in many:
			var front := RBMAuthorChallenges.side(RBMAuthorChallenges.boxes()[i].id) == "front"
			var side := _button("TitleBoxSide%d" % i, tr("銀の称号") if front else tr("金の称号"), Rect2(624 - (many - i) * (side_w + 4), 6, side_w, 19))
			side.pressed.connect(func():
				page = i
				_show_cards())
			_sides.append(side)
	_show_cards()
	focus_selected.call_deferred()

func focus_selected() -> void:
	var c := _card(selected)
	if c != null and is_inside_tree():
		c.grab_focus(true)

func select(id: String) -> void:
	if not owned.has(id):
		return
	selected = id
	_refresh()

## その箱に入っている称号（15枚と、特別な称号。裏ボスの称号は、手に入れた人にだけ最後の箱に出す）
static func _ids(box_index: int) -> Array[String]:
	var b: Dictionary = RBMAuthorChallenges.boxes()[box_index]
	var out: Array[String] = []
	out.append_array(b.ids)
	out.append(b.id)
	return out

func _turn(step: int) -> void:
	page = posmod(page + step, RBMAuthorChallenges.boxes().size())
	_show_cards()

func _button(node_name: String, text: String, r: Rect2) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.position = r.position * K
	b.size = r.size * K
	RBMBlackCard.style_button(b)
	add_child(b)
	return b

func _card(id: String) -> TitleCard:
	return _cards.get_node_or_null("TitleChoice_" + id) as TitleCard

func _show_cards() -> void:
	for c in _cards.get_children():
		_cards.remove_child(c)
		c.queue_free()
	var ids := _ids(page)
	var front := RBMAuthorChallenges.side(RBMAuthorChallenges.boxes()[page].id) == "front"
	_picture.texture = load(ART + ("front_title_box.png" if front else "title_box.png"))
	_head.as_silver(front)
	for i in _sides.size():
		RBMBlackCard.style_button(_sides[i])
		if i == page:
			RBMBlackCard.style_main_button(_sides[i])
	for i in ids.size():
		var id := ids[i]
		if RBMAuthorChallenges.is_special(id):
			_add_card(id, PLATE)
		else:
			_add_card(id, Rect2(CARD_AT + Vector2(i % COLUMNS, i / COLUMNS) * CARD_STEP, CARD_SIZE))
	if owned.has(RBMAuthorChallenges.SECRET) and page == RBMAuthorChallenges.boxes().size() - 1:
		# 裏ボスの称号（見た目は仮: 特別な札を半分ずつ並べる）
		var special := _card(ids[-1])
		special.place(Rect2(PLATE.position, Vector2(123, PLATE.size.y)))
		_add_card(RBMAuthorChallenges.SECRET, Rect2(PLATE.position + Vector2(127, 0), Vector2(123, PLATE.size.y)))
	_refresh()

func _add_card(id: String, area: Rect2) -> void:
	var c := TitleCard.new()
	c.name = "TitleChoice_" + id
	c.id = id
	c.has_title = owned.has(id)
	c.place(area)
	c.focus_entered.connect(select.bind(id))
	c.pressed.connect(func():
		select(id)
		if c.by_key:
			_wear.grab_focus())
	_cards.add_child(c)

func _choose_language(to: String) -> void:
	language = to
	_refresh()
	language_chosen.emit(to)

func _refresh() -> void:
	var now := RBMAuthorChallenges.title_language(language)
	for c: TitleCard in _cards.get_children():
		c.show_title(RBMAuthorChallenges.title(c.id, now) if c.has_title else tr("？？？"), c.id == selected, c.id == worn)
	for l: String in _languages:
		var b := _languages[l] as Button
		RBMBlackCard.style_button(b)
		if l == now:
			RBMBlackCard.style_main_button(b)
	var proof := RBMAuthorChallenges.title_proof(selected) if not selected.is_empty() else ""
	RBMDesktop.style_label(_proof, Color("e8d6b0"), false, RBMDesktop.font_regular().get_string_size(proof, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x > _proof.size.x)
	_proof.text = proof
	_wear.disabled = selected.is_empty()
	_wear.text = tr("はずす") if selected == worn and not worn.is_empty() else tr("会員証につける")
	_cards.queue_redraw()

func _draw() -> void:
	RBMDesktop.rect(self, 0, 0, 640, 360, Color(0.02, 0.012, 0.02, 0.62))
	RBMDesktop.rect(self, 26, 34, 600, 318, Color(0, 0, 0, 0.35))

## 手に入れた数（赤い箱の絵より手前に出すので、札の入れ物に描く）
func _draw_count() -> void:
	var ids := _ids(page).filter(func(id: String) -> bool: return not RBMAuthorChallenges.is_special(id))
	var have := ids.filter(func(id: String) -> bool: return owned.has(id)).size()
	var caption := tr("手に入れた数")
	RBMDesktop.draw_text(_cards, 210, 54, caption, 12, TAN)
	RBMDesktop.draw_text(_cards, 216 + RBMDesktop.text_width(caption), 54, "%d / %d" % [have, ids.size()], 12, LIGHT, true)

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_requested.emit()

## 小さな会員証（108×70。特別な称号は 250×34 の札）
class TitleCard:
	extends Button
	var id := ""
	var has_title := false
	var chosen := false
	var wearing := false
	var title := ""
	var by_key := false
	var _texture: Texture2D

	func _init() -> void:
		gui_input.connect(func(event: InputEvent): by_key = event.is_action("ui_accept"))
		var none := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, none)
		for s in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
			s.connect(queue_redraw)

	func place(area: Rect2) -> void:
		position = area.position * RBMDesktop.K
		size = area.size * RBMDesktop.K
		disabled = not has_title
		focus_mode = Control.FOCUS_ALL if has_title else Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if has_title else Control.CURSOR_ARROW
		var kind := id if ResourceLoader.exists(ART + "mini_%s.png" % id) else "fleece"
		_texture = load(ART + "mini_%s%s.png" % [kind, "" if has_title else "_d"])

	func show_title(p_title: String, p_chosen: bool, p_wearing: bool) -> void:
		title = p_title
		chosen = p_chosen
		wearing = p_wearing
		tooltip_text = title
		M.accessible_name(self, title)
		queue_redraw()

	func _draw() -> void:
		var z := size / RBMDesktop.K
		var up := 1.0 if is_hovered() and has_title else 0.0
		RBMDesktop.rect(self, 3, 4, z.x, z.y, Color(0, 0, 0, 0.35))
		if _texture.get_width() > z.x:  # 横長の札を短く使う時（左右の端だけ）
			var half := z.x / 2.0
			draw_texture_rect_region(_texture, Rect2(0, -up * RBMDesktop.K, half * RBMDesktop.K, size.y), Rect2(0, 0, half, z.y))
			draw_texture_rect_region(_texture, Rect2(half * RBMDesktop.K, -up * RBMDesktop.K, half * RBMDesktop.K, size.y), Rect2(_texture.get_width() - half, 0, half, z.y))
		else:
			draw_texture_rect(_texture, Rect2(Vector2(0, -up * RBMDesktop.K), size), false)
		var plate := z.y < 50.0
		var y := (roundf(z.y / 2.0) - 6.0 if plate else 51.0) - up
		var room := z.x - (20.0 if plate else 4.0)
		var bold := plate and has_title
		var small := RBMDesktop.font_for(12, bold).get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12 * RBMDesktop.K).x > room * RBMDesktop.K
		var shown := RBMDesktop.fit_text(title, room, 10) if small else title
		var px := 10 if small else 12
		var ink := (Color("eef3fa") if RBMAuthorChallenges.is_silver(id) else Color("ffe9a6")) if has_title else Color("4d4449")
		if has_title:
			RBMDesktop.draw_text(self, 1, y + 1 + (1 if small else 0), shown, px, Color(0, 0, 0, 0.6), bold, HORIZONTAL_ALIGNMENT_CENTER, z.x)
		RBMDesktop.draw_text(self, 0, y + (1 if small else 0), shown, px, ink, bold, HORIZONTAL_ALIGNMENT_CENTER, z.x)
		if wearing:  # つけている印
			RBMDesktop.disc(self, z.x - 9.0, 9.0 - up, 4.0, Color("2a1206"))
			RBMDesktop.disc(self, z.x - 9.0, 9.0 - up, 3.0, Color("ffe9a6"))
		if chosen:
			var c := Color("fff3c0")
			for s: Array in [[-3.0, -3.0, 1, 1], [z.x + 3.0, -3.0, -1, 1], [-3.0, z.y + 3.0, 1, -1], [z.x + 3.0, z.y + 3.0, -1, -1]]:
				RBMDesktop.rect(self, s[0] - (0.0 if s[2] > 0 else 9.0), s[1] - (0.0 if s[3] > 0 else 2.0), 9, 2, c)
				RBMDesktop.rect(self, s[0] - (0.0 if s[2] > 0 else 2.0), s[1] - (0.0 if s[3] > 0 else 9.0), 2, 9, c)
