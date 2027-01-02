class_name RBMCreatorEntry
extends Control

## Phase 1 Step 6 §29〜§33/§36/§37/§41 — CREATEの入口。
## 「新しいボス戦を作る」/「保存したボス戦を編集」の2系統と、後者から開く
## ローカル保存stage一覧（検索・削除つき、CHALLENGE一覧とは別画面、§31/§47）。
##
## RBMCreatorMainを1つだけ保持し続け（構築のたびに破棄・再構築しない）、
## start_new()/start_loaded()で中身のフィールドだけを差し替える——これは
## RBMCreatorMain側の設計（STEPビュー群が保持するdraft参照を維持したまま
## フィールドだけ書き換える）とセットで、UI二重構築を避けるための構成。
##
## 見た目の刷新（2026-10、ユーザーが完成イメージで承認）: 入口・作成方法の選択・保存したボス戦の一覧の
## 3画面を、挑戦側のオンライン一覧と同じ紺＋水色（RBMMenuUi／RBMChallengeListStyle）にした。
## 城の扉・工房の背景画像は使わず、図形だけの地（RBMMenuUi.Backdrop）に置く。
##   入口           = 2枚の大きなカード（RBMCreatorTopChoice。選んだ方が広がる）
##   作成方法の選択 = SIMPLE／HARDCORE の大きなカード（設定できることの一覧つき）
##   一覧           = 左にカード（RBMSavedBossCard）、右に詳細（RBMSavedBossDetailPanel）。
##                    オンライン一覧のカード・詳細をそのまま土台にして、中身と操作（編集する・削除）だけ差し替える。
## 画面の切り替え・検索の条件・開く・削除の処理（確認つき）は従来のまま。
## 3画面とも RBMWorldUi.walk() の金への再配色を受けない（各画面のルートに meta "world_skip"）。

## Phase 1 Step 8 §4 — 共通ルートへ戻る要求。RBMCreatorMain自身の`exited`
## シグナル（既存・無改修、未保存変更警告を含む正式な退出処理の完了通知）
## とは別物——こちらはCREATE自体（RBMCreatorEntryのTOP画面）から共通ルート
## 画面へ戻る、Step 8で新設した1段外側の退出経路。共通ルート側がCreatorを
## 強制的に非表示にして既存の未保存変更警告を迂回することは無い——TOP画面へ
## 到達できる唯一の経路は既存のpress_exit_creator()（未保存変更警告を含む）
## がexitedを発火した後だけであり、このexit_requestedはその後にのみ発火する。
signal exit_requested

const S := preload("res://src/bossmaker/challenge/rbm_challenge_list_style.gd")
const SampleStrip := preload("res://src/bossmaker/creator/samples/rbm_sample_strip.gd")
const SamplePicker := preload("res://src/bossmaker/creator/samples/rbm_sample_picker.gd")
const SampleBosses := preload("res://src/bossmaker/creator/samples/rbm_sample_bosses.gd")
## 入口の下の「見本から作る」の帯（2027-01-01）。左下の「戻る」の右。
const SAMPLE_STRIP_RECT := Rect2(212, 650, 1028, 60)
const Escape = preload("res://src/bossmaker/rbm_escape.gd")

## RBMCreatorGuideCharacterの表示scale/position（案内役の部品は残してあり、今の画面では使っていない）。
const GUIDE_CHARACTER_SCALE := 0.50
const GUIDE_CHARACTER_POSITION := Vector2(76.0, 19.0)

## 入口の2枚の札の左上（全体 1200×564、RBMCreatorTopChoice）。2026-12-21 パソコンとカセットの世界（試作 01）。
const TOP_CHOICE_POSITION := Vector2(40, 68)
## 作成方法の選択の札（試作 02: 紙の板にカセットと説明、下にボタンの面）。
const MODE_CARD_SIZE := Vector2(584, 428)
const MODE_CARD_TOP := 152.0
const MODE_CARD_STEP := 616.0
## 説明の欄の高さ（英語の長い説明でも、下のボタンの面と重ならない）。
const DESCRIPTION_HEIGHT := 300.0
## 下の「戻る」（各画面の左下、試作の nav）。
const BOTTOM_BACK_RECT := Rect2(32, 656, 148, 48)
## 保存したボス戦の一覧（2026-12-21 試作 18）: 左に木の棚（カセットを4本ずつ並べる）、右に詳細の紙、上に題と検索欄。
const LIST_RECT := Rect2(28, 113, 804, 517)
const DETAIL_RECT := Rect2(848, 113, 404, 517)
const NAME_SEARCH_RECT := Rect2(708, 57, 264, 40)
const ID_SEARCH_RECT := Rect2(988, 57, 260, 40)
## 高さは、注意の文が2行でもボタンに重ならない大きさ（2026-12-23。272 では2行目が「キャンセル」に隠れていた）。
const DELETE_DIALOG_SIZE := Vector2(560, 300)
const SHELF_COLUMNS := 4
const SHELF_ROW_PITCH := 252.0

var main: RBMCreatorMain

var _top_panel: Control
var _top_choice: RBMCreatorTopChoice
## 入口・作成方法の選択の上の帯の「ガイド」で開くガイド（最初に押した時に作る）。
var _entry_guide: RBMDemoGuide
## 入口の保存件数を、次に入口が見えた時に数え直すか。起動時の画面の作成では保存データを読まず、
## 最初に入口が見えた時・Creator から戻った時（保存した可能性がある）だけ数え直す。
## 一覧を読み込んだ時（削除の後も）は、その行から数えて入口へ渡す。
var _top_counts_dirty := true
var _mode_choice_panel: Control
var _mode_choice_content_built := false
var _guide_character: RBMCreatorGuideCharacter
var _list_panel: Control
var _name_search_field: LineEdit
var _id_search_field: LineEdit
var _list_rows: GridContainer
var _list_scroll: ScrollContainer
var _list_count_label: Label
var _list_warning: Panel
var _list_warning_label: Label
var _list_empty: Control
var _list_no_match: Control
var _saved_detail: RBMSavedBossDetailPanel
## 一覧で選んでいるボス戦と、一覧の各行（stage_id -> _saved_entries() の1件）。
var _selected_stage_id := ""
var _list_publishing := false
var _entries_by_id: Dictionary = {}
## 一覧に読み込んだ行（最終更新の新しい順）と、そのカード（stage_id -> RBMSavedBossCard）。
## 検索で外れたカードは隠すだけで作り直さない（_refresh_list() 参照）。
var _entries: Array = []
var _cards: Dictionary = {}
var _unreadable_count := 0
## 「覚醒」の札: ファイルの版（"stage_id:最終更新"）-> 覚醒するか。
var _awakening_by_version: Dictionary = {}

var _delete_confirm_panel: Control
var _delete_confirm_label: Label
var _delete_confirm_id_label: Label
var _delete_confirm_thumbnail: TextureRect
var _delete_cancel_button: Button
var _delete_target_stage_id: String = ""

func _ready() -> void:
	_build_ui()
	var world = preload("res://src/bossmaker/rbm_world_ui.gd").new()
	world.walk(self)

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_refresh_top_counts_if_visible()

