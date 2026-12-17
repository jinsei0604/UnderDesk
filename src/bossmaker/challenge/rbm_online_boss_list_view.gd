class_name RBMOnlineBossListView
extends Control

## Phase 4D-1 — 「オンライン」カテゴリ(旧「注目（準備中）」)専用の一覧画面。
## 既存のローカルカテゴリ一覧(_list_panel/_refresh_list())は無改修のまま
## 残し、オンライン専用の別パネルとして追加する。
##
## 一覧はboss_name/author_name/published_atの概要のみ(§4D-2)、選択した
## 1件だけ詳細payloadを取得する(§4D-3)。
##
## 挑戦ハブ SIMPLE/HARDCORE/新着連携(2026-09) — 挑戦ハブの複数カテゴリ
## ボタンがこの同じ画面を共有するようになったため、現在のmode/categoryを
## この画面自身が保持する(§「オンライン一覧側に必要最小限の状態として、
## current mode / current category を保持できるようにしてください」)。
## 実際の絞り込み・並び替えはlist-bosses(Edge Function)側で行う——この
## クラス自身はmode/categoryをAPI呼び出しへ渡して結果をそのまま表示する
## だけで、クライアント側で再フィルタ・再ソートはしない。
##
## オンラインと新着の違い(2026-10): どちらもlist-bosses(公開日時の新しい順、
## 公開中の全ボスが対象)の先頭20件から始まる。「オンライン」は公開中の全ボスを
## 見て回る入口で、「さらに表示」で次の20件を一覧の末尾へ足していける
## (サーバーのnext_cursorで続きの位置を受け取る)。「新着」は最新20件だけで、
## 続きは読まない(カードに公開日を添える)。
##
## 2カラムの画面(2026-10、モックアップで確定): 左 = ボスカード一覧(RBMOnlineBossCard)、
## 右 = 選択中ボスの詳細(RBMOnlineBossDetailPanel)。上部は「挑戦ハブ」へ戻るボタン・
## カテゴリ名・モード切替(すべて/SIMPLE/HARDCORE)。カードを選ぶと詳細を取得して右に出し
## (自動では選ばない)、右の「挑戦する」で challenge_requested を出す(戦闘の開始は
## RBMChallengeEntryの既存の経路が行う)。見た目の部品はRBMChallengeListStyle。

signal boss_selected(boss_id: String, draft: RBMCreatorDraft, boss_name: String, author_name: String)
signal back_requested()
## 右の詳細の「挑戦する」が押された(詳細は取得済み)。
signal challenge_requested(boss_id: String, draft: RBMCreatorDraft)

## 挑戦ハブ オンライン版「人気」/「高難度」連携(2026-09) — 5カテゴリ全て
## がこの画面を共有する。人気/高難度はSteam ticket不要(特定ユーザーに
## 紐づかない集計ランキングのため)、list_bosses()と同じ匿名GETの
## list_popular_bosses()/list_hard_bosses()を使う。人気/高難度のカードには
## 順位を付け、人気=挑戦者数・高難度=クリア率を強調する(RBMOnlineBossCard)。
const CATEGORY_ONLINE := "online"
const CATEGORY_NEW := "new"
const CATEGORY_UNCHALLENGED := "unchallenged"
const CATEGORY_POPULAR := "popular"
const CATEGORY_HIGH_DIFFICULTY := "high_difficulty"
## 挑戦トップの「ボスを検索」「ランダムで挑戦」（2026-10-17 プレイ体験監査 PX-03、ユーザー確定仕様）。
## 以前は手元の保存のうち「手元公開」の印のボスだけを対象にしていて、今の画面ではその印を付けられないため
## 使えなかった。今はオンライン公開ボスを対象に、サーバー側で探す・抽選する（search-bosses・random-boss）。
##   検索: ボス名・作者名・公開ID（RBMPublicBossId）。検索ボタン・Enterの時だけ通信する（文字を打つたびには
##         通信しない）。続きは「さらに表示」。モードの切替（すべて/SIMPLE/HARDCORE）で絞れる。
##   ランダム: 今のモード（すべて/SIMPLE/HARDCORE）の公開ボス全体から1件（未挑戦に限らない）。引いたボスを
##         選んだ状態で詳細を出す（戦闘は始めない）。「もう一度引く」で今のボス以外から引き直す。
const CATEGORY_SEARCH := "search"
const CATEGORY_RANDOM := "random"
## 検索語の長さの上限（search-bosses と同じ）。
const SEARCH_MAX_LENGTH := 50

## Phase 7 共通ロード表示(ロジックのみ) — オンライン/新着/未挑戦/人気/
## 高難度は全てこの画面のrefresh()を経由する1本の通信なので、まとめて
## 1つのoperation_idで管理する(RBMLoadingState参照)。
const LOADING_OP_LIST := "online_boss_list"
const LOADING_OP_DETAIL := "online_boss_detail"
## 「オンライン」の「さらに表示」(続きのページの取得)。
const LOADING_OP_MORE := "online_boss_list_more"
## 挑戦トップの下のページ（上位3体）の取得。
const LOADING_OP_PREVIEW := "online_boss_hub_preview"

