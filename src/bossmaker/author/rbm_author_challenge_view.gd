class_name RBMAuthorChallengeView
extends Control
## HAMALからの挑戦状の画面（見た目だけ。2026-12-25 ユーザーが「挑戦状の画面はこれでOK」と決めた案A「黒い箱」）。
## 左 = 金のカセットが15本入った黒い箱、右 = 選んだ1本に添えられた手紙（RBMAuthorLetter）。
## 倒すと、カセットに「撃破」の判子が押され、手紙のリボンが金になり、「この称号をつける」が出る。
## 寸法は案の絵（640×360 のドット）の2倍。机と箱・手紙の紙・リボン・封蝋は、先に描いておいた絵（assets_bossmaker/ui/author/）。
## 上の帯の「表の箱」「裏の箱」で箱を入れ替える。鍵がかかっている箱のボタンには錠前の印がつく。
##
## 使うのは下の5つの合図と、show_state()・select()・selected・cassette()・letter・celebrate() だけ。戦闘・記録・称号の処理はここには無い。

## 「このカセットで挑戦する」を押した
signal challenge_requested(id: String)
## 「この称号をつける」を押した
signal title_requested(id: String)
## 「とじる」を押した
signal close_requested
## 選んでいるカセットが変わった
signal selection_changed(id: String)
## 鍵が届いている箱のボタンを押した（ここで初めて錠前を開ける。勝手には開けない・2027-01-02 ユーザーの決定）
signal unlock_requested(box_id: String)

const M := preload("res://src/bossmaker/challenge/rbm_menu_ui.gd")
const Letter := preload("res://src/bossmaker/author/rbm_author_letter.gd")
const Ledger := preload("res://src/bossmaker/author/rbm_letter_ledger.gd")
const LockedPaper := preload("res://src/bossmaker/author/rbm_letter_locked.gd")
const PaperTurn := preload("res://src/bossmaker/author/fx/rbm_paper_turn_fx.gd")
const BoxSlide := preload("res://src/bossmaker/author/fx/rbm_box_slide_fx.gd")
const BoxUnlock := preload("res://src/bossmaker/author/fx/rbm_box_unlock_fx.gd")
const K := RBMDesktop.K
const ART := "res://assets_bossmaker/ui/author/"
## 箱の中の1本目の場所と間（ドット）
const SLOT_AT := Vector2(30, 76)
const SLOT_STEP := Vector2(64, 88)
const COLUMNS := 5
## 裏ボスの1本を置く所（箱の底のまん中。見た目は仮）
const SECRET_SLOT := 7
## 手紙の紙
const LETTER_AT := Vector2(376, 32)
## 箱の絵の場所
const BOX_AT := Rect2(12, 26, 352, 322)
const SILVER := Color("d3dbe6")
const SILVER_LIGHT := Color("f4f8fc")
const SILVER_DARK := Color("1c2233")
const STEEL := Color("9aa6ba")
const NAVY_DARK := Color("070d22")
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
## 手紙の裏の名簿と、鍵のかかった箱の紙
var ledger: Ledger
var locked_paper: LockedPaper
## 名簿の中身をもらう関数（RBMLetterLedger.source）と、倒した人の数をもらう関数（(id) -> 人数。わからない時は -1）
var ledger_source: Callable
var total_source: Callable
var _tabs: Array[PaperTab] = []
var _cases: Dictionary = {}
var _sides: Dictionary = {}
## 鍵が届いていて、まだ開けていない箱の id（無ければ空）
var waiting := ""
## 鍵のかかった箱を見ている時の、その箱の id
var _locked := ""
## 鍵を開ける演出の間（手紙・名簿の見出しの札は、終わってから出す）
var _unlocking := false
var _slots: Dictionary = {}
var _close: Button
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