func _build_ui() -> void:
	# Phase 3.5 UI統一§0/§5/§9: RBMCreatorEntry自身がCREATE全体の唯一のルートControlのため、
	# ここへ明示適用するだけでCREATE配下（Creator本体のSTEP画面など）すべてへカスケードする。
	theme = RBMUiTheme.build_theme()
	RBMBattleUiKit.add_root_background(self)

	_build_top_panel()
	_build_mode_choice_panel()
	_build_list_panel()

	main = RBMCreatorMain.new()
	main.name = "CreatorMain"
	## Step 8 最終修正 §1: mainはこのControl(RBMCreatorEntry)自身へ無アンカーの
	## まま加えられており、bareなControlの子は親のサイズを自動で継承しない
	## ため、mainのサイズが(0,0)のままだった。RBMCreatorMain内部で
	## root_column（STEPナビゲーション全体を統括する最上位VBoxContainer）を
	## FULL_RECTでmain自身に固定しても、main自体が(0,0)であれば無意味になる
	## ——このアンカーがSTEP1〜7全体の重なり修正の前提となる大元の1行。
	main.set_anchors_preset(Control.PRESET_FULL_RECT)
	main.visible = false
	add_child(main)
	main.exited.connect(_on_creator_exited)
	# 実機プレイ改善③ item4: 保存成功後「クリエイター一覧に戻る」専用の
	# 退出経路——既存の_on_creator_exited()（TOP画面へ戻る）とは別に、
	# 保存済みボス一覧を直接開く。
	main.exited_to_saved_list.connect(_on_creator_exited_to_saved_list)
	main.exited_to_home.connect(_on_creator_exited_to_home)

	_show_top()

## パソコンの画面の層（2026-12-21 試作 01・02・18）: 青緑の地・上の帯（「ボス作成」と「ガイド」・時計）。
func _desktop_layer(node_name: String, ground_name: String, bar_name: String) -> Control:
	var layer := Control.new()
	layer.name = node_name
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_meta("world_skip", true)
	add_child(layer)
	var ground := RBMDesktopParts.Ground.new()
	ground.name = ground_name
	layer.add_child(ground)
	var bar := RBMDesktopParts.Bar.new()
	bar.name = bar_name
	bar.title = tr("ボス作成")
	layer.add_child(bar)
	var guide := Button.new()
	guide.name = node_name + "GuideButton"
	guide.text = tr("ガイド")
	guide.pressed.connect(open_entry_guide)
	bar.add_menu(guide)
	return layer

## 左下の「戻る」（紙のボタン、左向きの印）。
func _bottom_back_button(node_name: String, parent: Control) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = tr("戻る")
	b.icon = RBMDesktop.icon_texture("L", RBMDesktop.INK)
	RBMDesktop.icon_beside_text(b)
	b.position = BOTTOM_BACK_RECT.position
	b.size = BOTTOM_BACK_RECT.size
	RBMDesktop.style_button(b, "sub")
	b.set_meta("desktop_styles", true)
	parent.add_child(b)
	return b

## 上の帯の「ガイド」: ボスの作り方のページから開く（ボス作成の中と同じ RBMDemoGuide）。
func open_entry_guide() -> void:
	if _entry_guide == null:
		_entry_guide = RBMDemoGuide.new()
		_entry_guide.set_meta("world_skip", true)
		_entry_guide.name = "EntryGuide"
		add_child(_entry_guide)
		RBMDesktop.guard_focus(_entry_guide, self)
	move_child(_entry_guide, get_child_count() - 1)
	_entry_guide.open_guide_at("make_mode")

# ---------------------------------------------------------------------------
# 入口（ボス戦を作成）
# ---------------------------------------------------------------------------

func _build_top_panel() -> void:
	_top_panel = _desktop_layer("EntryTopPanel", "EntryBackground", "EntryTitleBar")
	## Step 8 §4: CREATE自体を終了し共通ルート画面へ戻る（左下、試作の nav）。
	var back_to_root_button := _bottom_back_button("BackToRootButton", _top_panel)
	back_to_root_button.pressed.connect(_on_back_to_root_pressed)

	_top_choice = RBMCreatorTopChoice.new()
	_top_choice.name = "EntryChoice"
	_top_choice.position = TOP_CHOICE_POSITION
	_top_panel.add_child(_top_choice)
	_top_choice.new_card.pressed.connect(_on_new_pressed)
	_top_choice.edit_card.pressed.connect(_on_edit_saved_pressed)
	var strip := SampleStrip.new()
	strip.position = SAMPLE_STRIP_RECT.position
	strip.size = SAMPLE_STRIP_RECT.size
	strip.pressed.connect(open_samples)
	_top_panel.add_child(strip)

var _sample_panel: Control

## 「見本から作る」: 見本の棚を開く（初めて開く時に作る）。
func open_samples() -> void:
	if _sample_panel == null:
		_sample_panel = _desktop_layer("SamplePanel", "SampleBackground", "SampleTitleBar")
		_ground_title(_sample_panel, "SampleTitleLabel", tr("見本をえらぶ"))
		var note := Label.new()
		note.name = "SampleNoteLabel"
		note.text = tr("写した後は 名前も数字も技も自由に変えられます")
		note.add_theme_font_override("font", RBMDesktop.font_regular())
		note.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
		note.add_theme_color_override("font_color", RBMDesktop.ON_GROUND)
		note.position = Vector2(40 + RBMDesktop.text_size(_sample_panel.get_node("SampleTitleLabel")).x + 24, 72)
		_sample_panel.add_child(note)
		var picker := SamplePicker.new()
		picker.name = "SamplePicker"
		picker.chosen.connect(_on_sample_chosen)
		_sample_panel.add_child(picker)
		_bottom_back_button("SampleBackButton", _sample_panel).pressed.connect(_show_top)
	_top_panel.visible = false
	_sample_panel.visible = true

func _on_sample_chosen(id: String) -> void:
	_sample_panel.visible = false
	main.start_new()
	main.draft.restore_from_saved_dict(SampleBosses.draft(id).full_authoring_snapshot())
	main.visible = true
	main.go_to_step(1)

## 表示が切り替わる最中（NOTIFICATION_VISIBILITY_CHANGED）は子の is_visible_in_tree() がまだ古いため、
## 自分が見えていることと、入口の層そのものの visible で判断する。
func _refresh_top_counts_if_visible() -> void:
	if not _top_counts_dirty or _top_panel == null or not is_visible_in_tree() or not _top_panel.visible:
		return
	_top_counts_dirty = false
	_top_choice.set_counts(_counts_of(RBMLocalStageRepository.list()))

## 入口の「保存済み N件（うち下書き N件）」と内訳。
func _counts_of(entries: Array) -> Dictionary:
	var counts := {"total": 0, "draft": 0, "playable": 0, "clear_checked": 0, "published": 0}
	## 入口の棚に並べるカセット（最後に直した順に6本）と、最後に直したボス戦の名前・日時。
	var recent := entries.duplicate()
	recent.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("updated_unix_time", 0)) > int(b.get("updated_unix_time", 0)))
	counts["recent"] = recent.slice(0, RBMCreatorTopChoice.SHELF_SLOTS)
	if not recent.is_empty():
		counts["last_name"] = str(recent[0].get("boss_name", ""))
		counts["last_unix_time"] = int(recent[0].get("updated_unix_time", 0))
	for entry in entries:
		counts["total"] += 1
		var status := str(entry.get("status", "draft"))
		if counts.has(status):
			counts[status] += 1
		if bool(entry.get("online_published", false)):  # オンラインに公開しているボス（PX-05）
			counts["published"] += 1
	return counts

