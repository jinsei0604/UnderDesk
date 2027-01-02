class_name RBMAccountPage
extends Control

## アカウントページ（2026-12-03 案C で作り、2026-12-07 ユーザーが案B「名札と棚」から「最近倒したボス」の棚を除いた形を採用。
## 実績は作らない）。ホームの右の列の「アカウント」で開く。表示専用で、戦闘・乱数・保存データの中身には触れない（読むだけ）。
## 2026-12-21 パソコンとカセットの世界（ユーザー決定の アカウント 案A・画像を選ぶ、
## MC_決定版\06_パソコンとカセットの世界\5_ホーム・アカウント・BGM\02・03）: 上の帯「アカウント｜とじる」、窓の中に会員証と3つのフォルダ。
## 寸法は試作（640×360 のドット）の2倍。
## - 会員証: アカウントの画像（RBMAvatar）・名前・記録を始めた日・挑戦と勝利の回数・討伐記録（SIMPLE／HARDCORE／難関ボス討伐）。
##   右に「名前を変える」「画像を変える」。
## - フォルダ: 「倒したボス」（討伐記録の一覧）・「作ったボス」（手元に保存したボスの一覧）・「公開中のボス」（そのうち公開中の物）。
##   中のボスの顔を3つまで見せる。お気に入りは発売後に回したので出さない（2026-12-07）。
## 値は open() のたびに読み直す（data_source が返す物）。言語を切り替えたら作り直す。
## 画像を決めたら avatar_chosen を出す（保存とサーバーへの反映は RBMGameRoot）。
## 名前（2026-12-07、ユーザー「Steam のアカウント名だと個人情報がもれるので自分で設定できるように、初期は無名」）:
##   「名前を変える」で開く窓で決める。空＝「無名」。決めたら name_chosen を出す（保存は RBMGameRoot、RBMAccountStats の name）。

signal closed
## 画像を選び直した時（RBMAvatar の id。空＝初期のアイコン）。
signal avatar_chosen(id: String)
## 名前を決め直した時（RBMAccountStats.sanitize_name 済み。空＝無名）。
signal name_chosen(player_name: String)
## 「倒したボスの記録に名前と画像を」のせる・のせないを変えた（2027-01-02）
signal show_records_chosen(on: bool)
## 称号を選び直した時（RBMAuthorChallenges の称号の id。空＝つけない）。HAMALからの挑戦状を倒すともらえる称号を付けると、
## 会員証が黒と金になる（RBMBlackCard、2026-12-25）。
signal title_chosen(id: String)
## 称号の言語を選び直した時（"ja"・"en"）
signal title_language_chosen(language: String)

const M := preload("res://src/bossmaker/challenge/rbm_menu_ui.gd")
const Escape = preload("res://src/bossmaker/rbm_escape.gd")
const K := RBMDesktop.K
const Heart := preload("res://src/bossmaker/social/rbm_heart.gd")
## 窓（試作 pwin(30,30,580,312)）
const WINDOW_RECT := Rect2(60, 60, 1160, 624)
## 会員証（試作 idcard(46,52,548,176)）と3つのフォルダ（試作 y=239、高さ 92）。窓の中で縦の真ん中にそろえる範囲（画面の px）
const CARD_SIZE := Vector2(1096, 352)
const NAV_SIZE := Vector2(356, 184)
const NAV_GAP := 16.0
const CARD_NAV_GAP := 22.0
const CONTENT_TOP := 84.0
const CONTENT_BOTTOM := 682.0
const ROW_HEIGHT := 64.0
## 名札の名前の字の大きさ（長い名前は欄に収まるまで小さくする。点の字なので 12 の倍数で）
const NAME_FONT_SIZE := 72
const NAME_FONT_MIN := 24
const NAME_FONT_STEPS := [72, 48, 36, 24]
## 画像を選ぶ窓（試作 pwin(70,28,500,318)）
const PICKER_RECT := Rect2(140, 56, 1000, 636)
const PICKER_TILE := 72.0
const PICKER_GAP := 6.0
const PICKER_COLUMNS := 8
## 画像の一覧の白い欄（窓の中）と、その中のスクロールの範囲。一覧の中の左・上の余白（選んでいる印がはみ出す分）と、見出しの高さ・間
const PICKER_FIELD_RECT := Rect2(24, 72, 680, 500)
const PICKER_SCROLL_RECT := Rect2(28, 76, 672, 492)
const PICKER_LIST_X := 16.0
const PICKER_LIST_TOP := 8.0
const PICKER_CAPTION_H := 32.0
const PICKER_SECTION_GAP := 12.0
## 右の「選んだ画像」
const PICKER_SIDE_X := 732.0
const PICKER_SIDE_W := 244.0
## 名前を変える窓
const NAME_EDITOR_RECT := Rect2(290, 176, 700, 384)
## 字の色（試作の灰色の字）
const MUTED := Color("6b6355")
const FAINT := Color("746c5e")  # 白い欄の上の薄い字（4.5:1 以上）
const NOTE := Color("544d40")  # 灰色の窓（RBMDesktop.PF）の上の説明文（FAINT だと 3:1 で読みにくい）
const GOLD := Color("b98a14")
const PREVIEW_FILL := Color("cfe0ec")
const INK_COLOR := RBMDesktop.PX

## 値を返す Callable（RBMGameRoot が渡す）: {name, since_unix, counts{simple,hardcore,hard}, challenges, wins, avatar, title, titles[],
## title_language, defeated[], made[]}
## defeated: [{boss_id, name, appearance, author, author_avatar, mode, hard, at}]、made: RBMLocalStageRepository.list() の行
var data_source: Callable
var values: Dictionary = {}
var page := "main"
var _content: Control
var _picker: Control
var _picker_choice := RBMAvatar.DEFAULT
var _name_editor: Control
var _records_choice := true
var _title_picker: Control
## 会員証の称号の言語が変わった（会員証の箱を閉じた時に作り直す）
var _stale_card := false

