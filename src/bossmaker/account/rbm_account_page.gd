class_name RBMAccountPage
extends Control

## アカウントページ（2026-12-03 案C で作り、2026-12-07 ユーザーが案B「名札と棚」から「最近倒したボス」の棚を除いた形を採用。
## 実績は作らない）。ホーム右上の「アカウント」で開く。表示専用で、戦闘・乱数・保存データの中身には触れない（読むだけ）。
## 見た目は挑戦の画面と同じ部品（RBMMenuUi・RBMChallengeListStyle）。
## - 名札: アカウントの画像（RBMAvatar。「画像を変える」で選ぶ）・名前・記録を始めた日・挑戦と勝利の回数・
##   討伐記録（SIMPLE／HARDCORE／難関ボス討伐）。
## - 入口: 「倒したボス」（討伐記録の一覧）・「作ったボス」（手元に保存したボスの一覧）・「公開中のボス」（そのうち公開中の物）。
##   お気に入りは発売後に回したので入口も出さない（2026-12-07）。
## 値は open() のたびに読み直す（data_source が返す物）。言語を切り替えたら作り直す。
## 画像を決めたら avatar_chosen を出す（保存とサーバーへの反映は RBMGameRoot）。
## 名前（2026-12-07、ユーザー「Steam のアカウント名だと個人情報がもれるので自分で設定できるように、初期は無名」）:
##   「名前を変える」で開く窓で決める。空＝「無名」。決めたら name_chosen を出す（保存は RBMGameRoot、RBMAccountStats の name）。
## 試作: prototypes/account_page_2026-12-03（案A・B・C）、prototypes/account_page_2026-12-07（案A・B・C・画像を選ぶ画面）。

signal closed
## 画像を選び直した時（RBMAvatar の id。空＝初期のアイコン）。
signal avatar_chosen(id: String)
## 名前を決め直した時（RBMAccountStats.sanitize_name 済み。空＝無名）。
signal name_chosen(player_name: String)

const S := preload("res://src/bossmaker/challenge/rbm_challenge_list_style.gd")
const M := preload("res://src/bossmaker/challenge/rbm_menu_ui.gd")
## 名札と入口（縦に並べて、見出しの下の残りの高さの真ん中に置く）
const CARD_SIZE := Vector2(1000, 236)
const NAV_SIZE := Vector2(320, 104)
const NAV_GAP := 20.0
const CARD_NAV_GAP := 24.0
const CONTENT_TOP := 96.0
const CONTENT_BOTTOM := 704.0
const AVATAR_SIZE := 180.0
const ROW_HEIGHT := 58.0
## 画像を選ぶ窓
const PICKER_RECT := Rect2(220, 65, 840, 590)
const PICKER_TILE := 80.0
const PICKER_GAP := 12.0
const PICKER_COLUMNS := 8
## 画像の一覧のスクロールの範囲（窓の中）と、一覧の中の左・上の余白（選んでいる印・フォーカスの枠がはみ出す分）と、見出しの間
const PICKER_SCROLL_RECT := Rect2(24, 100, 800, 340)
const PICKER_LIST_X := 16.0
const PICKER_LIST_TOP := 6.0
const PICKER_SECTION_GAP := 14.0
## 名前を変える窓
const NAME_EDITOR_RECT := Rect2(290, 212, 700, 296)
## 名札の名前の字の大きさ（長い名前は欄に収まるまで小さくする）
const NAME_FONT_SIZE := 30
const NAME_FONT_MIN := 20

## 値を返す Callable（RBMGameRoot が渡す）: {name, since_unix, counts{simple,hardcore,hard}, challenges, wins, avatar, defeated[], made[]}
## defeated: [{boss_id, name, appearance, author, author_avatar, mode, hard, at}]、made: RBMLocalStageRepository.list() の行
var data_source: Callable
var values: Dictionary = {}
var page := "main"
var _content: Control
var _picker: Control
var _picker_choice := RBMAvatar.DEFAULT
var _name_editor: Control