# ---------------------------------------------------------------------------
# 作成方法の選択
# ---------------------------------------------------------------------------

## UI改善②: 「新しいボス戦を作る」を押した直後、STEP1へ進む前にSIMPLE/
## ADVANCEDのどちらで作るかをここで一度だけ選ばせる——以後、STEP1〜7の
## 途中でモード切替UIを常時見せない（切替が必要になった場合はSTEP7の
## 最終確認画面から行う、RBMCreatorStep7Summary._on_switch_mode_button_
## pressed()参照）。
##
## 中身はこの画面を初めて表示する直前（_show_mode_choice()）まで作らない——
## RBMCreatorEntryを生成するテストの大半はこの画面を一度も開かないため。
func _build_mode_choice_panel() -> void:
	_mode_choice_panel = Control.new()
	_mode_choice_panel.name = "ModeChoicePanel"
	_mode_choice_panel.visible = false
	_mode_choice_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mode_choice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_choice_panel.set_meta("world_skip", true)
	add_child(_mode_choice_panel)

func _ensure_mode_choice_content_built() -> void:
	if _mode_choice_content_built:
		return
	_mode_choice_content_built = true
	var ground := RBMDesktopParts.Ground.new()
	ground.name = "Background"
	_mode_choice_panel.add_child(ground)
	var bar := RBMDesktopParts.Bar.new()
	bar.name = "ModeChoiceTitleBar"
	bar.title = tr("ボス作成")
	_mode_choice_panel.add_child(bar)
	var guide := Button.new()
	guide.name = "ModeChoiceGuideButton"
	guide.text = tr("ガイド")
	guide.pressed.connect(open_entry_guide)
	bar.add_menu(guide)
	var title := Label.new()
	title.name = "ModeChoiceTitleLabel"
	title.text = tr("カセットを選ぶ")
	title.position = Vector2(40, 50)
	title.add_theme_font_override("font", RBMDesktop.font_bold())
	title.add_theme_font_size_override("font_size", RBMDesktop.SIZE_BIG)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_color_override("font_shadow_color", RBMDesktop.ON_GROUND_SHADOW)
	title.add_theme_constant_override("shadow_offset_x", 4)
	title.add_theme_constant_override("shadow_offset_y", 4)
	title.add_theme_constant_override("shadow_outline_size", 0)
	_mode_choice_panel.add_child(title)
	var advice := Label.new()
	advice.name = "ModeChoiceAdviceLabel"
	advice.text = tr("中に入れられるしくみが違います")
	advice.add_theme_font_override("font", RBMDesktop.font_regular())
	advice.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	advice.add_theme_color_override("font_color", RBMDesktop.ON_GROUND)
	_mode_choice_panel.add_child(advice)
	advice.position = Vector2(40 + RBMDesktop.text_size(title).x + 24, 72)

	var back := _bottom_back_button("ModeChoiceBackButton", _mode_choice_panel)
	back.pressed.connect(_on_mode_choice_back_pressed)
	var hint := Label.new()
	hint.name = "ModeChoiceHintLabel"
	hint.text = tr("作成を始めた後は、モードを変更できません。")
	hint.position = Vector2(BOTTOM_BACK_RECT.end.x + 28, BOTTOM_BACK_RECT.position.y + 8)
	hint.add_theme_font_override("font", RBMDesktop.font_regular())
	hint.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	hint.add_theme_color_override("font_color", RBMDesktop.ON_GROUND)
	_mode_choice_panel.add_child(hint)

	# 2026-12-21 ユーザー決定の試作 02 の説明文（改行の位置も試作のまま）。
	_mode_card(0, "SIMPLE", tr("かんたん"), tr("使用率や指定ターンを\n決めるだけで、手軽に\n作れます。\n\n入門に向いています。"), tr("SIMPLE で作る"), "ChooseSimpleModeButton",
		_on_choose_simple_mode_pressed)
	_mode_card(1, "HARDCORE", tr("作り込む"), tr("ターンごとの行動や、\n複雑な発動条件まで\n作り込めます。\n\n勝利条件も選べます。"), tr("HARDCORE で作る"), "ChooseAdvancedModeButton",
		_on_choose_advanced_mode_pressed)

## SIMPLE／HARDCORE の札（紙の板の全体が押せる Button）。左にそのモードのカセット（ラベルにモードの名前）、右に説明、下にボタンの面。
func _mode_card(index: int, category: String, title: String, description: String, cta_text: String, node_name: String, callback: Callable) -> void:
	var color: Color = (RBMDesktop.MODE_COLORS[category] as Array)[0]
	var card := RBMCreatorTopChoice.Card.new()
	card.name = node_name
	_mode_choice_panel.add_child(card)
	var art := Control.new()
	var cart := RBMCassette.new().setup("", "", category, 60)
	art.add_child(cart)
	card.setup(category == "SIMPLE", category, "", art, cta_text)
	card.size = MODE_CARD_SIZE
	card.position = Vector2(40 + index * MODE_CARD_STEP, MODE_CARD_TOP)
	art.position = Vector2(24, 28)
	art.size = cart.custom_minimum_size
	card.cta.kind = "blue" if category == "SIMPLE" else "red"
	card.cta.label.add_theme_color_override("font_color", Color.WHITE)
	card.cta.position = Vector2(28, 360)
	card.cta.size = Vector2(528, 44)
	for unused in [card.title_label, card.description_label, card.detail_label]:
		card.remove_child(unused)
		unused.free()
	RBMMenuUi.accessible_name(card, cta_text)
	card.pressed.connect(callback)
	card.mouse_entered.connect(card.set_glow.bind(1.0))
	card.mouse_exited.connect(card.set_glow.bind(0.0))
	card.focus_entered.connect(card.set_glow.bind(1.0))
	card.focus_exited.connect(card.set_glow.bind(0.0))
	# カセットのラベルの上のモードの名前（試作: SIMPLE／HARD CORE を大きく、下に「かんたん」「作り込む」）
	var label_rect := Rect2(art.position + Vector2(38, 34), Vector2(196, 168))
	var category_label := _card_text(card, "CategoryLabel", category if category == "SIMPLE" else "HARD\nCORE", Rect2(label_rect.position.x, label_rect.position.y + (52 if category == "SIMPLE" else 30), label_rect.size.x, 104),
		RBMDesktop.font_bold(), RBMDesktop.SIZE_BIG, color)
	category_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	category_label.add_theme_constant_override("line_spacing", -4)
	var sub := _card_text(card, "TitleLabel", title, Rect2(label_rect.position.x, label_rect.position.y + (110 if category == "SIMPLE" else 132), label_rect.size.x, 32),
		RBMDesktop.font_regular(), RBMDesktop.SIZE, color)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var desc := _card_text(card, "DescriptionLabel", description, Rect2(324, 36, 248, DESCRIPTION_HEIGHT), RBMDesktop.font_regular(), RBMDesktop.SIZE, RBMDesktop.INK)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	desc.add_theme_constant_override("line_spacing", 8)
	desc.clip_text = false
	desc.size = Vector2(248, DESCRIPTION_HEIGHT)
	card.title_label = sub
	card.description_label = desc
	# 体験版: HARDCORE は製品版限定（押せない。札と面の文で知らせる）。製品版は今までどおり。
	if node_name == "ChooseAdvancedModeButton" and not RBMEdition.allows_creator_mode(RBMCreatorDraft.CREATOR_MODE_ADVANCED):
		card.disabled = true
		card.mouse_default_cursor_shape = Control.CURSOR_ARROW
		card.cta.kind = "off"
		card.cta.label.add_theme_color_override("font_color", (RBMDesktop.BUTTON_KINDS["off"] as Array)[3])
		card.cta.label.text = tr("製品版で利用できます")
		var tag := _card_text(card, "FullVersionOnlyTag", tr("製品版限定"), Rect2(MODE_CARD_SIZE.x - 172, 300, 148, 36), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, Color.WHITE)
		# 英語は言葉が長いので、札を左へ広げる（右の端は下のボタンとそろえたまま）
		tag.size.x = maxf(148.0, RBMDesktop.font_small().get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x + 24.0)
		tag.position.x = MODE_CARD_SIZE.x - 24.0 - tag.size.x
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var tag_box := StyleBoxFlat.new()
		tag_box.bg_color = RBMDesktop.RED
		tag.add_theme_stylebox_override("normal", tag_box)

