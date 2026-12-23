extends GutTest

## 攻略側キャラクターの表示名の統一(「属性・呼称」の短い表記)の回帰テスト。
##
## 少女キャラだけ「雷属性・少女ヒーラー」と役職が付いていて、他(炎属性・勇者/
## 氷属性・老執事/風属性・侍)と不統一だったため「雷属性・少女」へ揃えた。変更は
## 表示名(display_name)とその英訳だけで、内部ID・性能・スキル構成は不変。

var _saved_locale := "ja"

func before_each() -> void:
	_saved_locale = RBMLocale.current_locale()

func after_each() -> void:
	RBMLocale.set_locale(_saved_locale)
	await get_tree().process_frame

func _master(id: String) -> Dictionary:
	return RBMDataLoader.load_dict("res://data_bossmaker/allies/%s.json" % id)

func test_girl_display_name_is_short_and_consistent_with_the_other_allies() -> void:
	assert_eq(str(_master("healer").get("display_name", "")), "雷属性・少女")
	assert_eq(str(_master("hero").get("display_name", "")), "炎属性・勇者")
	assert_eq(str(_master("samurai").get("display_name", "")), "風属性・侍")
	assert_eq(str(_master("butler").get("display_name", "")), "氷属性・老執事")
	assert_false(str(_master("healer").get("display_name", "")).contains("ヒーラー"), "the role suffix is gone from the user-facing name")

## ハンマー使いも「巨大な筋肉の」を外して「属性・呼称」の短い表記へ揃えた。英訳は
## 既存の"Neutral Hammer Titan"のまま。内部ID(tank)・性能・スキルは不変。
func test_hammer_user_display_name_is_short_like_the_others() -> void:
	assert_eq(str(_master("tank").get("display_name", "")), "無属性・ハンマー使い")
	assert_eq(str(_master("tank").get("id", "")), "tank", "internal id unchanged")
	RBMLocale.set_locale("en")
	assert_eq(TranslationServer.translate("無属性・ハンマー使い"), "Neutral Hammer Titan")

func test_english_name_follows_the_same_pattern() -> void:
	RBMLocale.set_locale("en")
	assert_eq(TranslationServer.translate("雷属性・少女"), "Lightning Girl")
	assert_eq(TranslationServer.translate("炎属性・勇者"), "Fire Hero")
	assert_eq(TranslationServer.translate("風属性・侍"), "Wind Samurai")
	RBMLocale.set_locale("ja")
	assert_eq(TranslationServer.translate("雷属性・少女"), "雷属性・少女")

func test_only_the_display_name_changed_id_and_skills_are_intact() -> void:
	var healer := _master("healer")
	assert_eq(str(healer.get("id", "")), "healer", "internal id unchanged")
	assert_eq(str(healer.get("attribute", "")), "LIGHTNING")
	var skill_ids: Array = []
	for skill in healer.get("skills", []):
		skill_ids.append(str(skill.get("id", "")))
	for expected in ["healer_shock", "healer_heal_single", "healer_heal_all"]:
		assert_true(skill_ids.has(expected), "skill %s is still there" % expected)
	assert_true(RBMDefinitionLoader.KNOWN_ALLY_PATHS.has("healer"), "still registered under the same id")

## 2026-10-17 STEP4 を案C（短い呼び名＋属性の印）に作り直した。仲間の札・人物の札・ステータス編集の
## 見出しは「少女」で、役職の「ヒーラー」は付かない。属性は「雷」の印で示す。
func test_step4_party_card_and_header_use_the_new_name() -> void:
	get_tree().root.size = Vector2i(1280, 720)
	var creator := RBMCreatorMain.new()
	add_child_autofree(creator)
	creator.draft.boss_name = "表示名テスト"
	creator.draft.add_party_character("healer")
	creator.go_to_step(4)
	await get_tree().process_frame
	await get_tree().process_frame
	var party: RBMCreatorStep5Party = creator._step_views[3]
	var card_button := creator.find_child("FormationSlot_0", true, false) as Button
	assert_not_null(card_button)
	assert_eq((card_button.find_child("FormationName_0", true, false) as Label).text, "少女")
	assert_eq((card_button.find_child("AttributeText", true, false) as Label).text, "雷")
	assert_eq(party.selected_character_id(), "healer", "the only member is shown on the character sheet")
	var sheet := creator.find_child("CharacterSheet", true, false) as Control
	assert_eq((sheet.find_child("SheetName", true, false) as Label).text, "少女")
	assert_eq((sheet.find_child("AttributeText", true, false) as Label).text, "雷")
	party.open_status_sheet()
	await get_tree().process_frame
	var member := creator.find_child("StatusEditMember_healer", true, false) as Control
	assert_true(member.find_children("*", "Label", true, false).any(func(l): return l.text == "少女"), "the member card in the status sheet uses the new name")
	for node in party.find_children("*", "Label", true, false):
		assert_false((node as Label).text.contains("ヒーラー"), "no role suffix in STEP4: %s" % (node as Label).text)