## 1回に取得する件数(新着/未挑戦/人気/高難度の件数、オンラインの1ページの件数)。
const PAGE_SIZE := 20

const S := preload("res://src/bossmaker/challenge/rbm_challenge_list_style.gd")
const M := preload("res://src/bossmaker/challenge/rbm_menu_ui.gd")
const WorldUi := preload("res://src/bossmaker/rbm_world_ui.gd")
const LIST_RECT := Rect2(24, 92, 444, 612)
const DETAIL_RECT := Rect2(484, 92, 772, 612)
const SKELETON_CARD_COUNT := 5

## 一覧の通信(先頭ページ・続き・詳細)が1本終わった。次の通信は、これを待ってから行う。
signal _list_request_finished()

var _api_adapter: RBMBossApiAdapter
var _recorder: RBMOnlineChallengeRecorder
var _title_label: Label
var _mode_buttons: Dictionary = {}
var _count_label: Label
## 2026-10-29 体験版: 異なるオンラインボスへの挑戦の累計（「オンライン挑戦 ○ / 15体」）。製品版では作らない（null）。
var _demo_meter: Panel
var _demo_meter_count: Label
var _demo_meter_note: Label
var _demo_meter_fill: ColorRect
const DEMO_METER_WIDTH := 300.0
var _status_title_label: Label
var _status_label: Label
var _retry_button: Button
var _scroll: ScrollContainer
var _skeleton_container: VBoxContainer
var _rows_container: VBoxContainer
var _more_error_label: Label
var _load_more_button: Button
var _detail: RBMOnlineBossDetailPanel
# 検索（PX-03）: 一覧の欄の上の検索の行、今の検索語（検索した時の文字。打っている途中の文字ではない）。
var _search_row: Control
var _search_edit: LineEdit
var _search_query := ""
# ランダム（PX-03）: 「もう一度引く」、今出しているボス、次の抽選で除くボス。
var _reroll_button: Button
var _random_shown_id := ""
var _random_exclude_id := ""

var _current_mode: String = ""
var _current_category: String = CATEGORY_ONLINE

# 「オンライン」のページ送り(2026-10): 次のページの位置(list-bossesのnext_cursor)、
# 続きがあるか、続きを取得中か、表示済みのboss_id(同じボスを2回並べない)。
var _next_cursor := ""
var _has_more := false
var _loading_more := false
var _shown_ids: Dictionary = {}
# 一覧の取り直し(refresh)のたびに進む番号。取得中にモード/カテゴリが変わったら、
# 古い要求の結果をこの番号で見分けて捨てる。
var _list_token := 0
# 進行中の通信の数（一覧の取り直し・さらに表示・詳細）。2026-10-17（プレイ体験監査 PX-04）から、
# 通信は1本ごとに別の HTTPRequest を使い（RBMBossApiAdapter）、待ち時間に上限がある。一覧の取り直し
# （カテゴリ・モードの切り替え・もう一度読み込む）は前の通信を待たずに始める——以前は返らない通信が1本
# あると、ほかのカテゴリ・「更新」まですべて読み込み中のまま止まっていた。古い結果は今と同じく token で捨てる。
# さらに表示・詳細は、今までどおり進行中の通信が終わってから行う。
var _requests_in_flight := 0
var _list_busy: bool:
	get:
		return _requests_in_flight > 0
## 読み込みに時間がかかっている時に一言出すまでの秒数
const SLOW_NOTICE_SECONDS := 4.0

# 選択(2026-10): 選んだボス、その詳細(取得済みなら)、一覧の行(boss_id -> 行の内容)。
# 詳細の取得もtokenで見分け、別のボスを選び直したら古い結果は捨てる。
var _selected_id := ""
var _selected_draft: RBMCreatorDraft = null
var _detail_token := 0

## Supabase の無料枠への負荷を減らす覚え書き（2026-10-18）。
## 人気・高難度（サーバーが全プレイヤーの挑戦記録を数えるので1回が重い）は、同じモードの結果を LIST_CACHE_SECONDS 秒の
## あいだ覚えておき、カテゴリを行き来しても取り直さない。「更新」「もう一度読み込む」は覚えた結果を使わない。
## 挑戦を始めたら（挑戦者数・クリアした人数が変わるので）忘れる。
const LIST_CACHE_SECONDS := 60.0
var _list_cache: Dictionary = {}
## 選んだボスの詳細（get-boss の応答）。一覧の行の版（revision）が同じなら、選び直した時に取り直さない。
var _detail_cache: Dictionary = {}
var _summaries: Dictionary = {}

func set_api_adapter_for_testing(adapter: RBMBossApiAdapter) -> void:
	_api_adapter = adapter

