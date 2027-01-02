extends GutTest

## RPG BOSS MAKER — ボス選択画面(RBMCreatorAppearancePicker)の回帰テスト。
## 2026-12-21 ユーザー承認の「動きを見て選ぶ」（パソコンとカセットの世界、試作 04）: 左にボスのシール（押すと選ぶだけ）、
## 真ん中にプレビュー動画（単体攻撃／全体攻撃・覚醒できるボスだけ通常の姿／覚醒後の姿）、右に名前・特徴・「このボスにする」。
##
## RBMCreatorAppearanceCatalog.ENTRIESはGodotのconstとして実行時読み取り専用のため、覚醒後アセットが無い場合などの
## 構造テストは picker._build_card() へその場限りの fixture Dictionary を直接渡して確かめる（実在の id と衝突しない
## "appearance_test_fixture*" だけを使う）。

const AWAKENING_IDS := ["appearance_dragon", "appearance_musha", "appearance_astronaut", "appearance_gentleman", "appearance_plush", "appearance_hero_boss", "appearance_lion", "appearance_flower", "appearance_lava", "appearance_clock"]

func after_each() -> void:
	await get_tree().process_frame

func _new_picker() -> RBMCreatorAppearancePicker:
	var picker := RBMCreatorAppearancePicker.new()
	picker.size = Vector2(1232, 640)
	add_child_autofree(picker)
	return picker

func _find(node: Node, name: String) -> Node:
	return node.find_child(name, true, false)

func _seal(picker: RBMCreatorAppearancePicker, id: String) -> RBMCreatorStep1Basic.AppearanceSeal:
	return _find(picker, "Appearance_%s" % id) as RBMCreatorStep1Basic.AppearanceSeal

# ---------------------------------------------------------------------------
# 一覧: 全ボス・同じ大きさの絵の枠・ドット絵はぼかさない・スクロール
# ---------------------------------------------------------------------------

func seal_background_width() -> int:
	return RBMCreatorStep1Basic.AppearanceSeal.BACKGROUNDS.get_width()

func test_thumbnails_share_one_box_size_and_use_nearest_filter() -> void:
	var picker := _new_picker()
	await get_tree().process_frame
	var sizes: Array = []
	for entry in RBMCreatorAppearanceCatalog.all():
		var id := str(entry["id"])
		var seal := _seal(picker, id)
		assert_not_null(seal)
		sizes.append(seal.size)
		var boss := RBMVisualAssets.boss_asset(id)
		assert_not_null(RBMAvatar.texture(boss), "%s shows its face" % id)
		assert_true(seal.BACKGROUND_ORDER.has(boss), "%s shows its own battlefield behind the face" % id)
		assert_eq(seal.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "pixel art must never be smoothed")
	assert_eq(seal_background_width(), RBMCreatorStep1Basic.AppearanceSeal.BACKGROUND_ORDER.size() * 42, "one background per boss")
	for s in sizes:
		assert_eq(s, sizes[0], "every sticker has the same size")

func test_the_list_has_every_boss_in_three_columns_that_all_fit() -> void:
	var picker := _new_picker()
	var grid: GridContainer = _find(picker, "AppearanceGrid")
	assert_eq(grid.columns, 3, "three stickers in a row (approved mock)")
	assert_eq(grid.get_child_count(), RBMCreatorAppearanceCatalog.all().size())
	var scroll := _find(picker, "GridScroll") as ScrollContainer
	assert_true(scroll.is_ancestor_of(grid), "the list scrolls when bosses are added")
	assert_eq(scroll.horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED)
	for i in range(3):
		await get_tree().process_frame
	assert_false(scroll.get_v_scroll_bar().visible, "all the bosses of today fit without scrolling")
	for entry in RBMCreatorAppearanceCatalog.all():
		var rect := _seal(picker, str(entry["id"])).get_global_rect().grow(4)
		assert_true(scroll.get_global_rect().encloses(rect), "%s and its red frame are not cut off" % entry["id"])

func test_picker_root_expands_to_fill_available_vertical_space() -> void:
	var picker := _new_picker()
	assert_eq(picker.size_flags_vertical, Control.SIZE_EXPAND_FILL)

