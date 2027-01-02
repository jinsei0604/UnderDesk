class_name RBMBossBook
extends Control
## ボス図鑑（ホームの右の列の「図鑑」、2026-12-30 ユーザー決定の案A「シール帳」）。ボスを完成させて保存すると、そのボスのシールが貼られ
## （RBMBossBookRecord。貼る演出は RBMBossStickerFx）、押すとそのボスの頁が開く。頁の文は、外見を選ぶ画面と同じボスの特徴
## （RBMCreatorAppearancePicker.FEATURES）。見るだけの画面で、戦闘・保存したボス戦には触れない。
## Esc: 頁 → 一覧 → 閉じる。

signal closed

const K := RBMDesktop.K
const Art := preload("res://src/bossmaker/boss_book/rbm_boss_book_art.gd")
const Escape := preload("res://src/bossmaker/rbm_escape.gd")
const AudioNode := preload("res://src/bossmaker/rbm_audio.gd")

var opened: Array[String] = []
## 開いている頁のボス（一覧なら空）
var current := ""
var _bar: RBMDesktopParts.Bar
var _album: Control
var _fx: RBMBossBookFx
## 後ろの暗さ（開く間に濃くなる）
var _dim := 1.0
var _list: RBMBossBookArt.ListView
var _page: Page
var _close: Button
var _prev: Button
var _back: Button
var _next: Button

func _init() -> void:
	name = "BossBook"
	set_meta("world_skip", true)
	set_meta("desktop_skip", true)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _draw() -> void:
	draw_rect(Rect2(0, 36, 1280, 684), Color(8 / 255.0, 18 / 255.0, 15 / 255.0, 0.86 * _dim))

func open() -> void:
	if visible:
		return
	_build()
	opened = RBMBossBookRecord.opened()
	RBMBossBookRecord.mark_seen()
	var by_key := _by_key()
	visible = true
	current = ""
	_fill_list()
	if not RBMDeskFx.enabled():
		_on_opened(by_key)
		return
	# シール帳が下から出て、表紙が開く。本物の頁は、透明にして先に描いておく（開き終わった時に初めて描くと、そこで一瞬止まる）
	_see_through(true)
	_fx = RBMBossBookFx.open_book(func(i: int) -> SubViewport: return _snap(_copy_of("") if i == 0 else Art.Cover.new(), i == 0), _set_dim)
	_fx.finished.connect(_on_opened.bind(by_key))
	_fx.start(self)

func _on_opened(by_key: bool) -> void:
	_fx = null
	_see_through(false)
	if not visible:
		return
	_focus(_close if opened.is_empty() else _list.stickers[opened[0]], by_key)

func _see_through(on: bool) -> void:
	_show_parts()
	for part: Control in [_album, _list, _close]:
		part.modulate.a = 0.0 if on else 1.0

func _set_dim(v: float) -> void:
	_dim = v
	queue_redraw()

func close() -> void:
	if not visible:
		return
	visible = false
	_finish_fx()
	closed.emit()

func _finish_fx() -> void:
	if is_instance_valid(_fx):
		_fx.stop()
	_fx = null

## 言語を切り替えた時（作り直す）
func refresh_locale() -> void:
	if _album == null:
		return
	_finish_fx()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_album = null
	if visible:
		_build()
		_show_content()
		_show_parts()
		_focus(_close if current == "" else _back, false)

func _build() -> void:
	if _album != null:
		return
	_bar = RBMDesktopParts.Bar.new()
	_bar.home_style = true
	_bar.title = "MAKERS & CHALLENGERS"
	add_child(_bar)
	var title := Button.new()
	title.name = "BossBookBarTitle"
	title.text = tr("ボス図鑑")
	title.focus_mode = Control.FOCUS_NONE
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_menu(title)
	_album = Art.Album.new()
	add_child(_album)
	_new_list()
	_new_page()
	_close = _button("BossBookCloseButton", tr("とじる"), 281, 78, "main", close)
	_prev = _button("BossBookPrevButton", tr("前へ"), 50, 72, "sub", step.bind(-1))
	_back = _button("BossBookListButton", tr("一覧へ"), 278, 84, "main", show_list)
	_next = _button("BossBookNextButton", tr("次へ", "page"), 518, 72, "sub", step.bind(1))