## 「未挑戦」はSteam ticketによる本人確認が必要なため、list_bosses()とは
## 別のRBMOnlineChallengeRecorder(RBMSteamTicketProvider経由でticketを
## 取得してからlist-unchallenged-bossesを呼ぶ)を使う。
func set_recorder_for_testing(recorder: RBMOnlineChallengeRecorder) -> void:
	_recorder = recorder

func current_mode() -> String:
	return _current_mode

func current_category() -> String:
	return _current_category

func selected_boss_id() -> String:
	return _selected_id

## 上部に出すカテゴリ名(ハブのSIMPLE/HARDCOREから開いても、見出しはカテゴリ名。モードは右上の切替で示す)。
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
		CATEGORY_SEARCH:
			return TranslationServer.translate("検索")
		CATEGORY_RANDOM:
			return TranslationServer.translate("ランダム抽選")
		_:
			return TranslationServer.translate("オンライン")

## 今の検索語（検索した時の文字）。
func search_query() -> String:
	return _search_query

func _ready() -> void:
	if _api_adapter == null:
		_api_adapter = RBMBossApiAdapter.new()
		add_child(_api_adapter)
	if _recorder == null:
		_recorder = RBMOnlineChallengeRecorder.new()
		add_child(_recorder)
	_build_ui()

func _build_ui() -> void:
	# 親(挑戦画面)いっぱいに広げる。set_anchors_preset()だけだと、親が既に大きさを
	# 持っている時点で呼ばれると今の大きさ(0)を保つ余白が入り、一覧の欄が0の高さに
	# なって行が1つも見えなかった(2026-10に実画面で確認して修正)。
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 地: 城の広間の絵は使わず、挑戦ハブ・保存したボス戦の一覧と同じ図形だけの地(RBMMenuUi.Backdrop)に置く。
	M.add_backdrop(self, "OnlineListBackground")

	_build_header()
	_build_list_panel()

	_detail = RBMOnlineBossDetailPanel.new()
	_detail.name = "OnlineBossDetailPanel"
	_detail.position = DETAIL_RECT.position
	_detail.size = DETAIL_RECT.size
	_detail.challenge_pressed.connect(_on_challenge_pressed)
	add_child(_detail)

func _build_header() -> void:
	var world = WorldUi.new()
	var back_button := Button.new()
	back_button.name = "OnlineListBackButton"
	back_button.text = tr("挑戦ハブ")
	back_button.icon = world.icon("left", S.SILVER)
	back_button.position = Vector2(24, 20)
	back_button.size = Vector2(150, 42)
	back_button.add_theme_font_size_override("font_size", 15)
	S.button_style(back_button)
	back_button.pressed.connect(func(): back_requested.emit())
	add_child(back_button)
	# 英語など文字が長い言語でもはみ出さないよう、文字に合わせて広げてから見出しを右に置く。
	back_button.size = Vector2(maxf(150.0, back_button.get_combined_minimum_size().x), 42)

	var title_x := back_button.position.x + back_button.size.x + 22
	S.rect(self, Rect2(title_x, 28, 4, 26), S.ACCENT_SOFT)
	_title_label = S.label(self, category_title(_current_category), Rect2(title_x + 16, 18, 400, 46), 27, S.TEXT, "OnlineListTitleLabel")

	var modes := [["", tr("すべて"), "OnlineListModeAll"], [RBMCreatorDraft.CREATOR_MODE_SIMPLE, "SIMPLE", "OnlineListModeSimple"], [RBMCreatorDraft.CREATOR_MODE_ADVANCED, "HARDCORE", "OnlineListModeHardcore"]]
	# 体験版は HARDCORE のボスが一覧に出ない（サーバーが体験版の範囲だけを返す）ので、空になる HARDCORE の切り替えは出さない（2026-10-30）。
	if RBMEdition.is_demo():
		modes.pop_back()
	var x := 1256.0
	for i in range(modes.size() - 1, -1, -1):
		var mode: String = modes[i][0]
		var segment := Button.new()
		segment.name = modes[i][2]
		segment.text = modes[i][1]
		segment.add_theme_font_size_override("font_size", 14)
		if not mode.is_empty():
			segment.add_theme_font_override("font", S.number_font())
		segment.pressed.connect(_on_mode_segment_pressed.bind(mode))
		add_child(segment)
		segment.size = Vector2(maxf(124.0 if i == 2 else 108.0, segment.get_combined_minimum_size().x), 40)
		x -= segment.size.x
		segment.position = Vector2(x, 21)
		x -= 4
		_mode_buttons[mode] = segment
	_update_mode_buttons()
	_build_demo_challenge_meter(x - 8)

	S.rect(self, Rect2(24, 76, 1232, 1), Color(S.PANEL_EDGE, 0.9))
	S.rect(self, Rect2(24, 76, 64, 1), S.ACCENT_SOFT)