func _ready() -> void:
	name = "AccountPage"
	set_meta("world_skip", true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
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

## 言語を切り替えた時（開いていれば今のページを作り直す）。
func refresh_locale() -> void:
	if visible:
		var picking := is_instance_valid(_picker)
		var naming := is_instance_valid(_name_editor)
		var typed := name_editor_text() if naming else ""
		show_page(page)
		if picking:
			open_picker(_picker_choice)
		if naming:
			open_name_editor(typed)

func show_page(which: String) -> void:
	page = which
	_picker = null
	_name_editor = null
	for c in get_children():
		c.queue_free()
	_content = Control.new()
	_content.name = "Content"
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_content)
	M.add_backdrop(_content, "AccountBackdrop")
	match which:
		"defeated":
			_build_list(tr("倒したボス"), _defeated_rows(), tr("まだ倒したボスはいません。挑戦で勝つと、ここに並びます。"))
		"made":
			_build_list(tr("作ったボス"), _made_rows(false), tr("まだボスを作っていません。"))
		"published":
			_build_list(tr("公開中のボス"), _made_rows(true), tr("公開中のボスはありません。ボス作成の最後の画面でオンラインに公開できます。"))
		_:
			_build_main()

func current_avatar() -> String:
	return RBMAvatar.normalize(str(values.get("avatar", RBMAvatar.DEFAULT)))

## 今の名前（空＝無名）。
func current_name() -> String:
	return RBMAccountStats.sanitize_name(str(values.get("name", "")))