func _card_text(card: Control, node_name: String, text: String, rect: Rect2, font: Font, font_px: int, color: Color) -> Label:
	var l := Label.new()
	l.name = node_name
	l.position = rect.position
	l.size = rect.size
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", color)
	l.set_meta("desktop_styles", true)
	card.add_child(l)
	return l

# ---------------------------------------------------------------------------
# 保存したボス戦の一覧
# ---------------------------------------------------------------------------

func _build_list_panel() -> void:
	_list_panel = _desktop_layer("EntryListPanel", "ListBackground", "EntryListTitleBar")
	_list_panel.visible = false

	var list_back_button := _bottom_back_button("ListBackButton", _list_panel)
	list_back_button.pressed.connect(_on_list_back_pressed)
	var title := _ground_title(_list_panel, "EntryListTitleLabel", tr("保存したボス戦"))
	_list_count_label = Label.new()
	_list_count_label.name = "SavedCountLabel"
	_list_count_label.add_theme_font_override("font", RBMDesktop.font_regular())
	_list_count_label.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	_list_count_label.add_theme_color_override("font_color", RBMDesktop.ON_GROUND)
	# 英語などで見出しと数が検索の欄に届く時は、見出しを一段小さくする
	var count_w := RBMDesktop.font_regular().get_string_size(tr("%d本・更新が新しい順") % 99, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x
	if title.position.x + RBMDesktop.text_size(title).x + 20 + count_w > NAME_SEARCH_RECT.position.x - 12:
		title.add_theme_font_size_override("font_size", RBMDesktop.SIZE_MID)
		title.position.y += 8
		title.size = RBMDesktop.text_size(title)
	_list_count_label.position = Vector2(title.position.x + RBMDesktop.text_size(title).x + 20, 72)
	_list_count_label.size = Vector2(NAME_SEARCH_RECT.position.x - _list_count_label.position.x - 12, 32)
	# それでも届く時（英語で10本以上）は、数の字も小さくする
	if count_w > _list_count_label.size.x:
		_list_count_label.add_theme_font_override("font", RBMDesktop.font_small())
		_list_count_label.add_theme_font_size_override("font_size", RBMDesktop.SIZE_SMALL)
		_list_count_label.position.y += 4
	_list_count_label.clip_text = true
	_list_panel.add_child(_list_count_label)

	_name_search_field = _search_field("NameSearchField", tr("ボス名で検索"), NAME_SEARCH_RECT)
	_id_search_field = _search_field("IdSearchField", tr("ステージIDで検索"), ID_SEARCH_RECT)

	var panel := ShelfFrame.new()
	panel.name = "SavedListPanel"
	panel.position = LIST_RECT.position
	panel.size = LIST_RECT.size
	_list_panel.add_child(panel)

	# 読み込めなかったファイルがあった時の一言（一覧は残す。壊れたファイルは従来どおり一覧に出さない、§43）。
	_list_warning = Panel.new()
	_list_warning.name = "SavedUnreadableWarning"
	_list_warning.position = Vector2(12, 12)
	_list_warning.size = Vector2(LIST_RECT.size.x - 24, 36)
	_list_warning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var warn_box := StyleBoxFlat.new()
	warn_box.bg_color = Color("fbe3dc")
	warn_box.border_color = RBMDesktop.RED
	warn_box.set_border_width_all(2)
	_list_warning.add_theme_stylebox_override("panel", warn_box)
	_list_warning.visible = false
	panel.add_child(_list_warning)
	_list_warning_label = Label.new()
	_list_warning_label.name = "SavedUnreadableLabel"
	_list_warning_label.position = Vector2(12, 0)
	_list_warning_label.size = Vector2(_list_warning.size.x - 24, 36)
	_list_warning_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_list_warning_label.clip_text = true
	_list_warning_label.add_theme_font_override("font", RBMDesktop.font_small())
	_list_warning_label.add_theme_font_size_override("font_size", RBMDesktop.SIZE_SMALL)
	_list_warning_label.add_theme_color_override("font_color", RBMDesktop.RED)
	_list_warning.add_child(_list_warning_label)

	_list_scroll = ScrollContainer.new()
	_list_scroll.name = "SavedListScroll"
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	RBMDesktop.style_scrollbar(_list_scroll.get_v_scroll_bar())
	panel.add_child(_list_scroll)
	var shelf := ShelfContent.new()
	shelf.name = "SavedListShelf"
	_list_scroll.add_child(shelf)
	_list_rows = GridContainer.new()
	_list_rows.name = "StageListRows"
	_list_rows.columns = SHELF_COLUMNS
	_list_rows.add_theme_constant_override("h_separation", 20)
	_list_rows.add_theme_constant_override("v_separation", int(SHELF_ROW_PITCH - RBMSavedBossCard.SIZE.y))
	_list_rows.position = Vector2(6, 10)
	shelf.add_child(_list_rows)
	shelf.grid = _list_rows
	_list_rows.minimum_size_changed.connect(shelf.fit_to_grid)

	_list_empty = _list_message(panel, "SavedListEmpty", tr("保存したボス戦はまだありません"), tr("「ボス戦を作成」の「新しいボス戦を作る」から作成し、\n保存するとここに並びます。"))
	_list_no_match = _list_message(panel, "SavedListNoMatch", tr("条件に合うボス戦はありません"), tr("ボス名は一部だけでも探せます。\nステージIDは10桁すべてを入力してください。"))
	var clear := Button.new()
	clear.name = "SavedListClearSearchButton"
	clear.text = tr("検索をクリア")
	RBMDesktop.style_button(clear, "sub")
	clear.focus_mode = Control.FOCUS_ALL
	clear.pressed.connect(_on_clear_search_pressed)
	_list_no_match.add_child(clear)
	clear.size = Vector2(maxf(220.0, RBMDesktop.text_size(clear).x), 46)
	clear.position = Vector2((LIST_RECT.size.x - clear.size.x) / 2.0, 312)

	_saved_detail = RBMSavedBossDetailPanel.new()
	_saved_detail.name = "SavedBossDetailPanel"
	_saved_detail.position = DETAIL_RECT.position
	_saved_detail.size = DETAIL_RECT.size
	_saved_detail.edit_pressed.connect(_on_detail_edit_pressed)
	_saved_detail.delete_pressed.connect(_on_detail_delete_pressed)
	_saved_detail.publish_pressed.connect(_on_detail_publish_pressed)
	_list_panel.add_child(_saved_detail)

	_build_delete_confirm_panel()

## 地の上の大きな題（白い字に濃い影、試作の「カセットを選ぶ」「保存したボス戦」）。
func _ground_title(parent: Control, node_name: String, text: String) -> Label:
	var title := Label.new()
	title.name = node_name
	title.text = text
	title.position = Vector2(40, 50)
	title.add_theme_font_override("font", RBMDesktop.font_bold())
	title.add_theme_font_size_override("font_size", RBMDesktop.SIZE_BIG)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_color_override("font_shadow_color", RBMDesktop.ON_GROUND_SHADOW)
	title.add_theme_constant_override("shadow_offset_x", 4)
	title.add_theme_constant_override("shadow_offset_y", 4)
	title.add_theme_constant_override("shadow_outline_size", 0)
	parent.add_child(title)
	return title

## 木の棚の枠（試作 18: 濃い木の縁と、中の木の板）。
class ShelfFrame:
	extends Control
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	const EDGE := Color("3a2517")
	const WOOD := Color("7a573b")
	const SEAM := Color("62432c")
	const GRAIN_DARK := Color("6c4c33")
	const GRAIN_LIGHT := Color("8a6646")
	func _draw() -> void:
		var w := floorf(size.x / RBMDesktop.K)
		var h := floorf(size.y / RBMDesktop.K)
		RBMDesktop.rect(self, 2, 3, w, h, Color(0, 0, 0, 0.3))
		RBMDesktop.rect(self, 0, 0, w, h, EDGE)
		RBMDesktop.rect(self, 4, 4, w - 8, h - 8, WOOD)
		# 横の板（約15ドットごとの継ぎ目）と、段ごとにずらした縦の継ぎ目・木目
		var plank := 15
		var y := 4
		var row := 0
		while y < h - 4:
			var ph := mini(plank, int(h) - 4 - y)
			if y > 4:
				RBMDesktop.rect(self, 4, y, w - 8, 1, SEAM)
			var joint := 4 + ((row * 97 + 61) % int(w - 40)) + 16
			RBMDesktop.rect(self, joint, y, 1, ph, SEAM)
			for g in 3:
				var gx := 4 + ((row * 53 + g * 131 + 17) % int(w - 30))
				var gy := y + 3 + ((row + g * 2) % maxi(1, ph - 5))
				RBMDesktop.rect(self, gx, gy, 10 + (g * 7) % 14, 1, GRAIN_DARK if g % 2 == 0 else GRAIN_LIGHT)
			y += plank
			row += 1

## 棚の中身（スクロールする）。grid の大きさに合わせる（棚板は札ごとに RBMSavedBossCard が描く）。
class ShelfContent:
	extends Control
	var grid: GridContainer
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
	func fit_to_grid() -> void:
		if grid == null:
			return
		custom_minimum_size = Vector2(0, grid.position.y + grid.get_combined_minimum_size().y + RBMSavedBossCard.BOARD_BELOW)

func _search_field(node_name: String, placeholder: String, area: Rect2) -> LineEdit:
	var field := LineEdit.new()
	field.name = node_name
	field.placeholder_text = placeholder
	field.position = area.position
	field.size = area.size
	field.clear_button_enabled = true
	field.add_theme_stylebox_override("normal", RBMDesktop.inset_box())
	field.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
	field.add_theme_stylebox_override("read_only", RBMDesktop.inset_box())
	field.add_theme_font_override("font", RBMDesktop.font_regular())
	field.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	field.add_theme_color_override("font_color", RBMDesktop.INK)
	field.add_theme_color_override("font_placeholder_color", Color("a39679"))
	field.add_theme_color_override("caret_color", RBMDesktop.INK)
	RBMDesktop.style_selection(field)
	field.text_changed.connect(func(_new_text: String): _refresh_list(false))
	_list_panel.add_child(field)
	return field

## 一覧の欄の中央に出す一言（0件・一致なし）。
func _list_message(panel: Control, node_name: String, title: String, hint: String) -> Control:
	var box := Control.new()
	box.name = node_name
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size = LIST_RECT.size
	box.visible = false
	panel.add_child(box)
	var paper := PanelContainer.new()
	paper.name = "MessagePaper"
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_theme_stylebox_override("panel", RBMDesktop.paper_box(16.0))
	paper.position = Vector2(80, 180)
	paper.size = Vector2(LIST_RECT.size.x - 160, 112)
	box.add_child(paper)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(col)
	var t := Label.new()
	t.name = "MessageTitle"
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	RBMDesktop.style_label(t, RBMDesktop.INK, true)
	col.add_child(t)
	var h := Label.new()
	h.name = "MessageHint"
	h.text = hint
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	RBMDesktop.style_label(h, RBMDesktop.GRAY, false, true)
	col.add_child(h)
	return box

func _desktop_dialog_label(parent: Control, text: String, rect: Rect2, color: Color, bold: bool, node_name: String) -> Label:
	var l := Label.new()
	l.name = node_name
	l.position = rect.position
	l.size = rect.size
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	RBMDesktop.style_label(l, color, bold)
	parent.add_child(l)
	return l

## 削除の確認（画面全体を暗くした上の中央のダイアログ）。最初の操作対象は安全な「キャンセル」（UI_UX §13）。
func _build_delete_confirm_panel() -> void:
	_delete_confirm_panel = Control.new()
	_delete_confirm_panel.name = "DeleteConfirmPanel"
	_delete_confirm_panel.visible = false
	_delete_confirm_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_delete_confirm_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_list_panel.add_child(_delete_confirm_panel)
	var shade := ColorRect.new()
	shade.name = "DeleteConfirmShade"
	shade.color = Color(0.02, 0.03, 0.05, 0.78)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_delete_confirm_panel.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dialog := Panel.new()
	dialog.name = "DeleteConfirmDialog"
	dialog.size = DELETE_DIALOG_SIZE
	dialog.position = ((Vector2(1280, 720) - DELETE_DIALOG_SIZE) / 2.0).floor()
	dialog.add_theme_stylebox_override("panel", RBMDesktop.paper_box(0.0))
	_delete_confirm_panel.add_child(dialog)
	var band := ColorRect.new()
	band.color = RBMDesktop.RED
	band.position = Vector2(4, 4)
	band.size = Vector2(DELETE_DIALOG_SIZE.x - 8, 8)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialog.add_child(band)
	_desktop_dialog_label(dialog, tr("このボス戦を削除しますか？"), Rect2(28, 22, 504, 36), RBMDesktop.INK, true, "DeleteConfirmTitle")
	_delete_confirm_thumbnail = TextureRect.new()
	_delete_confirm_thumbnail.name = "DeleteConfirmThumbnail"
	_delete_confirm_thumbnail.position = Vector2(28, 74)
	_delete_confirm_thumbnail.size = Vector2(64, 64)
	_delete_confirm_thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_delete_confirm_thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_delete_confirm_thumbnail.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_delete_confirm_thumbnail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialog.add_child(_delete_confirm_thumbnail)
	_delete_confirm_label = _desktop_dialog_label(dialog, "", Rect2(108, 74, 424, 32), RBMDesktop.INK, true, "DeleteConfirmLabel")
	_delete_confirm_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_delete_confirm_label.clip_text = true
	_delete_confirm_id_label = _desktop_dialog_label(dialog, "", Rect2(108, 106, 424, 26), RBMDesktop.GRAY, false, "DeleteConfirmStageId")
	var warning := _desktop_dialog_label(dialog, tr("この操作は取り消せません。保存したデータは元に戻せなくなります。"), Rect2(28, 148, 504, 56), RBMDesktop.RED, false, "DeleteConfirmWarning")
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_delete_cancel_button = Button.new()
	_delete_cancel_button.name = "DeleteCancelButton"
	_delete_cancel_button.text = tr("キャンセル")
	RBMDesktop.style_button(_delete_cancel_button, "sub")
	_delete_cancel_button.focus_mode = Control.FOCUS_ALL
	_delete_cancel_button.pressed.connect(_on_delete_cancelled)
	dialog.add_child(_delete_cancel_button)
	var confirm := Button.new()
	confirm.name = "DeleteConfirmButton"
	confirm.text = tr("削除する")
	RBMDesktop.style_button(confirm, "red")
	confirm.pressed.connect(_on_delete_confirmed)
	dialog.add_child(confirm)
	for b in [_delete_cancel_button, confirm]:
		b.size = Vector2(maxf(150.0, RBMDesktop.text_size(b).x), 46)
	confirm.position = Vector2(DELETE_DIALOG_SIZE.x - 28 - confirm.size.x, DELETE_DIALOG_SIZE.y - 28 - 46)
	_delete_cancel_button.position = Vector2(confirm.position.x - 12 - _delete_cancel_button.size.x, confirm.position.y)
	# ダイアログが開いている間、キーボードの操作対象が後ろの画面へ出ないよう、2つのボタンの間だけで動かす。
	for pair in [[_delete_cancel_button, confirm], [confirm, _delete_cancel_button]]:
		var from: Button = pair[0]
		var to: Button = pair[1]
		var path := from.get_path_to(to)
		from.focus_neighbor_left = path
		from.focus_neighbor_right = path
		from.focus_next = path
		from.focus_previous = path
		from.focus_neighbor_top = NodePath(".")
		from.focus_neighbor_bottom = NodePath(".")

# ---------------------------------------------------------------------------
# §30: 新しいボス戦を作る
# ---------------------------------------------------------------------------

func _on_new_pressed() -> void:
	_show_mode_choice()

## start_new()自体がdraft.restore_from_saved_dict({})経由でcreator_modeを
## 既定(SIMPLE)へリセットする——選んだモードの反映は必ずstart_new()の後で
## 行う（先に設定してもstart_new()に上書きされてしまうため）。
func _on_choose_simple_mode_pressed() -> void:
	_start_new_creation(RBMCreatorDraft.CREATOR_MODE_SIMPLE, "ChooseSimpleModeButton", "ChooseAdvancedModeButton")

func _on_choose_advanced_mode_pressed() -> void:
	if not RBMEdition.allows_creator_mode(RBMCreatorDraft.CREATOR_MODE_ADVANCED):
		return
	_start_new_creation(RBMCreatorDraft.CREATOR_MODE_ADVANCED, "ChooseAdvancedModeButton", "ChooseSimpleModeButton")

## 選んだモードで新しく作り始める。画面のある環境では、選んだカセットが回りながら作業台へ来る（2026-12-24、RBMModeChosenFx）。
func _start_new_creation(creator_mode: String, chosen_card: String, other_card: String) -> void:
	var shot := RBMScreenShot.take(main) if RBMDeskFx.enabled() and _mode_choice_panel.is_visible_in_tree() else null
	main.start_new()
	main.draft.set_creator_mode(creator_mode)
	main._refresh()  # start_new() は SIMPLE のまま描くので、左のカセットと札をもう一度（2026-12-24、HARDCORE でも灰色のままだった）
	_mode_choice_panel.visible = false
	_show_creator()
	if shot != null:
		var fx := RBMModeChosenFx.play(main, shot, "HARDCORE" if creator_mode == RBMCreatorDraft.CREATOR_MODE_ADVANCED else "SIMPLE",
			_mode_choice_panel.get_node(chosen_card), _mode_choice_panel.get_node(other_card))
		fx.finished.connect(shot.queue_free)

func _on_mode_choice_back_pressed() -> void:
	_mode_choice_panel.visible = false
	_show_top()

# ---------------------------------------------------------------------------
# §31/§32/§33: 保存したボス戦を編集（一覧・検索）
# ---------------------------------------------------------------------------

func _on_edit_saved_pressed() -> void:
	_show_list()

## 一覧に出す行: RBMLocalStageRepository.list()（壊れたファイルは静かに除外済み、§43）の各行に、
## カードの「覚醒」の札のための awakening を足し、最終更新の新しい順に並べたもの。
## awakening はファイルの版（stage_id と最終更新）ごとに覚えておき、変わっていないファイルは読み直さない。
func _saved_entries() -> Array:
	var entries: Array = []
	for row in RBMLocalStageRepository.list():
		var entry: Dictionary = row.duplicate()
		var stage_id := str(row.get("stage_id", ""))
		var version := "%s:%d" % [stage_id, int(row.get("updated_unix_time", 0))]
		if not _awakening_by_version.has(version):
			var awakening := false
			var loaded := RBMLocalStageRepository.load_stage(stage_id)
			if bool(loaded.get("ok", false)):
				var draft := RBMCreatorDraft.new()
				draft.restore_from_saved_dict(loaded.get("draft_data", {}))
				# ボスの覚醒は SIMPLE でも設定できる（2026-10-29 ユーザー確定）ので、モードでは分けない。
				awakening = draft.has_awakening() and draft.supports_awakening()
			_awakening_by_version[version] = awakening
		entry["awakening"] = _awakening_by_version[version]
		entries.append(entry)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta := int(a.get("updated_unix_time", 0))
		var tb := int(b.get("updated_unix_time", 0))
		if ta != tb:
			return ta > tb
		return str(a.get("stage_id", "")) < str(b.get("stage_id", "")))
	return entries