func _ready() -> void:
	name = "AccountPage"
	set_meta("world_skip", true)
	set_meta("desktop_skip", true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false

func open() -> void:
	values = data_source.call() if data_source.is_valid() else {}
	show_page("main")
	visible = true
	# 「画像を変える」で開く窓の画像を、今のうちに裏で読み始める（開いた時に止まらないように）
	RBMAvatar.preload_choices()

func close() -> void:
	visible = false
	closed.emit()

## 開いた後で、自分のボスのいいねの数が届いた時（窓を出している間は、閉じた後のページに出る）。
func refresh_values() -> void:
	if not visible or not data_source.is_valid():
		return
	values = data_source.call()
	if not is_instance_valid(_picker) and not is_instance_valid(_name_editor) and not is_instance_valid(_title_picker) and page in ["main", "published", "made"]:
		show_page(page)

## 言語を切り替えた時（開いていれば今のページを作り直す）。
func refresh_locale() -> void:
	if visible:
		var picking := is_instance_valid(_picker)
		var naming := is_instance_valid(_name_editor)
		var titling := is_instance_valid(_title_picker)
		var typed := name_editor_text() if naming else ""
		show_page(page)
		if picking:
			open_picker(_picker_choice)
		if naming:
			open_name_editor(typed)
		if titling:
			open_title_picker()

func show_page(which: String) -> void:
	page = which
	_stale_card = false
	_picker = null
	_name_editor = null
	_title_picker = null
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_content = Control.new()
	_content.name = "Content"
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)
	_content.add_child(RBMDesktopParts.Ground.new())
	var bar := RBMDesktopParts.Bar.new()
	bar.name = "AccountBar"
	bar.title = tr("アカウント")
	bar.home_style = true  # 試作の hbar
	_content.add_child(bar)
	match which:
		"defeated":
			_build_list(bar, tr("倒したボス"), _defeated_rows(), tr("まだ倒したボスはいません。挑戦で勝つと、ここに並びます。"))
		"made":
			_build_list(bar, tr("作ったボス"), _made_rows(false), tr("まだボスを作っていません。"))
		"published":
			_build_list(bar, tr("公開中のボス"), _made_rows(true), tr("公開中のボスはありません。ボス作成の最後の画面でオンラインに公開できます。"))
		_:
			_build_main(bar)

func current_avatar() -> String:
	return RBMAvatar.normalize(str(values.get("avatar", RBMAvatar.DEFAULT)))

## 今の名前（空＝無名）。
func current_name() -> String:
	return RBMAccountStats.sanitize_name(str(values.get("name", "")))

# --- 会員証 ------------------------------------------------------------------
func _build_main(bar: RBMDesktopParts.Bar) -> void:
	var back := Button.new()
	back.name = "AccountBackButton"
	back.text = tr("とじる")
	back.pressed.connect(close)
	bar.add_menu(back)
	_window(_content, WINDOW_RECT, tr("アカウント"), "AccountWindow")
	var block_h := CARD_SIZE.y + CARD_NAV_GAP + NAV_SIZE.y
	var top := roundf(CONTENT_TOP + (CONTENT_BOTTOM - CONTENT_TOP - block_h) * 0.5)
	var card_rect := Rect2(roundf((1280.0 - CARD_SIZE.x) * 0.5), top, CARD_SIZE.x, CARD_SIZE.y)
	# 会員証とフォルダは窓の上に重ねて置く（位置は画面の px）。称号を付けていれば、黒と金の会員証
	var rename: Button
	var change: Button
	var retitle: Button = null
	if current_title().is_empty():
		var cream := _build_cream_card(card_rect)
		rename = cream.get_node("ChangeNameButton")
		change = cream.get_node("ChangeAvatarButton")
		retitle = cream.get_node_or_null("ChangeTitleButton")
	else:
		var black := RBMBlackCard.create(values, current_title(), title_language())
		black.name = "ProfileCard"
		black.position = card_rect.position
		_content.add_child(black)
		rename = black.rename
		change = black.change
		retitle = black.retitle
	rename.pressed.connect(func(): open_name_editor(current_name()))
	change.pressed.connect(func(): open_picker(current_avatar()))
	if retitle != null:
		retitle.pressed.connect(open_title_picker)
	# 3つのフォルダ（試作 x=46+i*186、y=239）
	var made: Array = values.get("made", [])
	var published := made.filter(func(r): return bool(r.get("online_published", false)))
	var defeated := _defeated_rows()
	var navs := [["defeated", tr("倒したボス"), defeated.size(), "DefeatedBossesButton", Color("e0b04a"), defeated],
		["made", tr("作ったボス"), made.size(), "MadeBossesButton", Color("7fb0cf"), _made_rows(false)],
		["published", tr("公開中のボス"), published.size(), "PublishedBossesButton", Color("a6c36f"), _made_rows(true)]]
	var left := card_rect.position.x + (CARD_SIZE.x - (NAV_SIZE.x * 3 + NAV_GAP * 2)) * 0.5
	var nav_y := card_rect.end.y + CARD_NAV_GAP
	for i in range(navs.size()):
		_nav(_content, Rect2(Vector2(left + i * (NAV_SIZE.x + NAV_GAP), nav_y), NAV_SIZE), navs[i])

## 会員証（RBMBlackCard か、いつものクリーム色）。
func profile_card() -> Control:
	return _content.get_node_or_null("ProfileCard") as Control if is_instance_valid(_content) else null

## 会員証だけを出す・全部出す（称号をもらう演出で、ほかの部品を後から出すため）。
func show_card_only(only: bool) -> void:
	for c in _content.get_children():
		if c is CanvasItem and c != profile_card():
			(c as CanvasItem).visible = not only

