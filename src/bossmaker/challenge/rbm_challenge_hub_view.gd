class_name RBMChallengeHubView
extends Control

## 挑戦トップ。CHALLENGEへ入って最初に表示される画面（RBMChallengeEntry.enter_challenge()の既定の表示）。
##
## 2026-12-15 作り直し（ユーザーが「案Bを開いた画面にして案Dも取り入れる」形を採用）:
##   見出しの段（いつも見える）: 戻る・「挑戦」・検索の欄・ランダムで挑戦。
##   上のページ: SIMPLE／HARDCORE の大きなカード（ボスの絵とそのボスの戦闘背景つき）。押すとそのモードの一覧を開く。
##     体験版は HARDCORE のボスに挑戦できないので、SIMPLE を横いっぱいに1枚だけ出す。
##     下の端に細い帯「▼ 人気のボス」（言葉は選んでいる項目に合わせる）と、下のページのカードの上端が少しだけ見える。
##   下のページ: 上端に同じ帯（「▲ SIMPLE／HARDCORE に戻る」）。左に5つの項目（オンライン・新着・人気・未挑戦・高難度）。
##     押すと右が切り替わる。右はその項目の上位3体（絵・名前・作者・挑戦者・クリア率・SIMPLE/HARDCORE）と「一覧を見る」。
##     ボスを押すと、そのボスを選んだ状態で一覧を開く。
##   ページの切り替えは帯を押した時だけ（キーボード・パッドは帯を選んで決定）。0.3秒で滑らかに動く。
##   ホイール・ドラッグでは動かない（ユーザーの指定「普通にスクロールはできないようにしてボタンでできるようにしよう」）。
##   下のページの中身は通信で読む（読み込み中・空・失敗は下のページの中だけで出す）。上のページはすぐ使える。
##   最初に選ぶ項目は「人気」。人気が3体に満たない時は「新着」にする。
##   討伐記録はこの画面に出さない（アカウントページで見られる。数え方・保存は変えない）。
##
## 一覧そのもの（RBMOnlineBossListView）はこのクラスでは作らない。下のページの取得は、挑戦画面（RBMChallengeEntry）が
## set_preview_fetcher() で渡す関数で行う（一覧と同じ通信・同じ覚え）。
## 検索/ランダムはオンライン公開ボスを対象にする（RBMChallengeEntry._on_hub_search_requested()・_on_hub_random_requested()）。

## SIMPLE／HARDCORE のカード（そのモードの一覧を開く）。
signal category_selected(category: String)
signal random_requested
## 検索の欄で Enter。query は空のこともある（その時は一覧の検索の画面を開くだけ）。
signal search_requested(query: String)
signal back_to_root_requested
## 下のページから一覧を開く。boss_id はボスのカードから開いた時だけ（そのボスを選んだ状態で開く）。「一覧を見る」は空。
signal list_requested(category: String, boss_id: String)
## 下のページが空の時の「ボス戦を作成」。
signal create_requested

## RBMChallengeUiKit.filter_by_mode()等が直接読む値と一致させる——ハブ側
## だけの独自カテゴリID体系を新たに作らない。
const CATEGORY_SIMPLE := "simple"
const CATEGORY_HARDCORE := "hardcore"
const CATEGORY_FEATURED := "featured"
const CATEGORY_NEW := "new"
const CATEGORY_UNCHALLENGED := "unchallenged"
const CATEGORY_POPULAR := "popular"
const CATEGORY_HIGH_DIFFICULTY := "high_difficulty"

## 下のページの項目（上から。ユーザーが承認した並び）: [カテゴリ, 名前, 説明, ノード名]
const LOWER_CATEGORIES := [
	[CATEGORY_FEATURED, "オンライン", "公開中のすべてのボス", "FeaturedCategoryButton"],
	[CATEGORY_NEW, "新着", "新しく公開されたボス", "NewCategoryButton"],
	[CATEGORY_POPULAR, "人気", "挑戦した人が多い順", "PopularCategoryButton"],
	[CATEGORY_UNCHALLENGED, "未挑戦", "まだ挑戦していないボス", "UnchallengedCategoryButton"],
	[CATEGORY_HIGH_DIFFICULTY, "高難度", "クリア率が低い順", "HighDifficultyCategoryButton"],
]
const DEFAULT_CATEGORY := CATEGORY_POPULAR
const FALLBACK_CATEGORY := CATEGORY_NEW
const PREVIEW_COUNT := 3

const S := preload("res://src/bossmaker/challenge/rbm_challenge_list_style.gd")
const M := preload("res://src/bossmaker/challenge/rbm_menu_ui.gd")