# --- 名札 ------------------------------------------------------------------
func _build_main() -> void:
	var back := Button.new()
	back.name = "AccountBackButton"
	back.pressed.connect(close)
	M.header(_content, back, tr("戻る"), tr("アカウント"), tr("あなたの記録"), "AccountTitleLabel", "AccountSubtitleLabel")
	var block_h := CARD_SIZE.y + CARD_NAV_GAP + NAV_SIZE.y
	var top := roundf(CONTENT_TOP + (CONTENT_BOTTOM - CONTENT_TOP - block_h) * 0.5)
	var card_rect := Rect2(roundf((1280.0 - CARD_SIZE.x) * 0.5), top, CARD_SIZE.x, CARD_SIZE.y)
	var card := _panel(_content, card_rect, Color("0d151b", 0.96), Color(S.ACCENT_SOFT, 0.9), "ProfileCard")
	S.corner_marks(card, Rect2(Vector2.ZERO, CARD_SIZE), S.ACCENT_SOFT)
	S.gradient_rect(card, Rect2(0, 0, CARD_SIZE.x, 110), Color(S.ACCENT_SOFT, 0.18), Color(S.ACCENT_SOFT, 0.0))
	var frame := _panel(card, Rect2(28, 28, AVATAR_SIZE, AVATAR_SIZE), Color("101c24"), Color(S.ACCENT_SOFT, 0.9), "AvatarFrame")
	var pic := RBMAvatar.build(current_avatar(), AVATAR_SIZE - 8.0, "Avatar")
	pic.position = Vector2(4, 4)
	frame.add_child(pic)
	var change := Button.new()
	change.name = "ChangeAvatarButton"
	change.text = tr("画像を変える")
	change.add_theme_font_size_override("font_size", 15)
	S.button_style(change)
	change.focus_mode = Control.FOCUS_ALL
	card.add_child(change)
	change.pressed.connect(func(): open_picker(current_avatar()))
	# 「画像を変える」の下に「名前を変える」（2026-12-07）。2つは同じ幅で右にそろえる。
	var rename := Button.new()
	rename.name = "ChangeNameButton"
	rename.text = tr("名前を変える")
	rename.add_theme_font_size_override("font_size", 15)
	S.button_style(rename)
	rename.focus_mode = Control.FOCUS_ALL
	card.add_child(rename)
	rename.pressed.connect(func(): open_name_editor(current_name()))
	var button_w := maxf(150.0, maxf(change.get_combined_minimum_size().x, rename.get_combined_minimum_size().x))
	change.size = Vector2(button_w, 36)
	change.position = Vector2(CARD_SIZE.x - 28.0 - button_w, 32)
	rename.size = Vector2(button_w, 36)
	rename.position = Vector2(change.position.x, 76)
	var text_x := 28.0 + AVATAR_SIZE + 28.0
	# 名前は自分で決めた物だけ（Steam の名前は出さない）。決めていなければ「無名」。
	var player_name := current_name()
	var name_label := S.label(card, player_name if not player_name.is_empty() else tr("無名"), Rect2(text_x, 30, change.position.x - text_x - 16.0, 40), NAME_FONT_SIZE, S.TEXT, "PlayerNameLabel")
	_fit_font(name_label, NAME_FONT_SIZE, NAME_FONT_MIN)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# 記録を始めた日・挑戦した回数・勝った回数（1行）
	var x := text_x
	var since := int(values.get("since_unix", 0))
	if since > 0:
		var s := S.label(card, tr("記録の開始 %s") % date_text(since), Rect2(x, 76, 300, 24), 13, S.MUTED, "SinceLabel")
		s.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		x += s.get_combined_minimum_size().x + 28.0
	for l in [[tr("挑戦した回数"), int(values.get("challenges", 0)), "Challenges"], [tr("勝った回数"), int(values.get("wins", 0)), "Wins"]]:
		var cap := S.label(card, str(l[0]), Rect2(x, 76, 200, 24), 13, S.MUTED, "Line%sCaption" % l[2])
		cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		x += cap.get_combined_minimum_size().x + 8.0
		var n := _num(card, str(l[1]), Rect2(x, 74, 120, 28), 20, S.TEXT, "Line%sValue" % l[2])
		x += n.get_combined_minimum_size().x + 28.0
	# 討伐記録（体験版は HARDCORE の討伐が起きないので、HARDCORE の数は出さず2つで横いっぱいにする。挑戦トップと同じ）
	var counts: Dictionary = values.get("counts", {})
	var demo := RBMEdition.is_demo()
	var boxes := 2 if demo else 3
	var stats_w := CARD_SIZE.x - text_x - 28.0
	var w := (stats_w - 14.0 * (boxes - 1)) / boxes
	var sy := 124.0
	_stat(card, Rect2(text_x, sy, w, 70), "SIMPLE", str(int(counts.get("simple", 0))), S.SILVER, S.CARD_EDGE, true, false, "StatSimple")
	if not demo:
		_stat(card, Rect2(text_x + w + 14, sy, w, 70), "HARDCORE", str(int(counts.get("hardcore", 0))), S.HARD, S.HARD_EDGE, true, false, "StatHardcore")
	_stat(card, Rect2(text_x + (w + 14) * (boxes - 1), sy, w, 70), tr("難関ボス討伐"), str(int(counts.get("hard", 0))), S.GOLD, S.GOLD_EDGE, false, true, "StatHard")
	# 英語の「Rare Clears」だけでは基準が分からないので、クリア率5%以下の意味を小さく添える（2026-10-17 ユーザー指定。
	# 2026-12-15 に挑戦トップから討伐記録を外したので、ここへ移した）。日本語の表記は変えない。
	if not TranslationServer.get_locale().begins_with("ja"):
		var hard_box := card.get_node("StatHard") as Control
		var caption := hard_box.get_node("CaptionLabel") as Label
		var note := S.label(hard_box, "≤5%", Rect2(16 + caption.get_combined_minimum_size().x + 8, 0, 60, hard_box.size.y), 12, Color(S.GOLD, 0.75), "RareClearThreshold")
		note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		note.add_theme_font_override("font", S.number_font())
	# 入口
	var made: Array = values.get("made", [])
	var published := made.filter(func(r): return bool(r.get("online_published", false))).size()
	var navs := [["defeated", tr("倒したボス"), (values.get("defeated", []) as Array).size(), "DefeatedBossesButton"],
		["made", tr("作ったボス"), made.size(), "MadeBossesButton"],
		["published", tr("公開中のボス"), published, "PublishedBossesButton"]]
	var left := card_rect.position.x + (CARD_SIZE.x - (NAV_SIZE.x * 3 + NAV_GAP * 2)) * 0.5
	var nav_y := card_rect.end.y + CARD_NAV_GAP
	for i in range(navs.size()):
		_nav(Rect2(left + i * (NAV_SIZE.x + NAV_GAP), nav_y, NAV_SIZE.x, NAV_SIZE.y), navs[i])

