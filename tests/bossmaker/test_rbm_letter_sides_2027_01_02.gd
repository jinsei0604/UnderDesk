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

## 表を全部倒しても、裏の箱は勝手には開かない。「裏の箱」のボタンを押した時に開く（2027-01-02 ユーザーの決定）
func test_beating_the_last_front_letter_gives_the_silver_title_and_the_back_opens_with_its_button() -> void:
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
	var side := _button(view, "AuthorBox_fleece")
	assert_eq(view.shown_box(), "silver", "勝手には開かない")
	assert_eq(view.selected, "front_dragon")
	assert_eq(entry.record().unlock_waiting(), "fleece", "鍵は届いている")
	assert_not_null(side.icon, "開けるまでは錠前の印")
	var later := _entry()
	assert_eq(later.view().shown_box(), "silver", "閉じて開き直しても、ボタンを押すまでは表の箱")
	assert_eq(later.view().selected, "front_dragon")
	assert_null(later.fx())
	side.pressed.emit()
	assert_eq(view.shown_box(), "fleece", "裏の箱が出てくる")
	assert_eq(view.selected, "slime")
	assert_true(view.letter.visible)
	assert_false(view.locked_paper.visible)
	assert_null(side.icon, "開いたら錠前の印は無い")
	assert_false(_button(view, "AuthorChallengeButton").disabled)
	assert_eq(entry.record().unlock_waiting(), "", "1回だけ")
	assert_eq(_entry().view().shown_box(), "fleece", "次に開いた時は、まだの挑戦状がある裏の箱")

# --- 鍵を開ける演出（rbm_box_unlock_fx.gd）-------------------------------------

const BoxUnlock := preload("res://src/bossmaker/author/fx/rbm_box_unlock_fx.gd")
const AudioNode := preload("res://src/bossmaker/rbm_audio.gd")

## 表を全部倒した人が、「裏の箱」のボタンを押した所。演出が始まっている
func _unlocking_entry() -> RBMAuthorChallengeEntry:
	RBMDeskFx.mode = "on"
	_record(FRONT, ["silver"])
	var entry := _entry()
	assert_null(entry.fx(), "画面を開いただけでは始まらない")
	assert_eq(entry.view().shown_box(), "silver")
	_button(entry.view(), "AuthorBox_fleece").pressed.emit()
	return entry

func test_the_key_opens_the_back_box_and_hands_the_screen_back() -> void:
	var entry := _unlocking_entry()
	var view := entry.view()
	var fx := entry.fx() as BoxUnlock
	assert_not_null(fx, "ボタンを押すと、鍵が来る所から始まる")
	_button(view, "AuthorBox_fleece").pressed.emit()
	assert_eq(entry.fx(), fx, "途中でもう一度押しても、始め直さない")
	assert_eq(view.shown_box(), "fleece")
	assert_eq(entry.record().unlock_waiting(), "", "途中でゲームを閉じても、次は開いた箱から")
	for i in 2:
		assert_false(view._tabs[i].visible, "手紙・名簿の札は、手紙が置かれてから")
	assert_eq(view._slots["slime"].z_index, 0, "閉まったふたより手前に出ない")
	fx.jump(BoxUnlock.CLOSE_UP + 10.0)
	assert_true(fx._close.visible, "錠前の場面")
	assert_eq(fx._close.at, 10)
	fx.jump(BoxUnlock.CLOSE_UP + fx._reel.count())
	assert_false(fx._close.visible, "光が消えて、上から見た箱にもどる")
	fx.jump(BoxUnlock.DONE)
	await wait_process_frames(2)
	assert_null(entry.fx())
	for i in 2:
		assert_true(view._tabs[i].visible)
	assert_eq(view._slots["slime"].z_index, 1)
	assert_true(view.letter.visible)
	assert_eq(view.letter.modulate, Color.WHITE)
	assert_eq(view.selected, "slime")
	assert_false(view._cases["silver"].visible)
	assert_true(view._cases["fleece"].visible)
	assert_eq(view._cases["fleece"].offset_transform_position, Vector2.ZERO)
	RBMDeskFx.mode = "off"
	_button(view, "AuthorBox_silver").pressed.emit()
	assert_eq(view.shown_box(), "silver")
	RBMDeskFx.mode = "on"
	_button(view, "AuthorBox_fleece").pressed.emit()
	assert_null(entry.fx(), "演出は1回だけ。次からは、ふつうに箱が入れ替わる")
	assert_eq(view.shown_box(), "fleece")
	RBMDeskFx.mode = "off"
	assert_eq(_entry().view().shown_box(), "fleece", "開き直しても開いたまま")