## 出す物を渡す。p_entries: RBMAuthorRecord.entries()、p_cleared: 倒した id、p_worn: つけている称号の id（空＝なし）、
## p_waiting: 鍵が届いていて、まだ開けていない箱の id（空＝なし）。
func show_state(p_entries: Array[Dictionary], p_cleared: Array[String], p_worn: String, p_waiting := "") -> void:
	entries = p_entries
	cleared = p_cleared
	worn = p_worn
	waiting = p_waiting
	for e in entries:
		var slot: Slot = _slots.get(e.id)
		if slot == null:
			slot = _add_slot(e)
		slot.setup(e, cleared.has(e.id))
	for b in RBMAuthorChallenges.boxes():
		_case(b.id)
	if not _locked.is_empty() and RBMAuthorChallenges.box_open(_locked, cleared):
		_locked = ""
	if not entries.is_empty() and (_entry(selected).is_empty() or _shut(str(_entry(selected).box))):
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
	_redraw_heads()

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

## その箱に、まだ鍵がかかっているか（鍵が届いていても、開けるまでは）。
func _shut(box_id: String) -> bool:
	return not RBMAuthorChallenges.box_open(box_id, cleared) or (not waiting.is_empty() and box_id == waiting)

## 箱の中の、まだ倒していない最初の1本（全部倒していれば最後の1本）。box が空なら、開いている全部の箱から。裏ボスは入れない。
func _first_unbeaten(box := "") -> Dictionary:
	var last := {}
	for e in entries:
		if e.secret or (_shut(str(e.box)) if box.is_empty() else e.box != box):
			continue
		last = e
		if not cleared.has(e.id):
			break
	return last

## 今見えている箱の、倒した数と全部の数（裏ボスは数えない）。
func counts() -> Vector2i:
	var box := shown_box()
	var out := Vector2i.ZERO
	for e in entries:
		if not e.secret and (box.is_empty() or e.box == box):
			out += Vector2i(1 if cleared.has(e.id) else 0, 1)
	return out

## 今見えている箱の id（裏ボスは、最後の箱の底に入っている）。
func shown_box() -> String:
	if not _locked.is_empty():
		return _locked
	var box := str(_entry(selected).get("box", ""))
	return box if not box.is_empty() else str(RBMAuthorChallenges.boxes()[-1].id)

## 「表の箱」「裏の箱」のボタン。鍵が届いている箱なら、錠前を開ける所から（RBMAuthorChallengeEntry が unlock_box を呼ぶ）。
func _on_side(box_id: String) -> void:
	if not waiting.is_empty() and box_id == waiting:
		unlock_requested.emit(box_id)
	else:
		open_box(box_id)

## 箱を入れ替える。鍵がかかっている箱は、ふたが閉まったまま見える。
func open_box(box_id: String) -> void:
	var before := shown_box()
	if box_id == before or RBMAuthorChallenges.box(box_id).is_empty():
		if box_id == before and _is_secret(selected):
			select(str(_first_unbeaten(box_id).id)) # 箱の底から箱へもどる
		_refresh_sides()
		return
	_show_ledger(false)
	_locked = "" if RBMAuthorChallenges.box_open(box_id, cleared) else box_id
	if _locked.is_empty():
		select(str(_first_unbeaten(box_id).id))
	_refresh_selection()
	if RBMDeskFx.enabled() and is_visible_in_tree():
		BoxSlide.play(self, _cases[before], _cases[box_id], letter if _locked.is_empty() else locked_paper, 1.0 if RBMAuthorChallenges.side(box_id) == "back" else -1.0)

## 鍵のかかっていた箱が初めて開く演出を始める（演出を出さない環境では、箱を替えるだけで null）。終わると、いつもの画面にもどる。
func unlock_box(box_id: String) -> RBMDeskFx:
	if not RBMDeskFx.enabled() or not is_visible_in_tree():
		open_box(box_id)
		return null
	_show_ledger(false)
	_locked = ""
	select(str(_first_unbeaten(box_id).id))
	_set_unlocking(true)
	var fx := BoxUnlock.play(self, _cases[str(RBMAuthorChallenges.box(box_id).needs)], _cases[box_id], letter)
	fx.finished.connect(_set_unlocking.bind(false))
	return fx

func _set_unlocking(on: bool) -> void:
	_unlocking = on
	for s: Slot in _slots.values():
		s.raised = not on
	_refresh_selection()

# ---------------------------------------------------------------------------
# 作る