## 保存先にあるのに読み込めなかった（壊れている・形が違う）ボス戦の数。
func _unreadable_stage_count(readable_count: int) -> int:
	var dir := RBMLocalStageRepository.stages_dir()
	if not DirAccess.dir_exists_absolute(dir):
		return 0
	var files := 0
	for file_name in DirAccess.get_files_at(dir):
		if file_name.ends_with(".json") and _looks_like_stage_id(file_name.get_basename()):
			files += 1
	return maxi(0, files - readable_count)

static func _looks_like_stage_id(text: String) -> bool:
	if text.length() != 10:
		return false
	for i in range(text.length()):
		if not "0123456789".contains(text[i]):
			return false
	return true

## §32: 下書きも含めすべて表示、状態は都度算出（RBMLocalStageRepository.list()
## 自身が既にstatusをdraft/playable/clear_checkedとして返す）。
## §33: ボス名は大文字小文字を区別しない部分一致、stage_idは10桁完全一致。
## reload = 保存先から読み直す（一覧を開いた時・削除の後）。検索欄の入力では読み直さず、
## 読み込み済みの行を絞り込むだけ（保存データは一覧を開いている間に、この画面の外では変わらない）。
## カードは1件につき1枚を使い回し、検索で外れたカードは隠す（作り直さない）。読み直した時は、
## 内容が変わったカードと条件に合わないカードだけを捨てる。_list_rows の見えている子が、表示中の行。
func _refresh_list(reload: bool = true) -> void:
	if reload:
		_reload_entries()
	var name_query := _name_search_field.text
	var id_query := _id_search_field.text
	var shown := 0
	for entry in _entries:
		var stage_id := str(entry.get("stage_id", ""))
		var card: RBMSavedBossCard = _cards.get(stage_id)
		var boss_name := str(entry.get("boss_name", ""))
		var matches := (name_query.is_empty() or boss_name.to_lower().contains(name_query.to_lower())) and (id_query.is_empty() or stage_id == id_query)
		if matches:
			if card == null:
				card = _add_stage_row(entry)
			card.visible = true
			card.set_selected(stage_id == _selected_stage_id)
			_list_rows.move_child(card, shown)
			shown += 1
		elif card != null:
			if reload:
				_drop_card(stage_id)
			else:
				card.visible = false
	_update_list_state(_entries.size(), shown, _unreadable_count)
	if not _selected_stage_id.is_empty() and _find_row(_selected_stage_id) == null:
		_selected_stage_id = ""
	if _selected_stage_id.is_empty():
		_saved_detail.show_empty(shown > 0)

