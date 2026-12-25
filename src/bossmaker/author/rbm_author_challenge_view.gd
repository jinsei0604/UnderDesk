class_name RBMAuthorChallengeView
extends Control
## HAMALからの挑戦状の画面（見た目だけ。2026-12-25 ユーザーが「挑戦状の画面はこれでOK」と決めた案A「黒い箱」）。
## 左 = 金のカセットが15本入った黒い箱、右 = 選んだ1本に添えられた手紙（RBMAuthorLetter）。
## 倒すと、カセットに「撃破」の判子が押され、手紙のリボンが金になり、「この称号をつける」が出る。
## 寸法は案の絵（640×360 のドット）の2倍。机と箱・手紙の紙・リボン・封蝋は、先に描いておいた絵（assets_bossmaker/ui/author/）。
## 箱が2つ以上ある時（RBMAuthorChallenges.BOXES）は、上の帯に「つぎの箱」「まえの箱」が出る。
##
## 使うのは下の4つの合図と、show_state()・select()・selected・cassette()・letter・celebrate() だけ。戦闘・記録・称号の処理はここには無い。

## 「このカセットで挑戦する」を押した
signal challenge_requested(id: String)
## 「この称号をつける」を押した
signal title_requested(id: String)
## 「とじる」を押した
signal close_requested
## 選んでいるカセットが変わった
signal selection_changed(id: String)

const M := preload("res://src/bossmaker/challenge/rbm_menu_ui.gd")
const Letter := preload("res://src/bossmaker/author/rbm_author_letter.gd")
const K := RBMDesktop.K
const ART := "res://assets_bossmaker/ui/author/"
## 箱の中の1本目の場所と間（ドット）
const SLOT_AT := Vector2(30, 76)
const SLOT_STEP := Vector2(64, 88)
const COLUMNS := 5
## 裏ボスの1本を置く所（箱の底のまん中。見た目は仮）
const SECRET_SLOT := 7
## 手紙の紙
const LETTER_AT := Vector2(376, 28)
const GOLD := Color("e9bd4a")
const GOLD_LIGHT := Color("ffe59a")
const GOLD_DARK := Color("5e3f0c")
const TAN := Color("c8ab72")
const VELVET_DARK := Color("36070f")

var selected := ""
var entries: Array[Dictionary] = []
var cleared: Array[String] = []
var worn := ""
## 右の手紙
var letter: RBMAuthorLetter
var bar: RBMDesktopParts.Bar
var _slots: Dictionary = {}
var _head: Control
var _close: Button
var _previous: Button
var _next: Button
## 「箱の底」と「箱」を行き来するボタン（裏ボスに挑戦できる人にだけ出る）
var _under: Button

func _init() -> void:
	name = "AuthorChallengeView"
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_meta("world_skip", true)
	set_meta("desktop_skip", true)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()

## 出す物を渡す。p_entries: RBMAuthorRecord.entries()、p_cleared: 倒した id、p_worn: つけている称号の id（空＝なし）。
func show_state(p_entries: Array[Dictionary], p_cleared: Array[String], p_worn: String) -> void:
	entries = p_entries
	cleared = p_cleared
	worn = p_worn
	for e in entries:
		var slot: Slot = _slots.get(e.id)
		if slot == null:
			slot = _add_slot(e)
		slot.setup(e, cleared.has(e.id))
	if _entry(selected).is_empty() and not entries.is_empty():
		selected = str(_first_unbeaten().id)
	_refresh_selection()

## 1本を選ぶ（右の手紙が替わる）。
func select(id: String) -> void:
	if id == selected or _entry(id).is_empty():
		return
	selected = id
	_refresh_selection()
	selection_changed.emit(id)

## 選んでいるカセットのボタンへフォーカスを置く（shown = 枠を見せるか）。
func focus_selected(shown := false) -> void:
	if _slots.has(selected):
		(_slots[selected] as Slot).grab_focus(not shown)

## 挑戦の入りの演出で、テレビへ飛んでいくカセット。
func cassette() -> RBMCassette:
	return letter.cart