func _build_cream_card(card_rect: Rect2) -> Control:
	var card := _IdCard.new()
	card.name = "ProfileCard"
	card.position = card_rect.position
	card.size = card_rect.size
	_content.add_child(card)
	# 画像（試作 pin(60,82,112,132) の水色の欄）
	var frame := _Inset.new()
	frame.name = "AvatarFrame"
	frame.fill = PREVIEW_FILL
	frame.position = Vector2(28, 60)
	frame.size = Vector2(224, 264)
	card.add_child(frame)
	var pic := RBMAvatar.build(current_avatar(), 216, "Avatar")
	pic.position = Vector2(4, 4)
	pic.size = Vector2(216, 256)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(pic)
	# 右上に「名前を変える」、その下に「画像を変える」（試作 pbtn(452,84,126)・pbtn(452,110,126)）
	var rename := _pc_button(card, "ChangeNameButton", tr("名前を変える"), Rect2(812, 64, 252, 40))
	_pc_button(card, "ChangeAvatarButton", tr("画像を変える"), Rect2(812, 116, 252, 40))
	var text_x := 284.0
	# 名前は自分で決めた物だけ（Steam の名前は出さない）。決めていなければ「無名」。
	var player_name := current_name()
	var name_label := _label(card, "PlayerNameLabel", player_name if not player_name.is_empty() else tr("無名"), Rect2(text_x, 60, rename.position.x - text_x - 16.0, 80), INK_COLOR, true)
	_fit_pixel(name_label, NAME_FONT_STEPS)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# 称号を1つでも持っていれば、右に「称号を変える」
	if not owned_titles().is_empty():
		_pc_button(card, "ChangeTitleButton", tr("称号を変える"), Rect2(812, 168, 252, 40))
	# 記録を始めた日（試作 T(188,128) の小さい灰色の字）
	var since := int(values.get("since_unix", 0))
	if since > 0:
		var s := _label(card, "SinceLabel", tr("記録の開始 %s") % date_text(since), Rect2(text_x, 148, 420, 28), MUTED, false, true)
		s.size.x = RBMDesktop.text_size(s).x
	# 挑戦した回数・勝った回数（数は点の字の2倍）
	var x := text_x
	for l in [[tr("挑戦した回数"), int(values.get("challenges", 0)), "Challenges", 432.0], [tr("勝った回数"), int(values.get("wins", 0)), "Wins", 652.0]]:
		var cap := _label(card, "Line%sCaption" % l[2], str(l[0]), Rect2(x, 188, 300, 28), MUTED, false, true)
		cap.size.x = RBMDesktop.text_size(cap).x
		var vx := maxf(float(l[3]), x + cap.size.x + 16.0)
		var n := _dots(card, "Line%sValue" % l[2], str(l[1]), Rect2(vx, 186, 200, 36), 2, INK_COLOR)
		n.size.x = RBMDesktop.text_size(n).x
		x = maxf(524.0, vx + n.size.x + 40.0)
	# 討伐記録（体験版は HARDCORE の討伐が起きないので、HARDCORE の数は出さず2つで横いっぱいにする。挑戦トップと同じ）
	var counts: Dictionary = values.get("counts", {})
	var demo := RBMEdition.is_demo()
	var boxes := 2 if demo else 3
	var stats_w := 776.0
	var w := (stats_w - 16.0 * (boxes - 1)) / boxes
	var sy := 240.0
	var mode := RBMDesktop.MODE_COLORS
	_stat(card, Rect2(text_x, sy, w, 84), "SIMPLE", str(int(counts.get("simple", 0))), (mode["SIMPLE"] as Array)[0], "StatSimple")
	if not demo:
		_stat(card, Rect2(text_x + w + 16, sy, w, 84), "HARDCORE", str(int(counts.get("hardcore", 0))), (mode["HARDCORE"] as Array)[0], "StatHardcore")
	_stat(card, Rect2(text_x + (w + 16) * (boxes - 1), sy, w, 84), tr("難関ボス討伐"), str(int(counts.get("hard", 0))), GOLD, "StatHard")
	# 英語の「Brutal Clears」だけでは基準が分からないので、クリア率5%以下の意味を小さく添える（2026-10-17 ユーザー指定。
	# 2026-12-15 に挑戦トップから討伐記録を外したので、ここへ移した）。日本語の表記は変えない。
	if not RBMDesktop.wide_script():
		var hard_box := card.get_node("StatHard") as Control
		var caption := hard_box.get_node("CaptionLabel") as Label
		(hard_box.get_node("SubLabel") as Label).visible = false  # 同じ行に「≤5%」を出すので、重ならないように
		# 見出しの下の左（数は右寄せの大きな字なので、2桁・3桁になっても重ならない）
		_label(hard_box, "RareClearThreshold", "≤5%", Rect2(caption.position.x, caption.position.y + caption.size.y - 2, 70, 28), Color(GOLD, 0.8), false, true)
	return card

## つけている称号の id（空＝なし）と、持っている称号の id。
func current_title() -> String:
	var id := str(values.get("title", ""))
	return id if owned_titles().has(id) else ""

func owned_titles() -> Array:
	return values.get("titles", [])

## 称号の言語（"ja"・"en"・空＝画面の言語と同じ）。
func title_language() -> String:
	return str(values.get("title_language", ""))

# --- 会員証の箱（称号を選ぶ窓、2026-12-25。RBMTitleBox） ---------------------------------
## 持っている称号だけ選べる。
func open_title_picker() -> void:
	close_title_picker(false)
	var box := RBMTitleBox.create(owned_titles(), current_title(), title_language())
	_title_picker = box
	add_child(box)
	RBMDesktop.guard_focus(box, self)
	box.chosen.connect(_choose_title)
	box.language_chosen.connect(_choose_title_language)
	box.close_requested.connect(close_title_picker)

func close_title_picker(refocus := true) -> void:
	if is_instance_valid(_title_picker):
		remove_child(_title_picker)
		_title_picker.queue_free()
	_title_picker = null
	if _stale_card:
		show_page("main")
	if refocus:
		_focus_title_button()

func _focus_title_button() -> void:
	var retitle := find_child("ChangeTitleButton", true, false) as Button
	if retitle != null:
		_grab_later.call_deferred(retitle)

func _choose_title(id: String) -> void:
	var changed := id != current_title()
	values["title"] = id
	show_page("main")
	_focus_title_button()
	if changed:
		if profile_card() is RBMBlackCard:
			(profile_card() as RBMBlackCard).shine()
		title_chosen.emit(id)

## 称号の言語を変える（会員証の称号も、箱を閉じた時にはその言語になっている）。
func _choose_title_language(language: String) -> void:
	if language == title_language():
		return
	values["title_language"] = language
	_stale_card = true
	title_language_chosen.emit(language)

func _nav(win: Control, r: Rect2, n: Array) -> void:
	var b := _Folder.new()
	b.name = str(n[3])
	b.position = r.position
	b.size = r.size
	b.folder_color = n[4]
	var faces: Array[Texture2D] = []
	for row in (n[5] as Array):
		if faces.size() >= 3:
			break
		var t := _boss_face(str(row.get("appearance", "")))
		if t != null:
			faces.append(t)
	b.faces = faces
	M.accessible_name(b, "%s %s" % [str(n[1]), tr("%d 体") % int(n[2])])
	win.add_child(b)
	_label(b, "TitleLabel", str(n[1]), Rect2(96, 16, r.size.x - 108, 36), INK_COLOR, true).clip_text = true
	_label(b, "ValueLabel", tr("%d 体") % int(n[2]), Rect2(96, 50, r.size.x - 108, 32), RBMDesktop.PT, true)
	var which := str(n[0])
	if which == "published":
		var likes := 0
		for row in (n[5] as Array):
			likes += int(row.get("likes", 0))
		if likes > 0:
			b.likes = likes
			var l := _label(b, "LikesLabel", str(likes), Rect2(r.size.x - 130, 50, 112, 32), Color("b52b40"), true)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			b.likes_x = (r.size.x - 18 - RBMDesktop.text_size(l).x) / K - 9
	b.pressed.connect(func(): show_page(which))

## ボスの顔（アカウントの画像のボスの絵。知らない見た目は無し）。
static func _boss_face(appearance: String) -> Texture2D:
	if appearance.is_empty():
		return null
	var asset := RBMVisualAssets.boss_asset(appearance)
	if RBMAvatar.is_known(asset):
		return RBMAvatar.texture(asset)
	if RBMAvatar.is_known(appearance):
		return RBMAvatar.texture(appearance)
	return null

