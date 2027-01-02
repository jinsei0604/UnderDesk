extends GutTest
## 強化と回復の表示（2027-01-01〜02 のユーザーの決定）: 攻撃力の強化は「○倍」と残りのターンを、回復は量を、戦闘のログに残す。
## ボスの上に大きい字は出さず、上向きの印を体のまわりにのぼらせ、ボスの欄の下に小さい札を出す。戦闘の計算は変えない。
const Badge := preload("res://src/bossmaker/rbm_boss_boost_badge.gd")
const Numbers := preload("res://src/bossmaker/visuals/rbm_damage_numbers.gd")

func after_each() -> void:
	TranslationServer.set_locale("ja")

func _draft() -> RBMCreatorDraft:
	var d := RBMCreatorDraft.new()
	d.boss_name = "試しの竜"
	d.hp = 90000
	d.atk = 10
	d.spd = 400
	d.add_party_character("hero")
	return d

func _battle(skill: Dictionary) -> RBMChallengeSession:
	var d := _draft()
	d.normal_action_percentages[d.add_skill(skill)] = 100.0
	d.normal_actions_enabled = true
	return RBMChallengeSession.new(d.to_definition(), 1)

## 今の戦闘で起きた事（戦闘画面が持つログと同じ並び）
var _log: Array[Dictionary] = []

## ボスの最初の行動の、ログの1件分。
func _boss_entry(s: RBMChallengeSession) -> Dictionary:
	_log = s.take_presentation_log()
	for i in 20:
		for e in _log:
			if str(e.get("actor", "")) == "boss":
				return e
		_log.append_array(s.resolve_ally_action({"type": "defend"}) if s.is_waiting_for_ally_action() else s.advance())
	return {}

func test_a_boost_is_written_as_times_with_its_turns() -> void:
	var s := _battle({"name": "力をためる", "type": "atk_self_buff", "buff_multiplier": 2.5, "duration_turns": 3})
	var d := RBMBattleUiKit.describe_entry(_boss_entry(s), s.battle)
	assert_eq(d.headline, "力をためる")
	assert_eq(d.result_lines, ["攻撃力 2.5倍（3ターン）"])
	var rows := RBMBattleUiKit.log_window_rows(_log, s.battle)
	assert_true(rows.any(func(r): return r.get("text", "") == "攻撃力 2.5倍（3ターン）" and r.tag == "boost"), "ログの窓にも残る")

func test_a_heal_is_written_with_its_amount() -> void:
	var s := _battle({"name": "傷をふさぐ", "type": "self_heal", "heal_mode": "percent", "heal_percent": 10.0})
	var entry := _boss_entry(s)
	var d := RBMBattleUiKit.describe_entry(entry, s.battle)
	assert_eq(d.result_lines.size(), 1)
	assert_string_contains(str(d.result_lines[0]), "試しの竜 のHPが ")
	assert_string_contains(str(d.result_lines[0]), " 回復")
	assert_eq(d.tags.values(), ["heal"])

func test_an_awakening_writes_its_boost_and_heal() -> void:
	var s := _battle({"name": "打つ", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	var d := RBMBattleUiKit.describe_entry({"actor": "boss", "action": "awakening", "buff_multiplier": 2.0, "buff_duration_turns": 2, "heal_amount": 12000, "turn": 4}, s.battle)
	assert_eq(d.headline, "覚醒した！")
	assert_eq(d.result_lines, ["攻撃力 2倍（2ターン）", "試しの竜 のHPが 12,000 回復"])
	d = RBMBattleUiKit.describe_entry({"actor": "boss", "action": "awakening", "turn": 4}, s.battle)
	assert_eq(d.result_lines, [], "強化も回復も無い覚醒")

func test_english_and_chinese_have_the_same_lines() -> void:
	TranslationServer.set_locale("en")
	assert_eq(RBMBattleUiKit.boost_line({"multiplier": 2.0, "turns": 1}).contains("turns"), false, "1 turn")
	for locale in ["en", "zh"]:
		TranslationServer.set_locale(locale)
		assert_ne(RBMBattleUiKit.boost_text(2.0), "攻撃力 2倍", locale)

## 札: 強化されている間だけ、今の倍率と残りのターンを出す。
func test_the_badge_shows_only_while_the_boss_is_boosted() -> void:
	var badge := Badge.new()
	add_child_autofree(badge)
	badge.apply_state({"turn": 3, "boss": {"timed_effects": {}}}, false)
	assert_false(badge.visible)
	var s := _battle({"name": "力をためる", "type": "atk_self_buff", "buff_multiplier": 3.0, "duration_turns": 3})
	_boss_entry(s)
	var effects: Dictionary = s.battle.boss.timed_effects.duplicate(true)
	assert_false(effects.is_empty(), "sanity")
	badge.apply_state({"turn": s.battle.current_turn, "boss": {"timed_effects": effects}}, false)
	assert_true(badge.visible)
	assert_eq(badge.multiplier, 3.0)
	assert_eq(badge.turns_left, RBMBattleUiKit._remaining_turns(effects, "atk_buff", s.battle.current_turn))
	badge.apply_state({"turn": s.battle.current_turn + 10, "boss": {"timed_effects": effects}}, false)
	assert_false(badge.visible, "切れたら消える")

## 印は上へのぼり、少しの間で消える。字は出ない。
func test_the_marks_rise_and_disappear() -> void:
	var numbers := Numbers.new()
	add_child_autofree(numbers)
	numbers.stage = FakeStage.new()
	add_child_autofree(numbers.stage)
	numbers.show_boost("boss", true)
	assert_eq(numbers._risers.size(), Numbers.RISERS.size())
	assert_true(numbers._numbers.is_empty(), "ボスの上に字を出さない")
	assert_eq(numbers._rise_layer.z_index, Numbers.RISE_Z)
	for i in 100:
		numbers._process(0.02)
	assert_true(numbers._risers.is_empty())
	assert_false(numbers.is_processing())

class FakeStage:
	extends Control
	var _visuals := {"boss": Control.new()}
	func _chest(_key: String) -> Vector2:
		return Vector2(900, 300)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			(_visuals.boss as Control).free()