func _nav(r: Rect2, n: Array) -> void:
	var b := Button.new()
	b.name = str(n[3])
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_ALL
	M.card_styles(b, false, Vector4(20, 18, 44, r.size.y - 56))
	M.card_title(b, str(n[1]), 18, S.TEXT)
	_content.add_child(b)
	S.rect(b, Rect2(20, 0, 36, 2), S.ACCENT_SOFT)
	_num(b, tr("%d 体") % int(n[2]), Rect2(20, 54, r.size.x - 60, 32), 22, S.EMPHASIS, "ValueLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var arrow := M.arrow(b, Vector2(r.size.x - 34, r.size.y * 0.5 - 8.0), Color(S.SILVER, 0.6))
	M.on_highlight(b, func(on: bool) -> void: arrow.set_color(S.ACCENT if on else Color(S.SILVER, 0.6)))
	var which := str(n[0])
	b.pressed.connect(func(): show_page(which))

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
	var dim := ColorRect.new()
	dim.name = "AvatarPickerDim"
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_picker.add_child(dim)
	var win := _panel(_picker, PICKER_RECT, Color(S.PANEL, 0.98), S.ACCENT_SOFT, "AvatarPickerWindow")
	win.mouse_filter = Control.MOUSE_FILTER_STOP
	S.rect(win, Rect2(0, 0, PICKER_RECT.size.x, 3), S.ACCENT_SOFT)
	M.shadow(S.label(win, tr("画像を選ぶ"), Rect2(40, 22, 600, 40), 28, S.TEXT, "AvatarPickerTitle"))
	S.label(win, tr("公開したボスの作者名の横にも出ます"), Rect2(40, 62, 760, 20), 13, S.MUTED, "AvatarPickerNote")
	S.rect(win, Rect2(40, 92, 760, 1), S.PANEL_EDGE)
	# 画像の一覧は窓の中でスクロールする（2026-12-07「まだ種類は増やすから窓の中でスクロールできるようにして」）
	var scroll := ScrollContainer.new()
	scroll.name = "AvatarPickerScroll"
	scroll.position = PICKER_SCROLL_RECT.position
	scroll.size = PICKER_SCROLL_RECT.size
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	win.add_child(scroll)
	S.style_scrollbar(scroll.get_v_scroll_bar())
	var list := Control.new()
	list.name = "AvatarPickerList"
	scroll.add_child(list)
	var tiles: Array[Button] = []
	var first_x := PICKER_LIST_X
	# 初期のアイコンと味方の見出しがつながって読めないよう、間を広めに空ける。味方の覚醒は味方の真下にそろえる。
	var ally_x := first_x + PICKER_TILE + 56.0
	var y := PICKER_LIST_TOP
	S.label(list, tr("初期のアイコン"), Rect2(first_x, y, 200, 22), 14, S.SILVER, "AvatarPickerDefaultCaption")
	S.label(list, tr("味方"), Rect2(ally_x, y, 200, 22), 14, S.SILVER, "AvatarPickerAlliesCaption")
	y += 26.0
	tiles.append(_picker_tile(list, RBMAvatar.DEFAULT, Vector2(first_x, y)))
	var allies := RBMAvatar.ally_choices()
	for i in range(allies.size()):
		tiles.append(_picker_tile(list, allies[i], Vector2(ally_x + i * (PICKER_TILE + PICKER_GAP), y)))
	y += PICKER_TILE + PICKER_SECTION_GAP
	S.label(list, tr("味方の覚醒"), Rect2(ally_x, y, 300, 22), 14, S.SILVER, "AvatarPickerAlliesAwakenedCaption")
	y += 26.0
	var ally_awakened := RBMAvatar.ally_awakened_choices()
	for i in range(ally_awakened.size()):
		tiles.append(_picker_tile(list, ally_awakened[i], Vector2(ally_x + i * (PICKER_TILE + PICKER_GAP), y)))
	y += PICKER_TILE + PICKER_SECTION_GAP
	for section in [["ボス", "AvatarPickerBossesCaption", RBMAvatar.boss_choices()], ["覚醒したボス", "AvatarPickerBossesAwakenedCaption", RBMAvatar.boss_awakened_choices()],
			["ボスのしるし", "AvatarPickerBossSigilsCaption", RBMAvatar.boss_sigil_choices()], ["味方の得物", "AvatarPickerAllySigilsCaption", RBMAvatar.ally_sigil_choices()]]:
		var ids: Array[String] = section[2]
		if ids.is_empty():
			continue
		S.label(list, tr(str(section[0])), Rect2(first_x, y, 300, 22), 14, S.SILVER, str(section[1]))
		y += 26.0
		for i in range(ids.size()):
			tiles.append(_picker_tile(list, ids[i], Vector2(first_x + (i % PICKER_COLUMNS) * (PICKER_TILE + PICKER_GAP), y + (i / PICKER_COLUMNS) * (PICKER_TILE + PICKER_GAP))))
		var rows := ceili(ids.size() / float(PICKER_COLUMNS))
		y += rows * PICKER_TILE + (rows - 1) * PICKER_GAP + PICKER_SECTION_GAP
	list.custom_minimum_size = Vector2(PICKER_SCROLL_RECT.size.x - 16.0, y - PICKER_SECTION_GAP + 8.0)
	# 一覧の下の区切り（一覧がここで切れて、下に続くことが分かるように）
	S.rect(win, Rect2(40, PICKER_SCROLL_RECT.end.y + 4.0, 760, 1), S.PANEL_EDGE)
	# 選んでいる画像と、やめる・決める
	var preview := Control.new()
	preview.name = "AvatarPickerPreview"
	preview.position = Vector2(40, 450)
	preview.size = Vector2(380, 72)
	win.add_child(preview)
	var cancel := Button.new()
	cancel.name = "AvatarPickerCancelButton"
	cancel.text = tr("やめる")
	cancel.position = Vector2(430, 520)
	cancel.size = Vector2(180, 46)
	cancel.add_theme_font_size_override("font_size", 15)
	S.button_style(cancel)
	cancel.focus_mode = Control.FOCUS_ALL
	cancel.pressed.connect(close_picker)
	win.add_child(cancel)
	var ok := Button.new()
	ok.name = "AvatarPickerOkButton"
	ok.text = tr("決める")
	ok.position = Vector2(620, 520)
	ok.size = Vector2(180, 46)
	ok.add_theme_font_size_override("font_size", 15)
	S.button_style(ok, true)
	ok.focus_mode = Control.FOCUS_ALL
	ok.pressed.connect(_confirm_picker)
	win.add_child(ok)
	_refresh_picker()
	for t in tiles:
		if str(t.get_meta("avatar_id")) == _picker_choice:
			# そこにフォーカスを置き、選んでいる画像が一覧の真ん中に来るようにスクロールする
			t.grab_focus.call_deferred()
			_scroll_to_choice.call_deferred(scroll, t)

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
		change.grab_focus.call_deferred()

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
		change.grab_focus.call_deferred()
	if changed:
		avatar_chosen.emit(chosen)

func _picker_tile(win: Control, id: String, at: Vector2) -> Button:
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
		b.add_theme_stylebox_override(state, S.box(Color("101c24"), Color(S.SILVER, 0.7) if state.begins_with("hover") else Color(S.CARD_EDGE, 0.9)))
	b.add_theme_stylebox_override("focus", S.focus_ring())
	var pic := RBMAvatar.build(id, PICKER_TILE - 8.0, "Picture")
	pic.position = Vector2(4, 4)
	b.add_child(pic)
	var ring := Panel.new()
	ring.name = "SelectedRing"
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.position = Vector2(-3, -3)
	ring.size = Vector2(PICKER_TILE + 6, PICKER_TILE + 6)
	var ring_box := S.box(Color.TRANSPARENT, S.ACCENT, 3)
	ring_box.draw_center = false
	ring.add_theme_stylebox_override("panel", ring_box)
	b.add_child(ring)
	b.pressed.connect(select_in_picker.bind(id))
	win.add_child(b)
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
	var frame := _panel(preview, Rect2(0, 0, 72, 72), Color("101c24"), Color(S.ACCENT_SOFT, 0.9), "AvatarPickerPreviewFrame")
	var pic := RBMAvatar.build(_picker_choice, 66, "Picture")
	pic.position = Vector2(3, 3)
	frame.add_child(pic)
	S.label(preview, RBMAvatar.display_name(_picker_choice), Rect2(86, 10, 290, 26), 18, S.TEXT, "AvatarPickerChoiceName")
	S.label(preview, tr("選んでいる画像"), Rect2(86, 38, 290, 20), 13, S.MUTED, "AvatarPickerChoiceCaption")

func _unhandled_input(event: InputEvent) -> void:
	if visible and is_instance_valid(_picker) and event.is_action_pressed("ui_cancel"):
		close_picker()
		get_viewport().set_input_as_handled()
	elif visible and is_instance_valid(_name_editor) and event.is_action_pressed("ui_cancel"):
		close_name_editor()
		get_viewport().set_input_as_handled()

## 字の大きさを、欄の幅に収まるまで小さくする（min まで。それでも長ければ末尾を「…」）。
func _fit_font(l: Label, size: int, min_size: int) -> void:
	var font := l.get_theme_font("font")
	var s := size
	while s > min_size and font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > l.size.x:
		s -= 1
	l.add_theme_font_size_override("font_size", s)

# --- 名前を変える窓（2026-12-07） ---------------------------------------------------
## 名前を変える窓を開く（text: 最初に入っている名前。空なら入力欄に薄く「無名」）。
func open_name_editor(text: String) -> void:
	close_name_editor(false)
	_name_editor = Control.new()
	_name_editor.name = "NameEditor"
	_name_editor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_name_editor.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_name_editor)
	var dim := ColorRect.new()
	dim.name = "NameEditorDim"
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_name_editor.add_child(dim)
	var win := _panel(_name_editor, NAME_EDITOR_RECT, Color(S.PANEL, 0.98), S.ACCENT_SOFT, "NameEditorWindow")
	win.mouse_filter = Control.MOUSE_FILTER_STOP
	var w := NAME_EDITOR_RECT.size.x
	S.rect(win, Rect2(0, 0, w, 3), S.ACCENT_SOFT)
	M.shadow(S.label(win, tr("名前を変える"), Rect2(40, 22, w - 80, 40), 28, S.TEXT, "NameEditorTitle"))
	var note := S.label(win, tr("アカウントページと公開したボスの作者名に出る名前です。空欄なら「無名」と出ます。"), Rect2(40, 62, w - 80, 20), 13, S.MUTED, "NameEditorNote")
	note.clip_text = true
	S.rect(win, Rect2(40, 92, w - 80, 1), S.PANEL_EDGE)
	var edit := LineEdit.new()
	edit.name = "NameEdit"
	edit.position = Vector2(40, 112)
	edit.size = Vector2(w - 80, 52)
	edit.max_length = RBMAccountStats.MAX_NAME_LENGTH
	edit.placeholder_text = tr("無名")
	edit.clear_button_enabled = true
	M.search_field(edit)
	edit.add_theme_font_size_override("font_size", 22)
	edit.text = RBMAccountStats.sanitize_name(text)
	win.add_child(edit)
	var count := S.label(win, "", Rect2(40, 170, w - 80, 20), 13, S.MUTED, "NameEditorCount")
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	M.number_font(count)
	var update_count := func(value: String) -> void: count.text = "%d / %d" % [value.length(), RBMAccountStats.MAX_NAME_LENGTH]
	update_count.call(edit.text)
	edit.text_changed.connect(update_count)
	# Enter で決める・Esc でやめる（ボス名の入力と同じ）
	edit.text_submitted.connect(func(_t: String): _confirm_name())
	edit.gui_input.connect(_on_name_edit_gui_input.bind(edit))
	var cancel := Button.new()
	cancel.name = "NameEditorCancelButton"
	cancel.text = tr("やめる")
	cancel.position = Vector2(w - 40 - 180 - 10 - 180, 226)
	cancel.size = Vector2(180, 46)
	cancel.add_theme_font_size_override("font_size", 15)
	S.button_style(cancel)
	cancel.focus_mode = Control.FOCUS_ALL
	cancel.pressed.connect(close_name_editor)
	win.add_child(cancel)
	var ok := Button.new()
	ok.name = "NameEditorOkButton"
	# ボス名の入力（STEP1）と同じ「決定」（英語の「決める」は画像を選ぶ時の Choose なので使わない）
	ok.text = tr("決定")
	ok.position = Vector2(w - 40 - 180, 226)
	ok.size = Vector2(180, 46)
	ok.add_theme_font_size_override("font_size", 15)
	S.button_style(ok, true)
	ok.focus_mode = Control.FOCUS_ALL
	ok.pressed.connect(_confirm_name)
	win.add_child(ok)
	# 開いたらすぐ打てるように、入力欄へフォーカス
	edit.caret_column = edit.text.length()
	edit.grab_focus.call_deferred()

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
			rename.grab_focus.call_deferred()