# --- 画像を選ぶ窓 -------------------------------------------------------------
## 選ぶ窓を開く（selected: 最初に選んでいる画像）。
func open_picker(selected: String) -> void:
	if is_instance_valid(_picker):
		remove_child(_picker)
		_picker.queue_free()
	_picker_choice = RBMAvatar.normalize(selected)
	_picker = Control.new()
	_picker.name = "AvatarPicker"
	_picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picker.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_picker)
	RBMDesktop.guard_focus(_picker, self)
	_dim(_picker, "AvatarPickerDim")
	var win := _window(_picker, PICKER_RECT, tr("画像を選ぶ"), "AvatarPickerWindow")
	_label(win, "AvatarPickerNote", tr("公開したボスの作者名の横にも出ます"), Rect2(28, 38, 660, 28), NOTE, false, true).clip_text = true
	var field := _Inset.new()
	field.name = "AvatarPickerField"
	field.position = PICKER_FIELD_RECT.position
	field.size = PICKER_FIELD_RECT.size
	win.add_child(field)
	# 画像の一覧は窓の中でスクロールする（2026-12-07「まだ種類は増やすから窓の中でスクロールできるようにして」）
	var scroll := ScrollContainer.new()
	scroll.name = "AvatarPickerScroll"
	scroll.position = PICKER_SCROLL_RECT.position
	scroll.size = PICKER_SCROLL_RECT.size
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	win.add_child(scroll)
	RBMDesktop.style_scrollbar(scroll.get_v_scroll_bar())
	var list := Control.new()
	list.name = "AvatarPickerList"
	scroll.add_child(list)
	var tiles: Array[Button] = []
	var first_x := PICKER_LIST_X
	var step := PICKER_TILE + PICKER_GAP
	var y := PICKER_LIST_TOP
	# 初期のアイコンと味方は同じ段。味方の見出しが初期のアイコンの見出しにつながらないよう、見出しの幅の後ろから始める。
	var default_caption := _caption(list, "AvatarPickerDefaultCaption", tr("初期のアイコン"), Vector2(first_x, y))
	var ally_x := first_x + maxf(step, RBMDesktop.text_size(default_caption).x + 24.0)
	_caption(list, "AvatarPickerAlliesCaption", tr("味方"), Vector2(ally_x, y))
	y += PICKER_CAPTION_H
	tiles.append(_picker_tile(list, RBMAvatar.DEFAULT, Vector2(first_x, y)))
	var allies := RBMAvatar.ally_choices()
	for i in range(allies.size()):
		tiles.append(_picker_tile(list, allies[i], Vector2(ally_x + i * step, y)))
	y += PICKER_TILE + PICKER_SECTION_GAP
	_caption(list, "AvatarPickerAlliesAwakenedCaption", tr("味方の覚醒"), Vector2(ally_x, y))
	y += PICKER_CAPTION_H
	var ally_awakened := RBMAvatar.ally_awakened_choices()
	for i in range(ally_awakened.size()):
		tiles.append(_picker_tile(list, ally_awakened[i], Vector2(ally_x + i * step, y)))
	y += PICKER_TILE + PICKER_SECTION_GAP
	for section in [["ボス", "AvatarPickerBossesCaption", RBMAvatar.boss_choices()], ["覚醒したボス", "AvatarPickerBossesAwakenedCaption", RBMAvatar.boss_awakened_choices()],
			["ボスのしるし", "AvatarPickerBossSigilsCaption", RBMAvatar.boss_sigil_choices()], ["味方の得物", "AvatarPickerAllySigilsCaption", RBMAvatar.ally_sigil_choices()]]:
		var ids: Array[String] = section[2]
		if ids.is_empty():
			continue
		_caption(list, str(section[1]), tr(str(section[0])), Vector2(first_x, y))
		y += PICKER_CAPTION_H
		for i in range(ids.size()):
			tiles.append(_picker_tile(list, ids[i], Vector2(first_x + (i % PICKER_COLUMNS) * step, y + (i / PICKER_COLUMNS) * step)))
		var rows := ceili(ids.size() / float(PICKER_COLUMNS))
		y += rows * PICKER_TILE + (rows - 1) * PICKER_GAP + PICKER_SECTION_GAP
	list.custom_minimum_size = Vector2(PICKER_SCROLL_RECT.size.x - 24.0, y - PICKER_SECTION_GAP + 10.0)
	# 右: 選んだ画像と、決める・やめる（試作 x=436）
	var preview := Control.new()
	preview.name = "AvatarPickerPreview"
	preview.position = Vector2(PICKER_SIDE_X, 40)
	preview.size = Vector2(PICKER_SIDE_W, 380)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(preview)
	var ok := _pc_button(win, "AvatarPickerOkButton", tr("決める"), Rect2(PICKER_SIDE_X, 468, PICKER_SIDE_W, 40), true)
	ok.pressed.connect(_confirm_picker)
	var cancel := _pc_button(win, "AvatarPickerCancelButton", tr("やめる"), Rect2(PICKER_SIDE_X, 524, PICKER_SIDE_W, 40))
	cancel.pressed.connect(close_picker)
	_label(win, "AvatarPickerCount", tr("%d種類") % RBMAvatar.choices().size(), Rect2(PICKER_SIDE_X, 574, PICKER_SIDE_W, 28), NOTE, false, true)
	_refresh_picker()
	for t in tiles:
		if str(t.get_meta("avatar_id")) == _picker_choice:
			# そこにフォーカスを置き、選んでいる画像が一覧の真ん中に来るようにスクロールする
			_grab_later.call_deferred(t)
			_scroll_to_choice.call_deferred(scroll, t)

func _caption(list: Control, node_name: String, text: String, at: Vector2) -> Label:
	var l := _label(list, node_name, text, Rect2(at, Vector2(400, PICKER_CAPTION_H - 4.0)), INK_COLOR, true)
	l.size.x = RBMDesktop.text_size(l).x
	return l

## 一覧の大きさが決まった次のコマで、選んでいる画像を一覧の真ん中へ（大きさが決まる前はスクロールの幅が足りない）。
## await は使わない: 次のコマまでにページが消えると、止まった関数だけが残ってエラーになる。
## このページの関数へのつなぎはページが消えると外れる。
func _scroll_to_choice(scroll: ScrollContainer, tile: Control) -> void:
	if is_inside_tree():
		get_tree().process_frame.connect(_center_choice.bind(scroll, tile), CONNECT_ONE_SHOT)

func _center_choice(scroll: ScrollContainer, tile: Control) -> void:
	if is_instance_valid(scroll) and is_instance_valid(tile):
		scroll.scroll_vertical = maxi(0, int(tile.position.y - (scroll.size.y - tile.size.y) * 0.5))

func close_picker() -> void:
	if is_instance_valid(_picker):
		remove_child(_picker)
		_picker.queue_free()
	_picker = null
	var change := find_child("ChangeAvatarButton", true, false) as Button
	if change != null:
		_grab_later.call_deferred(change)