## 体験版だけ: 見出しの右・モードの切り替えの左に、小さな札（数・残り・細いバー）を置く。中身は挑戦画面
## （RBMChallengeEntry）がサーバーの使用状況を読んで set_demo_challenge_status() で入れる。
func _build_demo_challenge_meter(right: float) -> void:
	if not RBMEdition.is_demo():
		return
	_demo_meter = Panel.new()
	_demo_meter.name = "DemoChallengeMeter"
	_demo_meter.position = Vector2(right - DEMO_METER_WIDTH, 18)
	_demo_meter.size = Vector2(DEMO_METER_WIDTH, 46)
	_demo_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_demo_meter.add_theme_stylebox_override("panel", S.box(Color(S.INSET, 0.9), S.PANEL_EDGE))
	add_child(_demo_meter)
	S.rect(_demo_meter, Rect2(0, 0, 3, 46), S.ACCENT_SOFT)
	_demo_meter_count = S.label(_demo_meter, "", Rect2(14, 3, DEMO_METER_WIDTH - 24, 22), 14, S.TEXT, "DemoChallengeCountLabel")
	_demo_meter_note = S.label(_demo_meter, "", Rect2(14, 23, DEMO_METER_WIDTH - 24, 18), 11, S.MUTED, "DemoChallengeNoteLabel")
	_demo_meter_note.clip_text = true
	S.rect(_demo_meter, Rect2(14, 41, DEMO_METER_WIDTH - 28, 2), Color(S.PANEL_EDGE, 0.9), "DemoChallengeBarBack")
	_demo_meter_fill = S.rect(_demo_meter, Rect2(14, 41, 0, 2), S.ACCENT_SOFT, "DemoChallengeBarFill")
	set_demo_challenge_status({"state": "loading"})

## 体験版のオンライン挑戦の使用状況を表示する。state: "loading"（確認中）・"ok"（used / limit が分かった）・
## "unknown"（通信できず分からない。0体とは出さない）。製品版では何もしない。
func set_demo_challenge_status(status: Dictionary) -> void:
	if _demo_meter == null:
		return
	# "unlimited": サーバーが製品版のチケットと判断した（制限が無い）時は札を出さない。
	_demo_meter.visible = str(status.get("state", "")) != "unlimited"
	var limit := int(status.get("limit", RBMEdition.DEMO_MAX_ONLINE_CHALLENGED_BOSSES))
	match str(status.get("state", "")):
		"ok":
			var used := int(status.get("used", 0))
			_demo_meter_count.text = tr("オンライン挑戦　%d / %d体") % [used, limit]
			_demo_meter_note.text = tr("挑戦済みのボスには引き続き挑戦できます") if used >= limit else tr("新しいボスにあと%d体挑戦できます") % (limit - used)
			_demo_meter_fill.size.x = roundf((DEMO_METER_WIDTH - 28) * clampf(float(used) / float(maxi(limit, 1)), 0.0, 1.0))
			_demo_meter_fill.color = S.HARD if used >= limit else S.ACCENT_SOFT
		"unknown":
			_demo_meter_count.text = tr("オンライン挑戦　? / %d体") % limit
			_demo_meter_note.text = tr("通信できないため、残りの数を確認できません")
			_demo_meter_fill.size.x = 0
		_:
			_demo_meter_count.text = tr("オンライン挑戦　… / %d体") % limit
			_demo_meter_note.text = tr("確認中…")
			_demo_meter_fill.size.x = 0