## 初めて倒した後に戻ってきた時: 判子が押されて、番号の札が金になり、倒した数が増える（右の手紙の中身は替えない）。
func celebrate(id: String) -> void:
	select(id)
	if not cleared.has(id):
		cleared.append(id)
	if _slots.has(id):
		(_slots[id] as Slot).setup(_entry(id), true)
		(_slots[id] as Slot).stamp.press()
	letter.stamp.press()
	_head.queue_redraw()

## 箱の1本（演出が使う）。
func slot(id: String) -> Control:
	return _slots.get(id)

func _entry(id: String) -> Dictionary:
	for e in entries:
		if e.id == id:
			return e
	return {}

func _is_secret(id: String) -> bool:
	return bool(_entry(id).get("secret", false))

## 箱の中の、まだ倒していない最初の1本（全部倒していれば最後の1本）。box が空なら全部の箱から。裏ボスは入れない。
func _first_unbeaten(box := "") -> Dictionary:
	var last := {}
	for e in entries:
		if e.secret or (not box.is_empty() and e.box != box):
			continue
		last = e
		if not cleared.has(e.id):
			break
	return last

## 今見えている箱の、倒した数と全部の数（裏ボスは数えない）。
func counts() -> Vector2i:
	var box := str(_entry(selected).get("box", ""))
	var out := Vector2i.ZERO
	for e in entries:
		if not e.secret and (box.is_empty() or e.box == box):
			out += Vector2i(1 if cleared.has(e.id) else 0, 1)
	return out

## 前後の箱の id（step = -1・1。無ければ空）。
func _box_beside(step: int) -> String:
	var ids: Array = RBMAuthorChallenges.boxes().map(func(b: Dictionary) -> String: return b.id)
	var at := ids.find(_entry(selected).get("box", ""))
	return str(ids[at + step]) if at >= 0 and at + step >= 0 and at + step < ids.size() else ""

# ---------------------------------------------------------------------------
# 作る

func _build() -> void:
	var desk := TextureRect.new()
	desk.name = "AuthorDesk"
	desk.texture = load(ART + "desk.png")
	desk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	desk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(desk)
	bar = RBMDesktopParts.Bar.new()
	bar.name = "AuthorBar"
	bar.title = tr("HAMALからの挑戦状")
	bar.home_style = true
	add_child(bar)
	_close = _menu("AuthorCloseButton", tr("とじる"), close_requested.emit)
	_previous = _menu("AuthorPreviousBoxButton", tr("まえの箱"), _open_box.bind(-1))
	_next = _menu("AuthorNextBoxButton", tr("つぎの箱"), _open_box.bind(1))
	_under = _menu("AuthorUnderButton", tr("箱の底を見る"), func(): select(str(_first_unbeaten().id) if _is_secret(selected) else RBMAuthorChallenges.SECRET))
	_head = Control.new()
	_head.name = "AuthorBoxHead"
	_head.size = Vector2(1280, 720)
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.draw.connect(_draw_head)
	add_child(_head)
	letter = Letter.new()
	letter.position = LETTER_AT * K
	letter.challenge_pressed.connect(func(): challenge_requested.emit(selected))
	letter.title_pressed.connect(func(): title_requested.emit(selected))
	add_child(letter)