## 選ぶ窓で今選んでいる画像（テスト・検証用）。
func picker_choice() -> String:
	return _picker_choice

func select_in_picker(id: String) -> void:
	_picker_choice = RBMAvatar.normalize(id)
	_refresh_picker()

func _confirm_picker() -> void:
	var chosen := _picker_choice
	var changed := chosen != current_avatar()
	values["avatar"] = chosen
	show_page("main")
	var change := find_child("ChangeAvatarButton", true, false) as Button
	if change != null:
		_grab_later.call_deferred(change)
	if changed:
		avatar_chosen.emit(chosen)

## 画像の札（試作: 濃い四角の中に画像、選んでいる物は赤い太い枠）。
func _picker_tile(list: Control, id: String, at: Vector2) -> Button:
	var b := Button.new()
	b.name = "AvatarChoice_%s" % (id if not id.is_empty() else "default")
	b.set_meta("avatar_id", id)
	b.position = at
	b.size = Vector2(PICKER_TILE, PICKER_TILE)
	b.focus_mode = Control.FOCUS_ALL
	# ホイールを一覧のスクロールへ渡す（STOP だと画像の上でホイールを回しても動かない）
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = RBMAvatar.display_name(id)
	M.accessible_name(b, RBMAvatar.display_name(id))
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(state, _flat(Color("2b2724"), RBMDesktop.PT.lightened(0.25) if state.begins_with("hover") else RBMDesktop.PX, K))
	b.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
	var pic := RBMAvatar.build(id, PICKER_TILE - 2.0 * K, "Picture")
	pic.position = Vector2(K, K)
	b.add_child(pic)
	var ring := Panel.new()
	ring.name = "SelectedRing"
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.position = Vector2(-2 * K, -2 * K)
	ring.size = Vector2(PICKER_TILE + 4 * K, PICKER_TILE + 4 * K)
	var ring_box := _flat(Color.TRANSPARENT, (RBMDesktop.MODE_COLORS["HARDCORE"] as Array)[0], 3 * K)
	ring_box.draw_center = false
	ring.add_theme_stylebox_override("panel", ring_box)
	b.add_child(ring)
	b.pressed.connect(select_in_picker.bind(id))
	list.add_child(b)
	return b

func _refresh_picker() -> void:
	if not is_instance_valid(_picker):
		return
	for b in _picker.find_children("AvatarChoice_*", "Button", true, false):
		(b.get_node("SelectedRing") as Control).visible = str(b.get_meta("avatar_id")) == _picker_choice
	var preview := _picker.find_child("AvatarPickerPreview", true, false) as Control
	# 名前を引き継ぐので、消す前に外す（残っている間は新しい物の名前が変わってしまう）
	for c in preview.get_children():
		preview.remove_child(c)
		c.queue_free()
	_label(preview, "AvatarPickerChoiceCaption", tr("選んだ画像"), Rect2(0, 0, PICKER_SIDE_W, 32), INK_COLOR, true)
	var frame := _Inset.new()
	frame.name = "AvatarPickerPreviewFrame"
	frame.fill = PREVIEW_FILL
	frame.position = Vector2(0, 40)
	frame.size = Vector2(PICKER_SIDE_W, PICKER_SIDE_W)
	preview.add_child(frame)
	var pic := RBMAvatar.build(_picker_choice, PICKER_SIDE_W - 8.0, "Picture")
	pic.position = Vector2(4, 4)
	frame.add_child(pic)
	var nm := _label(preview, "AvatarPickerChoiceName", RBMAvatar.display_name(_picker_choice), Rect2(0, 296, PICKER_SIDE_W, 60), INK_COLOR, true)
	_fit_pixel(nm, [48, 36, 24])
	if RBMDesktop.text_size(nm).x > PICKER_SIDE_W:
		# 1行に入らない名前は2行で全部出す（日本語は「（覚醒後）」の前、英語は単語の切れ目で折り返す）
		nm.text = nm.text.replace("（", "\n（")
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _unhandled_input(event: InputEvent) -> void:
	if visible and is_instance_valid(_picker) and event.is_action_pressed("ui_cancel"):
		close_picker()
		get_viewport().set_input_as_handled()
	elif visible and is_instance_valid(_name_editor) and event.is_action_pressed("ui_cancel"):
		close_name_editor()
		get_viewport().set_input_as_handled()
	elif Escape.pressed(self, event):
		# 設定・BGM の画面と同じように、Esc で「とじる」（一覧のページでは「もどる」）
		Escape.consume(self)
		if page == "main":
			close()
		else:
			show_page("main")

## 字の大きさを、欄の幅に収まる一番大きい物にする（点の字なので決まった大きさから選ぶ。それでも長ければ末尾を「…」）。
func _fit_pixel(l: Label, sizes: Array) -> void:
	var font := l.get_theme_font("font")
	var chosen: int = sizes[sizes.size() - 1]
	for s in sizes:
		if font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(s)).x <= l.size.x:
			chosen = int(s)
			break
	l.add_theme_font_size_override("font_size", chosen)