func _build_list_panel() -> void:
	var panel := Panel.new()
	panel.name = "OnlineListPanel"
	panel.position = LIST_RECT.position
	panel.size = LIST_RECT.size
	panel.add_theme_stylebox_override("panel", S.box(Color(S.PANEL, 0.96), S.PANEL_EDGE))
	add_child(panel)
	S.section_title(panel, tr("ボス一覧"), Vector2(16, 12))

	var refresh_button := Button.new()
	refresh_button.name = "OnlineListRefreshButton"
	refresh_button.text = tr("更新")
	refresh_button.add_theme_font_size_override("font_size", 13)
	S.button_style(refresh_button)
	refresh_button.pressed.connect(_on_refresh_pressed)
	panel.add_child(refresh_button)
	refresh_button.size = Vector2(maxf(76.0, refresh_button.get_combined_minimum_size().x), 32)
	refresh_button.position = Vector2(LIST_RECT.size.x - 16 - refresh_button.size.x, 10)
	_count_label = S.label(panel, "", Rect2(150, 12, refresh_button.position.x - 162, 28), 12, S.MUTED, "OnlineListCountLabel")
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_build_search_row(panel)

	var area := Rect2(8, 52, LIST_RECT.size.x - 12, LIST_RECT.size.y - 60)
	_scroll = ScrollContainer.new()
	_scroll.name = "OnlineListScroll"
	_scroll.position = area.position
	_scroll.size = area.size
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	S.style_scrollbar(_scroll.get_v_scroll_bar())
	panel.add_child(_scroll)
	# 操作対象の白い枠(カードの外側3px)が切れないよう、左右と上に少し余白を取る。
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top"]:
		margin.add_theme_constant_override(side, 4)
	_scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.name = "OnlineListColumn"
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	_skeleton_container = VBoxContainer.new()
	_skeleton_container.name = "OnlineListSkeleton"
	_skeleton_container.add_theme_constant_override("separation", 10)
	_skeleton_container.visible = false
	column.add_child(_skeleton_container)
	for i in range(SKELETON_CARD_COUNT):
		_skeleton_container.add_child(_skeleton_card())

	_rows_container = VBoxContainer.new()
	_rows_container.name = "OnlineListRows"
	_rows_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_container.add_theme_constant_override("separation", 10)
	column.add_child(_rows_container)

	# 「さらに表示」に失敗した時の一言(一覧の続きとしてボタンのすぐ上に出す)。
	_more_error_label = Label.new()
	_more_error_label.name = "OnlineListMoreErrorLabel"
	_more_error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_more_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_more_error_label.custom_minimum_size = Vector2(RBMOnlineBossCard.SIZE.x, 0)
	_more_error_label.add_theme_font_size_override("font_size", 13)
	_more_error_label.add_theme_color_override("font_color", S.HARD)
	_more_error_label.visible = false
	column.add_child(_more_error_label)

	# 「オンライン」で続きがある時だけ出す。押すと次の20件を一覧の末尾へ追加する。
	_load_more_button = Button.new()
	_load_more_button.name = "OnlineListLoadMoreButton"
	_load_more_button.text = tr("さらに表示")
	_load_more_button.icon = WorldUi.new().icon("down", S.SILVER)
	_load_more_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_load_more_button.custom_minimum_size = Vector2(RBMOnlineBossCard.SIZE.x, 48)
	_load_more_button.add_theme_font_size_override("font_size", 15)
	S.button_style(_load_more_button)
	_load_more_button.visible = false
	_load_more_button.pressed.connect(func(): load_more())
	column.add_child(_load_more_button)

	# 「ランダム抽選」で引いたボスの下に出す。押すと今のボス以外から引き直す。
	_reroll_button = Button.new()
	_reroll_button.name = "OnlineListRerollButton"
	_reroll_button.text = tr("もう一度引く")
	_reroll_button.custom_minimum_size = Vector2(RBMOnlineBossCard.SIZE.x, 48)
	_reroll_button.add_theme_font_size_override("font_size", 15)
	S.button_style(_reroll_button)
	_reroll_button.visible = false
	_reroll_button.pressed.connect(func(): reroll())
	column.add_child(_reroll_button)
	var tail := Control.new()
	tail.custom_minimum_size = Vector2(0, 6)
	column.add_child(tail)

	# 一覧が無い時(空・取得失敗)の表示。見出し(失敗時だけ)+説明+「もう一度読み込む」(失敗時だけ)。
	_status_title_label = S.label(panel, "", Rect2(area.position.x, 222, area.size.x, 28), 16, S.TEXT, "OnlineListStatusTitleLabel")
	_status_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label = S.label(panel, "", Rect2(area.position.x + 16, 250, area.size.x - 32, 48), 13, S.MUTED, "OnlineListStatusLabel")
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_retry_button = Button.new()
	_retry_button.name = "OnlineListRetryButton"
	_retry_button.text = tr("もう一度読み込む")
	_retry_button.add_theme_font_size_override("font_size", 15)
	S.button_style(_retry_button)
	_retry_button.visible = false
	_retry_button.pressed.connect(func(): refresh(true))
	panel.add_child(_retry_button)
	_retry_button.size = Vector2(maxf(200.0, _retry_button.get_combined_minimum_size().x), 42)
	_retry_button.position = Vector2((LIST_RECT.size.x - _retry_button.size.x) / 2.0, 300)

## 「検索」の時だけ出す、一覧の欄の上の検索の行（入力欄＋「検索」）。出す時は一覧を少し下げる（_layout_for_category()）。
func _build_search_row(panel: Control) -> void:
	_search_row = Control.new()
	_search_row.name = "OnlineListSearchRow"
	_search_row.position = Vector2(16, 50)
	_search_row.size = Vector2(LIST_RECT.size.x - 32, 40)
	_search_row.visible = false
	panel.add_child(_search_row)
	var button := Button.new()
	button.name = "OnlineListSearchButton"
	button.text = tr("検索")
	button.add_theme_font_size_override("font_size", 14)
	S.button_style(button)
	button.pressed.connect(func(): submit_search(_search_edit.text))
	_search_row.add_child(button)
	button.size = Vector2(maxf(76.0, button.get_combined_minimum_size().x), 38)
	button.position = Vector2(_search_row.size.x - button.size.x, 1)
	_search_edit = LineEdit.new()
	_search_edit.name = "OnlineListSearchEdit"
	_search_edit.placeholder_text = tr("ボス名・作者名・公開ID")
	_search_edit.max_length = SEARCH_MAX_LENGTH
	_search_edit.clear_button_enabled = true
	_search_edit.add_theme_font_size_override("font_size", 15)
	_search_edit.position = Vector2(0, 1)
	_search_edit.size = Vector2(button.position.x - 8, 38)
	_search_edit.text_submitted.connect(submit_search)
	_search_row.add_child(_search_edit)