func _confirm_name() -> void:
	if not is_instance_valid(_name_editor):
		return
	var chosen := RBMAccountStats.sanitize_name(name_editor_text())
	var changed := chosen != current_name()
	values["name"] = chosen
	show_page("main")
	var rename := find_child("ChangeNameButton", true, false) as Button
	if rename != null:
		rename.grab_focus.call_deferred()
	if changed:
		name_chosen.emit(chosen)

# --- 一覧（倒したボス・作ったボス・公開中のボス） -----------------------------------
func _build_list(title: String, rows: Array, empty_text: String) -> void:
	var back := Button.new()
	back.name = "AccountListBackButton"
	back.pressed.connect(func(): show_page("main"))
	M.header(_content, back, tr("アカウント"), title, tr("%d 体") % rows.size(), "AccountListTitleLabel", "AccountListCountLabel")
	var scroll := ScrollContainer.new()
	scroll.name = "AccountListScroll"
	scroll.position = Vector2(40, 96)
	scroll.size = Vector2(1200, 600)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content.add_child(scroll)
	S.style_scrollbar(scroll.get_v_scroll_bar())
	var box := VBoxContainer.new()
	box.name = "AccountListRows"
	box.custom_minimum_size = Vector2(1184, 0)
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)
	if rows.is_empty():
		var e := S.label(_content, empty_text, Rect2(40, 140, 1200, 30), 16, S.MUTED, "AccountListEmpty")
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	for r in rows:
		box.add_child(_row(r))

