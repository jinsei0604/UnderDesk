class_name RBMOnlineBossListView
extends Control

## 挑戦の画面（2026-12-21 ユーザー決定「挑戦画面 案A ゲーム屋の棚」、試作 4_挑戦画面（ゲーム屋の棚）の 01・02・03、
## cassette_world_1221/pages/p12.js の v_a1・shopDetail）。ホームの「挑戦」からこの画面へ直接来る（前の挑戦トップは通らない）。
##   上の帯: 「挑戦」・ガイド・とじる（とじる = ホームへ）。
##   SIMPLE／HARDCORE の吊り看板（体験版は SIMPLE だけ）、さがす欄（ボス名・作者名・公開ID。Enter で探す）、「おまかせで1本」。
##   オンライン・新着・人気・未挑戦・高難度の札と、その説明・ページ（1ページ = 棚2段 × 5本）。
##   木の棚に、ボスのカセット（RBMOnlineBossCard）。人気・高難度は順位の丸。
##   カセットを押すと、棚を暗くして「はこのうら」（RBMOnlineBossDetailPanel）を開く。そこから「このカセットで挑戦する」。
##
## 通信の仕組みは前の一覧（2026-10〜12 の2カラムの画面）のまま:
## 一覧は boss_name/author_name/published_at などの概要だけ（list-bosses・list-popular-bosses・list-hard-bosses・
## list-unchallenged-bosses・search-bosses・random-boss）、押した1件だけ詳細（get-boss）を取る。絞り込み・並び替えは
## サーバー側で行い、この画面は結果をそのまま並べる。「オンライン」「検索」は続き（next_cursor）があれば、最後のページで
## 「次のページ」を押した時に続きの20件を読む。人気・高難度は同じモードの結果を LIST_CACHE_SECONDS 秒覚える。

signal boss_selected(boss_id: String, draft: RBMCreatorDraft, boss_name: String, author_name: String)
## 上の帯の「とじる」（ホームへ）。
signal back_requested()
## 「はこのうら」の「このカセットで挑戦する」が押された(詳細は取得済み)。
signal challenge_requested(boss_id: String, draft: RBMCreatorDraft)
## 上の帯の「ガイド」。
signal guide_requested()
## 棚に1本も無い時の「ボス戦を作成」（前の挑戦トップの空の時のボタンと同じ行き先）
signal create_requested()

const CATEGORY_ONLINE := "online"
const CATEGORY_NEW := "new"
const CATEGORY_UNCHALLENGED := "unchallenged"
const CATEGORY_POPULAR := "popular"
const CATEGORY_HIGH_DIFFICULTY := "high_difficulty"
## いいねが多い順（2027-01-01）
const CATEGORY_LIKED := "liked"
## さがす欄（ボス名・作者名・公開ID、search-bosses）と「おまかせで1本」（random-boss、今のモードの公開ボス全体から1本）。
## 探すのは Enter の時だけ（文字を打つたびには通信しない）。おまかせは引いた1本の「はこのうら」をすぐ開き、
## 「もう一度引く」で今のボス以外から引き直す。
const CATEGORY_SEARCH := "search"
const CATEGORY_RANDOM := "random"
## 札の順（試作の CT）
const TAB_CATEGORIES := [CATEGORY_ONLINE, CATEGORY_NEW, CATEGORY_POPULAR, CATEGORY_UNCHALLENGED, CATEGORY_HIGH_DIFFICULTY, CATEGORY_LIKED]
## 検索語の長さの上限（search-bosses と同じ）。
const SEARCH_MAX_LENGTH := 50

const LOADING_OP_LIST := "online_boss_list"
const LOADING_OP_DETAIL := "online_boss_detail"
const LOADING_OP_MORE := "online_boss_list_more"
const LOADING_OP_PREVIEW := "online_boss_hub_preview"

## 1回に取得する件数(新着/未挑戦/人気/高難度の件数、オンライン・検索の1回の件数)。
const PAGE_SIZE := 20
## 棚の1ページ（2段 × 5本）
const SHELF_COLUMNS := 5
const SHELF_ROWS := 2
const PER_PAGE := SHELF_COLUMNS * SHELF_ROWS
const K := RBMDesktop.K
## 棚の1段目の上（試作の y0）と段の間
const SHELF_Y := 86
const SHELF_STEP := 134
const WALL := Color("e9d8b4")
const WALL_STRIPE := Color("e2cfa6")
const NOTE_COLOR := Color("6b5c42")
const STRING_COLOR := Color("6b4630")

const S := preload("res://src/bossmaker/challenge/rbm_challenge_list_style.gd")
const TvEntry := preload("res://src/bossmaker/visuals/encounter/rbm_tv_entry.gd")
const SocialClient := preload("res://src/bossmaker/social/rbm_social_client.gd")

## 一覧の通信(先頭ページ・続き・詳細)が1本終わった。次の通信は、これを待ってから行う。
signal _list_request_finished()

var _api_adapter: RBMBossApiAdapter
var _recorder: RBMOnlineChallengeRecorder
var _bar: RBMDesktopParts.Bar
var _title_label: Label
var _mode_buttons: Dictionary = {}
var _tab_buttons: Dictionary = {}
var _description_label: Label
var _page_label: Label
var _prev_page_button: Button
var _next_page_button: Button
var _count_label: Label
## 2026-10-29 体験版: 異なるオンラインボスへの挑戦の累計（「オンライン挑戦 ○ / 15体」）。製品版では作らない（null）。
var _demo_meter: Panel
var _demo_meter_count: Label
var _demo_meter_note: Label
var _demo_meter_fill: ColorRect
const DEMO_METER_RECT := Rect2(148, 22, 142, 34)
var _status_panel: Panel
var _status_title_label: Label
var _status_label: Label
var _retry_button: Button
var _create_button: Button
var _skeleton_container: Control
var _rows_container: Control
var _more_error_label: Label
var _detail: RBMOnlineBossDetailPanel
var _search_edit: LineEdit
var _search_query := ""
var _random_shown_id := ""
var _random_exclude_id := ""

var _current_mode: String = RBMCreatorDraft.CREATOR_MODE_SIMPLE
var _current_category: String = CATEGORY_POPULAR
var _page := 0

var _next_cursor := ""
var _has_more := false
var _loading_more := false
var _shown_ids: Dictionary = {}
## 並んでいる順の boss_id（ページ・前の/次のに使う）
var _order: Array[String] = []
var _list_token := 0
var _requests_in_flight := 0
var _list_busy: bool:
	get:
		return _requests_in_flight > 0
## 読み込みに時間がかかっている時に一言出すまでの秒数
const SLOW_NOTICE_SECONDS := 4.0

var _selected_id := ""
var _selected_draft: RBMCreatorDraft = null
var _detail_token := 0
## 棚の動き（SIMPLE ⇔ HARDCORE の裏返り・おまかせの回転）。一覧を取り直す前に今のカセットを渡し、新しい一覧が届いたら続きを動かす
var _shelf_fx: RBMDeskFx = null
## おまかせを押す前の棚の札 [[場所, ボス, 一覧の種類, 順位], …]。「もう一度引く」で棚を回す時に流す
var _spin_neighbours: Array = []

const LIST_CACHE_SECONDS := 60.0
var _list_cache: Dictionary = {}
var _detail_cache: Dictionary = {}
var _summaries: Dictionary = {}

func set_api_adapter_for_testing(adapter: RBMBossApiAdapter) -> void:
	_api_adapter = adapter

func set_recorder_for_testing(recorder: RBMOnlineChallengeRecorder) -> void:
	_recorder = recorder

## いいね・通報・記録の窓口（RBMSocialClient。RBMChallengeEntry が渡す）。無ければ、いいねの数を見せるだけ。
var _social: SocialClient
## この PC で公開したボス（自分のボスには、いいねを付けられない）
var _own_ids: Dictionary = {}

func set_social(client: SocialClient) -> void:
	_social = client
	_social.like_changed.connect(_on_like_answered)
	_social.like_refused.connect(_on_like_refused)

func current_mode() -> String:
	return _current_mode

func current_category() -> String:
	return _current_category

func selected_boss_id() -> String:
	return _selected_id

## 今のページ（0 から）とページの数（読んだ分。続きがあればもう1ページあることにはしない）。
func current_page() -> int:
	return _page