## 保存先から読み直す。内容が変わった・無くなったボス戦のカードは捨てる。入口の件数も同じ行から数え直す。
func _reload_entries() -> void:
	_entries = _saved_entries()
	var previous := _entries_by_id
	_entries_by_id = {}
	for entry in _entries:
		_entries_by_id[str(entry.get("stage_id", ""))] = entry
	for stage_id in _cards.keys():
		if not _entries_by_id.has(stage_id) or previous.get(stage_id, {}) != _entries_by_id[stage_id]:
			_drop_card(stage_id)
	_unreadable_count = _unreadable_stage_count(_entries.size())
	_top_choice.set_counts(_counts_of(_entries))
	_top_counts_dirty = false

func _drop_card(stage_id: String) -> void:
	var card: Node = _cards.get(stage_id)
	_cards.erase(stage_id)
	if is_instance_valid(card):
		card.get_parent().remove_child(card)
		card.queue_free()

## 件数・0件・一致なし・読み込めないファイルの表示。
func _update_list_state(total: int, shown: int, unreadable: int) -> void:
	if total == 0:
		_list_count_label.text = ""
	elif shown == total:
		_list_count_label.text = RBMPlural.fix(tr("%d本・更新が新しい順") % total)
	else:
		_list_count_label.text = tr("%d本が一致・全%d本") % [shown, total]
	_list_warning.visible = unreadable > 0
	_list_warning_label.text = tr("読み込めないボス戦が%d件あります（ファイルが壊れている可能性）") % unreadable
	var top := 56.0 if unreadable > 0 else 8.0
	_list_scroll.position = Vector2(8, top)
	_list_scroll.size = Vector2(LIST_RECT.size.x - 16, LIST_RECT.size.y - top - 8)
	_list_scroll.visible = shown > 0
	_list_empty.visible = total == 0
	_list_no_match.visible = total > 0 and shown == 0

