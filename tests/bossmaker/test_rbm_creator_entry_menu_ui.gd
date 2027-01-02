extends GutTest

## 見た目の刷新（2026-10、ユーザーが完成イメージで承認）で作り直した4画面の振る舞い:
##   挑戦ハブ / ボス戦作成の入口（2枚のカードと保存件数）/ 保存したボス戦の一覧（カード・詳細・検索・
##   0件・一致なし・読み込めないファイル・編集・削除の確認）。
## 保存先はテスト専用のフォルダ（実プレイヤーの保存データには触れない）。

const TEST_DIR := "user://bossmaker_test_entry_menu_ui/stages"

func before_each() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_DIR)

func after_each() -> void:
	_remove_recursive(TEST_DIR)
	RBMLocalStageRepository.set_stages_dir_for_testing("")

func _remove_recursive(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for dir_name in DirAccess.get_directories_at(path):
		_remove_recursive(path.path_join(dir_name))
	for file_name in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file_name))
	DirAccess.remove_absolute(path)

func _new_entry() -> RBMCreatorEntry:
	var entry := RBMCreatorEntry.new()
	entry.size = Vector2(1280, 720)
	add_child_autofree(entry)
	await get_tree().process_frame
	return entry

func _valid_draft(boss_name: String) -> RBMCreatorDraft:
	var draft := RBMCreatorDraft.new()
	draft.boss_name = boss_name
	draft.appearance_id = "appearance_slime"
	draft.hp = 1000
	draft.atk = 100
	draft.spd = 50
	draft.add_skill({"name": "斬撃", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	draft.add_party_character("hero")
	return draft

## クリアチェックを実際の戦闘で達成させる（test_rbm_creator_save_load と同じ手順）。
func _win_clear_check(draft: RBMCreatorDraft) -> void:
	var atk_id := str(draft.skills[0]["skill_id"])
	draft.normal_actions_enabled = true
	draft.normal_action_percentages[atk_id] = 100.0
	var start := RBMDefinitionLoader.start_battle(draft.to_definition(), 1)
	var battle: RBMBattle = start["battle"]
	while not battle.battle_over:
		battle.resolve_turn({"0": {"type": "attack"}})
	assert_eq(battle.winner, "ally", "sanity: fixture must actually win")
	draft.record_clear_check_success()

func _save(draft: RBMCreatorDraft, updated_unix_time: int = 0) -> String:
	var result := RBMLocalStageRepository.save_new(draft)
	assert_true(bool(result.get("ok", false)), "sanity: save must succeed")
	var stage_id := str(result.get("stage_id", ""))
	if updated_unix_time > 0:
		# 並び順の確認のため、保存ファイルの最終更新だけをテスト用に書き換える（テスト専用フォルダの中だけ）。
		var path := RBMLocalStageRepository.stages_dir().path_join("%s.json" % stage_id)
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		data["updated_unix_time"] = updated_unix_time
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(data))
		file.close()
	return stage_id

const ONLINE_BOSS_ID := "0a1b2c3d-4e5f-6071-8293-a4b5c6d7e8f9"

## 下書き1・挑戦可能1・クリアチェック済みで公開中1・覚醒ありの下書き1。
func _save_mixed_library() -> Dictionary:
	var ids := {}
	var draft_only := RBMCreatorDraft.new()
	draft_only.boss_name = "下書きのボス"
	ids["draft"] = _save(draft_only, 1_700_000_100)
	ids["playable"] = _save(_valid_draft("挑戦できるボス"), 1_700_000_300)
	var checked := _valid_draft("公開したボス")
	_win_clear_check(checked)
	assert_true(checked.publish(), "sanity: a clear-checked boss can be published")
	# 「公開中」の札・公開状態はオンラインの公開状態を見る（2026-10-17、PX-05）。オンライン公開に成功した時と同じ値にする
	checked.set_online_boss_id(ONLINE_BOSS_ID)
	checked.set_online_published(true)
	ids["published"] = _save(checked, 1_700_000_200)
	var awakening := RBMCreatorDraft.new()
	awakening.boss_name = "覚醒する竜"
	awakening.appearance_id = "appearance_dragon"
	awakening.set_creator_mode(RBMCreatorDraft.CREATOR_MODE_ADVANCED)
	awakening.set_awakening({"conditions": [{"type": "hp_at_most", "percent": 50.0}], "condition_logic": "AND"})
	ids["awakening"] = _save(awakening, 1_700_000_050)
	return ids

## 一覧に表示中の行（検索で隠れたカードは数えない）。
func _rows(entry: RBMCreatorEntry) -> Array:
	return entry._list_rows.get_children().filter(func(c): return (c as Control).visible)

# ---------------------------------------------------------------------------
# ボス戦作成の入口
# ---------------------------------------------------------------------------

func test_top_screen_shows_saved_counts_and_breakdown() -> void:
	_save_mixed_library()
	var entry := await _new_entry()
	var edit: Button = entry.find_child("EditSavedBossButton", true, false)
	# 2026-12-21（試作 01）: 本数と、最後に直したボス戦の名前・日付。棚には直した順にカセットが並ぶ。
	assert_eq((edit.find_child("SavedCountLabel", true, false) as Label).text, "カセットが 4本 あります。")
	var last: String = (edit.find_child("SavedLastEditedLabel", true, false) as Label).text
	assert_true(last.begins_with("最後に直したのは「挑戦できるボス」 "), last)
	var shelf := (edit as RBMCreatorTopChoice.Card).art as RBMCreatorTopChoice.ShelfArt
	var shown := shelf._carts.filter(func(c): return c.visible)
	assert_eq(shown.map(func(c): return c.boss_name), ["挑戦できるボス", "公開したボス", "下書きのボス", "覚醒する竜"], "直した順")
	assert_eq(shown[3].mode, "HARDCORE")
	assert_eq(shown[3].boss_id, "dragon")
	assert_eq(shown[0].mode, "SIMPLE")

## 共通ルート（RBMGameRoot）と同じ順番: 見えない状態で作り、enter_create() の後に表示する。
## 作った時点では保存データを読まず、表示された時に数える。
func test_top_screen_counts_appear_when_the_hidden_entry_is_shown() -> void:
	_save_mixed_library()
	var entry := RBMCreatorEntry.new()
	entry.visible = false
	add_child_autofree(entry)
	await get_tree().process_frame
	var edit: Button = entry.find_child("EditSavedBossButton", true, false)
	assert_true(entry._top_counts_dirty, "a hidden entry must not read the saves yet")
	entry.enter_create()
	entry.visible = true
	assert_false(entry._top_counts_dirty)
	assert_eq((edit.find_child("SavedCountLabel", true, false) as Label).text, "カセットが 4本 あります。")

func test_top_screen_counts_refresh_when_returning_from_the_list() -> void:
	var entry := await _new_entry()
	var edit: Button = entry.find_child("EditSavedBossButton", true, false)
	assert_eq((edit.find_child("SavedCountLabel", true, false) as Label).text, "保存したボス戦はまだありません。", "no saves yet")
	assert_eq((edit.find_child("SavedLastEditedLabel", true, false) as Label).text, "作ったカセットはここに並びます。")
	_save(_valid_draft("あとから保存"))
	entry._on_edit_saved_pressed()
	entry._on_list_back_pressed()
	assert_eq((edit.find_child("SavedCountLabel", true, false) as Label).text, "カセットが 1本 あります。")
	assert_true((edit.find_child("SavedLastEditedLabel", true, false) as Label).text.contains("あとから保存"))

func test_top_screen_returns_to_the_even_layout_when_shown_again() -> void:
	var entry := await _new_entry()
	entry._top_choice.select(0, true)
	entry._on_edit_saved_pressed()
	entry._on_list_back_pressed()
	await get_tree().process_frame
	assert_eq(entry._top_choice.selected, RBMCreatorTopChoice.NONE)
	assert_eq(entry._top_choice.new_card.size, entry._top_choice.edit_card.size)
	assert_eq(entry._top_choice.new_card.glow, 0.0, "光ったまま残らない")

func test_top_cards_open_the_mode_choice_and_the_saved_list() -> void:
	var entry := await _new_entry()
	entry.find_child("NewBossButton", true, false).pressed.emit()
	assert_true(entry._mode_choice_panel.visible)
	entry.find_child("ModeChoiceBackButton", true, false).pressed.emit()
	assert_true(entry._top_panel.visible)
	entry.find_child("EditSavedBossButton", true, false).pressed.emit()
	assert_true(entry._list_panel.visible)
	assert_false(entry._top_panel.visible)

func test_new_screens_keep_their_own_colors_instead_of_the_gold_conversion() -> void:
	var entry := await _new_entry()
	for key in ["NewBossButton", "EditSavedBossButton", "BackToRootButton"]:
		var button: Button = entry.find_child(key, true, false)
		assert_false(button.has_meta("world_semantic"), "%s must not be touched by RBMWorldUi.walk()" % key)
		# 2026-12-21: 札は自分で紙を描き（枠は空）、「戻る」はパソコンの世界の紙のボタン
		if button is RBMCreatorTopChoice.Card:
			assert_true(button.get_theme_stylebox("normal") is StyleBoxEmpty, "%s draws its own paper card" % key)
		else:
			assert_same(button.get_theme_stylebox("normal"), RBMDesktop.button_box("sub", "normal", 16.0), "%s must keep the paper button style" % key)
	assert_true(entry._top_panel.has_meta("world_skip"))
	assert_true(entry._list_panel.has_meta("world_skip"))
	assert_true(entry._mode_choice_panel.has_meta("world_skip"))

# ---------------------------------------------------------------------------
# 保存したボス戦の一覧
# ---------------------------------------------------------------------------

func test_saved_list_is_sorted_by_last_update_and_shows_card_details() -> void:
	var ids := _save_mixed_library()
	var entry := await _new_entry()
	entry._on_edit_saved_pressed()
	var rows := _rows(entry)
	assert_eq(rows.size(), 4)
	var order: Array = rows.map(func(r): return (r as RBMSavedBossCard).stage_id)
	assert_eq(order, [ids["playable"], ids["published"], ids["draft"], ids["awakening"]], "newest update first")
	assert_eq(entry._list_count_label.text, "4本・更新が新しい順")

	# 2026-12-21（試作 18）: 1本ごとに、カセット（ラベルに絵・色にモード）と、下の札に名前・日付・クリアチェックの状態。
	# クリアチェック済みは緑の ✓（描く）、まだなら「未確認」、足りない項目があれば「下書き」。ステージIDは右の紙に出る。
	var published: RBMSavedBossCard = rows[1]
	assert_eq((published.get_node("BossNameLabel") as Label).text, "公開したボス")
	assert_eq((published.get_node("StatusLabel") as Label).text, "", "✓ だけ")
	assert_eq(published._status, "clear_checked")
	assert_eq((published.get_node("UpdatedLabel") as Label).text, RBMSavedBossCard.short_date_text(1_700_000_200))
	assert_not_null(published.get_node_or_null("PublishedTag"), "published bosses carry the 公開中 tag")
	assert_null(published.get_node_or_null("AwakeningTag"))
	assert_eq(published._cart.mode, "SIMPLE")
	for removed in ["AuthorLabel", "ChallengersValue", "ClearRateValue"]:
		assert_null(published.get_node_or_null(removed), "saved cards replace the online-only %s" % removed)
	var awakening: RBMSavedBossCard = rows[3]
	assert_eq((awakening.get_node("StatusLabel") as Label).text, "下書き")
	assert_not_null(awakening.get_node_or_null("AwakeningTag"), "an awakening HARDCORE boss carries the 覚醒 tag")
	assert_eq(awakening._cart.mode, "HARDCORE")
	assert_eq(awakening._cart.boss_id, "dragon")
	assert_eq((rows[0].get_node("StatusLabel") as Label).text, "未確認")

func test_saved_list_search_states_and_clear_button() -> void:
	_save_mixed_library()
	var entry := await _new_entry()
	entry._on_edit_saved_pressed()
	var count: Label = entry._list_count_label
	var no_match: Control = entry.find_child("SavedListNoMatch", true, false)
	entry._name_search_field.text = "ボス"
	entry._refresh_list()
	assert_eq(_rows(entry).size(), 3)
	assert_eq(count.text, "3本が一致・全4本")
	assert_false(no_match.visible)
	entry._name_search_field.text = "存在しない名前"
	entry._refresh_list()
	assert_eq(_rows(entry).size(), 0)
	assert_true(no_match.visible, "no-match message must show")
	assert_false((entry.find_child("SavedListEmpty", true, false) as Control).visible, "the empty-library message is for 0 saves only")
	assert_eq(count.text, "0本が一致・全4本")
	(no_match.find_child("SavedListClearSearchButton", true, false) as Button).pressed.emit()
	assert_eq(entry._name_search_field.text, "")
	assert_eq(_rows(entry).size(), 4)
	assert_false(no_match.visible)

## 検索欄の入力は、読み込み済みの行を絞り込むだけ（1文字ごとに保存ファイルを読み直さない・カードを作り直さない）。
## 外れたカードは置き場で保たれ、戻した時は同じカード（選択の状態も保つ）。
func test_search_filters_loaded_rows_without_rereading_or_rebuilding() -> void:
	var ids := _save_mixed_library()
	var entry := await _new_entry()
	entry._on_edit_saved_pressed()
	var card_before := entry._find_row(ids["published"])
	card_before.pressed.emit()
	# 読み直しが起きていないことは、行の配列そのものが同じであることで確かめる。
	var entries_before: Array = entry._entries
	entry._name_search_field.text = "竜"
	entry._name_search_field.text_changed.emit("竜")
	assert_eq(_rows(entry).size(), 1)
	assert_same(entry._entries, entries_before, "typing must not re-read the save files")
	entry._name_search_field.text = ""
	entry._name_search_field.text_changed.emit("")
	assert_eq(_rows(entry).size(), 4)
	assert_same(entry._find_row(ids["published"]), card_before, "the same card comes back")
	# 選んでいたボス戦が検索で外れたら選択も外れる（見えないボス戦の詳細を出したままにしない）。
	assert_false(card_before.is_selected())
	assert_eq(entry._selected_stage_id, "")
	assert_not_null(entry._saved_detail.find_child("DetailHint", true, false))
	# 選んだまま絞り込んで、選んだボス戦が残る時は、選択も詳細もそのまま。
	card_before.pressed.emit()
	entry._name_search_field.text = "公開"
	entry._name_search_field.text_changed.emit("公開")
	assert_eq(_rows(entry).size(), 1)
	assert_true(card_before.is_selected())
	assert_eq((entry._saved_detail.find_child("DetailBossName", true, false) as Label).text, "公開したボス")
	assert_eq(entry._list_rows.get_child_count(), 4, "filtering hides cards instead of making new ones")

## 一覧を開き直した時、内容の変わっていないボス戦のカードはそのまま使い、変わったものだけ作り直す。
func test_reopening_the_list_reuses_unchanged_cards_and_rebuilds_changed_ones() -> void:
	var ids := _save_mixed_library()
	var entry := await _new_entry()
	entry._on_edit_saved_pressed()
	var kept := entry._find_row(ids["playable"])
	var changed := entry._find_row(ids["draft"])
	var loaded := RBMLocalStageRepository.load_stage(ids["draft"])
	var draft := RBMCreatorDraft.new()
	draft.restore_from_saved_dict(loaded["draft_data"])
	draft.boss_name = "名前を変えたボス"
	assert_true(bool(RBMLocalStageRepository.overwrite(ids["draft"], draft).get("ok", false)))
	entry._on_list_back_pressed()
	entry._on_edit_saved_pressed()
	assert_same(entry._find_row(ids["playable"]), kept, "an unchanged boss keeps its card")
	var rebuilt := entry._find_row(ids["draft"])
	assert_ne(rebuilt, changed, "a changed boss gets a new card")
	assert_eq((rebuilt.get_node("BossNameLabel") as Label).text, "名前を変えたボス")
	assert_eq((_rows(entry)[0] as RBMSavedBossCard).stage_id, ids["draft"], "the just-updated boss moves to the top")
	assert_eq(entry._list_rows.get_child_count(), 4)

func test_saved_list_empty_state() -> void:
	var entry := await _new_entry()
	entry._on_edit_saved_pressed()
	assert_eq(_rows(entry).size(), 0)
	assert_true((entry.find_child("SavedListEmpty", true, false) as Control).visible)
	assert_false((entry.find_child("SavedListNoMatch", true, false) as Control).visible)
	assert_eq(entry._list_count_label.text, "")
	assert_null(entry._saved_detail.find_child("DetailHint", true, false), "nothing to choose, so no hint")

func test_unreadable_files_are_counted_but_never_listed() -> void:
	var good := _save(_valid_draft("健全なボス"))
	var file := FileAccess.open(RBMLocalStageRepository.stages_dir().path_join("1234567890.json"), FileAccess.WRITE)
	file.store_string("{ this is not json")
	file.close()
	var entry := await _new_entry()
	entry._on_edit_saved_pressed()
	assert_eq(_rows(entry).size(), 1, "§43: broken files stay out of the list")
	assert_eq((_rows(entry)[0] as RBMSavedBossCard).stage_id, good)
	var warning: Control = entry.find_child("SavedUnreadableWarning", true, false)
	assert_true(warning.visible)
	assert_eq((warning.find_child("SavedUnreadableLabel", true, false) as Label).text, "読み込めないボス戦が1件あります（ファイルが壊れている可能性）")
	assert_gte(entry._list_scroll.position.y, warning.position.y + warning.size.y, "the list must start below the warning")
	assert_true(RBMLocalStageRepository.stages_dir().path_join("1234567890.json") != "" and FileAccess.file_exists(RBMLocalStageRepository.stages_dir().path_join("1234567890.json")), "the broken file itself is left untouched")

func test_card_press_shows_detail_and_edit_opens_the_creator() -> void:
	var ids := _save_mixed_library()
	var entry := await _new_entry()
	entry._on_edit_saved_pressed()
	var detail := entry._saved_detail
	assert_eq((detail.find_child("DetailHint", true, false) as Label).text, "左の一覧から編集するボス戦を選んでください")
	var card := entry._find_row(ids["published"])
	card.pressed.emit()
	assert_true(card.is_selected())
	assert_eq((detail.find_child("DetailBossName", true, false) as Label).text, "公開したボス")
	assert_eq((detail.find_child("DetailStageIdValue", true, false) as Label).text, ids["published"])
	assert_eq((detail.find_child("DetailBossHpValue", true, false) as Label).text, "1,000")
	assert_eq((detail.find_child("DetailPublishStateValue", true, false) as Label).text, "公開中（ID %s）" % RBMPublicBossId.from_boss_id(ONLINE_BOSS_ID), "挑戦する人が検索に使う公開ID")
	assert_eq((detail.find_child("DetailClearCheck", true, false) as Label).text, "済み")
	assert_not_null(detail.find_child("DetailPartyFace_hero", true, false))
	assert_null(detail.find_child("DetailChallengeButton", true, false), "the saved list edits instead of challenging")
	var awakening := entry._find_row(ids["awakening"])
	awakening.pressed.emit()
	assert_false(card.is_selected(), "only one card is selected at a time")
	assert_not_null(detail.find_child("DetailAwakeningTag", true, false))
	assert_eq((detail.find_child("DetailClearCheck", true, false) as Label).text, "下書き（未完成）")
	assert_eq((detail.find_child("DetailPartyEmpty", true, false) as Label).text, "まだ選ばれていません")
	(detail.find_child("DetailEditButton", true, false) as Button).pressed.emit()
	assert_true(entry.main.visible, "the real 編集する button must open the creator")
	assert_eq(entry.main.current_stage_id, ids["awakening"])
	assert_eq(entry.main.draft.boss_name, "覚醒する竜")

## 2026-12-21（試作 18）: 右の紙は決まった大きさで、作者メッセージは出さない（編集で開いて読む）。
## 長い名前・4人のパーティ・公開のボタンがある時も、全部が紙の中に収まり、重ならない。
func test_the_saved_detail_fits_its_paper_even_with_everything_shown() -> void:
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		var panel := RBMSavedBossDetailPanel.new()
		panel.size = RBMCreatorEntry.DETAIL_RECT.size
		add_child_autofree(panel)
		var draft := _valid_draft("とても長い名前のボスの確認用の名前です")
		for id in ["butler", "samurai", "healer"]:
			draft.add_party_character(id)
		draft.set_author_notes("このボスは毎ターン回復するので、侍の構えで反撃してください。".repeat(6).left(RBMCreatorDraft.MAX_AUTHOR_NOTES_LENGTH))
		panel.show_boss({"boss_name": draft.boss_name, "stage_id": "1234567890", "status": "clear_checked", "awakening": true, "creator_mode": RBMCreatorDraft.CREATOR_MODE_ADVANCED, "updated_unix_time": 1_700_000_000}, draft)
		await get_tree().process_frame
		var paper := Rect2(Vector2.ZERO, panel.size)
		var edit := panel.find_child("DetailEditButton", true, false) as Control
		var delete := panel.find_child("DetailDeleteButton", true, false) as Control
		var publish := panel.find_child("DetailPublishButton", true, false) as Control
		assert_not_null(publish, "クリアチェック済みでまだ公開していないので、公開のボタンがある")
		for node in panel._content.get_children():
			var c := node as Control
			if c.visible and c.size.x > 0.0:
				assert_true(paper.grow(0.5).encloses(c.get_rect()), "%s: %s が紙の中に収まる" % [locale, c.name])
		assert_lte(publish.get_rect().end.y, edit.position.y, "%s: 公開は編集の上" % locale)
		assert_lte(delete.get_rect().end.x, edit.position.x, "%s: 削除は編集の左" % locale)
		var face := panel.find_child("DetailPartyFace_healer", true, false) as Control
		assert_lte(face.get_rect().end.y, publish.position.y, "%s: パーティの顔はボタンより上" % locale)
	TranslationServer.set_locale("ja")

func test_opening_a_stage_that_disappeared_shows_the_reason_and_stays_on_the_list() -> void:
	var stage_id := _save(_valid_draft("消えるボス"))
	var entry := await _new_entry()
	entry._on_edit_saved_pressed()
	entry._find_row(stage_id).pressed.emit()
	DirAccess.remove_absolute(RBMLocalStageRepository.stages_dir().path_join("%s.json" % stage_id))
	(entry._saved_detail.find_child("DetailEditButton", true, false) as Button).pressed.emit()
	assert_true(entry._list_panel.visible)
	assert_false(entry.main.visible)
	assert_eq((entry._saved_detail.find_child("DetailError", true, false) as Label).text, "このボス戦を開けませんでした。\nファイルが壊れている可能性があります。")

func test_delete_dialog_from_the_detail_starts_on_cancel_and_deletes_only_on_confirm() -> void:
	var keep := _save(_valid_draft("残すボス"), 1_700_000_100)
	var target := _save(_valid_draft("消すボス"), 1_700_000_200)
	var entry := await _new_entry()
	entry._on_edit_saved_pressed()
	entry._find_row(target).pressed.emit()
	(entry._saved_detail.find_child("DetailDeleteButton", true, false) as Button).pressed.emit()
	var dialog := entry._delete_confirm_panel
	assert_true(dialog.visible)
	assert_eq((dialog.find_child("DeleteConfirmLabel", true, false) as Label).text, "消すボス")
	assert_eq((dialog.find_child("DeleteConfirmStageId", true, false) as Label).text, "ステージID %s" % target)
	assert_true((dialog.find_child("DeleteCancelButton", true, false) as Button).has_focus(), "UI_UX §13: the safe side gets the initial focus")
	assert_eq(dialog.mouse_filter, Control.MOUSE_FILTER_STOP, "the dialog blocks clicks on the screen behind it")
	# キーボードの操作対象は、ダイアログの2つのボタンの間だけで動く。
	var cancel: Button = dialog.find_child("DeleteCancelButton", true, false)
	var confirm: Button = dialog.find_child("DeleteConfirmButton", true, false)
	assert_eq(cancel.get_node(cancel.focus_next), confirm)
	assert_eq(confirm.get_node(confirm.focus_next), cancel)
	cancel.pressed.emit()
	assert_false(dialog.visible)
	assert_true(RBMLocalStageRepository.exists(target), "cancel must not delete")
	(entry._saved_detail.find_child("DetailDeleteButton", true, false) as Button).pressed.emit()
	confirm.pressed.emit()
	assert_false(dialog.visible)
	assert_false(RBMLocalStageRepository.exists(target))
	assert_true(RBMLocalStageRepository.exists(keep), "deleting one boss must not touch the others")
	assert_eq(_rows(entry).size(), 1)
	assert_eq(entry._selected_stage_id, "")
	assert_not_null(entry._saved_detail.find_child("DetailHint", true, false), "after deleting, the detail asks to choose again")

func test_saved_list_screen_layout_follows_the_approved_mockup() -> void:
	_save_mixed_library()
	var entry := await _new_entry()
	entry._on_edit_saved_pressed()
	await get_tree().process_frame
	# 2026-12-21（試作 18）: 左に木の棚、右に選んだボス戦の紙、上に題と検索の欄、左下に「戻る」
	var panel: Control = entry.find_child("SavedListPanel", true, false)
	assert_eq(panel.get_global_rect(), RBMCreatorEntry.LIST_RECT)
	assert_eq(entry._saved_detail.get_global_rect(), RBMCreatorEntry.DETAIL_RECT)
	assert_false(RBMCreatorEntry.LIST_RECT.intersects(RBMCreatorEntry.DETAIL_RECT))
	var back: Button = entry.find_child("ListBackButton", true, false)
	assert_eq(back.get_rect(), RBMCreatorEntry.BOTTOM_BACK_RECT)
	assert_eq(back.text, "戻る")
	assert_gte(back.global_position.y, panel.get_global_rect().end.y, "棚の下")
	var count: Label = entry._list_count_label
	for field in [entry._name_search_field, entry._id_search_field]:
		assert_true(Rect2(0, 36, 1280, RBMCreatorEntry.LIST_RECT.position.y - 36).encloses(field.get_global_rect()), "search fields sit between the bar and the shelf")
		assert_lte(count.global_position.x + count.get_minimum_size().x, field.global_position.x, "題と本数に重ならない")
	assert_false(entry._name_search_field.get_global_rect().intersects(entry._id_search_field.get_global_rect()))
	assert_eq(entry._list_rows.columns, RBMCreatorEntry.SHELF_COLUMNS)
	for row in _rows(entry):
		var card := row as RBMSavedBossCard
		assert_eq(card.size, RBMSavedBossCard.SIZE)
		for label_variant in card.find_children("*", "Label", true, false):
			var label := label_variant as Label
			assert_true(Rect2(Vector2.ZERO, card.size).grow(0.5).encloses(Rect2(label.position, label.size)), "%s/%s must stay inside the card" % [card.name, label.name])

# ---------------------------------------------------------------------------
# 挑戦ハブ
# ---------------------------------------------------------------------------

func _new_hub() -> RBMChallengeHubView:
	var hub := RBMChallengeHubView.new()
	hub.size = Vector2(1280, 720)
	add_child_autofree(hub)
	await get_tree().process_frame
	return hub

## 2026-12-15 の挑戦トップ（案B を開いた画面・案D を下のページに。ユーザーが承認した形）。
func test_hub_layout_follows_the_approved_design() -> void:
	var hub := await _new_hub()
	assert_true(hub.has_meta("world_skip"))
	assert_true(hub.find_child("HubBackground", true, false) is RBMMenuUi.Backdrop)
	# 見出しの段（ページを切り替えても動かない）: 戻る・検索の欄・ランダム。ページの窓の外（hub の直下）で、見出しの線より上。
	for key in ["BackToRootButton", "SearchBossField", "RandomChallengeButton"]:
		var c: Control = hub.find_child(key, true, false)
		assert_not_null(c, key)
		assert_eq(c.get_parent(), hub, "%s is in the fixed header, not in a page" % key)
		assert_lt(c.get_rect().end.y, 76.0, "%s sits above the header line" % key)
	var search: LineEdit = hub.find_child("SearchBossField", true, false)
	var random: Button = hub.find_child("RandomChallengeButton", true, false)
	assert_gt(random.position.x, search.get_rect().end.x, "random sits right of the search field")
	assert_lte(random.get_rect().end.x, 1256.5)
	# 上のページ: SIMPLE／HARDCORE が画面のほとんどを占める（同じ大きさ・同じ高さ・ボスの絵つき）
	var simple: Button = hub.find_child("SimpleCategoryButton", true, false)
	var hardcore: Button = hub.find_child("HardcoreCategoryButton", true, false)
	assert_eq((simple.find_child("ModeNameLabel", true, false) as Label).text, "SIMPLE")
	assert_eq((hardcore.find_child("ModeNameLabel", true, false) as Label).text, "HARDCORE")
	assert_eq(simple.size, hardcore.size)
	assert_almost_eq(simple.global_position.y, hardcore.global_position.y, 0.5)
	assert_gt(simple.global_position.x + simple.size.x, 500.0)
	assert_gte(simple.size.y, 480.0, "the mode cards fill most of the first page")
	for card in [simple, hardcore]:
		assert_not_null(card.find_child("Sprite", true, false), "%s shows its boss" % card.name)
	# 下の端の帯と、その下に下のページのカードの上端だけが見える
	var bar: Button = hub.find_child("PageBarButton", true, false)
	assert_gt(bar.global_position.y, simple.get_global_rect().end.y, "the bar sits below the mode cards")
	assert_lt(bar.get_global_rect().end.y, 720.0, "the bar is fully visible on the first page")
	assert_gt(bar.get_global_rect().end.y, 640.0, "the bar is at the bottom of the first page")
	assert_gte(bar.size.x, 1180.0, "the bar spans the screen")
	var first_card := hub.find_child("PreviewSkeleton1", true, false) as Control
	assert_lt(first_card.global_position.y, 720.0, "the top edge of the lower page peeks in")
	assert_gt(first_card.global_position.y, 680.0, "only the top edge peeks in")
	_assert_inside_screen(hub, [simple, hardcore, bar, random, hub.find_child("BackToRootButton", true, false)])
	# 下のページ: 左に項目を縦に（オンライン・新着・人気・未挑戦・高難度）、右に上位3体、右下に「一覧を見る」
	hub.show_lower_page(false)
	var previous: Button = null
	var items: Array = []
	for key in ["FeaturedCategoryButton", "NewCategoryButton", "PopularCategoryButton", "UnchallengedCategoryButton", "HighDifficultyCategoryButton"]:
		var item: Button = hub.find_child(key, true, false)
		if previous != null:
			assert_gt(item.global_position.y, previous.get_global_rect().end.y, "%s is below the previous item" % key)
			assert_almost_eq(item.global_position.x, previous.global_position.x, 0.5)
		previous = item
		items.append(item)
	assert_gt(bar.global_position.y, 79.0, "the bar moved to the top of the lower page")
	assert_lt(bar.global_position.y, 81.0)
	var area := hub.find_child("HubPreviewArea", true, false) as Control
	assert_gt(area.global_position.x, previous.get_global_rect().end.x, "the boss cards are right of the items")
	assert_lte(area.get_global_rect().end.y, 720.0)
	_assert_inside_screen(hub, items + [bar, hub.find_child("OpenListButton", true, false)])

func _assert_inside_screen(_hub: Control, controls: Array) -> void:
	for c_variant in controls:
		var c := c_variant as Control
		assert_true(Rect2(0, 0, 1280, 720).encloses(c.get_global_rect()), "%s must be within the screen" % c.name)
		for label_variant in c.find_children("*", "Label", true, false):
			var label := label_variant as Label
			if label.clip_text:
				continue
			assert_true(Rect2(Vector2.ZERO, c.size).grow(0.5).encloses(Rect2(label.position, label.size)), "%s/%s must stay inside" % [c.name, label.name])
			assert_lte(label.get_minimum_size().x, label.size.x + 0.5, "%s/%s text must not be clipped" % [c.name, label.name])

func test_hub_buttons_emit_their_categories() -> void:
	var hub := await _new_hub()
	var seen: Array[String] = []
	hub.category_selected.connect(func(category: String): seen.append(category))
	for key in ["SimpleCategoryButton", "HardcoreCategoryButton"]:
		(hub.find_child(key, true, false) as Button).pressed.emit()
	assert_eq(seen, [RBMChallengeHubView.CATEGORY_SIMPLE, RBMChallengeHubView.CATEGORY_HARDCORE])
	# 下のページの項目は一覧を開かず、右の上位3体を切り替える（2026-12-15）
	hub.show_lower_page(false)
	(hub.find_child("HighDifficultyCategoryButton", true, false) as Button).pressed.emit()
	assert_eq(seen.size(), 2, "the lower items do not open a list")
	assert_eq(hub.selected_category(), RBMChallengeHubView.CATEGORY_HIGH_DIFFICULTY)
	var opened: Array = []
	hub.list_requested.connect(func(category: String, boss_id: String): opened.append([category, boss_id]))
	(hub.find_child("OpenListButton", true, false) as Button).pressed.emit()
	assert_eq(opened, [[RBMChallengeHubView.CATEGORY_HIGH_DIFFICULTY, ""]])
	watch_signals(hub)
	(hub.find_child("SearchBossField", true, false) as LineEdit).text_submitted.emit("  竜  ")
	(hub.find_child("RandomChallengeButton", true, false) as Button).pressed.emit()
	(hub.find_child("BackToRootButton", true, false) as Button).pressed.emit()
	assert_signal_emitted_with_parameters(hub, "search_requested", ["竜"])
	assert_signal_emitted(hub, "random_requested")
	assert_signal_emitted(hub, "back_to_root_requested")

func test_hub_cards_highlight_their_open_hint_on_hover_and_focus() -> void:
	var hub := await _new_hub()
	var simple: Button = hub.find_child("SimpleCategoryButton", true, false)
	var arrow := simple.find_child("Arrow", true, false) as RBMMenuUi.Arrow
	var idle := arrow.color
	simple.mouse_entered.emit()
	assert_eq(arrow.color, RBMChallengeListStyle.ACCENT)
	simple.mouse_exited.emit()
	assert_eq(arrow.color, idle)
	simple.grab_focus()
	assert_eq(arrow.color, RBMChallengeListStyle.ACCENT)
	simple.release_focus()
	assert_eq(arrow.color, idle)
