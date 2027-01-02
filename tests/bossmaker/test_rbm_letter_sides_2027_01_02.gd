extends GutTest
## HAMALからの挑戦状の表と裏（2027-01-01〜02 のユーザーの決定）: 表15通（同じ名前・銀の称号・ヒント・勝てること）、
## 裏は「裏・〜」で金・表を全部倒すまで開かない、単体攻撃もまざる、覚醒の後は技の名前が変わる、名簿（倒した順・ターン）。
## 裏15通の中身・画面の流れ・称号の箱は test_rbm_author_challenge_2026_12_24.gd。
const Client := preload("res://src/bossmaker/social/rbm_social_client.gd")
const FRONT := RBMAuthorChallenges.FRONT_ORDER
const BACK := RBMAuthorChallenges.ORDER
const ACCOUNT := "sides"

## 称号の演出・手紙・会員証は絵を裏で読み始める。headless の描画は裏で同時にテクスチャを作ると壊れるので、先に読んで持っておく
## （avatar_images_ready.gd）。
const AvatarImagesReady := preload("res://tests/bossmaker/avatar_images_ready.gd")
var _held_images: Array = []

func before_all() -> void:
	_held_images = AvatarImagesReady.hold() + AvatarImagesReady.hold_letters()

func after_all() -> void:
	AvatarImagesReady.wait_for_background_loads()
	_held_images.clear()

func before_each() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing("user://test_letter_sides_%d/stages" % Time.get_ticks_usec())

func after_each() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	RBMAuthorAchievements.steam_for_testing = null
	RBMDeskFx.mode = ""
	TranslationServer.set_locale("ja")

func _raw_name(id: String) -> String:
	return str(RBMAuthorChallenges.raw(id).draft.boss_name)

# --- 表の15通 ----------------------------------------------------------------

func test_the_front_has_the_same_fifteen_bosses_with_the_same_names() -> void:
	assert_eq(FRONT.size(), 15)
	for i in 15:
		assert_eq(FRONT[i], "front_" + BACK[i], "同じ順")
		assert_eq("裏・" + _raw_name(FRONT[i]), _raw_name(BACK[i]), "裏は「裏・」を付けた名前")
		assert_eq(RBMAuthorChallenges.raw(FRONT[i]).boss, RBMAuthorChallenges.raw(BACK[i]).boss)
		assert_eq(RBMAuthorChallenges.entry(FRONT[i]).number, i + 1)

func test_front_titles_are_silver_and_back_titles_are_gold() -> void:
	for id in FRONT:
		assert_true(RBMAuthorChallenges.is_silver(id), id)
	for id in BACK:
		assert_false(RBMAuthorChallenges.is_silver(id), id)
	assert_true(RBMAuthorChallenges.is_silver("silver"))
	assert_false(RBMAuthorChallenges.is_silver("fleece"))
	assert_eq(RBMAuthorChallenges.title("silver", "ja"), "銀羊毛の英雄")
	assert_eq(RBMAuthorChallenges.title("fleece", "ja"), "金羊毛の英雄")
	for id in FRONT + BACK + (["silver", "fleece"] as Array[String]):
		for language in ["ja", "en", "zh"]:
			assert_ne(RBMAuthorChallenges.title(id, language), "", "%s %s" % [id, language])

## ヒントは表だけ（裏は物語だけ）。
func test_only_the_front_letters_have_a_hint() -> void:
	for id in FRONT:
		assert_ne(RBMAuthorChallenges.entry(id).hint, "", id)
	for id in BACK:
		assert_eq(RBMAuthorChallenges.entry(id).hint, "", id)

func test_every_front_boss_is_playable_and_can_be_beaten() -> void:
	var json := JSON.new()
	json.parse(FileAccess.get_file_as_string("res://tests/bossmaker/author_challenge_front_solutions.json"))
	for id in FRONT:
		var d := RBMAuthorChallenges.draft(id)
		assert_true(d.is_playable(), id)
		assert_eq(d.appearance_id, "appearance_" + str(RBMAuthorChallenges.raw(id).boss), id)
		assert_eq(d.has_awakening(), d.supports_awakening(), id + " は覚醒できる姿なら覚醒する")
		var solution: Dictionary = json.data[id.trim_prefix("front_")]
		var s := RBMChallengeSession.new(d.to_definition(), int(solution.seed))
		for a in solution.actions:
			if s.battle.battle_over:
				break
			_act(s, a)
		assert_eq(s.battle.winner, "ally", id + " は記録のとおりに戦うと勝てる")