const LEFT := 40.0
const RIGHT := 1240.0
## ページを見せる窓（見出しの線の下から画面の下まで）。中の帯（_strip）を上下に動かしてページを切り替える。
const PAGER_RECT := Rect2(0, 80, 1280, 640)
## 帯（上のページの下端・下のページの上端）。窓の中の位置。
const BAR_Y := 544.0
const BAR_HEIGHT := 44.0
const LOWER_Y := BAR_Y + BAR_HEIGHT
const PAGE_SECONDS := 0.3
## SIMPLE／HARDCORE のカード（窓の中の位置）。
const MODE_CARD_TOP := 12.0
const MODE_CARD_HEIGHT := 516.0
const MODE_CARD_GAP := 16.0
const MODE_SPRITE_FIT := Vector2(400, 340)
## 下のページ（_lower の中の位置）。
const CATEGORY_TOP := 16.0
const CATEGORY_SIZE := Vector2(280, 88)
const CATEGORY_STEP := 98.0
const PREVIEW_LEFT := 340.0
const PREVIEW_TOP := 16.0
const PREVIEW_CARD_SIZE := Vector2(290, 480)
const PREVIEW_CARD_STEP := 305.0
const PREVIEW_PICTURE_HEIGHT := 300.0
const PREVIEW_SPRITE_FIT := Vector2(240, 230)
const LIST_BUTTON_RECT := Rect2(1000, 512, 240, 48)
## 下のページの取得結果を覚えておく秒数（一覧の人気・高難度と同じ。挑戦を始めたら忘れる）。
const PREVIEW_CACHE_SECONDS := 60.0

var _pager: Control
var _strip: Control
var _upper: Control
var _lower: Control
var _bar: Button
var _preview_area: Control
var _list_button: Button
var _category_items: Dictionary = {}
var _tween: Tween

var _on_lower := false
var _category := ""
## まだ自動で項目を選んでいる（人気が3体に満たなければ新着にする）。ユーザーが項目を押したら終わる。
var _auto_pick := true
var _fetcher: Callable
var _cache: Dictionary = {}
var _token := 0
var _shown_ids: Array[String] = []
## 上位3体のカード（1回だけ作り、項目を切り替える時は中身だけ入れ替える。2026-12-15）
var _cards: Array[Button] = []

func _ready() -> void:
	set_meta("world_skip", true)
	_build_ui()

func _build_ui() -> void:
	M.add_backdrop(self, "HubBackground")
	_build_pages()
	_build_header()
	_select_category(DEFAULT_CATEGORY)
	_show_skeleton()
	_apply_page_input()

# ---------------------------------------------------------------------------
# 見出しの段（ページを切り替えても動かない）

func _build_header() -> void:
	var back_button := Button.new()
	back_button.name = "BackToRootButton"
	back_button.pressed.connect(func(): back_to_root_requested.emit())
	M.header(self, back_button, tr("戻る"), tr("挑戦"), "", "HubTitleLabel", "HubSubtitleLabel")

	var random := Button.new()
	random.name = "RandomChallengeButton"
	random.text = tr("ランダムで挑戦")
	random.add_theme_font_size_override("font_size", 15)
	S.button_style(random)
	random.focus_mode = Control.FOCUS_ALL
	random.pressed.connect(func(): random_requested.emit())
	add_child(random)
	random.size = Vector2(maxf(174.0, random.get_combined_minimum_size().x), 42)
	random.position = Vector2(1256.0 - random.size.x, 20)

	var search := LineEdit.new()
	search.name = "SearchBossField"
	search.placeholder_text = tr("ボス名・作者名・公開ID")
	search.max_length = RBMOnlineBossListView.SEARCH_MAX_LENGTH
	M.search_field(search)
	search.text_submitted.connect(func(text: String) -> void: search_requested.emit(text.strip_edges()))
	add_child(search)
	search.size = Vector2(300, 42)
	search.position = Vector2(random.position.x - 12.0 - search.size.x, 20)
	M.accessible_name(search, tr("ボスを検索"))

# ---------------------------------------------------------------------------
# ページ

func _build_pages() -> void:
	_pager = Control.new()
	_pager.name = "HubPager"
	_pager.position = PAGER_RECT.position
	_pager.size = PAGER_RECT.size
	_pager.clip_contents = true
	_pager.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pager)
	_strip = Control.new()
	_strip.name = "HubPageStrip"
	_strip.size = Vector2(PAGER_RECT.size.x, LOWER_Y + PAGER_RECT.size.y - BAR_HEIGHT)
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pager.add_child(_strip)

	_upper = Control.new()
	_upper.name = "HubUpperPage"
	_upper.size = Vector2(PAGER_RECT.size.x, BAR_Y)
	_upper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_child(_upper)
	_build_mode_cards()

	_lower = Control.new()
	_lower.name = "HubLowerPage"
	_lower.position = Vector2(0, LOWER_Y)
	_lower.size = Vector2(PAGER_RECT.size.x, PAGER_RECT.size.y - BAR_HEIGHT)
	_lower.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_child(_lower)
	_build_lower_page()

	_build_bar()