## 1行: 左に立ち絵・名前・作者（作者の画像つき）、右に札と日付。
func _row(r: Dictionary) -> Control:
	var row := Panel.new()
	row.custom_minimum_size = Vector2(1184, ROW_HEIGHT)
	row.add_theme_stylebox_override("panel", S.box(Color(S.CARD, 0.93), Color(S.CARD_EDGE, 0.8)))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var thumb := _panel(row, Rect2(8, 5, ROW_HEIGHT - 10, ROW_HEIGHT - 10), S.INSET, Color(S.CARD_EDGE, 0.8), "Thumb")
	var asset := RBMVisualAssets.boss_asset(str(r.get("appearance", "")))
	if not asset.is_empty():
		var tex := TextureRect.new()
		tex.texture = S.fitted_sprite(asset, thumb.size - Vector2(6, 6))
		tex.position = Vector2(3, 3)
		tex.size = thumb.size - Vector2(6, 6)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		thumb.add_child(tex)
	var nm := str(r.get("name", ""))
	var author := str(r.get("author", ""))
	var name_y := 6.0 if not author.is_empty() else roundf((ROW_HEIGHT - 24.0) * 0.5)
	var name_label := S.label(row, nm if not nm.is_empty() else tr("（名前の記録なし）"), Rect2(ROW_HEIGHT + 6, name_y, 640, 24), 16, S.TEXT if not nm.is_empty() else S.DIM, "NameLabel")
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not author.is_empty():
		row.add_child(RBMAvatar.build_framed(str(r.get("author_avatar", "")), Rect2(ROW_HEIGHT + 6, 31, 18, 18), Color(S.CARD_EDGE, 0.9), "AuthorAvatar"))
		var a := S.label(row, "by " + author, Rect2(ROW_HEIGHT + 30, 30, 616, 20), 12, S.MUTED, "AuthorLabel")
		a.clip_text = true
	var x := 1184.0 - 120.0
	var date := _num(row, date_text(int(r.get("at", 0))) if int(r.get("at", 0)) > 0 else "", Rect2(x, 0, 104, ROW_HEIGHT), 14, S.MUTED, "DateLabel")
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for t in (r.get("tags", []) as Array):
		var tag := M.tag(row, str(t[0]), Vector2.ZERO, t[1], t[2], Color(S.INSET, 0.9), bool(t[3]))
		tag.size = tag.get_combined_minimum_size()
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
			tags.append([tr("難関"), S.GOLD, S.GOLD_EDGE, false])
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
			tags.append([tr("公開中"), S.ACCENT, S.ACCENT_SOFT, false])
		elif str(m.get("status", "")) == "clear_checked":
			tags.append([tr("クリアチェック済み"), S.SILVER, Color("3a4a53"), false])
		else:
			tags.append([tr("作成中"), S.DIM, Color(S.CARD_EDGE, 0.8), false])
		out.append({"name": m.get("boss_name", ""), "appearance": m.get("appearance_id", ""), "author": "", "at": m.get("updated_unix_time", 0), "tags": tags})
	return out