## 検索の行を出すかどうかで、一覧の欄の上端を決める。
func _layout_for_category() -> void:
	var searching := _current_category == CATEGORY_SEARCH
	_search_row.visible = searching
	var top := 100.0 if searching else 52.0
	_scroll.position.y = top
	_scroll.size.y = LIST_RECT.size.y - 8.0 - top

## 検索ボタン・Enter。今の検索語で一覧を取り直す（空なら案内だけを出し、通信しない）。
func submit_search(text: String) -> void:
	if _current_category != CATEGORY_SEARCH:
		return
	var query := text.strip_edges().substr(0, SEARCH_MAX_LENGTH)
	if query == _search_query and _skeleton_container.visible:
		return # 同じ言葉を読み込み中——Enter の連打で通信を重ねない（サーバーの負荷）
	_search_query = query
	refresh()

## 「ランダム抽選」で、今のボス以外から引き直す（ほかに無ければ同じボス）。
func reroll() -> void:
	if _current_category != CATEGORY_RANDOM or _skeleton_container.visible:
		return # 抽選中——「更新」の連打で通信を重ねない（サーバーの負荷）
	_random_exclude_id = _random_shown_id
	refresh()

## 一覧の欄の「更新」。ランダムでは引き直し、それ以外は取り直し。
func _on_refresh_pressed() -> void:
	if _current_category == CATEGORY_RANDOM:
		reroll()
	else:
		refresh(true)

func _skeleton_card() -> Control:
	var card := Panel.new()
	card.custom_minimum_size = RBMOnlineBossCard.SIZE
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", S.box(S.CARD, Color("1c2830")))
	S.rect(card, Rect2(10, 10, 96, 96), Color("0b1116"))
	S.rect(card, Rect2(122, 18, 190, 14), S.SKELETON)
	S.rect(card, Rect2(122, 44, 96, 10), S.SKELETON)
	S.rect(card, Rect2(122, 82, 74, 18), S.SKELETON)
	S.rect(card, Rect2(250, 70, 60, 30), S.SKELETON)
	S.rect(card, Rect2(330, 70, 60, 30), S.SKELETON)
	return card

## 挑戦ハブの各カテゴリボタンから呼ぶ入口。mode/categoryを保持したうえで
## refresh()する——「モードを切り替えたら現在のカテゴリを維持したまま
## 再取得」は、呼び出し側(RBMChallengeEntry)が現在のcategoryをそのまま
## 渡し直すことで実現する。
## select_id: 開いた時に選んでおくボス（挑戦トップの下のページでボスを押した時。2026-12-15）。一覧に無ければ一番上。
func refresh_with(mode: String, category: String, title_text: String, select_id: String = "") -> void:
	_current_mode = mode
	_current_category = category
	_title_label.text = title_text
	_update_mode_buttons()
	_layout_for_category()
	# 挑戦トップから開き直した時は、前の検索語・前に引いたボスを持ち越さない。
	_search_query = ""
	_search_edit.text = ""
	_random_shown_id = ""
	_random_exclude_id = ""
	if category == CATEGORY_SEARCH and is_inside_tree():
		_search_edit.grab_focus.call_deferred()
	await refresh(false, select_id)

## 挑戦トップの検索の欄で Enter した語で探す（検索の画面を開いた後に呼ぶ）。空なら探し方の案内のまま。
func search_for(text: String) -> void:
	_search_edit.text = text.strip_edges().substr(0, SEARCH_MAX_LENGTH)
	_search_edit.caret_column = _search_edit.text.length()
	submit_search(_search_edit.text)

## 挑戦トップの下のページ（上位3体）のための取得（2026-12-15）。一覧と同じ通信を使い、人気・高難度は一覧と同じ覚え
## （_list_cache）を使う・覚える（挑戦トップで見た後に同じ一覧を開いても取り直さない）。一覧の表示は変えない。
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

## 右上のモード切替(すべて/SIMPLE/HARDCORE)。カテゴリはそのままで、一覧を先頭から取り直す
## (検索は同じ検索語で探し直し、ランダムはそのモードの中から引き直す)。
func _on_mode_segment_pressed(mode: String) -> void:
	_current_mode = mode
	_update_mode_buttons()
	_random_exclude_id = ""
	refresh()

func _update_mode_buttons() -> void:
	for mode in _mode_buttons:
		S.segment_style(_mode_buttons[mode], mode == _current_mode)