## SIMPLE／HARDCORE の大きなカード。体験版は SIMPLE だけを横いっぱいに。
func _build_mode_cards() -> void:
	if RBMEdition.is_demo():
		_mode_card(Rect2(LEFT, MODE_CARD_TOP, RIGHT - LEFT, MODE_CARD_HEIGHT), "SIMPLE", tr("シンプルなボス戦"), S.SILVER, "dragon", "SimpleCategoryButton", CATEGORY_SIMPLE)
		return
	var width := (RIGHT - LEFT - MODE_CARD_GAP) * 0.5
	_mode_card(Rect2(LEFT, MODE_CARD_TOP, width, MODE_CARD_HEIGHT), "SIMPLE", tr("シンプルなボス戦"), S.SILVER, "slime", "SimpleCategoryButton", CATEGORY_SIMPLE)
	_mode_card(Rect2(LEFT + width + MODE_CARD_GAP, MODE_CARD_TOP, width, MODE_CARD_HEIGHT), "HARDCORE", tr("作り込まれたボス戦"), S.HARD, "musha", "HardcoreCategoryButton", CATEGORY_HARDCORE)

func _mode_card(area: Rect2, mode_name: String, subtitle: String, color: Color, asset: String, node_name: String, category: String) -> void:
	var card := Button.new()
	card.name = node_name
	card.position = area.position
	card.size = area.size
	M.card_styles(card, false)
	card.pressed.connect(func(): category_selected.emit(category))
	_upper.add_child(card)
	var inner := Rect2(1, 1, area.size.x - 2, area.size.y - 2)
	var wide := area.size.x > 700.0
	_picture(card, asset, inner, MODE_SPRITE_FIT, Vector2(inner.size.x * (0.74 if wide else 0.70), inner.size.y - 44))
	S.gradient_rect(card, inner, Color(S.PANEL, 0.96), Color(S.PANEL, 0.05), true, 0.18, 0.72)
	S.gradient_rect(card, Rect2(1, inner.size.y - 180, inner.size.x, 180), Color(S.PANEL, 0.0), Color(S.PANEL, 0.55))
	M.accent_bar(card, color, area.size.y)
	var title := S.label(card, mode_name, Rect2(36, area.size.y - 152, 460, 64), 56, color, "ModeNameLabel")
	title.add_theme_font_override("font", S.number_font())
	M.shadow(title)
	M.shadow(S.label(card, subtitle, Rect2(40, area.size.y - 84, 460, 32), 20, S.TEXT, "SubtitleLabel"))
	var arrow := M.arrow(card, Vector2(area.size.x - 40, area.size.y - 62), Color(S.SILVER, 0.7))
	M.on_highlight(card, func(on: bool) -> void: arrow.set_color(S.ACCENT if on else Color(S.SILVER, 0.7)))

## 帯（上のページでは「▼ 人気のボス」、下のページでは「▲ SIMPLE／HARDCORE に戻る」）。押すとページを切り替える。
func _build_bar() -> void:
	_bar = Button.new()
	_bar.name = "PageBarButton"
	_bar.position = Vector2(LEFT, BAR_Y)
	_bar.size = Vector2(RIGHT - LEFT, BAR_HEIGHT)
	_bar.focus_mode = Control.FOCUS_ALL
	_bar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_bar.add_theme_font_size_override("font_size", 15)
	_bar.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var normal := S.box(Color(S.PANEL, 0.97), Color(S.ACCENT_SOFT, 0.55))
	var hover := S.box(Color("10232c", 0.98), S.ACCENT)
	hover.shadow_color = Color(S.ACCENT, 0.18)
	hover.shadow_size = 6
	_bar.add_theme_stylebox_override("normal", normal)
	_bar.add_theme_stylebox_override("hover", hover)
	_bar.add_theme_stylebox_override("pressed", hover)
	_bar.add_theme_stylebox_override("hover_pressed", hover)
	_bar.add_theme_stylebox_override("focus", S.focus_ring())
	for key in ["font_color", "font_focus_color"]:
		_bar.add_theme_color_override(key, S.SILVER)
	for key in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		_bar.add_theme_color_override(key, S.TEXT)
	_bar.pressed.connect(func() -> void: show_upper_page() if _on_lower else show_lower_page())
	_strip.add_child(_bar)
	var chevron := TextureRect.new()
	chevron.name = "Chevron"
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chevron.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bar.add_child(chevron)
	_update_bar()