func _build() -> void:
	var desk := TextureRect.new()
	desk.name = "AuthorDesk"
	desk.texture = load(ART + "desk_empty.png")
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
	for b in RBMAuthorChallenges.boxes():
		var side := _menu("AuthorBox_%s" % b.id, tr("表の箱") if b.side == "front" else tr("裏の箱"), _on_side.bind(b.id))
		_sides[b.id] = side
	_under = _menu("AuthorUnderButton", tr("箱の底を見る"), func(): select(str(_first_unbeaten().id) if _is_secret(selected) else RBMAuthorChallenges.SECRET))
	for i in 2:
		var t := PaperTab.new()
		t.name = "AuthorTabLetter" if i == 0 else "AuthorTabLedger"
		t.pressed.connect(turn_to_ledger.bind(i == 1))
		add_child(t)
		_tabs.append(t)
	ledger = Ledger.new()
	ledger.position = LETTER_AT * K
	ledger.visible = false
	ledger.source = func(ids: Array) -> Dictionary: return ledger_source.call(ids) if ledger_source.is_valid() else {"state": "failed"}
	add_child(ledger)
	locked_paper = LockedPaper.new()
	locked_paper.position = LETTER_AT * K
	locked_paper.visible = false
	locked_paper.back_pressed.connect(func(): open_box(str(_entry(selected).box)))
	add_child(locked_paper)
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

## 箱1つ: 影・箱の絵・見出し・（鍵がかかっている時は）ふたと錠前。カセットはこの中に入る。
func _case(box_id: String) -> Control:
	if _cases.has(box_id):
		return _cases[box_id]
	var c := Control.new()
	c.name = "AuthorCase_%s" % box_id
	c.size = Vector2(1280, 720)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(c)
	move_child(c, _tabs[0].get_index()) # 手紙はいつも箱のカセットより手前
	var shadow := ColorRect.new()
	shadow.position = (BOX_AT.position + Vector2(5, 6)) * K
	shadow.size = BOX_AT.size * K
	shadow.color = Color(0, 0, 0, 0.42)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(shadow)
	var picture := TextureRect.new()
	picture.name = "CasePicture"
	picture.texture = load(ART + "box_%s.png" % RBMAuthorChallenges.side(box_id))
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.position = BOX_AT.position * K
	picture.size = BOX_AT.size * K
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(picture)
	var head := Control.new()
	head.name = "CaseHead"
	head.size = c.size
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.draw.connect(_draw_head.bind(head, box_id))
	c.add_child(head)
	var lid := Control.new()
	lid.name = "CaseLid"
	lid.size = c.size
	lid.z_index = 2
	lid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lid.draw.connect(func():
		lid.draw_texture_rect(load(ART + RBMLetterStage.worded("lid") + ".png"), Rect2(BOX_AT.position * K, BOX_AT.size * K), false)
		lid.draw_texture_rect(load(ART + "lock.png"), Rect2(Vector2(166, 314) * K, Vector2(44, 46) * K), false))
	c.add_child(lid)
	_cases[box_id] = c
	return c

func _redraw_heads() -> void:
	for id: String in _cases:
		(_cases[id].get_node("CaseHead") as Control).queue_redraw()

## 手紙（false）と名簿（true）を裏返す。
func turn_to_ledger(to_ledger: bool) -> void:
	if ledger.visible == to_ledger or not _locked.is_empty():
		_refresh_tabs()
		return
	_show_ledger(to_ledger)
	if RBMDeskFx.enabled() and is_visible_in_tree():
		PaperTurn.play(self, letter if to_ledger else ledger, ledger if to_ledger else letter)

## 名簿・人数が届いた時に書き直す。
func refresh_ledger() -> void:
	ledger.refresh()
	_refresh_tabs()

func _ledger_entry(id: String) -> Dictionary:
	var e := _entry(id).duplicate()
	e["cleared"] = cleared.has(id)
	return e

func _show_ledger(on: bool) -> void:
	if on:
		ledger.show_entry(_ledger_entry(selected))
	ledger.visible = on
	letter.visible = not on and _locked.is_empty()
	_refresh_tabs()