# --- 名前を変える窓（2026-12-07） ---------------------------------------------------
## 名前を変える窓を開く（text: 最初に入っている名前。空なら入力欄に薄く「無名」）。
func open_name_editor(text: String) -> void:
	close_name_editor(false)
	_name_editor = Control.new()
	_name_editor.name = "NameEditor"
	_name_editor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_name_editor.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_name_editor)
	RBMDesktop.guard_focus(_name_editor, self)
	_dim(_name_editor, "NameEditorDim")
	var win := _window(_name_editor, NAME_EDITOR_RECT, tr("名前を変える"), "NameEditorWindow")
	var w := NAME_EDITOR_RECT.size.x
	var note := _label(win, "NameEditorNote", tr("アカウントページと公開したボスの作者名に出る名前です。空欄なら「無名」と出ます。"), Rect2(28, 40, w - 56, 56), NOTE, false, true)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var edit := LineEdit.new()
	edit.name = "NameEdit"
	edit.position = Vector2(28, 104)
	edit.size = Vector2(w - 56, 56)
	edit.max_length = RBMAccountStats.MAX_NAME_LENGTH
	edit.placeholder_text = tr("無名")
	edit.clear_button_enabled = true
	for state in ["normal", "focus", "read_only"]:
		edit.add_theme_stylebox_override(state, RBMDesktop.inset_box(RBMDesktop.FIELD, 14, 6))
	edit.add_theme_font_override("font", RBMDesktop.font_regular())
	edit.add_theme_font_size_override("font_size", RBMDesktop.SIZE_MID)
	edit.add_theme_color_override("font_color", RBMDesktop.PX)
	edit.add_theme_color_override("font_placeholder_color", FAINT)
	edit.add_theme_color_override("caret_color", RBMDesktop.PX)
	RBMDesktop.style_selection(edit)
	edit.add_theme_color_override("clear_button_color", RBMDesktop.PD)
	edit.add_theme_color_override("clear_button_color_pressed", RBMDesktop.PX)
	edit.text = RBMAccountStats.sanitize_name(text)
	win.add_child(edit)
	var count := _label(win, "NameEditorCount", "", Rect2(28, 166, w - 56, 28), NOTE, false, true)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var update_count := func(value: String) -> void: count.text = "%d / %d" % [value.length(), RBMAccountStats.MAX_NAME_LENGTH]
	update_count.call(edit.text)
	edit.text_changed.connect(update_count)
	# Enter で決める・Esc でやめる（ボス名の入力と同じ）
	edit.text_submitted.connect(func(_t: String): _confirm_name())
	edit.gui_input.connect(_on_name_edit_gui_input.bind(edit))
	# ほかの人のボスを倒した記録に、名前と画像をのせるか（2027-01-01）
	_label(win, "ShowInRecordsCaption", tr("倒したボスの記録に名前と画像を"), Rect2(28, 204, w - 56, 32), INK_COLOR, true)
	_records_choice = bool(values.get("show_records", true))
	var seg_x := 28.0
	for s in [[true, tr("のせる"), "ShowInRecordsOn"], [false, tr("のせない"), "ShowInRecordsOff"]]:
		var b := _Choice.new()
		b.name = str(s[2])
		b.text = str(s[1])
		b.position = Vector2(seg_x, 242)
		b.size = Vector2(150, 40)
		b.on = bool(s[0]) == _records_choice
		b.pressed.connect(func():
			_records_choice = bool(s[0])
			for other in win.get_children():
				if other is _Choice:
					(other as _Choice).on = (str(other.name) == "ShowInRecordsOn") == _records_choice)
		win.add_child(b)
		seg_x += 158.0
	_label(win, "ShowInRecordsNote", tr("のせない時は 自分だけに見えます"), Rect2(seg_x + 8, 246, 330, 32), NOTE, false, true)
	var cancel := _pc_button(win, "NameEditorCancelButton", tr("やめる"), Rect2(w - 28 - 200 - 16 - 200, 322, 200, 40))
	cancel.pressed.connect(close_name_editor)
	# ボス名の入力（STEP1）と同じ「決定」（英語の「決める」は画像を選ぶ時の Choose なので使わない）
	var ok := _pc_button(win, "NameEditorOkButton", tr("決定"), Rect2(w - 28 - 200, 322, 200, 40), true)
	ok.pressed.connect(_confirm_name)
	# 開いたらすぐ打てるように、入力欄へフォーカス
	edit.caret_column = edit.text.length()
	_grab_later.call_deferred(edit)

func _on_name_edit_gui_input(event: InputEvent, edit: LineEdit) -> void:
	if event.is_action_pressed("ui_cancel"):
		edit.accept_event()
		close_name_editor()

## 名前を変える窓で今入っている文字（テスト・検証用）。
func name_editor_text() -> String:
	if not is_instance_valid(_name_editor):
		return ""
	var edit := _name_editor.find_child("NameEdit", true, false) as LineEdit
	return edit.text if edit != null else ""

func close_name_editor(refocus := true) -> void:
	if is_instance_valid(_name_editor):
		remove_child(_name_editor)
		_name_editor.queue_free()
	_name_editor = null
	if refocus:
		var rename := find_child("ChangeNameButton", true, false) as Button
		if rename != null:
			_grab_later.call_deferred(rename)

func _confirm_name() -> void:
	if not is_instance_valid(_name_editor):
		return
	var chosen := RBMAccountStats.sanitize_name(name_editor_text())
	var changed := chosen != current_name()
	values["name"] = chosen
	var records_changed := _records_choice != bool(values.get("show_records", true))
	values["show_records"] = _records_choice
	show_page("main")
	var rename := find_child("ChangeNameButton", true, false) as Button
	if rename != null:
		_grab_later.call_deferred(rename)
	if records_changed:
		show_records_chosen.emit(_records_choice)
	if changed:
		name_chosen.emit(chosen)

# --- 一覧（倒したボス・作ったボス・公開中のボス） -----------------------------------
## 上の帯は「もどる｜とじる」、窓の見出しは一覧の名前、中は白い欄に1行ずつ（試作 アカウント 案B の行）。
func _build_list(bar: RBMDesktopParts.Bar, title: String, rows: Array, empty_text: String) -> void:
	var back := Button.new()
	back.name = "AccountListBackButton"
	back.text = tr("もどる")
	back.pressed.connect(func(): show_page("main"))
	bar.add_menu(back)
	var shut := Button.new()
	shut.name = "AccountCloseButton"
	shut.text = tr("とじる")
	shut.pressed.connect(close)
	bar.add_menu(shut)
	var win := _window(_content, WINDOW_RECT, title, "AccountWindow")
	var ww := WINDOW_RECT.size.x
	var heading := _label(win, "AccountListTitleLabel", title, Rect2(28, 42, 600, 40), INK_COLOR, true)
	heading.size.x = RBMDesktop.text_size(heading).x
	_label(win, "AccountListCountLabel", tr("%d 体") % rows.size(), Rect2(heading.position.x + heading.size.x + 16, 42, 200, 40), RBMDesktop.PT, true)
	var field := _Inset.new()
	field.name = "AccountListField"
	field.position = Vector2(24, 88)
	field.size = Vector2(ww - 48, 512)
	win.add_child(field)
	var scroll := ScrollContainer.new()
	scroll.name = "AccountListScroll"
	scroll.position = Vector2(28, 92)
	scroll.size = Vector2(ww - 56, 504)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	win.add_child(scroll)
	RBMDesktop.style_scrollbar(scroll.get_v_scroll_bar())
	var box := VBoxContainer.new()
	box.name = "AccountListRows"
	box.custom_minimum_size = Vector2(ww - 56 - 24, 0)
	box.add_theme_constant_override("separation", 0)
	scroll.add_child(box)
	if rows.is_empty():
		var e := _label(win, "AccountListEmpty", empty_text, Rect2(28, 140, ww - 56, 36), FAINT)
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.size.y = 80
		return
	for r in rows:
		box.add_child(_row(r, box.custom_minimum_size.x))