func page_count() -> int:
	return maxi(1, ceili(float(_order.size()) / float(PER_PAGE)))

static func category_title(category: String) -> String:
	match category:
		CATEGORY_NEW:
			return TranslationServer.translate("新着")
		CATEGORY_UNCHALLENGED:
			return TranslationServer.translate("未挑戦")
		CATEGORY_POPULAR:
			return TranslationServer.translate("人気")
		CATEGORY_HIGH_DIFFICULTY:
			return TranslationServer.translate("高難度")
		CATEGORY_LIKED:
			return TranslationServer.translate("いいね", "tab")
		CATEGORY_SEARCH:
			return TranslationServer.translate("検索")
		CATEGORY_RANDOM:
			return TranslationServer.translate("ランダム抽選")
		_:
			return TranslationServer.translate("オンライン")

## 札の右の説明（試作の CTD）。
func category_description(category: String) -> String:
	match category:
		CATEGORY_NEW:
			return tr("新しく公開されたボス")
		CATEGORY_UNCHALLENGED:
			return tr("まだ挑戦していないボス")
		CATEGORY_POPULAR:
			return tr("挑戦した人が多い順")
		CATEGORY_HIGH_DIFFICULTY:
			return tr("クリア率が低い順")
		CATEGORY_LIKED:
			return tr("いいねが多い順")
		CATEGORY_SEARCH:
			return tr("「%s」でさがした結果") % _search_query if not _search_query.is_empty() else ""
		CATEGORY_RANDOM:
			return tr("おまかせで選んだ1本")
	return tr("公開中のすべてのボス")

func search_query() -> String:
	return _search_query

func is_detail_open() -> bool:
	return _detail != null and _detail.visible

## 「はこのうら」に出ているカセット（挑戦の入りの演出で、ここからゲーム機へ飛んでいく）。開いていなければ null。
func detail_cassette() -> RBMCassette:
	return _detail.cassette() if is_detail_open() else null

## 「はこのうら」を閉じて棚へもどす（Esc・「棚にもどす」）。
func close_detail() -> void:
	_more_error_label.visible = false
	_detail_token += 1
	_selected_draft = null
	_detail.visible = false
	_detail.show_empty(false)

func _ready() -> void:
	if _api_adapter == null:
		_api_adapter = RBMBossApiAdapter.new()
		add_child(_api_adapter)
	if _recorder == null:
		_recorder = RBMOnlineChallengeRecorder.new()
		add_child(_recorder)
	_build_ui()

func _build_ui() -> void:
	# 親(挑戦画面)いっぱいに広げる(set_anchors_preset()だけだと、今の大きさ0を保つ余白が入る)。
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var back := _ShopBack.new()
	back.name = "OnlineListBackground"
	add_child(back)

	_bar = RBMDesktopParts.Bar.new()
	_bar.name = "OnlineListBar"
	_bar.title = tr("挑戦")
	_bar.home_style = true
	add_child(_bar)
	var guide := Button.new()
	guide.name = "OnlineListGuideButton"
	guide.text = tr("ガイド")
	guide.pressed.connect(func(): guide_requested.emit())
	_bar.add_menu(guide)
	var close := Button.new()
	close.name = "OnlineListBackButton"
	close.text = tr("とじる")
	close.pressed.connect(func(): back_requested.emit())
	_bar.add_menu(close)
	# 見出し（前の版の名前を残す。今のカテゴリの名前。画面には札で示すので出さない）
	_title_label = Label.new()
	_title_label.name = "OnlineListTitleLabel"
	_title_label.visible = false
	add_child(_title_label)

	_build_header()
	_build_shelf()

	_detail = RBMOnlineBossDetailPanel.new()
	_detail.name = "OnlineBossDetailPanel"
	_detail.visible = false
	_detail.challenge_pressed.connect(_on_challenge_pressed)
	_detail.back_pressed.connect(close_detail)
	_detail.prev_pressed.connect(func(): _step_detail(-1))
	_detail.next_pressed.connect(func(): _step_detail(1))
	_detail.reroll_pressed.connect(func(): reroll())
	_detail.like_toggled.connect(func(on: bool): _send_like(_selected_id, on))
	_detail.reported.connect(_send_report)
	_detail.records_requested.connect(_read_records)
	add_child(_detail)
	RBMDesktop.guard_focus(_detail, self, [_bar])  # 上の帯は暗くしないので、選べるまま
	move_child(_more_error_label, -1)  # 箱の「次の」で続きを読めなかった時も見えるように、箱より手前