func test_skipping_the_key_at_any_moment_leaves_the_same_open_box() -> void:
	for at: float in [20.0, 45.0, 120.0, 330.0, 380.0, 430.0]:
		RBMLocalStageRepository.set_stages_dir_for_testing("user://test_letter_sides_%d/stages" % Time.get_ticks_usec())
		var entry := _unlocking_entry()
		var view := entry.view()
		entry.fx().jump(at)
		entry.fx().skip()
		await wait_process_frames(2)
		assert_null(entry.fx(), "%d" % at)
		assert_eq(view.shown_box(), "fleece")
		assert_true(view._cases["fleece"].visible and not view._cases["silver"].visible)
		assert_true(view._tabs[0].visible and view._tabs[1].visible)
		assert_eq(view.letter.modulate, Color.WHITE)
		assert_eq(view._cases["fleece"].offset_transform_position, Vector2.ZERO)
		entry.queue_free()
		await wait_process_frames(1)

## 銀の称号を「あとで」にした後は、表の箱のまま。そこで「裏の箱」を押し、演出の間に表のカセットへフォーカスがもどっても、裏の箱のまま
## （2027-01-02。もどした先のカセットが選び直されて、演出の後に表の箱が出ていた）
func test_the_back_box_stays_when_the_focus_goes_back_to_the_front() -> void:
	_record(FRONT.slice(0, 14))
	var entry := _entry()
	var view := entry.view()
	assert_eq(view.selected, "front_dragon")
	entry.record().mark_cleared("front_dragon", 9)
	entry.record().mark_box_seen("silver")
	entry._show_view() # 戦闘から戻った時と同じ
	RBMDeskFx.mode = "on"
	entry._give_title("silver", true)
	var award := entry.fx() as RBMTitleAwardFx
	award.jump(RBMTitleAwardFx.ASK + 1.0)
	_button(award, "AwardLaterButton").pressed.emit()
	award.jump(award.length)
	await wait_process_frames(4)
	assert_null(entry.fx(), "称号の後に、勝手には始まらない")
	assert_eq(view.shown_box(), "silver")
	assert_eq(get_viewport().gui_get_focus_owner(), view.slot("front_dragon"))
	_button(view, "AuthorBox_fleece").pressed.emit()
	var fx := entry.fx() as BoxUnlock
	assert_not_null(fx)
	assert_eq(view.selected, "slime")
	assert_eq(view.shown_box(), "fleece")
	view._slots["front_dragon"].focus_entered.emit()
	assert_eq(view.selected, "slime", "演出の間は選び直さない")
	fx.jump(BoxUnlock.DONE)
	await wait_process_frames(3)
	assert_eq(view.shown_box(), "fleece", "終わっても裏の箱")
	assert_true(view._cases["fleece"].visible and not view._cases["silver"].visible)
	assert_eq(get_viewport().gui_get_focus_owner(), view.slot("slime"), "裏の1本目から選べる")

func test_the_baked_key_scene_matches_the_animation() -> void:
	var reel: BoxUnlock.Reel = load(BoxUnlock.KEY)
	assert_eq(reel.size, Vector2i(640, 360))
	assert_eq(reel.marks.size(), reel.count())
	assert_gt(reel.count(), int(BoxUnlock.T.end), "光の中で上から見た箱に替わるまで続く")
	assert_eq(BoxUnlock.CLOSE_UP + float(BoxUnlock.T.end), BoxUnlock.LID.x)
	assert_gt(reel.colors.size(), 8)
	for i in [0, 84, 160, 220, 312, reel.count() - 1]:
		var dots := reel.pixels(i)
		assert_eq(dots.size(), 640 * 360, "%dコマ目" % i)
		var top := 0
		for v in dots: top = maxi(top, v)
		assert_lt(top, reel.colors.size(), "色の番号が表の中にある")

func test_every_sound_of_the_key_exists_and_the_music_starts_with_the_light() -> void:
	var entry := _unlocking_entry()
	var fx := entry.fx() as BoxUnlock
	for cue in fx.cues:
		assert_true(AudioNode.Catalog.FILES.has(cue[1]), cue[1])
		assert_true(ResourceLoader.exists(AudioNode.Catalog.FILES.get(cue[1], "")), cue[1])
		assert_true(RBMDeskFx.LEAD.has(cue[1]) or cue[1] in ["desk_set_down", "desk_lid_rest"], cue[1])
	var music: AudioStream = load(AudioNode.Catalog.FILES["desk_key_open"])
	assert_gt(music.get_length(), (BoxUnlock.HUSH - BoxUnlock.OPEN + float(RBMDeskFx.LEAD["desk_key_open"])) / 60.0)
	assert_eq(fx.ringing(), 0.0, "ふたが上がる前に飛ばしたら、音楽は鳴らない")
	fx.jump(200.0)
	assert_eq(fx.ringing(), 0.0)
	fx.jump(400.0)
	assert_almost_eq(fx.ringing(), (BoxUnlock.HUSH - 400.0) / 60.0, 0.05)
	fx.skip()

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