func _act(s: RBMChallengeSession, a: Variant) -> void:
	var parts := str(a).split(":")
	s.resolve_ally_action({"type": a} if parts.size() == 1 else {"type": "skill", "skill_id": parts[0], "target_id": int(parts[1])})
	while not s.battle.battle_over and not s.is_waiting_for_ally_action():
		s.advance()

## 全体攻撃だけにしない（1人で挑む裏のスライムは、もともと1人だけが相手）。
func test_single_target_attacks_are_mixed_in() -> void:
	for id in FRONT + BACK:
		var targets: Array = RBMAuthorChallenges.raw(id).draft.skills.filter(func(k): return str(k.type) == "attack").map(func(k): return str(k.target))
		assert_has(targets, "single", id)
		if id != "slime":
			assert_has(targets, "all", id)

## 覚醒の後だけの技は、前の技と違う名前（名前で威力と中身がわかるように、ユーザーの依頼）。
func test_moves_are_renamed_after_the_awakening() -> void:
	for id in FRONT + BACK:
		var raw := RBMAuthorChallenges.raw(id)
		var names: Array = raw.draft.skills.map(func(k): return str(k.name))
		for n in names:
			assert_eq(names.count(n), 1, "%s に同じ名前の技は無い: %s" % [id, n])
		var d := RBMAuthorChallenges.draft(id)
		if not d.has_awakening():
			continue
		var after := JSON.stringify(raw.draft.get("awakened_actions", raw.draft.get("awakening", {})))
		assert_ne(after, "{}", id)

# --- 表を全部倒すまで、裏は開かない ------------------------------------------------

func _record(ids: Array, seen: Array = []) -> RBMAuthorRecord:
	var r := RBMAuthorRecord.new(ACCOUNT)
	for id in ids:
		r.mark_cleared(id, 9)
	for b in seen:
		r.mark_box_seen(b)
	return r

func _entry() -> RBMAuthorChallengeEntry:
	var entry := RBMAuthorChallengeEntry.new()
	entry.set_anchors_preset(Control.PRESET_FULL_RECT)
	entry.account_source = func() -> String: return ACCOUNT
	add_child_autoqfree(entry)
	entry.enter()
	return entry

func _button(host: Node, button: String) -> Button:
	return host.find_child(button, true, false) as Button

func test_the_back_box_is_locked_until_all_fifteen_are_beaten() -> void:
	_record(FRONT.slice(0, 14))
	assert_false(RBMAuthorChallenges.box_open("fleece", FRONT.slice(0, 14) as Array[String]))
	assert_true(RBMAuthorChallenges.box_open("fleece", FRONT))
	var entry := _entry()
	var view := entry.view()
	assert_eq(view.shown_box(), "silver")
	assert_eq(view.selected, "front_dragon", "まだ倒していない最後の1通")
	view.open_box("fleece")
	assert_eq(view.shown_box(), "fleece")
	assert_true(view.locked_paper.visible, "鍵の紙が出る")
	assert_false(view.letter.visible, "手紙は読めない")
	assert_false((view.find_child("AuthorCase_fleece", true, false).find_child("CaseLid", true, false) as Control).visible == false, "ふたが閉まっている")
	for id in BACK:
		var s := view.slot(id) as Button
		assert_true(s.disabled, id + " は選べない")
		assert_eq(s.focus_mode, Control.FOCUS_NONE, id + " はキーでも選べない")
	assert_eq(view.locked_paper.find_children("LockedDone*", "Control", true, false).size(), 14)
	view.locked_paper.back.pressed.emit()
	assert_eq(view.shown_box(), "silver")
	assert_true(view.letter.visible)

func test_beating_the_last_front_letter_gives_the_silver_title_and_opens_the_back() -> void:
	_record(FRONT.slice(0, 14))
	var entry := _entry()
	_button(entry.view(), "AuthorChallengeButton").pressed.emit()
	entry.battle_view().challenge_won.emit()
	entry.battle_view().returned_to_list.emit()
	var award := entry.fx() as RBMTitleAwardFx
	assert_eq(award.title_id, "front_dragon")
	_button(award, "AwardLaterButton").pressed.emit()
	award = entry.fx() as RBMTitleAwardFx
	assert_eq(award.title_id, "silver", "表を全部倒した時の称号")
	_button(award, "AwardLaterButton").pressed.emit()
	await wait_process_frames(2)
	assert_null(entry.fx())
	var view := entry.view()
	assert_eq(view.shown_box(), "fleece", "裏の箱が出てくる")
	assert_eq(view.selected, "slime")
	assert_true(view.letter.visible)
	assert_false(_button(view, "AuthorChallengeButton").disabled)
	assert_eq(entry.record().unlock_waiting(), "", "1回だけ")
	assert_eq(_entry().view().shown_box(), "fleece", "次に開いた時も、まだの挑戦状がある裏の箱")