## 吊り看板・さがす欄・おまかせ・札・説明・ページ。
func _build_header() -> void:
	var modes := [[RBMCreatorDraft.CREATOR_MODE_SIMPLE, "SIMPLE", "OnlineListModeSimple"], [RBMCreatorDraft.CREATOR_MODE_ADVANCED, "HARDCORE", "OnlineListModeHardcore"]]
	# 体験版は HARDCORE のボスが一覧に出ない（サーバーが体験版の範囲だけを返す）ので、HARDCORE の看板は出さない（2026-10-30）。
	if RBMEdition.is_demo():
		modes.pop_back()
	for i in range(modes.size()):
		var plaque := _Plaque.new()
		plaque.name = modes[i][2]
		plaque.text = modes[i][1]
		plaque.mode_name = modes[i][1]
		plaque.position = Vector2(14 + i * 134, 18) * K
		plaque.size = Vector2(126, 39) * K
		plaque.pressed.connect(_on_mode_sign_clicked.bind(modes[i][0]))
		if RBMDeskFx.enabled():
			plaque.set_meta("rbm_press_sound", "")  # 音は、看板が揺れる動きの方で鳴らす
		add_child(plaque)
		_mode_buttons[modes[i][0]] = plaque
	_update_mode_buttons()
	_build_demo_challenge_meter()

	# さがす欄（試作の find）。左の虫めがねを押しても探す。
	_search_edit = LineEdit.new()
	_search_edit.name = "OnlineListSearchEdit"
	_search_edit.placeholder_text = tr("ボス名・作者名・公開ID")
	_search_edit.max_length = SEARCH_MAX_LENGTH
	_search_edit.clear_button_enabled = true
	_search_edit.add_theme_font_override("font", RBMDesktop.font_regular())
	_search_edit.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	_search_edit.add_theme_color_override("font_color", RBMDesktop.INK)
	_search_edit.add_theme_color_override("font_placeholder_color", Color("a39a88"))
	_search_edit.add_theme_color_override("caret_color", RBMDesktop.INK)
	RBMDesktop.style_selection(_search_edit)
	_search_edit.add_theme_color_override("clear_button_color", RBMDesktop.PD)
	var field := RBMDesktop.inset_box(RBMDesktop.FIELD, 12.0, 2.0).duplicate() as StyleBoxTexture
	field.content_margin_left = 18 * K
	_search_edit.add_theme_stylebox_override("normal", field)
	_search_edit.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
	_search_edit.position = Vector2(296, 28) * K
	_search_edit.size = Vector2(186, 20) * K
	# 英語の長い案内（Boss name, author, or public ID）は、欄に入らなければ小さな字にする
	if RBMDesktop.font_regular().get_string_size(_search_edit.placeholder_text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x > (186 - 26) * K:
		_search_edit.add_theme_font_override("font", RBMDesktop.font_small())
		_search_edit.add_theme_font_size_override("font_size", RBMDesktop.SIZE_SMALL)
	_search_edit.text_submitted.connect(_on_search_submitted)
	add_child(_search_edit)
	var find := Button.new()
	find.name = "OnlineListSearchButton"
	find.icon = RBMDesktop.icon_texture("find", Color("8d8577"))
	find.flat = true
	find.focus_mode = Control.FOCUS_NONE
	find.tooltip_text = tr("検索")
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		find.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	find.position = Vector2(298, 30) * K
	find.size = Vector2(16, 16) * K
	find.pressed.connect(func(): _on_search_submitted(_search_edit.text))
	add_child(find)

	var random := Button.new()
	random.name = "OnlineListRandomButton"
	random.text = tr("おまかせで1本")
	RBMDesktop.style_pc_button(random)
	random.position = Vector2(490, 28) * K
	random.size = Vector2(136, 20) * K
	random.pressed.connect(open_random)
	add_child(random)

	# 札（試作: 高さ 20、幅 = 字の幅 + 22、間 5）
	var x := 14.0
	for category in TAB_CATEGORIES:
		var tab := _Tab.new()
		tab.name = "OnlineListCategory_%s" % category
		tab.text = category_title(category)
		var w := ceilf(RBMDesktop.font_regular().get_string_size(tab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x / K) + 22.0
		tab.position = Vector2(x, 58) * K
		tab.size = Vector2(w, 20) * K
		tab.pressed.connect(_on_tab_pressed.bind(category))
		add_child(tab)
		_tab_buttons[category] = tab
		x += w + 5.0
	_description_label = _note("OnlineListDescriptionLabel", "", Rect2(x + 3, 60, 0, 16))
	# ページ（試作: 「1 / 9 ページ」と右の矢印。前のページへの矢印も足す）
	_prev_page_button = _arrow("OnlineListPrevPageButton", "L", Vector2(522, 61))
	_prev_page_button.pressed.connect(func(): show_page(_page - 1))
	_page_label = _note("OnlineListPageLabel", "", Rect2(532, 60, 70, 16))
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next_page_button = _arrow("OnlineListNextPageButton", "R", Vector2(604, 61))
	_next_page_button.pressed.connect(next_page)
	_description_label.size.x = maxf(0.0, (520 - x - 6) * K)
	_description_label.mouse_filter = Control.MOUSE_FILTER_PASS  # 入らずに「…」になった時は、指を置くと全部読める
	_update_tabs()

func _note(node_name: String, text: String, rect: Rect2) -> Label:
	var l := Label.new()
	l.name = node_name
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", RBMDesktop.font_small())
	l.add_theme_font_size_override("font_size", RBMDesktop.SIZE_SMALL)
	l.add_theme_color_override("font_color", NOTE_COLOR)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.position = rect.position * K
	l.size = rect.size * K
	add_child(l)
	l.size = rect.size * K
	return l

func _arrow(node_name: String, icon: String, at: Vector2) -> Button:
	var b := Button.new()
	b.name = node_name
	b.icon = RBMDesktop.icon_texture(icon, RBMDesktop.INK)
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.add_theme_color_override("icon_disabled_color", Color(RBMDesktop.INK, 0.25))
	b.add_theme_color_override("icon_hover_color", RBMDesktop.RED)
	b.position = at * K
	b.size = Vector2(12, 14) * K
	add_child(b)
	return b

## 体験版だけ: SIMPLE の看板の右（HARDCORE の看板の場所）に、挑戦できる数の札（数・残り・細いバー）。中身は挑戦画面
## （RBMChallengeEntry）がサーバーの使用状況を読んで set_demo_challenge_status() で入れる。
func _build_demo_challenge_meter() -> void:
	if not RBMEdition.is_demo():
		return
	var r := DEMO_METER_RECT
	_demo_meter = Panel.new()
	_demo_meter.name = "DemoChallengeMeter"
	_demo_meter.position = r.position * K
	_demo_meter.size = r.size * K
	_demo_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_demo_meter.add_theme_stylebox_override("panel", RBMDesktop.card_box(Color("fffaf0"), Color("b8a987"), 0.0))
	add_child(_demo_meter)
	var w := (r.size.x - 10) * K
	_demo_meter_count = _meter_label("DemoChallengeCountLabel", Rect2(5 * K, 2 * K, w, 12 * K), RBMDesktop.font_small(), RBMDesktop.INK)
	# 残りの案内は1行に入る短い文。長い説明はツールチップに出す（2行にすると札の中で字が重なる）
	_demo_meter_note = _meter_label("DemoChallengeNoteLabel", Rect2(5 * K, 15 * K, w, 12 * K), RBMDesktop.font_small(), NOTE_COLOR)
	var back := ColorRect.new()
	back.name = "DemoChallengeBarBack"
	back.color = Color("e0d4b8")
	back.position = Vector2(5, 30) * K
	back.size = Vector2(r.size.x - 10, 2) * K
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_demo_meter.add_child(back)
	_demo_meter_fill = ColorRect.new()
	_demo_meter_fill.name = "DemoChallengeBarFill"
	_demo_meter_fill.color = RBMDesktop.BLUE
	_demo_meter_fill.position = back.position
	_demo_meter_fill.size = Vector2(0, 2 * K)
	_demo_meter_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_demo_meter.add_child(_demo_meter_fill)
	set_demo_challenge_status({"state": "loading"})

func _meter_label(node_name: String, rect: Rect2, font: Font, color: Color) -> Label:
	var l := Label.new()
	l.name = node_name
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", RBMDesktop.SIZE_SMALL)
	l.add_theme_color_override("font_color", color)
	l.clip_text = true
	l.position = rect.position
	l.size = rect.size
	_demo_meter.add_child(l)
	l.size = rect.size
	return l

## 体験版のオンライン挑戦の使用状況を表示する。state: "loading"（確認中）・"ok"（used / limit が分かった）・
## "unknown"（通信できず分からない。0体とは出さない）。製品版では何もしない。
func set_demo_challenge_status(status: Dictionary) -> void:
	if _demo_meter == null:
		return
	# "unlimited": サーバーが製品版のチケットと判断した（制限が無い）時は札を出さない。
	_demo_meter.visible = str(status.get("state", "")) != "unlimited"
	var limit := int(status.get("limit", RBMEdition.DEMO_MAX_ONLINE_CHALLENGED_BOSSES))
	var full := (DEMO_METER_RECT.size.x - 10) * K
	var detail := ""
	match str(status.get("state", "")):
		"ok":
			var used := int(status.get("used", 0))
			_demo_meter_count.text = tr("オンライン挑戦　%d / %d体") % [used, limit]
			_demo_meter_note.text = tr("挑戦済みはまた遊べます") if used >= limit else RBMPlural.fix(tr("新しいボスはあと%d体") % (limit - used))
			detail = tr("挑戦済みのボスには引き続き挑戦できます") if used >= limit else RBMPlural.fix(tr("新しいボスにあと%d体挑戦できます") % (limit - used))
			_demo_meter_fill.size.x = roundf(full * clampf(float(used) / float(maxi(limit, 1)), 0.0, 1.0))
			_demo_meter_fill.color = RBMDesktop.RED if used >= limit else RBMDesktop.BLUE
		"unknown":
			_demo_meter_count.text = tr("オンライン挑戦　? / %d体") % limit
			_demo_meter_note.text = tr("残りの数は確認できません")
			detail = tr("通信できないため、残りの数を確認できません")
			_demo_meter_fill.size.x = 0
		_:
			_demo_meter_count.text = tr("オンライン挑戦　… / %d体") % limit
			_demo_meter_note.text = tr("確認中…")
			_demo_meter_fill.size.x = 0
	_demo_meter.tooltip_text = "%s\n%s" % [_demo_meter_count.text, detail if detail != "" else _demo_meter_note.text]

## 木の棚（カセットの置き場・読み込み中の影・一覧が無い時の札）。
func _build_shelf() -> void:
	_rows_container = _new_rows()
	add_child(_rows_container)

	_skeleton_container = _Skeleton.new()
	_skeleton_container.name = "OnlineListSkeleton"
	_skeleton_container.visible = false
	add_child(_skeleton_container)
	_count_label = Label.new()
	_count_label.name = "OnlineListCountLabel"
	_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_label.add_theme_font_override("font", RBMDesktop.font_regular())
	_count_label.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	_count_label.add_theme_color_override("font_color", Color("f3e3c2"))
	_count_label.add_theme_color_override("font_shadow_color", Color("2c1b12"))
	_count_label.add_theme_constant_override("shadow_offset_x", 2)
	_count_label.add_theme_constant_override("shadow_offset_y", 2)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.position = Vector2(0, 340) * K
	_count_label.size = Vector2(640, 16) * K
	add_child(_count_label)

	# 一覧が無い時(空・取得失敗)の札。見出し(失敗時だけ)+説明+「もう一度読み込む」(失敗時だけ)。
	_status_panel = Panel.new()
	_status_panel.name = "OnlineListStatusPanel"
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_panel.add_theme_stylebox_override("panel", RBMDesktop.paper_box(0.0, Color("fffaf0")))
	_status_panel.position = Vector2(138, 140) * K
	_status_panel.size = Vector2(364, 120) * K
	_status_panel.visible = false
	add_child(_status_panel)
	_status_title_label = _status_text("OnlineListStatusTitleLabel", Rect2(12, 14, 340, 18), RBMDesktop.font_bold(), RBMDesktop.INK)
	_status_label = _status_text("OnlineListStatusLabel", Rect2(12, 36, 340, 40), RBMDesktop.font_regular(), NOTE_COLOR)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_retry_button = Button.new()
	_retry_button.name = "OnlineListRetryButton"
	_retry_button.text = tr("もう一度読み込む")
	RBMDesktop.style_button(_retry_button, "sub")
	_retry_button.visible = false
	_retry_button.pressed.connect(func(): refresh(true))
	_status_panel.add_child(_retry_button)
	_retry_button.size = Vector2(maxf(160.0 * K, RBMDesktop.text_size(_retry_button).x), 20 * K)
	_retry_button.position = Vector2((364 * K - _retry_button.size.x) / 2.0, 88 * K)
	_create_button = Button.new()
	_create_button.name = "OnlineListCreateButton"
	_create_button.text = tr("ボス戦を作成")
	RBMDesktop.style_button(_create_button, "sub")
	_create_button.visible = false
	_create_button.pressed.connect(func(): create_requested.emit())
	_status_panel.add_child(_create_button)
	_create_button.size = Vector2(maxf(160.0 * K, RBMDesktop.text_size(_create_button).x), 20 * K)
	_create_button.position = Vector2((364 * K - _create_button.size.x) / 2.0, 88 * K)

	# 続き（次のページ）の取得に失敗した時の一言の紙（_show_more_error）。
	_more_error_label = Label.new()
	_more_error_label.name = "OnlineListMoreErrorLabel"
	_more_error_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	RBMDesktop.style_label(_more_error_label, RBMDesktop.RED, false, true)
	_more_error_label.add_theme_stylebox_override("normal", RBMDesktop.paper_box(12.0, Color("fffaf0")))
	_more_error_label.visible = false
	add_child(_more_error_label)

func _new_rows() -> Control:
	var rows := Control.new()
	rows.name = "OnlineListRows"
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return rows

## 今並んでいるカセットを、棚の動きに渡す（一覧の入れ物を新しい空の物に取り替える。渡した物は動きの方が片付ける）。
func _hand_over_rows() -> Control:
	var old := _rows_container
	old.name = "OnlineListRowsLeaving"
	_rows_container = _new_rows()
	add_child(_rows_container)
	move_child(_rows_container, old.get_index() + 1)
	return old

func _shown_cards() -> Array:
	return _rows_container.get_children().filter(func(c: Node) -> bool: return c is RBMOnlineBossCard and (c as Control).visible)

func _status_text(node_name: String, rect: Rect2, font: Font, color: Color) -> Label:
	var l := Label.new()
	l.name = node_name
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = rect.position * K
	l.size = rect.size * K
	_status_panel.add_child(l)
	l.size = rect.size * K
	return l

## ホームから入った時（RBMChallengeEntry.enter_challenge）・カテゴリを開き直す時の入口。mode/category を覚えて取り直す。
## select_id: 開いた時に「はこのうら」を開いておくボス（一覧に無ければ開かない）。
func refresh_with(mode: String, category: String, title_text: String, select_id: String = "") -> void:
	RBMCassetteTurn.warm(["pick", "flip"])  # 手に取る・裏返す動きの絵を、裏で読んでおく
	RBMDeskFx.warm_shaders(self, [RBMCassetteTurn.SHADER, RBMDotSprite.SHADER])
	# すべて（""）は無くなった（2026-12-21 吊り看板は SIMPLE／HARDCORE だけ）。前の呼び方は SIMPLE で開く。
	_current_mode = mode if not mode.is_empty() else RBMCreatorDraft.CREATOR_MODE_SIMPLE
	if RBMEdition.is_demo():
		_current_mode = RBMCreatorDraft.CREATOR_MODE_SIMPLE
	_current_category = category
	_own_ids = RBMLocalStageRepository.online_boss_ids()
	_title_label.text = title_text
	_update_mode_buttons()
	_clear_search()
	_random_shown_id = ""
	_random_exclude_id = ""
	_update_tabs()
	if category == CATEGORY_SEARCH and is_inside_tree():
		_search_edit.grab_focus.call_deferred()
	await refresh(false, select_id)

## さがす欄で Enter（または虫めがね）。空なら今の札のまま何もしない。
func _on_search_submitted(text: String) -> void:
	var query := text.strip_edges().substr(0, SEARCH_MAX_LENGTH)
	if query.is_empty():
		return
	if _current_category != CATEGORY_SEARCH:
		_current_category = CATEGORY_SEARCH
		_title_label.text = category_title(CATEGORY_SEARCH)
	submit_search(query)

## 前の版の入口: さがす欄に語を入れて探す（空なら探し方の案内だけ）。
func search_for(text: String) -> void:
	_search_edit.text = text.strip_edges().substr(0, SEARCH_MAX_LENGTH)
	_search_edit.caret_column = _search_edit.text.length()
	submit_search(_search_edit.text)

## 今の検索語で一覧を取り直す（空なら案内だけを出し、通信しない）。
func submit_search(text: String) -> void:
	if _current_category != CATEGORY_SEARCH:
		return
	var query := text.strip_edges().substr(0, SEARCH_MAX_LENGTH)
	if query == _search_query and _skeleton_container.visible:
		return # 同じ言葉を読み込み中——Enter の連打で通信を重ねない（サーバーの負荷）
	_search_query = query
	_update_tabs()
	refresh()

## 「おまかせで1本」: 今のモードの公開ボス全体から1本引き、「はこのうら」を開く。
func open_random() -> void:
	if _current_category == CATEGORY_RANDOM:
		reroll()
		return
	var fx := _begin_spin()
	_current_category = CATEGORY_RANDOM
	_title_label.text = category_title(CATEGORY_RANDOM)
	_clear_search()
	_random_shown_id = ""
	_random_exclude_id = ""
	_update_tabs()
	refresh(false, "", fx)

## おまかせで、今のボス以外から引き直す（ほかに無ければ同じボス）。
func reroll() -> void:
	if _current_category != CATEGORY_RANDOM or _skeleton_container.visible:
		return # 抽選中——連打で通信を重ねない（サーバーの負荷）
	_random_exclude_id = _random_shown_id
	refresh(false, "", _begin_spin())

## おまかせ: 今の棚が回り始める（動きは表示だけ。選ぶのは今までどおりサーバー）。棚が空なら動きなし。
func _begin_spin() -> RBMDeskFx:
	if not RBMDeskFx.enabled() or not is_visible_in_tree() or _shown_cards().is_empty():
		return null
	var again := _current_category == CATEGORY_RANDOM
	if not again:
		_spin_neighbours = []
		for card: RBMOnlineBossCard in _shown_cards():
			_spin_neighbours.append([card.shelf_slot(), _summaries.get(card.boss_id, {}), _current_category, card.rank()])
	elif _spin_neighbours.is_empty():
		return null
	_stop_shelf_fx()
	RBMCassetteTurn.ready_sheets(["pick"])
	return RBMShelfSpinFx.play(self, _hand_over_rows(), _detail, [_skeleton_container, _count_label], _spin_neighbours if again else [])

## 札を押した。今の札をもう一度押したら、覚えている結果を使わずに取り直す（前の版の「更新」）。読み込み中は重ねない。
func _on_tab_pressed(category: String) -> void:
	if category == _current_category:
		_update_tabs()
		if not _skeleton_container.visible:
			refresh(true)
		return
	_current_category = category
	_title_label.text = category_title(category)
	_clear_search()
	_update_tabs()
	refresh()

## さがした言葉を片付ける（ほかの札やおまかせに移った後も欄に残ると、その言葉で絞った棚に見える）。
func _clear_search() -> void:
	_search_query = ""
	_search_edit.text = ""

func _update_tabs() -> void:
	for category in _tab_buttons:
		(_tab_buttons[category] as _Tab).on = category == _current_category
	if _description_label != null:
		var description := category_description(_current_category)
		_description_label.tooltip_text = description
		if _current_category == CATEGORY_SEARCH and not _search_query.is_empty():
			# さがした言葉が長い時は、言葉の方を短くする（「でさがした結果」まで読めるように）
			description = RBMDesktop.fit_name(func(query: String) -> String: return tr("「%s」でさがした結果") % query, _search_query, _description_label.size.x)
		_description_label.text = description

## 挑戦トップの下のページ（上位3体）のための取得（前の版の入口。今は使う画面が無いが、通信の覚えは同じ物）。
func fetch_preview(category: String, mode: String) -> Dictionary:
	var key := "%s|%s" % [category, mode]
	var cached := _cached_list(key)
	if not cached.is_empty():
		return cached
	var response: Dictionary
	RBMLoadingState.begin(LOADING_OP_PREVIEW)
	match category:
		CATEGORY_UNCHALLENGED:
			response = await _recorder.list_unchallenged_bosses(mode, PAGE_SIZE)
		CATEGORY_POPULAR:
			response = await _api_adapter.list_popular_bosses(PAGE_SIZE, mode)
			_remember_list(key, response)
		CATEGORY_HIGH_DIFFICULTY:
			response = await _api_adapter.list_hard_bosses(PAGE_SIZE, mode)
			_remember_list(key, response)
		_:
			response = await _api_adapter.list_bosses(PAGE_SIZE, mode)
	RBMLoadingState.end(LOADING_OP_PREVIEW)
	return response

## 吊り看板（SIMPLE／HARDCORE）。札はそのままで、一覧を先頭から取り直す。
func _on_mode_segment_pressed(mode: String) -> void:
	if mode == _current_mode:
		_update_mode_buttons()
		return
	_switch_mode(mode, false)

## 看板をプレイヤーが押した: 看板が揺れ、カセットが裏返って次の並びになる（動きは表示だけ）。
func _on_mode_sign_clicked(mode: String) -> void:
	if not RBMDeskFx.enabled() or not is_visible_in_tree() or is_detail_open():
		_on_mode_segment_pressed(mode)
	elif mode == _current_mode:
		_update_mode_buttons()
		RBMShelfFlipFx.play(self, null, _mode_buttons.values(), _mode_buttons[mode], [])
	else:
		_switch_mode(mode, true)

func _switch_mode(mode: String, animate: bool) -> void:
	_current_mode = mode
	_update_mode_buttons()
	_random_exclude_id = ""
	var fx: RBMDeskFx = null
	if animate and not _shown_cards().is_empty():
		RBMCassetteTurn.ready_sheets(["flip"])
		_stop_shelf_fx()
		fx = RBMShelfFlipFx.play(self, _hand_over_rows(), _mode_buttons.values(), _mode_buttons[mode], [_skeleton_container, _count_label])
	refresh(false, "", fx)

func _stop_shelf_fx() -> void:
	if is_instance_valid(_shelf_fx) and _shelf_fx.is_playing():
		_shelf_fx.stop()
	_shelf_fx = null

func _update_mode_buttons() -> void:
	for mode in _mode_buttons:
		(_mode_buttons[mode] as _Plaque).on = mode == _current_mode

## 一覧を最初から取り直す(札/看板の切り替え・「もう一度読み込む」)。並んでいるカセット・続きの位置・開いている箱は捨てる。
## force=true は覚えている人気・高難度の結果を使わず、必ず取り直す。fx: 新しい一覧が届いたら続きを動かす棚の動き（無ければ null）。
func refresh(force: bool = false, select_id: String = "", fx: RBMDeskFx = null) -> void:
	if fx != _shelf_fx:
		_stop_shelf_fx()
	_shelf_fx = fx
	_list_token += 1
	var token := _list_token
	_next_cursor = ""
	_has_more = false
	_shown_ids.clear()
	_order.clear()
	_summaries.clear()
	_page = 0
	_clear_selection()
	_detail.visible = false
	_detail.show_empty(false)
	_more_error_label.visible = false
	_show_list_message("", "", false)
	for child in _rows_container.get_children():
		_rows_container.remove_child(child)
		child.queue_free()
	_update_page_controls()
	if _current_category == CATEGORY_SEARCH and _search_query.is_empty():
		# 検索語が無い——通信せず、探し方だけを出す。
		_skeleton_container.visible = false
		_count_label.text = ""
		_show_list_message("", tr("ボス名・作者名・公開IDで探せます。"), false)
		return
	_count_label.text = tr("読み込み中...")
	_skeleton_container.visible = true
	# 前の通信を待たずに始める（PX-04）。前の通信の結果は token が変わったので使われない。
	_start_slow_notice(token)
	var response: Dictionary
	_requests_in_flight += 1
	RBMLoadingState.begin(LOADING_OP_LIST)
	var cache_key := "%s|%s" % [_current_category, _current_mode]
	var cached := {} if force else _cached_list(cache_key)
	match _current_category:
		_ when not cached.is_empty():
			response = cached
		CATEGORY_UNCHALLENGED:
			response = await _recorder.list_unchallenged_bosses(_current_mode, PAGE_SIZE)
		CATEGORY_POPULAR:
			response = await _api_adapter.list_popular_bosses(PAGE_SIZE, _current_mode)
			_remember_list(cache_key, response)
		CATEGORY_HIGH_DIFFICULTY:
			response = await _api_adapter.list_hard_bosses(PAGE_SIZE, _current_mode)
			_remember_list(cache_key, response)
		CATEGORY_LIKED:
			response = await _api_adapter.list_liked_bosses(PAGE_SIZE, _current_mode)
			_remember_list(cache_key, response)
		CATEGORY_SEARCH:
			response = await _api_adapter.search_bosses(_search_query, PAGE_SIZE, _current_mode)
		CATEGORY_RANDOM:
			response = await _api_adapter.random_boss(_current_mode, _random_exclude_id)
		_:
			# オンラインも新着も、まずは最新の先頭ページ。続きを読むのはオンラインだけ。
			response = await _api_adapter.list_bosses(PAGE_SIZE, _current_mode)
	RBMLoadingState.end(LOADING_OP_LIST)
	_finish_list_request()
	if token != _list_token:
		return # 取得中に別の札/看板へ切り替わった——古い結果は使わない
	_skeleton_container.visible = false
	_count_label.text = ""
	if not bool(response.get("ok", false)):
		if is_instance_valid(_shelf_fx) and _shelf_fx is RBMWorldArrivalFx:  # 飛ばされて、もう消えていることがある
			_shelf_arrived([])  # カセットは届かないまま、店の明かりだけがつく
		else:
			_stop_shelf_fx()
		_show_list_message(tr("一覧を取得できませんでした"), RBMOnlineErrorText.full_text(response), true)
		return

	if _pages_more():
		_take_paging(response)
	var bosses: Array = response.get("bosses", [])
	if bosses.is_empty():
		_shelf_arrived([])
		_show_list_message("", _empty_list_text(), false, _current_category != CATEGORY_SEARCH and _current_category != CATEGORY_RANDOM)
		_update_page_controls()
		return

	_append_rows(bosses)
	# いいねに対応する前のサーバーの行には likes が無い。その時は「いいね」の札を出さない
	_tab_buttons[CATEGORY_LIKED].visible = (_summaries[_order[0]] as Dictionary).has("likes") if not _order.is_empty() else true
	if _current_category == CATEGORY_RANDOM:
		# 引いたボスの「はこのうら」をすぐ開く（戦闘は始めない）。
		_random_shown_id = str((bosses[0] as Dictionary).get("id", "")) if bosses[0] is Dictionary else ""
		if not _random_shown_id.is_empty():
			_on_card_pressed(_random_shown_id)
		_shelf_arrived(_shown_cards())
		return
	# 棚の一番左上のカセットを選んだ印（黄色の枠）だけ付ける。箱は押した時だけ開く（詳細の通信もその時だけ）。
	if _shown_ids.has(select_id):
		show_page(_order.find(select_id) / PER_PAGE)
		_on_card_pressed(select_id)
	else:
		_mark_selected(_order[0] if not _order.is_empty() else "")
	_shelf_arrived(_shown_cards())

## ホームの「挑戦」から来た時（RBMWorldArrivalFx）: 世界中からカセットが届いて棚に並ぶ。一覧の取得は、もう始まっている。
func play_arrival(shot: RBMScreenShot) -> RBMDeskFx:
	if not is_visible_in_tree():
		return null
	_stop_shelf_fx()
	var fx := RBMWorldArrivalFx.play(self, _rows_container, shot)
	_shelf_fx = fx
	if not _skeleton_container.visible:
		fx.arrive(_shown_cards())  # 少し前に取った一覧が、もう並んでいる
	return fx

## 新しい一覧が棚に並んだことを、棚の動きに伝える。
func _shelf_arrived(cards: Array) -> void:
	if is_instance_valid(_shelf_fx) and _shelf_fx.is_playing():
		_shelf_fx.call("arrive", cards)

## 覚えている人気・高難度の結果（LIST_CACHE_SECONDS 秒以内に取ったもの）。無ければ空。
func _cached_list(key: String) -> Dictionary:
	var entry: Dictionary = _list_cache.get(key, {})
	if entry.is_empty() or Time.get_ticks_msec() - int(entry.get("at", 0)) > int(LIST_CACHE_SECONDS * 1000.0):
		return {}
	return (entry["response"] as Dictionary).duplicate(true)

func _remember_list(key: String, response: Dictionary) -> void:
	if bool(response.get("ok", false)):
		_list_cache[key] = {"at": Time.get_ticks_msec(), "response": response.duplicate(true)}

func _empty_list_text() -> String:
	match _current_category:
		CATEGORY_SEARCH:
			return tr("条件に合うボスは見つかりませんでした。")
		CATEGORY_RANDOM:
			return tr("抽選できる公開ボスがありません。")
		CATEGORY_UNCHALLENGED:
			return tr("未挑戦のボスはありません")
		CATEGORY_LIKED:
			return tr("いいねの付いたボスはまだありません。")
	return tr("公開されているボスはまだありません。")

## 棚の次のページ。読んだ分の最後のページで、続きがあれば（オンライン・検索）続きの20件を読んでから進む。
func next_page() -> void:
	if _page + 1 < page_count():
		show_page(_page + 1)
	elif _pages_more() and _has_more:
		var before := _order.size()
		await load_more()
		if _order.size() > before:
			show_page(_page + 1)

## 前の版の入口: 続きの20件を読んで棚の末尾へ足す。続きが無い・取得中・続きの無い札なら何もしない。
## 失敗しても並んでいるカセットと続きの位置は残すので、もう一度押せば同じ続きを取り直せる。
func load_more() -> void:
	if not _pages_more() or not _has_more or _next_cursor.is_empty() or _loading_more:
		return
	var token := _list_token
	_loading_more = true
	_more_error_label.visible = false
	_update_page_controls()
	while _list_busy:
		await _list_request_finished
		if token != _list_token:
			_loading_more = false
			_update_page_controls()
			return
	_requests_in_flight += 1
	RBMLoadingState.begin(LOADING_OP_MORE)
	var response: Dictionary
	if _current_category == CATEGORY_SEARCH:
		response = await _api_adapter.search_bosses(_search_query, PAGE_SIZE, _current_mode, _next_cursor)
	else:
		response = await _api_adapter.list_bosses(PAGE_SIZE, _current_mode, _next_cursor)
	RBMLoadingState.end(LOADING_OP_MORE)
	_loading_more = false
	if token == _list_token:
		if bool(response.get("ok", false)):
			_take_paging(response)
			_append_rows(response.get("bosses", []))
		else:
			_show_more_error(response)
		_update_page_controls()
	_finish_list_request()

## 続き（次のページ）を読めなかった時の一言。棚では ▶ のすぐ下、箱を開いている時は「前の・次の」のすぐ上の紙に出す
## （以前は棚の一番下に地の無い字で出していて、カセットの札の字と重なって読めなかった——2026-12-23）。
func _show_more_error(response: Dictionary) -> void:
	_show_slip("%s\n%s" % [tr("続きを取得できませんでした。"), RBMOnlineErrorText.full_text(response)])

func _show_slip(text: String) -> void:
	var in_detail := is_detail_open()
	var room := (230.0 if in_detail else 560.0) * K
	_more_error_label.text = RBMDesktop.break_sentences(text, room, RBMDesktop.SIZE_SMALL)
	_more_error_label.visible = true
	_more_error_label.reset_size()
	_more_error_label.position = Vector2(34 * K, 280 * K - _more_error_label.size.y) if in_detail else Vector2(626 * K - _more_error_label.size.x, 82 * K)

func _finish_list_request() -> void:
	_requests_in_flight = maxi(0, _requests_in_flight - 1)
	_list_request_finished.emit()

func _start_slow_notice(token: int) -> void:
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = SLOW_NOTICE_SECONDS
	add_child(timer)
	timer.timeout.connect(_on_slow_notice_timeout.bind(token, timer))
	timer.start()

func _on_slow_notice_timeout(token: int, timer: Timer) -> void:
	timer.queue_free()
	if token == _list_token and _skeleton_container.visible:
		_count_label.text = tr("読み込み中...（時間がかかっています）")

func _take_paging(response: Dictionary) -> void:
	_next_cursor = str(response.get("next_cursor", "")) if bool(response.get("has_more", false)) else ""
	_has_more = not _next_cursor.is_empty()

## 棚の末尾へカセットを足す。既に並んでいるボスは足さない。人気/高難度はサーバーの順が順位。
func _append_rows(bosses: Array) -> void:
	var ranked := _current_category in [CATEGORY_POPULAR, CATEGORY_HIGH_DIFFICULTY, CATEGORY_LIKED]
	for boss_variant in bosses:
		if not (boss_variant is Dictionary):
			continue
		var boss: Dictionary = boss_variant
		var boss_id := str(boss.get("id", ""))
		if _shown_ids.has(boss_id):
			continue
		_shown_ids[boss_id] = true
		_order.append(boss_id)
		_summaries[boss_id] = boss
		_add_social(boss)
		var card := RBMOnlineBossCard.new()
		card.name = "OnlineBossRow_%s" % boss_id
		card.setup(boss, _current_category, _shown_ids.size() if ranked else 0)
		card.set_selected(boss_id == _selected_id)
		card.pressed.connect(_on_card_clicked.bind(boss_id))
		_rows_container.add_child(card)
	_layout_page()

## 今のページのカセットだけを棚に置く。
func _layout_page() -> void:
	var cards := _rows_container.get_children()
	for i in range(cards.size()):
		var card := cards[i] as Control
		var slot := i - _page * PER_PAGE
		if _current_category == CATEGORY_RANDOM and cards.size() == 1:
			slot = 2  # おまかせの1本は、回った棚が止まる所（上の段の真ん中）に置く
		card.visible = slot >= 0 and slot < PER_PAGE
		if card.visible:
			var x := 10 + (slot % SHELF_COLUMNS) * 126
			var y := SHELF_Y + (slot / SHELF_COLUMNS) * SHELF_STEP
			card.position = (Vector2(x, y) - RBMOnlineBossCard.CART) * K
	_update_page_controls()

func show_page(page: int) -> void:
	_more_error_label.visible = false
	_page = clampi(page, 0, page_count() - 1)
	_layout_page()

func _pages_more() -> bool:
	return _current_category == CATEGORY_ONLINE or _current_category == CATEGORY_SEARCH

func _update_page_controls() -> void:
	if _page_label == null:
		return
	var any := not _order.is_empty()
	_page_label.visible = any
	_page_label.text = tr("%d / %d ページ") % [_page + 1, page_count()]
	_prev_page_button.visible = any
	_next_page_button.visible = any
	_prev_page_button.disabled = _page <= 0
	_next_page_button.disabled = _loading_more or not (_page + 1 < page_count() or (_pages_more() and _has_more))

func _show_list_message(title: String, message: String, retry: bool, create: bool = false) -> void:
	_status_title_label.text = title
	_status_title_label.visible = not title.is_empty()
	_status_label.text = RBMDesktop.break_sentences(message, _status_label.size.x)
	_status_label.add_theme_color_override("font_color", RBMDesktop.RED if retry else NOTE_COLOR)
	_retry_button.visible = retry
	_create_button.visible = create
	_status_panel.visible = not message.is_empty() or not title.is_empty()
	# 見出しが無い時は説明を上へ、説明が長い時（通信の失敗の文＋小さなコードの行）は札を伸ばす
	_status_label.position.y = (36 if not title.is_empty() else 16) * K
	var needed := float(maxi(1, _status_label.get_line_count()) * _status_label.get_line_height()) + 4.0
	_status_label.size.y = maxf(40.0 * K, needed) if retry else needed
	_retry_button.position.y = _status_label.position.y + _status_label.size.y + 8 * K
	_create_button.position.y = _retry_button.position.y
	var bottom := (_retry_button.position.y + _retry_button.size.y) if retry or create else (_status_label.position.y + _status_label.size.y)
	_status_panel.size.y = bottom + 14 * K
	_status_panel.position.y = roundf((SHELF_Y + 110) * K - _status_panel.size.y / 2.0)

# ---------------------------------------------------------------------------
# いいね・通報・記録（2027-01-02。通信と手元の控えは RBMSocialClient、ここは見た目と行の数だけ）

## 一覧の行に、自分が付けたいいね・押せるか・通報したかを足す（「はこのうら」と戦闘の後の画面が読む）。
func _add_social(boss: Dictionary) -> void:
	if _social == null or not boss.has("likes"):
		return
	var boss_id := str(boss.get("id", ""))
	boss["liked"] = _social.is_liked(boss_id)
	boss["reported"] = _social.is_reported(boss_id)
	boss["can_like"] = _social.can_send() and not _own_ids.has(boss_id)
	boss["like_tip"] = tr("自分のボスには付けられません") if _own_ids.has(boss_id) else tr("Steamにログインしている時に付けられます")

## 戦闘の後の画面で付けた・外した時（行の数も変える。「はこのうら」で押した時は、行はもう変わっている）。
func like_from_battle(boss_id: String, on: bool) -> void:
	var row: Dictionary = _summaries.get(boss_id, {})
	if bool(row.get("liked", false)) != on:
		row["liked"] = on
		row["likes"] = maxi(0, int(row.get("likes", 0)) + (1 if on else -1))
	_send_like(boss_id, on)
	_detail.refresh_likes()

func _send_like(boss_id: String, on: bool) -> void:
	_list_cache.clear()  # 覚えている人気・高難度・いいねの結果は、数が古くなる
	_show_card_likes(boss_id)
	if _social != null:
		_social.set_like(boss_id, on)

func _show_card_likes(boss_id: String) -> void:
	var card := _rows_container.get_node_or_null("OnlineBossRow_%s" % boss_id) as RBMOnlineBossCard
	var row: Dictionary = _summaries.get(boss_id, {})
	if card != null and not row.is_empty():
		card.show_likes(int(row.get("likes", 0)), bool(row.get("liked", false)))

func _on_like_answered(boss_id: String, liked: bool, likes: int) -> void:
	_set_row_likes(boss_id, liked, likes)

func _on_like_refused(boss_id: String, reason: String) -> void:
	var row: Dictionary = _summaries.get(boss_id, {})
	if bool(row.get("liked", false)):
		_set_row_likes(boss_id, false, maxi(0, int(row.get("likes", 0)) - 1))
	if boss_id == _selected_id and is_detail_open():
		_show_slip(tr("今日いいねできる数の上限です。明日また付けられます。") if reason == "limit" \
			else tr("自分のボスには付けられません") if reason == "own" else RBMOnlineErrorText.describe({"error_kind": reason}))

func _set_row_likes(boss_id: String, liked: bool, likes: int) -> void:
	var row: Dictionary = _summaries.get(boss_id, {})
	if not row.has("likes"):
		return
	row["liked"] = liked
	row["likes"] = likes
	_show_card_likes(boss_id)
	if boss_id == _selected_id:
		_detail.refresh_likes()

func _send_report(reason: String, card: Control) -> void:
	var boss_id := _selected_id
	var response: Dictionary = await _social.report(boss_id, reason) if _social != null else {"error_kind": "network_error"}
	if bool(response.get("ok", false)) and _summaries.has(boss_id):
		_summaries[boss_id]["reported"] = true
	if not is_instance_valid(card):
		return
	if bool(response.get("ok", false)):
		card.accept()
	else:
		card.refuse(tr("自分のボスは通報できません") if str(response.get("server_error_kind", "")) == "own" else RBMOnlineErrorText.describe(response))

func _read_records() -> void:
	var boss_id := _selected_id
	var records: Dictionary = await _social.boss_records(boss_id) if _social != null else {"state": "failed"}
	if boss_id == _selected_id:
		_detail.show_records(records)

# ---------------------------------------------------------------------------
# 選択と「はこのうら」

func _clear_selection() -> void:
	_selected_id = ""
	_selected_draft = null
	_detail_token += 1

func _mark_selected(boss_id: String) -> void:
	for card in _rows_container.get_children():
		if card is RBMOnlineBossCard:
			(card as RBMOnlineBossCard).set_selected((card as RBMOnlineBossCard).boss_id == boss_id)

## 棚のカセットを、プレイヤーが押した: 「はこのうら」を開き、手に取る動きを重ねる（動きは表示だけ。開く・読むのは押した時に始まる）。
func _on_card_clicked(boss_id: String) -> void:
	var was_open := is_detail_open()
	_on_card_pressed(boss_id)
	if not was_open and is_detail_open():
		_play_pick_up(boss_id)

func _play_pick_up(boss_id: String, pick := 2.0, dim_at := 2.0, dim_time := 9.0) -> RBMDeskFx:
	var card := _rows_container.get_node_or_null("OnlineBossRow_%s" % boss_id) as RBMOnlineBossCard
	if not RBMDeskFx.enabled() or card == null or not is_visible_in_tree():
		return null
	RBMCassetteTurn.ready_sheets(["pick"])
	return RBMPickUpFx.play(self, _detail, card, card.cassette_center(), card.cassette_label(), pick, dim_at, dim_time)

## カセットを押した: 黄色の枠を移し、「はこのうら」を開いて詳細を取る。
func _on_card_pressed(boss_id: String) -> void:
	_more_error_label.visible = false
	_mark_selected(boss_id)
	_update_detail_navigation(boss_id)
	_detail.visible = true
	TvEntry.warm(self) # 「このカセットで挑戦する」の演出の準備（押した時に止まらないように）
	if boss_id == _selected_id and _selected_draft != null:
		_detail.show_boss(_shown_summary(boss_id), _selected_draft)
		return # 詳細は取得済み——取り直さない
	_selected_id = boss_id
	_selected_draft = null
	var summary: Dictionary = _summaries.get(boss_id, {})
	_detail.show_loading(summary)
	await _fetch_detail(boss_id, summary)

## 「前の」「次の」: 並びの中で隣のボスの箱を開く（棚のページもそのボスのページへ）。最後で続きがあれば続きを読む。
func _step_detail(direction: int) -> void:
	var index := _order.find(_selected_id)
	if index < 0:
		return
	var target := index + direction
	if target >= _order.size() and _pages_more() and _has_more:
		await load_more()
	if target < 0 or target >= _order.size():
		return
	var boss_id := _order[target]
	if target / PER_PAGE != _page:
		show_page(target / PER_PAGE)
	_on_card_pressed(boss_id)

func _update_detail_navigation(boss_id: String) -> void:
	var index := _order.find(boss_id)
	var total := _order.size()
	var more := _pages_more() and _has_more
	_detail.set_navigation("%d / %d%s" % [index + 1, total, "+" if more else ""], index > 0, index + 1 < total or more, _current_category == CATEGORY_RANDOM)

func _shown_summary(boss_id: String) -> Dictionary:
	return _summaries.get(boss_id, {})

func _fetch_detail(boss_id: String, summary: Dictionary) -> void:
	_detail_token += 1
	var token := _detail_token
	while _list_busy:
		await _list_request_finished
		if token != _detail_token:
			return
	_requests_in_flight += 1
	RBMLoadingState.begin(LOADING_OP_DETAIL)
	var result: Dictionary = await RBMOnlineChallengeLoader.load_boss_for_challenge(_api_adapter, boss_id, _detail_cache, int(summary.get("revision", -1)))
	RBMLoadingState.end(LOADING_OP_DETAIL)
	_finish_list_request()
	if token != _detail_token:
		return # 取得中に別のボスを開き直した/棚を取り直した/箱を閉じた——古い結果は使わない
	if not bool(result.get("ok", false)):
		_detail.show_error(summary, "%s\n%s" % [tr("このボスを取得できませんでした。"), RBMOnlineErrorText.full_text({"error_kind": str(result.get("error", "unknown")), "message": str(result.get("message", ""))})])
		return
	var draft: RBMCreatorDraft = result["draft"]
	# 名前・作者は詳細の応答に入っていればそちら(最新)、空なら一覧の行のまま。
	var shown := summary.duplicate()
	for key in ["boss_name", "author_name"]:
		if not str(result.get(key, "")).is_empty():
			shown[key] = result[key]
	_summaries[boss_id] = shown
	_selected_draft = draft
	_detail.show_boss(shown, draft)
	boss_selected.emit(boss_id, draft, str(shown.get("boss_name", "")), str(shown.get("author_name", "")))

## 一覧の行の情報（挑戦者数・クリアした人数を含む。討伐記録が、挑戦を始めた時の正式なクリア率に使う）。無ければ空。
func summary_for(boss_id: String) -> Dictionary:
	return (_summaries.get(boss_id, {}) as Dictionary).duplicate()

func _on_challenge_pressed() -> void:
	if _selected_draft == null or _selected_id.is_empty():
		return
	# 挑戦すると挑戦者数・クリアした人数が変わるので、覚えている人気・高難度の結果は使わない
	_list_cache.clear()
	challenge_requested.emit(_selected_id, _selected_draft)

## 新着カードの公開日(テスト・既存呼び出しのための入口。中身はRBMChallengeListStyle)。
static func _published_date_text(published_at: String, utc_offset_minutes: int) -> String:
	return RBMChallengeListStyle.published_date_text(published_at, utc_offset_minutes)

# ---------------------------------------------------------------------------
# 見た目の部品

## 棚の木目の絵（640×282 ドット）。保存した後の棚（RBMSavedShelf）でも同じ物を使う
static var _shelf_wood: ImageTexture
static func shelf_wood() -> ImageTexture:
	if _shelf_wood == null:
		_shelf_wood = _ShopBack._wood_texture()
	return _shelf_wood

## ゲーム屋の壁と木の棚（試作の shopBack・shelves の地）。
class _ShopBack:
	extends Control
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void:
		var w := 640.0
		RBMDesktop.rect(self, 0, 0, w, 360, WALL)
		var x := 0.0
		while x < w:
			RBMDesktop.rect(self, x, 18, 16, 64, WALL_STRIPE)
			x += 32.0
		var top := SHELF_Y - 8
		draw_texture_rect(RBMOnlineBossListView.shelf_wood(), Rect2(0, top * K, w * K, (360 - top) * K), false)
		for r in range(SHELF_ROWS):
			var y := SHELF_Y + r * SHELF_STEP
			RBMDesktop.rect(self, 0, y + 101, w, 32, Color("a4703f"))
			RBMDesktop.rect(self, 0, y + 101, w, 2, Color("d39b62"))
			RBMDesktop.rect(self, 0, y + 131, w, 3, Color("4b2c18"))

	## 木目（試作の wood、板の高さ 80・seed 31）を1枚の絵にしておく（毎回たくさんの四角を描かない）。
	static func _wood_texture() -> ImageTexture:
		var w := 640
		var h := 360 - (SHELF_Y - 8)
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var c := Color("6b4630")
		var d := Color("553523")
		var l := Color("835a3f")
		var k := Color("2c1b12")
		img.fill(c)
		var rng := RandomNumberGenerator.new()
		rng.seed = 31
		var pl := 80
		var row := 0
		var py := 0
		while py < h:
			var ph := mini(pl, h - py)
			img.fill_rect(Rect2i(0, py, w, 1), l)
			for i in range(int(w * ph / 90.0)):
				var gx := int(rng.randf() * w)
				var gy := py + 2 + int(rng.randf() * (ph - 4))
				var gw := 8 + int(rng.randf() * 40)
				img.fill_rect(Rect2i(gx, gy, mini(gw, w - gx), 1), d if rng.randf() < 0.6 else l)
			for i in range(2):
				var kx := 10 + int(rng.randf() * (w - 30))
				var ky := py + 6 + int(rng.randf() * maxi(1, ph - 14))
				if ph > 14:
					img.fill_rect(Rect2i(kx - 4, ky - 1, 8, 3), d)
					img.fill_rect(Rect2i(kx - 2, ky, 4, 1), k)
			img.fill_rect(Rect2i(0, py + ph - 1, w, 1), k)
			var jx := (row * 137 + 60) % w
			img.fill_rect(Rect2i(jx, py, 1, ph), k)
			if jx + 1 < w:
				img.fill_rect(Rect2i(jx + 1, py, 1, ph), l)
			py += pl
			row += 1
		# 棚の奥の暗さ（試作の rgba(20,10,4,.28)）
		var shade := Image.create(w, h, false, Image.FORMAT_RGBA8)
		shade.fill(Color(20 / 255.0, 10 / 255.0, 4 / 255.0, 0.28))
		img.blend_rect(shade, Rect2i(0, 0, w, h), Vector2i.ZERO)
		return ImageTexture.create_from_image(img)

## SIMPLE／HARDCORE の吊り看板（試作 v_a1: 紐2本・影・看板・内側の面・大きな字）。選んでいない方は色を落とす。
class _Plaque:
	extends Button
	var mode_name := "SIMPLE"
	var on := false:
		set(v):
			on = v
			queue_redraw()
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		focus_mode = Control.FOCUS_ALL
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		# 紐の分だけ枠の上端を下げる。focus_box() は全部の画面で共有しているので、必ず写しを直す
		var focus := RBMDesktop.focus_box().duplicate() as StyleBoxTexture
		focus.expand_margin_top = -6 * RBMDesktop.K
		add_theme_stylebox_override("focus", focus)
		# 字は自分で描く（Button の字は使わない）
		add_theme_color_override("font_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_hover_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_pressed_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_hover_pressed_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_focus_color", Color(0, 0, 0, 0))
	## 揺れる動きの絵にする写し（同じ見た目の、押せない看板）
	func copy() -> Button:
		var p := _Plaque.new()
		p.mode_name = mode_name
		p.on = on
		p.size = size
		return p
	func _draw() -> void:
		var colors: Array = RBMDesktop.MODE_COLORS[mode_name]
		var hover := is_hovered() and not on
		RBMDesktop.rect(self, 20, 0, 2, 6, STRING_COLOR)
		RBMDesktop.rect(self, 104, 0, 2, 6, STRING_COLOR)
		RBMDesktop.round_rect(self, 2, 9, 126, 30, Color(0, 0, 0, 0.25), 2)
		RBMDesktop.round_rect(self, 0, 6, 126, 30, colors[0] if on else (Color("c4b693") if hover else Color("b9ab8c")), 2)
		RBMDesktop.round_rect(self, 2, 8, 122, 26, colors[1] if on else (Color("d6c9aa") if hover else Color("cabd9f")), 1)
		RBMDesktop.draw_text(self, 0, 9, mode_name, 24, Color.WHITE if on else Color("857a62"), true, HORIZONTAL_ALIGNMENT_CENTER, 126)

## 札（試作 v_a1: 高さ 20、黒い縁、選んだ札は黄色で太字）。
class _Tab:
	extends Button
	var on := false:
		set(v):
			on = v
			queue_redraw()
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		focus_mode = Control.FOCUS_ALL
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			add_theme_color_override(key, Color(0, 0, 0, 0))
	func _draw() -> void:
		var w := size.x / RBMDesktop.K
		var fill := RBMDesktop.YELLOW if on else (Color("fff3d0") if is_hovered() else Color("fffaf0"))
		RBMDesktop.round_rect(self, 0, 0, w, 20, fill, 1)
		RBMDesktop.outline_rect(self, 0, 0, w, 20, RBMDesktop.INK)
		RBMDesktop.draw_text(self, 0, 4, text, 12, RBMDesktop.INK, on, HORIZONTAL_ALIGNMENT_CENTER, w)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_ENTER or what == NOTIFICATION_MOUSE_EXIT:
			queue_redraw()

## 読み込み中の棚（カセットの形の影を2段×5本）。
class _Skeleton:
	extends Control
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void:
		for r in range(SHELF_ROWS):
			for i in range(SHELF_COLUMNS):
				var x := 10 + i * 126
				var y := SHELF_Y + r * SHELF_STEP
				RBMDesktop.round_rect(self, x + 1, y + 2, 114, 98, Color(0, 0, 0, 0.22), 3)
				RBMDesktop.round_rect(self, x + 1, y + 104, 114, 27, Color(1, 1, 1, 0.12), 1)