func _update_bar() -> void:
	if _bar == null:
		return
	if _on_lower:
		_bar.text = tr("SIMPLE に戻る") if RBMEdition.is_demo() else tr("SIMPLE／HARDCORE に戻る")
	else:
		_bar.text = tr("%sのボス") % tr(_category_name(_category))
	# 矢印は文字のすぐ左（Button.icon だと帯の左端に離れてしまう）
	var chevron := _bar.get_node("Chevron") as TextureRect
	chevron.texture = _chevron(_on_lower)
	chevron.size = chevron.texture.get_size()
	var text_width := _bar.get_theme_font("font").get_string_size(_bar.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _bar.get_theme_font_size("font_size")).x
	chevron.position = Vector2(roundf((_bar.size.x - text_width) * 0.5 - chevron.size.x - 10.0), roundf((BAR_HEIGHT - chevron.size.y) * 0.5))
	# 下のページでは帯から下へ進むと、まず左の列の選んでいる項目へ（読む順。近さで選ぶと真ん中のボスへ飛ぶ）
	var item: Button = _category_items.get(_category)
	_bar.focus_neighbor_bottom = _bar.get_path_to(item) if _on_lower and item != null else NodePath()

## 帯の矢印（共通のドット絵アイコン「down」。上向きはそれを上下反転）。
func _chevron(up: bool) -> Texture2D:
	var down: ImageTexture = M.icon("down", S.ACCENT)
	if not up:
		return down
	var image := down.get_image()
	image.flip_y()
	return ImageTexture.create_from_image(image)

## 下のページ: 左に項目、右に上位3体、右下に「一覧を見る」。
func _build_lower_page() -> void:
	for i in LOWER_CATEGORIES.size():
		var entry: Array = LOWER_CATEGORIES[i]
		var item := Button.new()
		item.name = entry[3]
		item.position = Vector2(LEFT, CATEGORY_TOP + i * CATEGORY_STEP)
		item.size = CATEGORY_SIZE
		item.pressed.connect(_on_category_item_pressed.bind(str(entry[0])))
		_lower.add_child(item)
		var desc := S.label(item, tr(entry[2]), Rect2(24, 50, CATEGORY_SIZE.x - 56, 24), 13, S.MUTED, "DescriptionLabel")
		desc.clip_text = true
		desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		S.rect(item, Rect2(0, 10, 3, CATEGORY_SIZE.y - 20), S.ACCENT, "SelectedBar")
		M.arrow(item, Vector2(CATEGORY_SIZE.x - 32, 37), Color(S.SILVER, 0.5))
		_category_items[str(entry[0])] = item
		_style_category_item(item, str(entry[0]), false)

	_preview_area = Control.new()
	_preview_area.name = "HubPreviewArea"
	_preview_area.position = Vector2(PREVIEW_LEFT, PREVIEW_TOP)
	_preview_area.size = Vector2(RIGHT - PREVIEW_LEFT, PREVIEW_CARD_SIZE.y)
	_preview_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lower.add_child(_preview_area)

	_list_button = Button.new()
	_list_button.name = "OpenListButton"
	_list_button.text = tr("一覧を見る")
	_list_button.icon = M.icon("right", S.TEXT)
	_list_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_list_button.add_theme_font_size_override("font_size", 16)
	S.button_style(_list_button, true)
	_list_button.focus_mode = Control.FOCUS_ALL
	_list_button.pressed.connect(func() -> void: list_requested.emit(_category, ""))
	_lower.add_child(_list_button)
	_list_button.size = Vector2(maxf(LIST_BUTTON_RECT.size.x, _list_button.get_combined_minimum_size().x), LIST_BUTTON_RECT.size.y)
	_list_button.position = Vector2(RIGHT - _list_button.size.x, LIST_BUTTON_RECT.position.y)

func _style_category_item(item: Button, category: String, selected: bool) -> void:
	# 上書き（枠4つ・文字の色6つなど）を1回の変更通知にまとめる（1つずつだと、そのたびに中の文字の準備が走る）
	item.begin_bulk_theme_override()
	M.card_styles(item, selected, Vector4(24, 14, 40, 40))
	M.card_title(item, tr(_category_name(category)), 20, S.TEXT if selected else S.SILVER)
	item.end_bulk_theme_override()
	(item.get_node("SelectedBar") as CanvasItem).visible = selected
	(item.get_node("Arrow") as M.Arrow).set_color(S.ACCENT if selected else Color(S.SILVER, 0.5))

static func _category_name(category: String) -> String:
	for entry in LOWER_CATEGORIES:
		if entry[0] == category:
			return str(entry[1])
	return ""

# ---------------------------------------------------------------------------
# ページの切り替え（帯を押した時だけ）

func is_lower_page() -> bool:
	return _on_lower

func show_lower_page(animate: bool = true) -> void:
	_go_to_page(true, animate)