func _refresh_tabs() -> void:
	var front := str(_entry(selected).get("side", "back")) == "front"
	var total: int = total_source.call(selected) if total_source.is_valid() and not selected.is_empty() else -1
	var x := LETTER_AT.x + 10.0
	for i in 2:
		_tabs[i].visible = _locked.is_empty() and not _unlocking
		_tabs[i].setup(tr("手紙", "ledger") if i == 0 else (tr("名簿 %s人") % str(total) if total >= 0 else tr("名簿")), (i == 1) == ledger.visible, front)
		_tabs[i].position = Vector2(x, 19) * K
		x += _tabs[i].size.x / K + 3.0

func _refresh_sides() -> void:
	for id: String in _sides:
		var b := _sides[id] as Button
		var here := id == shown_box()
		b.add_theme_font_override("font", RBMDesktop.font_bold() if here else RBMDesktop.font_regular())
		b.add_theme_color_override("font_color", RBMDesktop.BLUE if here else RBMDesktop.PX)
		b.icon = RBMDesktop.icon_texture("lock", RBMDesktop.PX) if _shut(id) else null

func _add_slot(e: Dictionary) -> Slot:
	var i: int = SECRET_SLOT if e.secret else (RBMAuthorChallenges.box(e.box).ids as Array).find(e.id)
	var added := Slot.new()
	added.name = "AuthorSlot_%s" % e.id
	added.position = (SLOT_AT + Vector2(i % COLUMNS, i / COLUMNS) * SLOT_STEP - Vector2(2, 6)) * K
	var inside := _case(str(e.box) if not str(e.box).is_empty() else str(RBMAuthorChallenges.boxes()[-1].id))
	inside.add_child(added)
	inside.move_child(added, inside.get_node("CaseLid").get_index())
	_slots[e.id] = added
	added.focus_entered.connect(func():
		if not _unlocking: # 演出の間に、前の箱のカセットへフォーカスがもどることがある。選ぶのは開けた箱のまま
			select(e.id))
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
		s.visible = other.secret == e.secret # 裏ボスは箱の底（15本とは別の段）。ほかの箱のカセットは、箱ごと隠れる
		# 鍵のかかった箱の中のカセットは、ふたの下なので選べない（マウスでもキーでも）
		var shut: bool = not _locked.is_empty() and other.box == _locked
		s.disabled = shut
		s.focus_mode = Control.FOCUS_NONE if shut else Control.FOCUS_ALL
		s.mouse_default_cursor_shape = Control.CURSOR_ARROW if shut else Control.CURSOR_POINTING_HAND
	for id: String in _cases:
		_cases[id].visible = id == shown_box() or (e.secret and id == RBMAuthorChallenges.boxes()[-1].id)
		_cases[id].get_node("CaseLid").visible = id == _locked
	_refresh_sides()
	_under.visible = bool(entries[-1].secret)
	_under.text = tr("箱にもどる") if e.secret else tr("箱の底を見る")
	letter.show_entry(e, cleared.has(selected), worn)
	letter.visible = _locked.is_empty() and not ledger.visible
	locked_paper.visible = not _locked.is_empty()
	if not _locked.is_empty():
		var needs := str(RBMAuthorChallenges.box(_locked).needs)
		locked_paper.show_state(entries.filter(func(o: Dictionary) -> bool: return o.box == needs), cleared)
	elif ledger.visible:
		ledger.show_entry(_ledger_entry(selected))
	_refresh_tabs()
	_redraw_heads()