## 一覧を最初から取り直す(カテゴリ/モードの切り替え・「更新」・「もう一度読み込む」)。表示中の行、
## 「オンライン」の続きの位置(cursor)、選択中のボスは捨てる。force=true（「更新」「もう一度読み込む」）は
## 覚えている人気・高難度の結果を使わず、必ず取り直す。
func refresh(force: bool = false, select_id: String = "") -> void:
	_list_token += 1
	var token := _list_token
	_next_cursor = ""
	_has_more = false
	_shown_ids.clear()
	_summaries.clear()
	_clear_selection()
	_detail.show_empty(false)
	_more_error_label.visible = false
	_reroll_button.visible = false
	_update_load_more_button()
	_show_list_message("", "", false)
	for child in _rows_container.get_children():
		_rows_container.remove_child(child)
		child.queue_free()
	# 取り直した一覧は先頭から見せる(「さらに表示」で下まで読んだ後にモード/カテゴリを
	# 切り替えても、新しい一覧の途中から始まらない)。
	_scroll.scroll_vertical = 0
	if _current_category == CATEGORY_SEARCH and _search_query.is_empty():
		# 検索語が無い——通信せず、探し方だけを出す(PX-03)。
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
		return # 取得中に別のカテゴリ/モードへ切り替わった——古い結果は使わない
	_skeleton_container.visible = false
	_count_label.text = ""
	if not bool(response.get("ok", false)):
		_show_list_message(tr("一覧を取得できませんでした"), RBMOnlineErrorText.full_text(response), true)
		return

	if _current_category == CATEGORY_ONLINE or _current_category == CATEGORY_SEARCH:
		_take_paging(response)
	var bosses: Array = response.get("bosses", [])
	if bosses.is_empty():
		_show_list_message("", _empty_list_text(), false)
		_update_load_more_button()
		return

	_append_rows(bosses)
	_update_load_more_button()
	if _current_category == CATEGORY_RANDOM:
		# 引いたボスを選んだ状態で詳細を出す（戦闘は始めない）。
		_random_shown_id = str((bosses[0] as Dictionary).get("id", "")) if bosses[0] is Dictionary else ""
		_count_label.text = ""
		_reroll_button.visible = true
		if not _random_shown_id.is_empty():
			_on_card_pressed(_random_shown_id)
		return
	# 一覧の一番上のボスを選んだ状態で開く（右に詳細を最初から出す。前は右半分が「左の一覧からボスを選択してください」
	# だけだった。2026-12-11 ユーザーが案Bを採用）。戦闘は始めない。
	var first_id := select_id if _shown_ids.has(select_id) else _first_row_id()
	if first_id.is_empty():
		_detail.show_empty(true)
		return
	if first_id == select_id:
		# 挑戦トップで押したボスが一覧の下の方にある時は、そのカードまで送る
		var picked := _rows_container.get_node_or_null("OnlineBossRow_%s" % select_id) as Control
		if picked != null:
			_scroll.ensure_control_visible.call_deferred(picked)
	_on_card_pressed(first_id)

## 一覧の一番上のカードのボス（無ければ空）。
func _first_row_id() -> String:
	for card in _rows_container.get_children():
		if card is RBMOnlineBossCard and not (card as RBMOnlineBossCard).is_queued_for_deletion():
			return (card as RBMOnlineBossCard).boss_id
	return ""

## 覚えている人気・高難度の結果（LIST_CACHE_SECONDS 秒以内に取ったもの）。無ければ空。
func _cached_list(key: String) -> Dictionary:
	var entry: Dictionary = _list_cache.get(key, {})
	if entry.is_empty() or Time.get_ticks_msec() - int(entry.get("at", 0)) > int(LIST_CACHE_SECONDS * 1000.0):
		return {}
	return (entry["response"] as Dictionary).duplicate(true)

## 取れた人気・高難度の結果を覚える（失敗は覚えない）。
func _remember_list(key: String, response: Dictionary) -> void:
	if bool(response.get("ok", false)):
		_list_cache[key] = {"at": Time.get_ticks_msec(), "response": response.duplicate(true)}

## 一覧が空の時の一言（カテゴリごと）。
func _empty_list_text() -> String:
	match _current_category:
		CATEGORY_SEARCH:
			return tr("条件に合うボスは見つかりませんでした。")
		CATEGORY_RANDOM:
			return tr("抽選できる公開ボスがありません。")
	return tr("公開されているボスはまだありません。")

## 「オンライン」で、表示中の一覧の続き(次の20件)を末尾へ追加する。続きが無い・取得中・
## 別カテゴリなら何もしない。失敗しても表示済みの行と続きの位置は残すので、もう一度押せば
## 同じ続きを取り直せる。
func load_more() -> void:
	if not _pages_more() or not _has_more or _next_cursor.is_empty() or _loading_more:
		return
	var token := _list_token
	_loading_more = true
	_more_error_label.visible = false
	_update_load_more_button()
	# 詳細の取得などが進行中なら、終わるのを待ってから続きを取りに行く。
	while _list_busy:
		await _list_request_finished
		if token != _list_token:
			_loading_more = false
			_update_load_more_button()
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
			_more_error_label.text = "%s\n%s" % [tr("続きを取得できませんでした。"), RBMOnlineErrorText.full_text(response)]
			_more_error_label.visible = true
		_update_load_more_button()
	_finish_list_request()