## 1件のカードを作る。押すと右に詳細を出す（開く・削除は詳細の「編集する」「削除」から）。
func _add_stage_row(entry: Dictionary) -> RBMSavedBossCard:
	var card := RBMSavedBossCard.new()
	# 先に一覧へ入れてから中身を作る（札を横に並べる時の文字の幅は、画面の文字の設定が届いてから測る）。
	_list_rows.add_child(card)
	card.setup_saved(entry)
	card.pressed.connect(_on_stage_card_pressed.bind(card.stage_id))
	_cards[card.stage_id] = card
	return card

## 表示中（検索で隠れていない）のカード。
func _find_row(stage_id: String) -> RBMSavedBossCard:
	var card: RBMSavedBossCard = _cards.get(stage_id)
	return card if card != null and card.visible else null

func _on_stage_card_pressed(stage_id: String) -> void:
	_selected_stage_id = stage_id
	for child in _list_rows.get_children():
		if child is RBMSavedBossCard:
			(child as RBMSavedBossCard).set_selected((child as RBMSavedBossCard).stage_id == stage_id)
	var summary := _detail_summary(stage_id)
	var loaded := RBMLocalStageRepository.load_stage(stage_id)
	if not bool(loaded.get("ok", false)):
		_saved_detail.show_open_error(summary)
		return
	var draft := RBMCreatorDraft.new()
	draft.restore_from_saved_dict(loaded.get("draft_data", {}))
	_saved_detail.show_boss(summary, draft)

## 詳細に渡す行（名前が空なら「（名前未設定）」）。
func _detail_summary(stage_id: String) -> Dictionary:
	var summary: Dictionary = (_entries_by_id.get(stage_id, {"stage_id": stage_id}) as Dictionary).duplicate()
	if str(summary.get("boss_name", "")).is_empty():
		summary["boss_name"] = tr("（名前未設定）")
	return summary

func _on_detail_edit_pressed() -> void:
	if not _selected_stage_id.is_empty():
		_on_open_stage_pressed(_selected_stage_id)

func _on_detail_delete_pressed() -> void:
	if not _selected_stage_id.is_empty():
		_on_delete_stage_pressed(_selected_stage_id, str(_detail_summary(_selected_stage_id).get("boss_name", "")))

## 一覧から「オンラインに公開する」（2026-12-21 試作 18。まだ公開していなくてクリアチェック済みの時だけ出る）。
## ボス作成（main）にそのボス戦を読み込み（画面は一覧のまま）、最終確認と同じ公開の処理と転送の演出を使う。
## 公開できたら公開の状態をそのまま上書き保存し、一覧と詳細を出し直す。
func _on_detail_publish_pressed() -> void:
	var stage_id := _selected_stage_id
	if stage_id.is_empty() or _list_publishing:
		return
	var result := main.start_loaded(stage_id)
	if not bool(result.get("ok", false)):
		_saved_detail.show_open_error(_detail_summary(stage_id))
		return
	var summary: RBMCreatorStep7Summary = null
	for v in main._step_views:
		if v is RBMCreatorStep7Summary:
			summary = v
	if summary == null:
		return
	# 読み込むと、最終確認を開いた時と同じ戦闘の素材の準備が始まる。一覧のままなので手放す（戦闘は始めない）
	main._test_battle_view.release_presentations()
	_list_publishing = true
	var ok: bool = await summary.publish_online(self)
	_list_publishing = false
	# 公開できなかった時は、演出の窓が理由を出している（一覧の中身は変わらない。閉じると押したボタンへ戻る）
	if not ok or not is_inside_tree():
		return
	_refresh_list()
	if _cards.has(stage_id):
		_on_stage_card_pressed(stage_id)
		(_cards[stage_id] as Control).grab_focus(true)