## 1行: 左にボスの顔・名前・作者（作者の画像つき）、右に札と日付。行の下に細い線。
func _row(r: Dictionary, w: float) -> Control:
	var row := _Row.new()
	row.custom_minimum_size = Vector2(w, ROW_HEIGHT)
	row.face = _boss_face(str(r.get("appearance", "")))
	var nm := str(r.get("name", ""))
	var author := str(r.get("author", ""))
	var name_y := 4.0 if not author.is_empty() else roundf((ROW_HEIGHT - 32.0) * 0.5)
	var name_label := _label(row, "NameLabel", nm if not nm.is_empty() else str(r.get("no_name", tr("（名前の記録なし）"))), Rect2(76, name_y, 560, 32), INK_COLOR if not nm.is_empty() else FAINT, true)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not author.is_empty():
		row.add_child(RBMAvatar.build_framed(str(r.get("author_avatar", "")), Rect2(76, 38, 20, 20), RBMDesktop.PX, "AuthorAvatar"))
		var a := _label(row, "AuthorLabel", "by " + author, Rect2(102, 34, 530, 28), MUTED, false, true)
		a.clip_text = true
	var x := w - 136.0
	if int(r.get("likes", 0)) > 0:
		row.likes = int(r["likes"])
		var l := _label(row, "LikesLabel", str(row.likes), Rect2(x - 340, 0, 100, ROW_HEIGHT), Color("b52b40"), true)
		row.likes_x = l.position.x / K - 9
	var date := _label(row, "DateLabel", date_text(int(r.get("at", 0))) if int(r.get("at", 0)) > 0 else "", Rect2(x, 0, 124, ROW_HEIGHT), INK_COLOR, false, true)
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for t in (r.get("tags", []) as Array):
		var tag := Label.new()
		tag.text = str(t[0])
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		RBMDesktop.style_label(tag, t[2], false, true)
		var box := _flat(t[1], Color.TRANSPARENT, 0)
		box.set_corner_radius_all(K)
		box.content_margin_left = 10
		box.content_margin_right = 10
		box.content_margin_top = 2
		box.content_margin_bottom = 2
		tag.add_theme_stylebox_override("normal", box)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(tag)
		tag.size = RBMDesktop.text_size(tag)
		x -= tag.size.x + 12.0
		tag.position = Vector2(x, roundf((ROW_HEIGHT - tag.size.y) * 0.5))
	return row

func _defeated_rows() -> Array:
	var out: Array = []
	var list: Array = (values.get("defeated", []) as Array).duplicate()
	list.sort_custom(func(a, b): return int(a.get("at", 0)) > int(b.get("at", 0)))
	for d in list:
		var tags: Array = [_mode_tag(str(d.get("mode", "")))]
		if bool(d.get("hard", false)):
			tags.append([tr("難関"), RBMDesktop.YELLOW, RBMDesktop.PX])
		out.append({"name": d.get("name", ""), "appearance": d.get("appearance", ""), "author": d.get("author", ""),
			"author_avatar": d.get("author_avatar", ""), "at": d.get("at", 0), "tags": tags})
	return out

## 作ったボス（published_only: 公開中の物だけ）。
func _made_rows(published_only: bool) -> Array:
	var out: Array = []
	var list: Array = (values.get("made", []) as Array).duplicate()
	if published_only:
		list = list.filter(func(m): return bool(m.get("online_published", false)))
	list.sort_custom(func(a, b): return int(a.get("updated_unix_time", 0)) > int(b.get("updated_unix_time", 0)))
	for m in list:
		var tags: Array = [_mode_tag(str(m.get("creator_mode", "")))]
		if bool(m.get("online_published", false)):
			tags.append([tr("公開中"), RBMDesktop.GREEN, Color.WHITE])
		elif str(m.get("status", "")) == "clear_checked":
			tags.append([tr("クリアチェック済み"), RBMDesktop.PD, Color.WHITE])
		else:
			tags.append([tr("作成中"), RBMDesktop.PF, RBMDesktop.PX])
		out.append({"name": m.get("boss_name", ""), "no_name": tr("（名前未設定）"), "appearance": m.get("appearance_id", ""), "author": "", "at": m.get("updated_unix_time", 0), "tags": tags, "likes": int(m.get("likes", 0))})
	return out

## [文字, 地の色, 字の色]
func _mode_tag(mode: String) -> Array:
	if mode == RBMCreatorDraft.CREATOR_MODE_ADVANCED:
		return ["HARDCORE", (RBMDesktop.MODE_COLORS["HARDCORE"] as Array)[0], Color.WHITE]
	return ["SIMPLE", (RBMDesktop.MODE_COLORS["SIMPLE"] as Array)[0], Color.WHITE]