func test_the_front_and_back_have_their_own_steam_achievements() -> void:
	var steam := FakeSteam.new()
	RBMAuthorAchievements.steam_for_testing = steam
	steam.known = {"AUTHOR_ALL": false, "AUTHOR_ALL_SILVER": false, "AUTHOR_SLIME": false, "AUTHOR_FRONT_SLIME": false}
	assert_eq(Array(RBMAuthorAchievements.sync(FRONT, true)), ["AUTHOR_FRONT_SLIME", "AUTHOR_ALL_SILVER"])
	assert_eq(Array(RBMAuthorAchievements.sync(BACK, true)), ["AUTHOR_SLIME", "AUTHOR_ALL"])

class FakeSteam:
	extends RefCounted
	var known := {}
	func getAchievement(n: String) -> Dictionary:
		return {"ret": known.has(n), "achieved": known.get(n, false)}
	func setAchievement(n: String) -> bool:
		known[n] = true
		return true
	func storeStats() -> bool:
		return true

# --- 名簿 ------------------------------------------------------------------

## 名簿の窓口の代わり（通信しない）。
class FakeSocial:
	extends Node
	signal letters_changed
	var synced: Array = []
	var asked: Array = []
	var total := -1
	var board := {"state": "loading"}
	func letter_board(ids: Array) -> Dictionary:
		asked.append(ids)
		return board
	func letter_total(_id: String) -> int:
		return total
	func sync_letters(cleared: Dictionary) -> void:
		synced.append(cleared.duplicate(true))

func _line(player: String, turns: int, rank: int, mine := false) -> Dictionary:
	return {"rank": rank, "rank_turns": rank, "name": player, "avatar": "hero", "turns": turns, "at": "2027-01-0%dT00:00:00+00:00" % rank, "me": mine}

func _names(view: Node) -> Array:
	return view.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text)

func test_the_back_of_the_letter_lists_who_beat_it() -> void:
	_record(["front_slime"])
	var social := FakeSocial.new()
	add_child_autofree(social)
	var entry := RBMAuthorChallengeEntry.new()
	entry.set_anchors_preset(Control.PRESET_FULL_RECT)
	entry.account_source = func() -> String: return ACCOUNT
	entry.social_source = func() -> Node: return social
	add_child_autoqfree(entry)
	entry.enter()
	assert_eq(social.synced.size(), 1, "開いた時に、倒した分を届ける")
	assert_eq(social.synced[0].keys(), ["front_slime"])
	var view := entry.view()
	assert_false(view.ledger.visible)
	assert_eq(_tab_text(view), "名簿", "人数がわからない間は数字を出さない")
	social.total = 3
	social.board = {"state": "ok", "total": 3, "first": [_line("いちばん乗り", 20, 1), _line("はやい人", 8, 2)], "fast": [_line("はやい人", 8, 1), _line("いちばん乗り", 20, 2)], "mine": null}
	social.letters_changed.emit()
	assert_eq(_tab_text(view), "名簿 3人")
	view.select("front_slime")
	view.turn_to_ledger(true)
	await wait_process_frames(2)
	assert_true(view.ledger.visible)
	assert_false(view.letter.visible)
	assert_eq(social.asked[-1], ["front_slime"])
	var words := _names(view.ledger)
	assert_has(words, "いちばん乗り")
	assert_has(words, "はやい人")
	assert_has(words, "あなたの記録は まだ届いていません", "倒したのに自分の行が無い")
	var rows := view.ledger.board.sorted().map(func(r): return r.name)
	assert_eq(rows, ["いちばん乗り", "はやい人"], "倒した順")
	view.ledger.board.set_sort(true)
	assert_eq(view.ledger.board.sorted().map(func(r): return r.name), ["はやい人", "いちばん乗り"], "ターンが少ない順")
	# 十五通すべてを倒した人
	_button(view.ledger, "LedgerAll").pressed.emit()
	assert_eq(social.asked[-1], FRONT)
	# 勝つと、もう一度届ける
	view.turn_to_ledger(false)
	view.select("front_wolf")
	_button(view, "AuthorChallengeButton").pressed.emit()
	entry.battle_view().challenge_won.emit()
	assert_eq(social.synced.size(), 2)
	assert_has(social.synced[1].keys(), "front_wolf")

func _tab_text(view: RBMAuthorChallengeView) -> String:
	return str(view.find_child("AuthorTabLedger", true, false).get("label"))

func test_without_the_server_the_ledger_says_it_cannot_be_read() -> void:
	var view := _entry().view()
	view.turn_to_ledger(true)
	await wait_process_frames(2)
	assert_has(_names(view.ledger), "記録を読めませんでした")