func test_boss_name_labels_are_present_and_readable() -> void:
	var picker := _new_picker()
	var font := RBMDesktop.font_small()
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		for entry in RBMCreatorAppearanceCatalog.all():
			var seal := _seal(picker, str(entry["id"]))
			assert_ne(seal.shown_name(), "")
			assert_lte(font.get_string_size(seal.shown_name(), HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x, 100.0, "%s: the name fits under the face (%s)" % [entry["id"], locale])
	TranslationServer.set_locale("ja")
	assert_eq(_seal(picker, "appearance_dragon").shown_name(), "竜")
	assert_eq(_seal(picker, "appearance_musha").tooltip_text, "朽ちた機械武者", "the full name stays in the tooltip")

# ---------------------------------------------------------------------------
# 選ぶ（カード）と決める（このボスにする）
# ---------------------------------------------------------------------------

func test_clicking_a_card_selects_it_and_shows_its_profile_without_confirming() -> void:
	var picker := _new_picker()
	var confirmed_ids: Array = []
	picker.confirmed.connect(func(id): confirmed_ids.append(id))
	picker.open("appearance_slime")
	_find(picker, "Appearance_appearance_dragon").pressed.emit()
	assert_true(confirmed_ids.is_empty(), "a card only selects; the decision is the confirm button")
	assert_eq(picker.selected_appearance_id(), "appearance_dragon")
	assert_true((_find(picker, "Appearance_appearance_dragon") as Button).button_pressed)
	assert_false((_find(picker, "Appearance_appearance_slime") as Button).button_pressed, "single selection highlight")
	assert_eq((_find(picker, "ProfileBossName") as Label).text, tr("竜"))
	assert_eq((_find(picker, "ProfileDescription") as Label).text, tr("大きな翼を持つ緑の竜"))
	assert_true((_find(picker, "ProfileFeatures") as Label).text.contains(tr("炎の息で焼き払う")))
	assert_eq((_find(picker, "ProfileAwakenedArt") as RBMCreatorStep4ActionPatterns.AwakenedArt).boss, "dragon")
	assert_true(picker._video.current_path.ends_with("dragon_all.ogv"), "its own movie plays")

func test_the_confirm_button_confirms_the_selected_boss_only() -> void:
	var picker := _new_picker()
	var confirmed_ids: Array = []
	picker.confirmed.connect(func(id): confirmed_ids.append(id))
	picker.open("appearance_slime")
	_find(picker, "Appearance_appearance_knight").pressed.emit()
	(_find(picker, "ConfirmAppearanceButton") as Button).pressed.emit()
	assert_eq(confirmed_ids, ["appearance_knight"])

func test_opening_selects_the_current_boss() -> void:
	var picker := _new_picker()
	picker.open("appearance_golem")
	assert_eq(picker.selected_appearance_id(), "appearance_golem")
	assert_true((_find(picker, "Appearance_appearance_golem") as Button).button_pressed)

# ---------------------------------------------------------------------------
# 「戻る」: 選択内容を変更しない
# ---------------------------------------------------------------------------

func test_back_button_emits_cancelled_without_confirming() -> void:
	var picker := _new_picker()
	var confirmed_ids: Array = []
	var cancelled_marks: Array = []
	picker.confirmed.connect(func(id): confirmed_ids.append(id))
	picker.cancelled.connect(func(): cancelled_marks.append(true))
	picker.open("appearance_dragon")
	_find(picker, "BackButton").pressed.emit()
	assert_eq(cancelled_marks.size(), 1)
	assert_true(confirmed_ids.is_empty(), "戻るはconfirmedを一切発火してはならない")

func test_back_button_returns_to_the_boss_it_was_opened_with() -> void:
	var picker := _new_picker()
	picker.open("appearance_dragon")
	_find(picker, "Appearance_appearance_wolf").pressed.emit()
	_find(picker, "BackButton").pressed.emit()
	assert_eq(picker._selected_id, "appearance_dragon", "戻るはboss idを変更しない")

## 2026-12-09: 外見をまだ決めていない新しいボス（開いた時の id が空）で「戻る」→ 開き直すと、一覧はどれも光らず、
## プロフィールだけ前のボスのまま、「このボスにする」を押しても何も起きなかった。直前に見ていたボスを選んだままにする。
func test_back_on_a_new_boss_keeps_the_last_viewed_boss_selected() -> void:
	var picker := _new_picker()
	var confirmed_ids: Array = []
	picker.confirmed.connect(func(id): confirmed_ids.append(id))
	picker.open("")
	_find(picker, "Appearance_appearance_wolf").pressed.emit()
	_find(picker, "BackButton").pressed.emit()
	assert_eq(picker.selected_appearance_id(), "appearance_wolf", "the last viewed boss stays selected")
	picker.open("")
	assert_eq(picker.selected_appearance_id(), "appearance_wolf")
	assert_true((_find(picker, "Appearance_appearance_wolf") as Button).button_pressed, "its card stays highlighted")
	assert_eq((_find(picker, "ProfileBossName") as Label).text, tr("狼"))
	assert_true(_seal(picker, "appearance_wolf").selected, "its red frame stays")
	(_find(picker, "ConfirmAppearanceButton") as Button).pressed.emit()
	assert_eq(confirmed_ids, ["appearance_wolf"], "このボスにする confirms the boss the profile shows")

## 開いた時のボスが一覧に無い（消えた・体験版で選べない）時も、「戻る」で選択を消さない。
func test_back_after_opening_with_a_boss_not_in_the_list_keeps_a_selection() -> void:
	var picker := _new_picker()
	picker.open("appearance_test_not_in_list")
	_find(picker, "Appearance_appearance_knight").pressed.emit()
	_find(picker, "BackButton").pressed.emit()
	assert_eq(picker.selected_appearance_id(), "appearance_knight")
	var lit := 0
	for entry in RBMCreatorAppearanceCatalog.all():
		if (_find(picker, "Appearance_%s" % entry["id"]) as Button).button_pressed:
			lit += 1
	assert_eq(lit, 1, "exactly one card stays highlighted")

# ---------------------------------------------------------------------------
# 覚醒: 一覧の札・プロフィールの切り替え（覚醒できるボスだけ）
# ---------------------------------------------------------------------------

func test_only_awakening_bosses_show_the_badge_and_the_profile_toggle() -> void:
	var picker := _new_picker()
	var toggle: Button = _find(picker, "AwakenedPreviewToggle")
	for entry in RBMCreatorAppearanceCatalog.all():
		var id := str(entry["id"])
		picker.select(id)
		var can := id in AWAKENING_IDS
		assert_eq(_seal(picker, id).awakens, can, "%s: the star on the sticker" % id)
		assert_eq((_find(picker, "ProfileStateTag") as TextureRect).visible, can, "%s: the star by the name" % id)
		assert_eq(toggle.visible, can, "%s: the awakened form switch" % id)
		assert_eq((_find(picker, "ProfileAwakenedArt") as Control).visible, can, "%s: the awakened picture" % id)
		assert_eq((_find(picker, "ProfileNoAwakening") as Label).visible, not can, "%s: the line that says there is none" % id)
		if can:
			assert_false(toggle.disabled)

func test_the_toggle_switches_the_profile_and_previews_to_awakened_and_back() -> void:
	var picker := _new_picker()
	picker.open("appearance_dragon")
	var awakened: Button = _find(picker, "AwakenedPreviewToggle")
	var normal: Button = _find(picker, "NormalPreviewToggle")
	var features: Label = _find(picker, "ProfileFeatures")
	var normal_text := features.text
	assert_eq([normal.text, awakened.text], [tr("通常の姿"), tr("覚醒後の姿")])
	assert_true(normal.button_pressed)
	assert_eq((_find(picker, "PreviewCaption") as Label).text, tr("全体攻撃"))
	awakened.pressed.emit()
	assert_true(picker.is_showing_awakened("appearance_dragon"))
	assert_true(awakened.button_pressed)
	assert_false(normal.button_pressed)
	assert_ne(features.text, normal_text, "the traits become those of the awakened form")
	assert_eq((_find(picker, "PreviewCaption") as Label).text, tr("覚醒後の全体攻撃"))
	(_find(picker, "SingleAttackButton") as Button).pressed.emit()
	assert_eq((_find(picker, "PreviewCaption") as Label).text, tr("覚醒後の単体攻撃"))
	normal.pressed.emit()
	assert_false(picker.is_showing_awakened("appearance_dragon"))
	assert_true(normal.button_pressed)
	assert_eq(features.text, normal_text)
	assert_eq((_find(picker, "PreviewCaption") as Label).text, tr("単体攻撃"), "the chosen attack stays")

## 2026-10-29: 竜の通常の単体攻撃・全体攻撃の動画を足した。2026-11-16: 覚醒後の竜も録った（準備中の表示は出ない）。
func test_dragon_plays_its_normal_and_awakened_previews() -> void:
	var picker := _new_picker()
	picker.open("appearance_dragon")
	assert_eq(picker.find_children("*", "VideoStreamPlayer", true, false).size(), 1, "one movie plays at a time")
	assert_eq(picker.find_children("*", "SubViewport", true, false).size(), 0)
	var expected := {"single": ["dragon_single.ogv", "dragon_awakened_single.ogv"], "all": ["dragon_all.ogv", "dragon_awakened_all.ogv"]}
	for awakened in [false, true]:
		picker._set_form("appearance_dragon", awakened)
		for kind in expected:
			(_find(picker, "SingleAttackButton" if kind == "single" else "AllAttackButton") as Button).pressed.emit()
			assert_eq(picker.shown_attack(), kind)
			assert_false((_find(picker, "PreviewPending") as Label).visible, "the dragon has all its recordings")
			assert_true(str(picker._video.current_path).ends_with("/" + expected[kind][int(awakened)]), str(picker._video.current_path))

func test_toggle_never_confirms_and_never_changes_the_selection() -> void:
	var picker := _new_picker()
	var confirmed_ids: Array = []
	var cancelled_marks: Array = []
	picker.confirmed.connect(func(id): confirmed_ids.append(id))
	picker.cancelled.connect(func(): cancelled_marks.append(true))
	picker.open("appearance_musha")
	(_find(picker, "AwakenedPreviewToggle") as Button).pressed.emit()
	assert_true(confirmed_ids.is_empty(), "覚醒後を見るは選択確定を一切発火してはならない")
	assert_eq(cancelled_marks.size(), 0)
	assert_eq(picker.selected_appearance_id(), "appearance_musha")
	(_find(picker, "ConfirmAppearanceButton") as Button).pressed.emit()
	assert_eq(confirmed_ids, ["appearance_musha"], "the real boss id is confirmed, not an awakened asset id")

func test_each_boss_keeps_its_own_preview_state_and_reopening_resets_all() -> void:
	var picker := _new_picker()
	picker.open("appearance_dragon")
	picker._on_preview_toggle_pressed("appearance_dragon")
	picker.select("appearance_musha")
	assert_false(picker.is_showing_awakened("appearance_musha"), "another boss is unaffected")
	assert_false((_find(picker, "AwakenedPreviewToggle") as Button).button_pressed)
	picker.select("appearance_dragon")
	assert_true((_find(picker, "AwakenedPreviewToggle") as Button).button_pressed)
	picker.open("appearance_dragon")
	assert_false(picker.is_showing_awakened("appearance_dragon"), "reopening the screen resets every boss to its normal preview")

# ---------------------------------------------------------------------------
# fixture経由: 覚醒対応の外見が来た場合の構造(catalog本体は不変のまま)
# ---------------------------------------------------------------------------

func test_fixture_supporting_appearance_shows_badge_and_a_disabled_toggle_without_asset() -> void:
	var picker := _new_picker()
	var grid: GridContainer = _find(picker, "AppearanceGrid")
	picker._build_card(grid, {"id": "appearance_test_fixture", "name": "Fixture", "supports_awakening": true})
	assert_true(_seal(picker, "appearance_test_fixture").awakens, "supports_awakening=true must show the star")
	picker.select("appearance_test_fixture")
	var toggle: Button = _find(picker, "AwakenedPreviewToggle")
	assert_true(toggle.visible)
	# supports_awakening=trueと素材の実在は別概念 -- fixture idには覚醒後アセットが無いので、クラッシュせずdisabledになる。
	assert_true(toggle.disabled, "no awakened design file exists for this id, so the toggle must be safely disabled")

func test_fixture_non_supporting_or_missing_key_shows_no_badge_and_no_toggle() -> void:
	var picker := _new_picker()
	var grid: GridContainer = _find(picker, "AppearanceGrid")
	picker._build_card(grid, {"id": "appearance_test_fixture_off", "name": "FixtureOff", "supports_awakening": false})
	picker._build_card(grid, {"id": "appearance_test_fixture_missing", "name": "FixtureMissing"})
	for id in ["appearance_test_fixture_off", "appearance_test_fixture_missing"]:
		assert_false(_seal(picker, id).awakens)
		picker.select(id)
		assert_false((_find(picker, "AwakenedPreviewToggle") as Button).visible)

func test_card_contents_do_not_block_the_card_click() -> void:
	var picker := _new_picker()
	var card: Button = _find(picker, "Appearance_appearance_dragon")
	assert_eq(card.mouse_filter, Control.MOUSE_FILTER_STOP, "the sticker itself takes the click")
	for node in card.find_children("*", "Control", true, false):
		assert_eq((node as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s must let the click reach the card" % node.name)

## 2026-12-21 試作 04: 右の紙の字は、どのボス・どちらの言語でも決まった行に収まる（下の物に重ならない）。
func test_every_text_on_the_right_paper_fits_in_both_languages() -> void:
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		var picker := _new_picker()
		var small := RBMDesktop.font_small()
		for entry in RBMCreatorAppearanceCatalog.all():
			var id := str(entry["id"])
			for awakened in [false, true]:
				picker._set_form(id, awakened)
				picker.select(id)
				for label_name in ["ProfileDescription", "ProfileFeatures", "ProfileAwakenedCaption"]:
					var label := _find(picker, label_name) as Label
					var lines := label.text.split("\n")
					assert_lte(lines.size(), 2, "%s %s" % [id, label_name])
					for line in lines:
						assert_lte(small.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x, label.size.x, "%s %s: %s" % [locale, id, line])
	TranslationServer.set_locale("ja")