func _mode_tag(mode: String) -> Array:
	if mode == RBMCreatorDraft.CREATOR_MODE_ADVANCED:
		return ["HARDCORE", S.HARD, S.HARD_EDGE, true]
	return ["SIMPLE", S.SILVER, Color("3a4a53"), true]

# --- 部品 ------------------------------------------------------------------
func _panel(p: Control, r: Rect2, fill: Color, edge: Color, node_name: String) -> Panel:
	var c := Panel.new()
	c.name = node_name
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_theme_stylebox_override("panel", S.box(fill, edge))
	p.add_child(c)
	return c

func _num(p: Control, text: String, r: Rect2, size: int, col: Color, node_name: String) -> Label:
	var l := S.label(p, text, r, size, col, node_name)
	l.add_theme_font_override("font", S.number_font())
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _stat(p: Control, r: Rect2, caption: String, value: String, col: Color, edge: Color, latin: bool, gold: bool, node_name: String) -> void:
	var c := _panel(p, r, Color("15130d", 0.94) if gold else Color(S.CARD, 0.93), edge, node_name)
	M.accent_bar(c, col, r.size.y)
	var cap := S.label(c, caption, Rect2(16, 0, r.size.x * 0.62, r.size.y), 15 if latin else 14, col, "CaptionLabel")
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if latin:
		cap.add_theme_font_override("font", S.number_font())
	var v := _num(c, value, Rect2(r.size.x * 0.4, 0, r.size.x * 0.6 - 16, r.size.y), 32, S.GOLD if gold else S.TEXT, "ValueLabel")
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

## 日付（その PC の時刻で 2026/12/10）。
static func date_text(unix: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	var d := Time.get_datetime_dict_from_unix_time(unix + bias * 60)
	return "%04d/%02d/%02d" % [int(d.year), int(d.month), int(d.day)]