func _draw_head(_head: Control, box_id: String) -> void:
	var front := RBMAuthorChallenges.side(box_id) == "front"
	var title := tr("表の挑戦状") if front else tr("裏の挑戦状")
	var big := RBMDesktop.text_width(title, true) * 2 <= 210
	RBMDesktop.draw_text(_head, 30, 38 if big else 41, title, 24 if big else 18, SILVER if front else GOLD, true, HORIZONTAL_ALIGNMENT_LEFT, -1.0, SILVER_DARK if front else GOLD_DARK, 1)
	# 倒した数（右の真鍮の角の手前にそろえる）
	var caption := tr("倒した数")
	var ids: Array = RBMAuthorChallenges.box(box_id).ids
	var beaten := Vector2i(ids.filter(func(id: String) -> bool: return cleared.has(id)).size(), ids.size())
	var total := "/ %d" % beaten.y
	var x := 342.0 - RBMDesktop.text_width(total)
	RBMDesktop.draw_text(_head, x, 43, total, 12, STEEL if front else TAN, true)
	var count := str(beaten.x)
	x -= RBMDesktop.dots_width(count, 2) + 5.0
	RBMDesktop.draw_dots(_head, x, 39, count, SILVER_LIGHT if front else GOLD_LIGHT, 2)
	x -= RBMDesktop.font_small().get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x / K + 7.0
	RBMDesktop.draw_text(_head, x, 44, caption, 10, STEEL if front else TAN)

# ---------------------------------------------------------------------------
# 部品

## 箱の中の1本（カセット・番号の札・判子）。選んでいる物は少し持ち上がって金の枠が付く。
class Slot:
	extends Button
	var number := 0
	var beaten := false
	var front := false
	var chosen := false:
		set(v):
			chosen = v
			z_index = 1 if v and raised else 0  # となりのカセットより手前
			_place()
	## 選んだ1本を手前に出すか（閉まったふたを演出が描く間は出さない。ふたより手前に見えてしまうため）
	var raised := true:
		set(v):
			raised = v
			z_index = 1 if v and chosen else 0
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
		front = str(e.get("side", "back")) == "front"
		cart.mode = "FRONT" if front else "AUTHOR"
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
			RBMDesktop.round_rect(self, -2, 0, 68, 66, RBMDesktop.BLUE.lightened(0.45) if has_focus(true) else (SILVER_LIGHT if front else GOLD_LIGHT), 2)
			RBMDesktop.round_rect(self, -1, 1, 66, 64, NAVY_DARK if front else VELVET_DARK, 2)
		RBMDesktop.round_rect(self, 1, 68, 62, 14, (Color("aeb9ca") if front else Color("c99526")) if beaten else (Color("1d2336") if front else Color("3b2a1c")), 1)
		RBMDesktop.rect(self, 2, 68, 60, 1, (Color("f4f8fc") if front else Color("f5d983")) if beaten else (Color("39435f") if front else Color("5b4430")))
		var text := "%02d" % number
		RBMDesktop.draw_dots(self, 32.0 - roundf(RBMDesktop.dots_width(text) / 2.0), 72, text, (Color("1c2233") if front else Color("3a2606")) if beaten else (Color("8492b0") if front else Color("a98a58")))

## 紙の上に出ている見出しの札（手紙・名簿）
class PaperTab:
	extends Button
	var label := ""
	var on := false
	var front := false
	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var none := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, none)
		for s in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
			s.connect(queue_redraw)
	func setup(text_now: String, p_on: bool, p_front: bool) -> void:
		label = text_now
		on = p_on
		front = p_front
		z_index = 1 if on else 0
		M.accessible_name(self, label)
		size = Vector2(ceilf(RBMDesktop.font_small().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x / RBMDesktop.K) + 16.0, 15.0) * RBMDesktop.K
		queue_redraw()
	func _draw() -> void:
		var w := size.x / RBMDesktop.K
		var paper := Color("f3e6c2") * (RBMAuthorLetter.FRONT_PAPER if front else Color.WHITE)
		var fill := paper if on else paper.darkened(0.16 if is_hovered() else 0.30)
		var y := 0.0 if on else 1.0
		RBMDesktop.rect(self, 1, y, w - 2, 1, Color("8a7346"))
		RBMDesktop.rect(self, 0, y + 1, w, 14.0 - y, Color("8a7346"))
		RBMDesktop.rect(self, 1, y + 1, w - 2, 14.0 - y, fill)
		if has_focus(true):
			RBMDesktop.outline_rect(self, 2, y + 2, w - 4, 10.0 - y, RBMDesktop.BLUE)
		RBMDesktop.draw_text(self, 0, y + 2, label, 10, Color("2c2118") if on else Color("33281a"), false, HORIZONTAL_ALIGNMENT_CENTER, w)