func show_upper_page(animate: bool = true) -> void:
	_go_to_page(false, animate)

func _go_to_page(lower: bool, animate: bool) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	_on_lower = lower
	_update_bar()
	var target := -BAR_Y if lower else 0.0
	if not animate or not is_inside_tree() or is_equal_approx(_strip.position.y, target):
		_strip.position.y = target
		_apply_page_input()
		return
	# 動いている間は、どちらのページも押せない（帯だけは押せる。押すと戻る向きに動き直す）。
	_set_page_input(_upper, false)
	_set_page_input(_lower, false)
	_tween = create_tween()
	_tween.tween_property(_strip, "position:y", target, PAGE_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.finished.connect(_apply_page_input)

## 見えているページだけを押せる・キーボードで選べるようにする（隠れたページへフォーカスが行かない）。
func _apply_page_input() -> void:
	_set_page_input(_upper, not _on_lower)
	_set_page_input(_lower, _on_lower)

func _set_page_input(page: Control, on: bool) -> void:
	page.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if on else Control.FOCUS_BEHAVIOR_DISABLED
	page.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if on else Control.MOUSE_BEHAVIOR_DISABLED

## ページが動いている途中か（テスト・検証用）。
func is_page_moving() -> bool:
	return _tween != null and _tween.is_valid() and _tween.is_running()

# ---------------------------------------------------------------------------
# 下のページの中身（通信）

## 下のページの取得に使う関数（category を受け取り、一覧と同じ形の応答 {ok, bosses} を返す。await してよい）。
func set_preview_fetcher(fetcher: Callable) -> void:
	_fetcher = fetcher

## 選んでいる項目（テスト・検証用）。
func selected_category() -> String:
	return _category

## 右に出しているボス（上から。テスト・検証用）。
func preview_boss_ids() -> Array[String]:
	return _shown_ids.duplicate()

## 挑戦トップが出た時に呼ぶ（RBMChallengeEntry）。覚えている結果があればそれを使う。
func refresh_preview() -> void:
	_load_preview(_category)

## 挑戦トップが隠れた時（一覧へ進んだ・戦闘を始めた）は、読み込み中の結果を捨てる（届いても使わず、覚えもしない）。
## 2026-12-16: 戦闘の登場の途中に届いて、裏でカード3枚（31部品・絵3枚）を作り、約70〜90msの停止になっていた。
## もう一度出る時は必ず refresh_preview() で取り直す（RBMChallengeEntry）。届いた時の is_visible_in_tree() では判断しない
## （挑戦画面が出た visibility_changed の中ではまだ子へ伝わっておらず false で、すぐ返る答えまで捨ててしまう）。
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_token += 1

## 覚えている下のページの結果を捨てる（挑戦を始めた時。挑戦者数・クリア率が変わるため）。
func forget_preview() -> void:
	_cache.clear()

func _on_category_item_pressed(category: String) -> void:
	_auto_pick = false
	if category == _category and not _shown_ids.is_empty():
		return
	_select_category(category)
	_load_preview(category)

func _select_category(category: String) -> void:
	var previous := _category
	_category = category
	# 見た目が変わるのは前の項目と今の項目だけ（作った時は全部「選んでいない」形）。2026-12-15: 5つ全部を
	# 付け直すと項目を押したコマが約20ms重くなっていた
	for key in [previous, category]:
		if _category_items.has(key):
			_style_category_item(_category_items[key], key, key == category)
	_update_bar()

func _cached(category: String) -> Dictionary:
	var entry: Dictionary = _cache.get(category, {})
	if entry.is_empty() or Time.get_ticks_msec() - int(entry.get("at", 0)) > int(PREVIEW_CACHE_SECONDS * 1000.0):
		return {}
	return entry["response"]

func _load_preview(category: String, force: bool = false) -> void:
	_token += 1
	var token := _token
	var response := {} if force else _cached(category)
	if response.is_empty():
		_show_skeleton()
		if not _fetcher.is_valid():
			return
		response = await _fetcher.call(category)
		if token != _token or not is_inside_tree():
			return # 読み込み中に別の項目を選んだ・画面を離れた——古い結果は使わない
		if bool(response.get("ok", false)):
			_cache[category] = {"at": Time.get_ticks_msec(), "response": response}
	if not bool(response.get("ok", false)):
		_show_message(tr("一覧を取得できませんでした"), tr("もう一度読み込む"), "PreviewRetryButton", func() -> void: _load_preview(_category, true))
		return
	var bosses: Array = []
	for boss in response.get("bosses", []):
		if boss is Dictionary and bosses.size() < PREVIEW_COUNT:
			bosses.append(boss)
	if _auto_pick and category == DEFAULT_CATEGORY and bosses.size() < PREVIEW_COUNT:
		# 人気が3体に満たない（公開されたばかり・挑戦の記録が少ない）——最初は新着を見せる
		_auto_pick = false
		_select_category(FALLBACK_CATEGORY)
		_load_preview(FALLBACK_CATEGORY)
		return
	_auto_pick = false
	if bosses.is_empty():
		_show_message(_empty_text(category), tr("ボス戦を作成"), "PreviewCreateButton", func() -> void: create_requested.emit())
		return
	_show_bosses(bosses, category)

func _empty_text(category: String) -> String:
	match category:
		CATEGORY_UNCHALLENGED:
			return tr("未挑戦のボスはありません")
		CATEGORY_POPULAR, CATEGORY_HIGH_DIFFICULTY:
			return tr("まだ挑戦の記録がありません")
	return tr("まだボスがいません")

func _clear_preview() -> void:
	_shown_ids.clear()
	for child in _preview_area.get_children():
		if child is Button and _cards.has(child):
			(child as Button).visible = false
			continue
		_preview_area.remove_child(child)
		child.queue_free()
	_list_button.visible = false

## 読み込み中: カードの形だけを3枚。
func _show_skeleton() -> void:
	_clear_preview()
	for i in PREVIEW_COUNT:
		var card := Panel.new()
		card.name = "PreviewSkeleton%d" % (i + 1)
		card.position = Vector2(i * PREVIEW_CARD_STEP, 0)
		card.size = PREVIEW_CARD_SIZE
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override("panel", S.box(Color(S.CARD, 0.9), S.CARD_EDGE))
		_preview_area.add_child(card)
		S.rect(card, Rect2(1, 1, PREVIEW_CARD_SIZE.x - 2, PREVIEW_PICTURE_HEIGHT), S.SKELETON)
		S.rect(card, Rect2(18, 318, 180, 18), S.SKELETON)
		S.rect(card, Rect2(18, 350, 120, 12), S.SKELETON)
		S.rect(card, Rect2(18, 396, 200, 26), S.SKELETON)

## 空・失敗: 右の欄の真ん中に一言とボタン。
func _show_message(text: String, button_text: String, button_name: String, action: Callable) -> void:
	_clear_preview()
	var box := Panel.new()
	box.name = "PreviewMessage"
	box.size = _preview_area.size
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", S.box(Color(S.PANEL, 0.9), S.PANEL_EDGE))
	_preview_area.add_child(box)
	var label := S.label(box, text, Rect2(0, box.size.y * 0.5 - 60, box.size.x, 36), 18, S.TEXT, "PreviewMessageLabel")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var button := Button.new()
	button.name = button_name
	button.text = button_text
	button.add_theme_font_size_override("font_size", 15)
	S.button_style(button, true)
	button.focus_mode = Control.FOCUS_ALL
	button.pressed.connect(action)
	box.add_child(button)
	button.size = Vector2(maxf(220.0, button.get_combined_minimum_size().x), 46)
	button.position = Vector2((box.size.x - button.size.x) * 0.5, box.size.y * 0.5)

func _show_bosses(bosses: Array, category: String) -> void:
	_clear_preview()
	if _cards.is_empty():
		for i in PREVIEW_COUNT:
			_cards.append(_make_card(i))
	for i in mini(bosses.size(), PREVIEW_COUNT):
		_fill_card(_cards[i], i, bosses[i], category)
	_list_button.visible = true

## 上位のボス1体のカードの入れ物（絵・名前・作者・挑戦者・クリア率・モード）。中身は _fill_card で入れる。
## 中身を全部作ってから画面に入れる（画面の中で上書きを1つずつ足すと、そのたびに変更の通知と文字の準備が走る）。
func _make_card(index: int) -> Button:
	var card := Button.new()
	card.name = "PreviewBossCard%d" % (index + 1)
	card.set_meta("boss_id", "")
	card.position = Vector2(index * PREVIEW_CARD_STEP, 0)
	card.size = PREVIEW_CARD_SIZE
	card.visible = false
	M.card_styles(card, false)
	card.pressed.connect(func() -> void: list_requested.emit(_category, str(card.get_meta("boss_id"))))
	var w := PREVIEW_CARD_SIZE.x
	var clip := Control.new()
	clip.name = "Picture"
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.position = Vector2(1, 1)
	clip.size = Vector2(w - 2, PREVIEW_PICTURE_HEIGHT)
	card.add_child(clip)
	for node_name in ["Background", "Sprite"]:
		var t := TextureRect.new()
		t.name = node_name
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_SCALE
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.add_child(t)
		if node_name == "Background":
			var foot := _preview_foot()
			S.floor_shadow(clip, Rect2(foot.x - PREVIEW_SPRITE_FIT.x * 0.36, foot.y - 14, PREVIEW_SPRITE_FIT.x * 0.72, 24))
	S.gradient_rect(card, Rect2(1, PREVIEW_PICTURE_HEIGHT - 70, w - 2, 72), Color(S.CARD, 0.0), Color(S.CARD, 1.0))
	var name_label := S.label(card, "", Rect2(18, 308, w - 36, 32), 20, S.TEXT, "NameLabel")
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var author_label := S.label(card, "", Rect2(44, 344, w - 62, 22), 13, S.MUTED, "AuthorLabel")
	author_label.clip_text = true
	author_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_stat(card, tr("挑戦者"), "", Vector2(18, 384), "Challengers", false)
	_stat(card, tr("クリア率"), "", Vector2(150, 384), "ClearRate", false)
	S.mode_tag(card, RBMCreatorDraft.CREATOR_MODE_SIMPLE, Vector2(18, 444))
	card.set_meta("mode", RBMCreatorDraft.CREATOR_MODE_SIMPLE)
	_preview_area.add_child(card)
	return card

## 絵の中のボスの足元（カードの絵の枠の中の位置）。
func _preview_foot() -> Vector2:
	return Vector2(PREVIEW_CARD_SIZE.x * 0.5, PREVIEW_PICTURE_HEIGHT - 22)

## 上位のボス1体の中身を入れる。絵（そのボスの戦闘背景の上）・順位（人気・高難度だけ）・名前・作者・挑戦者・クリア率・
## モード・公開日（新着だけ）。変わった所だけ書き換える。
func _fill_card(card: Button, index: int, boss: Dictionary, category: String) -> void:
	var boss_id := str(boss.get("id", ""))
	_shown_ids.append(boss_id)
	card.set_meta("boss_id", boss_id)
	var w := PREVIEW_CARD_SIZE.x
	var asset := RBMVisualAssets.boss_asset(str(boss.get("appearance_id", "")))
	if str(card.get_meta("asset", "~")) != asset:
		card.set_meta("asset", asset)
		_set_picture(card.get_node("Picture") as Control, asset)
	var ranked := category == CATEGORY_POPULAR or category == CATEGORY_HIGH_DIFFICULTY
	var badge := card.get_node_or_null("RankBadge") as Label
	if ranked and badge == null:
		badge = S.label(card, str(index + 1), Rect2(10, 10, 34, 28), 17, S.TEXT, "RankBadge")
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.add_theme_font_override("font", S.number_font())
		badge.add_theme_stylebox_override("normal", S.box(Color("0f2a30"), Color(S.ACCENT, 0.8)))
	elif not ranked and badge != null:
		card.remove_child(badge)
		badge.queue_free()
	(card.get_node("NameLabel") as Label).text = str(boss.get("boss_name", ""))
	var author := str(boss.get("author_name", ""))
	(card.get_node("AuthorLabel") as Label).text = tr("by %s") % (author if not author.is_empty() else tr("無名"))
	var avatar_id := str(boss.get("author_avatar", ""))
	var avatar := card.get_node_or_null("AuthorAvatar")
	if avatar == null or str(avatar.get_meta("avatar_id", "~")) != avatar_id:
		var at := -1
		if avatar != null:
			at = avatar.get_index()
			card.remove_child(avatar)
			avatar.queue_free()
		avatar = RBMAvatar.build_framed(avatar_id, Rect2(18, 345, 20, 20), Color(S.CARD_EDGE, 0.9), "AuthorAvatar")
		avatar.set_meta("avatar_id", avatar_id)
		card.add_child(avatar)
		if at >= 0:
			card.move_child(avatar, at)
	# 数値が無い応答(更新前のサーバー)や挑戦者0人では「—」にする（一覧のカードと同じ）。
	var has_counts := boss.has("unique_challengers")
	var challengers := int(boss.get("unique_challengers", 0))
	var rate_text := "—"
	if has_counts and boss.has("unique_clearers") and challengers > 0:
		rate_text = "%.1f%%" % (float(boss["unique_clearers"]) / float(challengers) * 100.0)
	_set_stat(card, "Challengers", tr("%d人") % challengers if has_counts else "—", category == CATEGORY_POPULAR)
	_set_stat(card, "ClearRate", rate_text, category == CATEGORY_HIGH_DIFFICULTY)
	var mode := str(boss.get("creator_mode", RBMCreatorDraft.CREATOR_MODE_SIMPLE))
	if str(card.get_meta("mode")) != mode:
		card.set_meta("mode", mode)
		var old_tag := card.get_node("ModeTag")
		var at := old_tag.get_index()
		card.remove_child(old_tag)
		old_tag.queue_free()
		card.move_child(S.mode_tag(card, mode, Vector2(18, 444)), at)
	var date := card.get_node_or_null("DateLabel") as Label
	if category == CATEGORY_NEW:
		if date == null:
			date = S.label(card, "", Rect2(w - 140, 442, 122, 24), 13, S.SILVER, "DateLabel")
			date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			date.add_theme_font_override("font", S.number_font())
		date.text = S.local_published_date_text(str(boss.get("published_at", "")))
	elif date != null:
		card.remove_child(date)
		date.queue_free()
	card.visible = true

## カードの絵を入れ替える（背景はドット絵がにじまない整数倍で下端を合わせる、ボスは足元に置く。_picture と同じ置き方）。
func _set_picture(clip: Control, asset: String) -> void:
	var bg := clip.get_node("Background") as TextureRect
	var texture := RBMBattleBackgrounds.texture_for(asset, "night")
	bg.texture = texture
	bg.visible = texture != null
	if texture != null:
		var tex_size := texture.get_size()
		var k := maxf(1.0, ceilf(maxf(clip.size.x / tex_size.x, clip.size.y / tex_size.y)))
		bg.size = tex_size * k
		bg.position = Vector2(roundf((clip.size.x - bg.size.x) * 0.5), clip.size.y - bg.size.y)
	var sprite := clip.get_node("Sprite") as TextureRect
	var sprite_texture: Texture2D = S.fitted_sprite(asset, PREVIEW_SPRITE_FIT)
	sprite.texture = sprite_texture
	sprite.visible = sprite_texture != null
	if sprite_texture != null:
		var foot := _preview_foot()
		sprite.size = S.fitted_size(sprite_texture, PREVIEW_SPRITE_FIT)
		sprite.position = Vector2(foot.x - sprite.size.x * 0.5, foot.y - sprite.size.y).round()

## 挑戦者・クリア率の数値と、その項目で目立たせるか（人気＝挑戦者、高難度＝クリア率）。
func _set_stat(card: Control, node_prefix: String, value: String, emphasized: bool) -> void:
	var value_label := card.get_node(node_prefix + "Value") as Label
	value_label.text = value
	if bool(value_label.get_meta("emphasized", false)) == emphasized:
		return
	value_label.set_meta("emphasized", emphasized)
	var caption := card.get_node(node_prefix + "Caption") as Label
	caption.add_theme_color_override("font_color", S.ACCENT_SOFT.lightened(0.2) if emphasized else S.DIM.lightened(0.2))
	value_label.begin_bulk_theme_override()
	value_label.add_theme_font_size_override("font_size", 22 if emphasized else 20)
	value_label.add_theme_color_override("font_color", S.EMPHASIS if emphasized else S.SILVER)
	value_label.end_bulk_theme_override()

func _stat(card: Control, caption: String, value: String, at: Vector2, node_prefix: String, emphasized: bool) -> void:
	S.label(card, caption, Rect2(at.x, at.y, 120, 18), 12, S.ACCENT_SOFT.lightened(0.2) if emphasized else S.DIM.lightened(0.2), node_prefix + "Caption")
	var value_label := S.label(card, value, Rect2(at.x, at.y + 18, 120, 30), 22 if emphasized else 20, S.EMPHASIS if emphasized else S.SILVER, node_prefix + "Value")
	value_label.add_theme_font_override("font", S.number_font())

## ボスの絵＋そのボスの戦闘背景を、rect の中に切り抜いて置く。背景はドット絵がにじまない整数倍で、下端を合わせる。
func _picture(parent: Control, asset: String, area: Rect2, fit: Vector2, foot: Vector2) -> void:
	var clip := Control.new()
	clip.name = "Picture"
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.position = area.position
	clip.size = area.size
	parent.add_child(clip)
	var texture := RBMBattleBackgrounds.texture_for(asset, "night")
	if texture != null:
		var tex_size := texture.get_size()
		var k := maxf(1.0, ceilf(maxf(area.size.x / tex_size.x, area.size.y / tex_size.y)))
		var bg := TextureRect.new()
		bg.name = "Background"
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.texture = texture
		bg.size = tex_size * k
		bg.position = Vector2(roundf((area.size.x - bg.size.x) * 0.5), area.size.y - bg.size.y)
		clip.add_child(bg)
	S.floor_shadow(clip, Rect2(foot.x - fit.x * 0.36, foot.y - 14, fit.x * 0.72, 24))
	var sprite_texture: Texture2D = S.fitted_sprite(asset, fit)
	if sprite_texture == null:
		return
	var sprite := TextureRect.new()
	sprite.name = "Sprite"
	sprite.texture = sprite_texture
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_SCALE
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sprite.size = S.fitted_size(sprite_texture, fit)
	sprite.position = Vector2(foot.x - sprite.size.x * 0.5, foot.y - sprite.size.y).round()
	clip.add_child(sprite)