func _menu(node_name: String, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.pressed.connect(action)
	bar.add_menu(b)
	return b

func _open_box(step: int) -> void:
	var box := _box_beside(step)
	if not box.is_empty():
		select(str(_first_unbeaten(box).id))

func _add_slot(e: Dictionary) -> Slot:
	var i: int = SECRET_SLOT if e.secret else (RBMAuthorChallenges.box(e.box).ids as Array).find(e.id)
	var added := Slot.new()
	added.name = "AuthorSlot_%s" % e.id
	added.position = (SLOT_AT + Vector2(i % COLUMNS, i / COLUMNS) * SLOT_STEP - Vector2(2, 6)) * K
	add_child(added)
	move_child(added, letter.get_index()) # 手紙はいつも箱のカセットより手前
	_slots[e.id] = added
	added.focus_entered.connect(select.bind(e.id))
	added.pressed.connect(func():
		select(e.id)
		# キーボードの決定なら、そのまま「挑戦する」へ進める（マウスは選ぶだけ）
		if added.by_key:
			letter.challenge.grab_focus())
	return added

func _refresh_selection() -> void:
	var e := _entry(selected)
	if e.is_empty():
		return
	for other in entries:
		var s := _slots[other.id] as Slot
		s.chosen = other.id == selected
		s.visible = other.secret == e.secret and other.box == e.box # 裏ボスは箱の底（15本とは別の段）
	_previous.visible = not e.secret and not _box_beside(-1).is_empty()
	_next.visible = not e.secret and not _box_beside(1).is_empty()
	_under.visible = bool(entries[-1].secret)
	_under.text = tr("箱にもどる") if e.secret else tr("箱の底を見る")
	letter.show_entry(e, cleared.has(selected), worn)
	_head.queue_redraw()

func _draw_head() -> void:
	var title := tr("HAMALからの挑戦状")
	var big := RBMDesktop.text_width(title) * 2 <= 210
	RBMDesktop.draw_text(_head, 30, 38 if big else 41, title, 24 if big else 18, GOLD, true, HORIZONTAL_ALIGNMENT_LEFT, -1.0, GOLD_DARK, 1)
	# 倒した数（右の真鍮の角の手前にそろえる）
	var caption := tr("倒した数")
	var beaten := counts()
	var total := "/ %d" % beaten.y
	var x := 342.0 - RBMDesktop.text_width(total)
	RBMDesktop.draw_text(_head, x, 43, total, 12, TAN, true)
	var count := str(beaten.x)
	x -= RBMDesktop.dots_width(count, 2) + 5.0
	RBMDesktop.draw_dots(_head, x, 39, count, GOLD_LIGHT, 2)
	x -= RBMDesktop.font_small().get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x / K + 7.0
	RBMDesktop.draw_text(_head, x, 44, caption, 10, TAN)

# ---------------------------------------------------------------------------
# 部品

## 箱の中の1本（カセット・番号の札・判子）。選んでいる物は少し持ち上がって金の枠が付く。
class Slot:
	extends Button
	var number := 0
	var beaten := false
	var chosen := false:
		set(v):
			chosen = v
			z_index = 1 if v else 0
			_place()
	var cart: RBMCassette
	var stamp: RBMAuthorLetter.Stamp
	## 今の操作がキーボード・パッドの決定か（押された合図の前に、もとの入力を見ておく）
	var by_key := false

	func _init() -> void:
		gui_input.connect(func(event: InputEvent): by_key = event.is_action("ui_accept"))
		size = Vector2(64, 83) * RBMDesktop.K
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var none := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, none)
		cart = RBMCassette.new().setup("", "", "AUTHOR", 26)
		add_child(cart)
		stamp = RBMAuthorLetter.Stamp.new()
		stamp.small = true
		stamp.position = Vector2(47, 14) * RBMDesktop.K
		add_child(stamp)
		for s in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
			s.connect(_place)

	func setup(e: Dictionary, p_beaten: bool) -> void:
		number = e.number
		beaten = p_beaten
		cart.boss_id = e.boss
		cart.boss_name = e.name
		stamp.visible = beaten
		M.accessible_name(self, "%d %s" % [number, e.name])
		tooltip_text = e.name
		_place()

	func _place() -> void:
		var up := 3.0 if chosen else (1.0 if is_hovered() else 0.0)
		cart.position = Vector2(2, 6.0 - up) * RBMDesktop.K
		cart.show_shadow = not chosen
		queue_redraw()

	func _draw() -> void:
		if chosen:
			RBMDesktop.round_rect(self, -2, 0, 68, 66, RBMDesktop.BLUE.lightened(0.45) if has_focus(true) else GOLD_LIGHT, 2)
			RBMDesktop.round_rect(self, -1, 1, 66, 64, VELVET_DARK, 2)
		RBMDesktop.round_rect(self, 1, 68, 62, 14, Color("c99526") if beaten else Color("3b2a1c"), 1)
		RBMDesktop.rect(self, 2, 68, 60, 1, Color("f5d983") if beaten else Color("5b4430"))
		var text := "%02d" % number
		RBMDesktop.draw_dots(self, 32.0 - roundf(RBMDesktop.dots_width(text) / 2.0), 72, text, Color("3a2606") if beaten else Color("a98a58"))