func _button(node_name: String, words: String, x: float, w: float, kind: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = words
	RBMDesktop.style_button(b, kind, RBMDesktop.SIZE, 6.0)
	b.set_meta("desktop_styles", true)
	b.position = Vector2(x, 334) * K
	b.size = Vector2(w, 20) * K
	b.pressed.connect(on_press)
	add_child(b)
	return b

func _new_list() -> void:
	_list = Art.ListView.new()
	add_child(_list)
	move_child(_list, _album.get_index() + 1)

func _new_page() -> void:
	_page = Page.new()
	add_child(_page)
	move_child(_page, _album.get_index() + 1)

func _fill_list() -> void:
	_list.setup(opened)
	for id in _list.stickers:
		(_list.stickers[id] as Button).pressed.connect(show_boss.bind(id))

func _show_content() -> void:
	if current == "":
		_fill_list()
	else:
		_page.show_boss(current)

func show_list() -> void:
	if current != "":
		_turn_to("")

func show_boss(id: String) -> void:
	if opened.has(id) and id != current:
		_turn_to(id)

## 紙をめくって、そのボスの頁（空なら一覧）へ。一覧が最初の見開きで、貼ってあるボスの頁が番号の順に続く。離れた頁へは紙が3枚までめくれる。
## めくっている途中なら、その紙はすぐ着く。
func _turn_to(id: String) -> void:
	_finish_fx()
	var by_key := _by_key()
	var focus := get_viewport().gui_get_focus_owner()
	var from := _spread_of(current)
	var to := _spread_of(id)
	var was := current
	var moves := visible and RBMDeskFx.enabled()
	var shots: Array = []
	if moves:
		# めくる前の見開きは、そのまま写しに使う。残りは1コマに1枚ずつ作る
		shots.append(_snap(_take_shown()))
		shots.resize(mini(absi(to - from), 3) + 1)
	current = id
	_show_content()
	_show_parts()
	if id == "":
		_focus(_list.stickers[was], by_key)
	elif focus not in [_prev, _next]:
		_focus(_back if _next.disabled else _next, by_key)
	if not moves:
		AudioNode.for_owner(self).play_sound("desk_turn_page")
		return
	var sheets := shots.size() - 1
	_fx = RBMBossBookFx.turn(shots, func(i: int) -> SubViewport: return _snap(_copy_of(_id_at(roundi(lerpf(from, to, float(i) / sheets))))), to < from)
	_fx.start(self)

func _spread_of(id: String) -> int:
	return opened.find(id) + 1

func _id_at(spread: int) -> String:
	return "" if spread <= 0 else opened[spread - 1]

## 今出ている見開きの中身を、画面から外して渡す（代わりに新しい空の物を置く）
func _take_shown() -> Control:
	var shown: Control = _list if current == "" else _page
	remove_child(shown)
	if current == "":
		_new_list()
	else:
		_new_page()
	return shown

## 見開きの中身をもう1つ作る（写しの中に使う）
func _copy_of(id: String) -> Control:
	if id == "":
		var list := Art.ListView.new()
		list.setup(opened)
		return list
	var page := Page.new()
	page.show_boss(id)
	return page

## 見開き1つ（帳面 + content）だけの写し
func _snap(content: Control, album := true) -> SubViewport:
	var view := SubViewport.new()
	view.name = "BossBookShot"
	view.size = Vector2i(get_viewport().get_texture().get_size())
	view.size_2d_override = Vector2i(1280, 720)
	view.size_2d_override_stretch = true
	view.disable_3d = true
	view.transparent_bg = true
	view.gui_disable_input = true
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	if album:
		var ground := Art.Album.new()
		ground.rings = false
		view.add_child(ground)
	view.add_child(content)
	content.visible = true
	add_child(view)
	return view

## キーボード・パッドで選んでいる途中か（マウスで開いた時は、選んでいる枠を出さない）
func _by_key() -> bool:
	var owner := get_viewport().gui_get_focus_owner()
	return owner != null and owner.has_focus(true)

func _focus(b: Button, by_key: bool) -> void:
	b.grab_focus(not by_key)

## 前・次の、貼ってあるボスの頁へ（端の次は、反対の端）
func step(by: int) -> void:
	if current != "":
		show_boss(opened[posmod(opened.find(current) + by, opened.size())])

func _show_parts() -> void:
	var page := current != ""
	_list.visible = not page
	_page.visible = page
	_close.visible = not page
	for b: Button in [_prev, _back, _next]:
		b.visible = page
	for b: Button in [_prev, _next]:
		b.disabled = opened.size() < 2

func _unhandled_input(event: InputEvent) -> void:
	if not Escape.pressed(self, event):
		return
	Escape.consume(self)
	if current != "":
		show_list()
	else:
		close()

## 1体の頁: 左に写真（覚醒できるボスは、覚醒した姿も）、右に紙のメモ（番号・名前・特徴）
class Page:
	extends Control
	const PHOTO := Rect2(62, 50, 236, 220)
	## 覚醒できるボスの2枚: ふだんの姿は小さく、覚醒した姿は大きく（オーラまで入るように。2026-12-30 ユーザー「覚醒後の姿はちゃんとオーラもいれて」）
	const PHOTO_BEFORE := Rect2(54, 40, 146, 116)
	const PHOTO_AWAKENED := Rect2(106, 104, 200, 210)
	## 2枚とも、本物の戦闘画面の写し（tools/make_boss_book_photos.gd が作る）
	const PRINTS := "res://assets_bossmaker/ui/boss_book/%s_%s.png"
	## 写真の中の絵のまわりの余白（ふち5＋頭の上・足の下）
	const ROOM := Vector2(10, 24)
	const NOTE := Vector2(338, 46)
	const NOTE_W := 246.0
	const TEXT_W := 226.0
	var id := ""
	var _tex := {}
	var _labels: Array[Label] = []
	var _lines_top := 0.0
	var _traits_y := 0.0
	var _awakened_y := 0.0
	var _note_h := 0.0

	func _init() -> void:
		name = "BossBookPage"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		size = Vector2(1280, 720)

	func awakens() -> bool:
		return RBMCreatorAppearanceCatalog.supports_awakening(id)

	func show_boss(p_id: String) -> void:
		id = p_id
		var asset := RBMVisualAssets.boss_asset(id)
		if awakens():
			_tex = {"before": load(PRINTS % ["before", asset]), "awakened": load(PRINTS % ["awakened", asset])}
		else:
			_tex = {"bg": load("res://assets_bossmaker/battle/backgrounds/%s/background.png" % asset), "boss": load("res://assets_bossmaker/ui/cassette/boss/boss_%s.png" % asset)}
		for l in _labels:
			remove_child(l)
			l.queue_free()
		_labels.clear()
		var words: Dictionary = RBMCreatorAppearancePicker.FEATURES.get(id, {})
		var normal: Array = words.get("normal", [])
		var y := NOTE.y + 60.0
		_lines_top = y
		if not normal.is_empty():
			y = _text("BossBookSummary", tr(normal[0]), NOTE.x + 10, y, TEXT_W)
		_traits_y = y + 10.0
		y = _traits_y + 23.0
		for line in normal.slice(1):
			y = _text("BossBookTrait", "・" + tr(line), NOTE.x + 10, y, TEXT_W)
		if awakens():
			_awakened_y = y + 10.0
			y = _awakened_y + 23.0
			for line in words.get("awakened", []):
				y = _text("BossBookAwakened", "・" + tr(line), NOTE.x + 10, y, TEXT_W)
		_note_h = y + 14.0 - NOTE.y
		queue_redraw()

	## 折り返す文を1つ置く。戻り値は、次の文の y
	func _text(node_name: String, words: String, x: float, y: float, w: float) -> float:
		var l := Label.new()
		l.name = node_name
		l.text = words
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		RBMDesktop.style_label(l, Color("2e2620"))
		l.set_meta("desktop_styles", true)
		l.add_theme_constant_override("line_spacing", 6)
		l.position = Vector2(x, y) * K
		l.size = Vector2(w * K, 0)
		l.custom_minimum_size.x = w * K
		add_child(l)
		_labels.append(l)
		return y + ceilf((l.get_line_count() * (l.get_line_height() + 6)) / K) + 1.0

	func _draw() -> void:
		if id == "":
			return
		if awakens():
			for e in [[PHOTO_AWAKENED, "awakened"], [PHOTO_BEFORE, "before"]]:
				var r: Rect2 = e[0]
				_print(r)
				draw_texture_rect(_tex[e[1]], Rect2(r.grow(-5.0).position * K, r.grow(-5.0).size * K), false)
				_corners(r)
		else:
			var boss: Texture2D = _tex["boss"]
			var zoom := 2.0
			while zoom > 1.0 and (boss.get_width() * zoom > PHOTO.size.x - ROOM.x or boss.get_height() * zoom > PHOTO.size.y - ROOM.y):
				zoom -= 0.5
			_photo(PHOTO, boss, zoom)
		var o := NOTE
		RBMDesktop.rect(self, o.x + 3, o.y + 4, NOTE_W, _note_h, Color(0.2, 0.1, 0.0, 0.3))
		RBMDesktop.rect(self, o.x, o.y, NOTE_W, _note_h, Color("fdf8ea"))
		RBMBossBookArt.tape(self, o.x + 92, o.y - 6, 62, 13, Color(0.95, 0.75, 0.35, 0.9))
		RBMDesktop.draw_text(self, o.x + 11, o.y + 10, "No.%02d" % (RBMBossBookRecord.bosses().find(id) + 1), 10, Color("a0522d"))
		var full := RBMCreatorAppearanceCatalog.display_name(id)
		var px := 24
		for s in [24, 18, 12]:
			px = s
			if RBMDesktop.font_for(s, true).get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, s * K).x <= TEXT_W * K:
				break
		RBMDesktop.draw_text(self, o.x + 10, o.y + 23 + (24 - px) / 2.0, full, px, RBMDesktop.INK, true)
		RBMDesktop.rect(self, o.x + 10, o.y + 52, TEXT_W, 1, Color("d9c9a4"))
		_heading(tr("特徴"), _traits_y, Color("bfe0c8"), Color("1f5a36"))
		if awakens():
			_heading(tr("覚醒した姿"), _awakened_y, Color("cdb7e6"), Color("4b2a78"))

	func _heading(words: String, y: float, paper: Color, ink: Color) -> void:
		var w := RBMDesktop.font_for(12, true).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x / K
		RBMBossBookArt.tape(self, NOTE.x + 10, y, w + 12, 16, paper)
		RBMDesktop.draw_text(self, NOTE.x + 16, y + 2, words, 12, ink, true)

	## 白いふちの写真（四すみを黒い角で留める）
	func _photo(r: Rect2, boss: Texture2D, zoom: float) -> void:
		_print(r)
		var view := r.grow(-5.0)
		draw_texture_rect_region(_tex["bg"], Rect2(view.position * K, view.size * K), Rect2(Vector2((640.0 - view.size.x) / 2.0 - 20.0, 110.0), view.size))
		var drawn := boss.get_size() * zoom
		RBMDesktop.ellipse(self, r.get_center().x, view.end.y - 9.0, r.size.x * 0.26, 5, Color(0, 0, 0, 0.35))
		# 足もとは下のふちの少し上。枠より背の高いボスは、頭が切れないように下へはみ出させる
		var foot := maxf(view.end.y - 7.0, view.position.y + 4.0 + drawn.y)
		var dest := Rect2(roundf(r.get_center().x - drawn.x / 2.0), foot - drawn.y, drawn.x, drawn.y)
		var shown := dest.intersection(view)
		draw_texture_rect_region(boss, Rect2(shown.position * K, shown.size * K), Rect2((shown.position - dest.position) / zoom, shown.size / zoom))
		_corners(r)

	func _print(r: Rect2) -> void:
		RBMDesktop.rect(self, r.position.x + 2, r.position.y + 3, r.size.x, r.size.y, Color(0.2, 0.1, 0.0, 0.35))
		RBMDesktop.rect(self, r.position.x, r.position.y, r.size.x, r.size.y, Color("fffdf6"))

	func _corners(r: Rect2) -> void:
		for i in 12:
			var w := 12 - i
			for low in [false, true]:
				var y := r.end.y + 2 - i if low else r.position.y - 3 + i
				RBMDesktop.rect(self, r.position.x - 3, y, w, 1, Color("3a2a1c"))
				RBMDesktop.rect(self, r.end.x + 3 - w, y, w, 1, Color("3a2a1c"))