# --- 部品 ------------------------------------------------------------------
## 次のコマでフォーカスを置く（その間にページを作り直して消えていたら何もしない）。
func _grab_later(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree():
		c.grab_focus()

func _window(p: Control, r: Rect2, title: String, node_name: String) -> RBMDesktopParts.PcWindow:
	var win := RBMDesktopParts.PcWindow.new()
	win.name = node_name
	win.title = title
	win.position = r.position
	win.size = r.size
	p.add_child(win)
	return win

## 上の帯から下を少し暗く（試作 rgba(20,24,24,.45)）。
func _dim(p: Control, node_name: String) -> void:
	var dim := ColorRect.new()
	dim.name = node_name
	dim.color = Color(20 / 255.0, 24 / 255.0, 24 / 255.0, 0.45)
	dim.position = Vector2(0, RBMDesktopParts.Bar.HEIGHT)
	dim.size = Vector2(1280, 720 - RBMDesktopParts.Bar.HEIGHT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	p.add_child(dim)

func _label(p: Control, node_name: String, text: String, r: Rect2, color: Color, bold: bool = false, small: bool = false) -> Label:
	var l := Label.new()
	l.name = node_name
	l.position = r.position
	l.size = r.size
	# 字は大きさを決めた後に入れる（先に入れると、既定の字体の文字の幅まで枠が広がったまま固まる）
	l.text = text
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	RBMDesktop.style_label(l, color, bold, small)
	p.add_child(l)
	return l

## 点の字の数（k: 1 点の大きさ、試作のドット）。
func _dots(p: Control, node_name: String, text: String, r: Rect2, k: int, color: Color) -> Label:
	var l := _label(p, node_name, text, r, color)
	l.add_theme_font_override("font", RBMDesktop.dot_font())
	l.add_theme_font_size_override("font_size", RBMDesktop.DOT_SIZE * k)
	return l

func _pc_button(p: Control, node_name: String, text: String, r: Rect2, default_button: bool = false) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	RBMDesktop.style_pc_button(b, RBMDesktop.SIZE, default_button)
	b.clip_text = true
	p.add_child(b)
	return b

static func _flat(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(width)
	return s

## 討伐記録の箱（試作: 白い地に色の太い枠、左上に名前・下に「倒したボス」、右に点の字の数）。
func _stat(p: Control, r: Rect2, caption: String, value: String, col: Color, node_name: String) -> void:
	var c := Panel.new()
	c.name = node_name
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_theme_stylebox_override("panel", _flat(Color.WHITE, col, 2 * K))
	p.add_child(c)
	var cap := _label(c, "CaptionLabel", caption, Rect2(16, 12, r.size.x * 0.7, 32), col, true)
	cap.clip_text = true
	_label(c, "SubLabel", tr("倒したボス", "stat_card"), Rect2(16, 44, r.size.x - 100, 28), FAINT, false, true).clip_text = true
	var v := _dots(c, "ValueLabel", value, Rect2(r.size.x * 0.4, 36, r.size.x * 0.6 - 20, 36), 2, col)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

## 日付（その PC の時刻で 2026/12/10）。
static func date_text(unix: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	var d := Time.get_datetime_dict_from_unix_time(unix + bias * 60)
	return "%04d/%02d/%02d" % [int(d.year), int(d.month), int(d.day)]

## ボスの顔を枠の大きさに合わせて、はみ出す分を切って描く。
static func draw_face(ci: CanvasItem, tex: Texture2D, r: Rect2) -> void:
	if tex == null:
		return
	var ts := tex.get_size()
	var src := Rect2(Vector2.ZERO, ts)
	if r.size.x / r.size.y > ts.x / ts.y:
		src.size.y = ts.x * r.size.y / r.size.x
	else:
		src.size.x = ts.y * r.size.x / r.size.y
	src.position = (ts - src.size) * 0.5
	ci.draw_texture_rect_region(tex, r, src)

## 白い欄（試作 pin）。
class _Inset:
	extends Control
	var fill := RBMDesktop.FIELD
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		RBMDesktop.inset(self, 0, 0, size.x / RBMDesktop.K, size.y / RBMDesktop.K, fill)

## 会員証（試作 idcard）: 影・クリーム色の角の丸い紙・赤茶の帯に「MAKERS & CHALLENGERS」と「会員証」・薄い点の地。
class _IdCard:
	extends Control
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		var w := size.x / RBMDesktop.K
		var h := size.y / RBMDesktop.K
		RBMDesktop.round_rect(self, 3, 4, w, h, Color(0, 0, 0, 0.28), 3)
		RBMDesktop.round_rect(self, 0, 0, w, h, Color("fbf6e8"), 3)
		RBMDesktop.rect(self, 2, 2, w - 4, 20, RBMDesktop.PT)
		RBMDesktop.draw_text(self, 12, 6, "MAKERS & CHALLENGERS", 12, Color("fff1dc"), true)
		var badge := tr("会員証")
		RBMDesktop.draw_text(self, w - 12 - RBMDesktop.text_width(badge, true), 7, badge, 12, Color("f3c9a8"), true)
		var i := 0.0
		while i < w:
			var j := 30.0
			while j < h - 8:
				RBMDesktop.rect(self, 4 + fmod(i, w - 8), j, 1, 1, Color("eadfc4"))
				j += 9
			i += 9

## フォルダ（試作: 出っ張った灰色の札に色つきのフォルダ・名前・数・中のボスの顔3つ・右に矢印）。
class _Folder:
	extends Button
	var folder_color := Color("e0b04a")
	var faces: Array[Texture2D] = []
	var likes := 0
	var likes_x := 0.0
	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var empty := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, empty)
		add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
	func _draw() -> void:
		var w := size.x / RBMDesktop.K
		var h := size.y / RBMDesktop.K
		var mode := get_draw_mode()
		var down := mode == DRAW_PRESSED or mode == DRAW_HOVER_PRESSED
		var hover := mode == DRAW_HOVER
		RBMDesktop.rect(self, 0, 0, w, h, RBMDesktop.PX)
		var face := RBMDesktop.PH.lerp(RBMDesktop.PF, 0.5) if hover else RBMDesktop.PF
		if down:
			RBMDesktop.bevel(self, 1, 1, w - 2, h - 2, face, RBMDesktop.PD, RBMDesktop.PH, 2)
		else:
			RBMDesktop.bevel(self, 1, 1, w - 2, h - 2, face, RBMDesktop.PH, RBMDesktop.PD, 2)
		# フォルダの絵（試作 DI.folder）
		var fx := 11.0
		var fy := 9.0
		RBMDesktop.round_rect(self, fx + 2, fy + 6, 12, 6, RBMDesktop.PX, 1)
		RBMDesktop.round_rect(self, fx + 3, fy + 7, 10, 5, folder_color, 1)
		RBMDesktop.round_rect(self, fx + 2, fy + 9, 28, 19, RBMDesktop.PX, 1)
		RBMDesktop.round_rect(self, fx + 3, fy + 10, 26, 17, folder_color, 1)
		RBMDesktop.rect(self, fx + 3, fy + 10, 26, 2, folder_color.lightened(0.35))
		RBMDesktop.rect(self, fx + 3, fy + 25, 26, 2, folder_color.darkened(0.3))
		# 中のボスの顔（試作 26×30、間 30）
		for k in range(faces.size()):
			var x := 13.0 + k * 30.0
			RBMDesktop.rect(self, x - 1, 50, 28, 32, RBMDesktop.PX)
			RBMAccountPage.draw_face(self, faces[k], Rect2(x * RBMDesktop.K, 51 * RBMDesktop.K, 26 * RBMDesktop.K, 30 * RBMDesktop.K))
		RBMDesktop.draw_icon(self, "R", w - 19, 61, RBMDesktop.PX)
		if likes > 0:
			Heart.draw(self, Vector2(likes_x, 33), 11, "sticker", Vector2.ONE, 1.0)

## 「のせる｜のせない」の1つ。選んでいる方は青。
class _Choice:
	extends Button
	var on := false:
		set(v):
			on = v
			queue_redraw()
	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		add_theme_font_size_override("font_size", 1)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			add_theme_color_override(c, Color.TRANSPARENT)
	func _draw() -> void:
		var k := RBMDesktop.K
		var w := size.x / k
		var h := size.y / k
		RBMDesktop.rect(self, 0, 0, w, h, RBMDesktop.PX)
		RBMDesktop.rect(self, 1, 1, w - 2, h - 2, RBMDesktop.BLUE if on else RBMDesktop.FIELD)
		RBMDesktop.draw_text(self, 0, 4, text, 12, Color.WHITE if on else RBMDesktop.PX, true, HORIZONTAL_ALIGNMENT_CENTER, w)

## 一覧の1行（左にボスの顔、下に細い線）。
class _Row:
	extends Control
	var likes := 0
	var likes_x := 0.0
	var face: Texture2D
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		var k := RBMDesktop.K
		draw_rect(Rect2(8, 6, 56, size.y - 12), RBMDesktop.PX)
		if face != null:
			RBMAccountPage.draw_face(self, face, Rect2(8 + k, 6 + k, 56 - 2 * k, size.y - 12 - 2 * k))
		draw_rect(Rect2(0, size.y - k, size.x, k), Color("d5cdbb"))
		if likes > 0:
			Heart.draw(self, Vector2(likes_x, size.y / k / 2.0), 11, "sticker", Vector2.ONE, 1.0)