## 通信を1本終えたことにして、待っている取り直しがあれば通信させる。
func _finish_list_request() -> void:
	_requests_in_flight = maxi(0, _requests_in_flight - 1)
	_list_request_finished.emit()

## 読み込みに時間がかかっている時、件数の欄に一言出す（その取り直しが終わっていなければ）。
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

## 続きがあるかと次の位置を、list-bossesの応答から受け取る(古いサーバーで項目が無ければ続き無し)。
func _take_paging(response: Dictionary) -> void:
	_next_cursor = str(response.get("next_cursor", "")) if bool(response.get("has_more", false)) else ""
	_has_more = not _next_cursor.is_empty()

## 一覧の末尾へカードを足す。既に表示しているボスは足さない。人気/高難度はサーバーの順が順位。
func _append_rows(bosses: Array) -> void:
	var ranked := _current_category == CATEGORY_POPULAR or _current_category == CATEGORY_HIGH_DIFFICULTY
	for boss_variant in bosses:
		if not (boss_variant is Dictionary):
			continue
		var boss: Dictionary = boss_variant
		var boss_id := str(boss.get("id", ""))
		if _shown_ids.has(boss_id):
			continue
		_shown_ids[boss_id] = true
		_summaries[boss_id] = boss
		var card := RBMOnlineBossCard.new()
		card.name = "OnlineBossRow_%s" % boss_id
		card.setup(boss, _current_category, _shown_ids.size() if ranked else 0)
		card.set_selected(boss_id == _selected_id)
		card.pressed.connect(_on_card_pressed.bind(boss_id))
		_rows_container.add_child(card)
	_count_label.text = tr("%d件表示中") % _shown_ids.size() if not _shown_ids.is_empty() else ""

## 「さらに表示」で続きを読むカテゴリ（オンライン・検索）。
func _pages_more() -> bool:
	return _current_category == CATEGORY_ONLINE or _current_category == CATEGORY_SEARCH

func _update_load_more_button() -> void:
	_load_more_button.visible = _pages_more() and _has_more
	_load_more_button.disabled = _loading_more
	_load_more_button.text = tr("読み込み中...") if _loading_more else tr("さらに表示")

## title: 失敗時の見出し(空なら出さない)。message: 説明。retry: 「もう一度読み込む」を出すか。
func _show_list_message(title: String, message: String, retry: bool) -> void:
	_status_title_label.text = title
	_status_title_label.visible = not title.is_empty()
	_status_label.text = message
	_status_label.add_theme_color_override("font_color", S.HARD if retry else S.MUTED)
	_status_label.add_theme_font_size_override("font_size", 13 if retry else 15)
	_retry_button.visible = retry
	# 説明が3行以上になる時（通信の失敗の文＋小さなコードの行。PX-14）は、欄を伸ばし「もう一度読み込む」を下へずらす
	var needed := float(maxi(1, _status_label.get_line_count()) * _status_label.get_line_height()) + 4.0
	_status_label.size.y = maxf(48.0, needed)
	_retry_button.position.y = maxf(300.0, _status_label.position.y + _status_label.size.y + 8.0)

# ---------------------------------------------------------------------------
# 選択と詳細

func _clear_selection() -> void:
	_selected_id = ""
	_selected_draft = null
	_detail_token += 1

func _on_card_pressed(boss_id: String) -> void:
	if boss_id == _selected_id and _selected_draft != null:
		return # 選んで詳細も出ている——取り直さない
	_selected_id = boss_id
	_selected_draft = null
	for card in _rows_container.get_children():
		if card is RBMOnlineBossCard:
			(card as RBMOnlineBossCard).set_selected((card as RBMOnlineBossCard).boss_id == boss_id)
	var summary: Dictionary = _summaries.get(boss_id, {})
	_detail.show_loading(summary)
	await _fetch_detail(boss_id, summary)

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
		return # 取得中に別のボスを選び直した/一覧を取り直した——古い結果は使わない
	if not bool(result.get("ok", false)):
		_detail.show_error(summary, "%s\n%s" % [tr("このボスを取得できませんでした。"), RBMOnlineErrorText.full_text({"error_kind": str(result.get("error", "unknown")), "message": str(result.get("message", ""))})])
		return
	var draft: RBMCreatorDraft = result["draft"]
	# 名前・作者は詳細の応答に入っていればそちら(最新)、空なら一覧の行のまま。
	var shown := summary.duplicate()
	for key in ["boss_name", "author_name"]:
		if not str(result.get(key, "")).is_empty():
			shown[key] = result[key]
	_selected_draft = draft
	_detail.show_boss(shown, draft)
	# 「挑戦する」(challenge_requested)と同じく、選んだカードのboss_idで知らせる。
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