func _on_clear_search_pressed() -> void:
	_name_search_field.text = ""
	_id_search_field.text = ""
	_refresh_list()
	if _name_search_field.is_visible_in_tree():
		_name_search_field.grab_focus()

## ホームの「つづき」（2026-12-21）: 保存したボス戦をそのまま開く。開けなければ保存したボス戦の一覧を出す。
func open_saved_stage(stage_id: String) -> void:
	var result := main.start_loaded(stage_id)
	if bool(result.get("ok", false)):
		_show_creator()
	else:
		_show_list()

## §34/§43: 破損/存在しないstageならstart_loaded()が{"ok":false}を返す——
## クラッシュせず一覧画面に留まり、詳細に開けなかったことを出す。他の健全なstageは引き続き利用できる。
func _on_open_stage_pressed(stage_id: String) -> void:
	var result := main.start_loaded(stage_id)
	if bool(result.get("ok", false)):
		_show_creator()
	else:
		_saved_detail.show_open_error(_detail_summary(stage_id))

# ---------------------------------------------------------------------------
# §41/§42: 削除
# ---------------------------------------------------------------------------

func _on_delete_stage_pressed(stage_id: String, boss_name: String) -> void:
	_delete_target_stage_id = stage_id
	var entry: Dictionary = _entries_by_id.get(stage_id, {})
	_delete_confirm_label.text = boss_name if not boss_name.is_empty() else tr("（名前未設定）")
	# 長い名前（全角20文字まで）は小さい字にして、最後まで見せる
	var fits := RBMDesktop.font_bold().get_string_size(_delete_confirm_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x <= _delete_confirm_label.size.x
	RBMDesktop.style_label(_delete_confirm_label, RBMDesktop.INK, true, not fits)
	_delete_confirm_id_label.text = tr("ステージID %s") % stage_id
	_delete_confirm_thumbnail.texture = S.fitted_sprite(RBMVisualAssets.boss_asset(str(entry.get("appearance_id", ""))), Vector2(64, 64))
	_delete_confirm_panel.visible = true
	if _delete_cancel_button.is_visible_in_tree():
		_delete_cancel_button.grab_focus()

func _on_delete_confirmed() -> void:
	RBMLocalStageRepository.delete(_delete_target_stage_id)
	if _delete_target_stage_id == _selected_stage_id:
		_selected_stage_id = ""
	_delete_confirm_panel.visible = false
	_delete_target_stage_id = ""
	_refresh_list()
	_focus_list_after_dialog()

func _on_delete_cancelled() -> void:
	_delete_confirm_panel.visible = false
	_delete_target_stage_id = ""
	var delete_button := _saved_detail.find_child("DetailDeleteButton", true, false) as Control
	if delete_button != null and delete_button.is_visible_in_tree():
		delete_button.grab_focus()

## 削除した後は、一覧の先頭のカード（無ければボス名の検索欄）を操作対象にする。
func _focus_list_after_dialog() -> void:
	if not _list_panel.is_visible_in_tree():
		return
	if _list_rows.get_child_count() > 0 and (_list_rows.get_child(0) as Control).visible:
		(_list_rows.get_child(0) as Control).grab_focus()
	else:
		_name_search_field.grab_focus()

func _on_list_back_pressed() -> void:
	_show_top()

## Esc で戻る（PX-13、2026-10-18）: 削除の確認 → キャンセル、保存したボス戦の一覧 → 作成トップ、作成方法の選択 → 作成トップ、
## 作成トップ → ホーム。ボス作成の画面（main）が出ている時は、main が自分で受ける。
func _unhandled_input(event: InputEvent) -> void:
	if not Escape.pressed(self, event) or main.visible or _list_publishing:
		return
	if _delete_confirm_panel.visible:
		Escape.consume(self)
		_on_delete_cancelled()
	elif _list_panel.visible:
		Escape.consume(self)
		_on_list_back_pressed()
	elif _mode_choice_panel.visible:
		Escape.consume(self)
		_on_mode_choice_back_pressed()
	elif _sample_panel != null and _sample_panel.visible:
		Escape.consume(self)
		_show_top()
	elif _top_panel.visible:
		Escape.consume(self)
		_on_back_to_root_pressed()

# ---------------------------------------------------------------------------
# §36/§37: Creatorからの退出
# ---------------------------------------------------------------------------

func _on_creator_exited() -> void:
	# Creator で保存した可能性があるので、入口の件数を数え直す。
	_top_counts_dirty = true
	_show_top()

## 実機プレイ改善③ item4: 保存成功→クリエイター一覧の直帰。_show_list()
## （既存、無改修）がRBMLocalStageRepository.list()から毎回再取得するため、
## 直前に保存されたばかりのstageも正しく一覧へ反映される。
func _on_creator_exited_to_saved_list() -> void:
	_show_list()

## 最終確認の「ホームへ戻る」（2026-12-21）: 入口を最初の画面へ戻してから、ホームへ。
func _on_creator_exited_to_home() -> void:
	_top_counts_dirty = true
	_show_top()
	exit_requested.emit()

# ---------------------------------------------------------------------------
# Step 8 §4: 共通ルートとの接続
# ---------------------------------------------------------------------------

func _on_back_to_root_pressed() -> void:
	exit_requested.emit()

## 共通ルートがCREATEへ入るたびに呼ぶ公開エントリポイント。既存の
## _show_top()をそのまま呼ぶだけ——ロジック自体は無改修。
func enter_create() -> void:
	_show_top()

## ホームの「ボス作成」から来た時の演出（RBMWorkbenchFx）。shot = 押した時のホームの写し。出せない時は null。
func play_workbench(shot: RBMScreenShot) -> RBMDeskFx:
	if not _top_panel.is_visible_in_tree():
		return null
	return RBMWorkbenchFx.play(_top_panel, _top_panel.get_node("EntryBackground"), _top_choice, _top_panel.get_node("BackToRootButton"), shot)

# ---------------------------------------------------------------------------

func _show_top() -> void:
	if _sample_panel != null:
		_sample_panel.visible = false
	_top_panel.visible = true
	_mode_choice_panel.visible = false
	_list_panel.visible = false
	main.visible = false
	_refresh_top_counts_if_visible()

func _show_mode_choice() -> void:
	_ensure_mode_choice_content_built()
	RBMModeChosenFx.warm(self)
	_top_panel.visible = false
	_mode_choice_panel.visible = true
	_list_panel.visible = false
	main.visible = false

func _show_list() -> void:
	_name_search_field.text = ""
	_id_search_field.text = ""
	_delete_confirm_panel.visible = false
	_delete_target_stage_id = ""
	_selected_stage_id = ""
	_refresh_list()
	_list_scroll.scroll_vertical = 0
	_top_panel.visible = false
	_mode_choice_panel.visible = false
	_list_panel.visible = true
	main.visible = false

func _show_creator() -> void:
	_top_panel.visible = false
	_mode_choice_panel.visible = false
	_list_panel.visible = false
	main.visible = true
