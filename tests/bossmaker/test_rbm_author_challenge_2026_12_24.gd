extends GutTest
## HAMALからの挑戦状（2026-12-24、src/bossmaker/author/。名前・順番・称号・物語・演出は 2026-12-25 にユーザーが決めた物）:
## 15体のデータ・勝てること・手紙の行・記録と称号・Steam の実績・画面の流れ（演出なし・あり）・最後の手紙・箱を足した時・裏ボス・
## 黒と金の会員証と「会員証の箱」・体験版では出ないこと。見た目は tools/verify_author_challenge_gpu.gd で確かめる。
## 2027-01-02: この15通は「裏の挑戦状」（名前に「裏・」）。表の15通を倒すまで開かないので、画面の流れは表を倒した記録から始める。
## 表の15通・錠・銀の称号・名簿は test_rbm_letter_sides_2027_01_02.gd。

const ID_FIRST := "slime"
const FRONT := RBMAuthorChallenges.FRONT_ORDER
const SECRET := RBMAuthorChallenges.SECRET
## ユーザーが決めた並び・ボスの名前（画面では前に「裏・」が付く）・称号
const DECIDED := [["slime", "はじまりのスライム", "はじまり"], ["wolf", "銀狼", "銀狼狩り"], ["ghost", "置き去りの魂", "魂を継ぐ者"],
	["knight", "守りの騎士", "精鋭騎士"], ["golem", "眠る巨石", "岩砕き"], ["plush", "悲しみの糸", "糸断ち"], ["astronaut", "宇宙の真理", "地球は青かった"],
	["flower", "白い花", "散華を見届けし者"], ["lava", "灼熱の炉心", "炉が冷めるまで"], ["gentleman", "霧の都の紳士", "ロンドンの奇術師"],
	["lion", "金環の裁定者", "金環日食"], ["clock", "時間を操る者", "時止め"], ["hero_boss", "孤独の英雄", "堕ちた英雄"],
	["musha", "墨染めの剣豪", "不朽の残心"], ["dragon", "終焉の黒竜王", "竜殺し"]]
var _dir := ""

## アカウントのページを開くと画像を裏で一度に読み始める。headless の描画は裏で同時にテクスチャを作ると壊れるので、
## 先に読んで持っておく（裏では読まずに「読み終わり」で返る。avatar_images_ready.gd）。
const AvatarImagesReady := preload("res://tests/bossmaker/avatar_images_ready.gd")
var _held_images: Array = []

func before_all() -> void:
	_held_images = AvatarImagesReady.hold() + AvatarImagesReady.hold_letters()

func after_all() -> void:
	AvatarImagesReady.wait_for_background_loads()
	_held_images.clear()

func before_each() -> void:
	_dir = "user://test_author_challenge_%d" % Time.get_ticks_usec()
	RBMLocalStageRepository.set_stages_dir_for_testing(_dir + "/stages")

func after_each() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	RBMEdition.reset_for_testing()
	RBMAuthorAchievements.steam_for_testing = null
	RBMAuthorChallenges.boxes_for_testing = []
	for id in [SECRET, "later_1", "later_2"]:
		RBMAuthorChallenges._raw.erase(id)
	RBMDeskFx.mode = ""
	TranslationServer.set_locale("ja")

# --- 15体のデータ ---------------------------------------------------------------

func test_every_boss_has_one_playable_challenge() -> void:
	var bosses: Array[String] = []
	var titles: Array[String] = []
	for id in RBMAuthorChallenges.ORDER:
		var e := RBMAuthorChallenges.entry(id)
		assert_false(e.is_empty(), id + " のファイルが読める")
		var d := RBMAuthorChallenges.draft(id)
		assert_true(d.is_playable(), id + " は遊べる")
		assert_eq(d.appearance_id, "appearance_" + id, id + " の見た目")
		assert_true(RBMDefinitionLoader.resolve(d.to_definition()).ok, id + " は戦闘に使える")
		assert_between(str(e.name).length(), 1, 20, id + " の名前の長さ")
		assert_true(e.party.size() >= 1, id + " の仲間")
		bosses.append(e.boss)
		titles.append(e.title)
	assert_eq(bosses.size(), 15)
	for appearance in RBMCreatorAppearanceCatalog.all():
		assert_has(bosses, str(appearance.id).trim_prefix("appearance_"), "どのボスにも挑戦状がある")
	for t in titles:
		assert_eq(titles.count(t), 1, "称号は全部ちがう: " + t)

func test_order_names_and_titles_are_the_decided_ones() -> void:
	assert_eq(RBMAuthorChallenges.ORDER.size(), DECIDED.size())
	for i in DECIDED.size():
		var id: String = DECIDED[i][0]
		var e := RBMAuthorChallenges.entry(id)
		assert_eq([RBMAuthorChallenges.ORDER[i], e.number, e.name, e.title], [id, i + 1, "裏・" + DECIDED[i][1], DECIDED[i][2]])
		assert_eq(str(RBMAuthorChallenges.raw(id).draft.author_name), "HAMAL")
	assert_eq(RBMAuthorChallenges.title("fleece", "ja"), "金羊毛の英雄")

## 勝ち方の記録（乱数の種と手順）のとおりに戦うと、本物の挑戦の戦闘で勝てる（＝とてつもなく難しいが、倒せる）。
func test_every_boss_can_be_beaten() -> void:
	var json := JSON.new()
	json.parse(FileAccess.get_file_as_string("res://tests/bossmaker/author_challenge_solutions.json"))
	for id in RBMAuthorChallenges.ORDER:
		var solution: Dictionary = json.data[id]
		var s := RBMChallengeSession.new(RBMAuthorChallenges.draft(id).to_definition(), int(solution.seed))
		for a in solution.actions:
			if s.battle.battle_over:
				break
			var parts := str(a).split(":")
			s.resolve_ally_action({"type": a} if parts.size() == 1 else {"type": "skill", "skill_id": parts[0], "target_id": int(parts[1])})
			while not s.battle.battle_over and not s.is_waiting_for_ally_action():
				s.advance()
		assert_true(s.battle.battle_over and s.battle.winner == "ally", id + " に勝てる")
		assert_eq(s.battle.is_awakened, RBMAuthorChallenges.draft(id).supports_awakening(), id + " は勝つまでに覚醒する")

## 覚醒できる姿のボスは必ず覚醒する（2026-12-26 のユーザーの指定）: 覚醒が設定してあり、味方の一番大きい一撃でも、
## 覚醒の条件より上の HP から倒し切れない（＝覚醒を飛ばして勝てない）。
func test_bosses_that_can_awaken_always_do() -> void:
	for id in RBMAuthorChallenges.ORDER:
		var d := RBMAuthorChallenges.draft(id)
		assert_eq(d.has_awakening(), d.supports_awakening(), id + " は覚醒できる姿なら覚醒が設定してある")
		if not d.has_awakening():
			continue
		var b := RBMChallengeSession.new(d.to_definition(), 1).battle
		assert_eq(b.awakening.conditions.size(), 1, id + " の条件は1つだけ")
		var c: Dictionary = b.awakening.conditions[0]
		if b.boss.never_downed:
			assert_true(str(c.type) == "turn_at_least" and int(c.turn) <= b.survive_turns, id + " は生き残る長さの中で覚醒する")
		else:
			assert_eq(str(c.type), "hp_at_most", id)
			assert_lt(_biggest_hit(b), floori(b.boss.max_hp * float(c.percent) / 100.0) + 1, id + " は一撃で覚醒を飛ばせない")

## 味方1人の1回の攻撃で出せる一番大きいダメージ（覚醒・攻撃力を上げる技・次の攻撃を強くする技を全部重ねた時）。
func _biggest_hit(b: RBMBattle) -> int:
	var best := 0
	for u: RBMUnit in b.party:
		var up := {"buff_atk_self": 1.0, "buff_next_attack": 1.0, "ally_awakening": 1.0}
		for k in u.skills:
			if up.has(str(k.effect)):
				up[str(k.effect)] = float(k.get("buff_multiplier", k.get("awakening_multiplier", 1.0)))
		for k in u.skills + [{"effect": "damage", "atk_multiplier": RBMConstants.NORMAL_ATTACK_ATK_MULTIPLIER, "attribute": "NEUTRAL"}]:
			if str(k.effect) in ["damage", "counter_stance"]:
				var attribute := RBMConstants.attribute_from_name(str(k.attribute))
				var weak := RBMConstants.attribute_multiplier_for_lists(attribute, b.boss.weak_attributes, b.boss.resist_attributes)
				best = maxi(best, RBMBattle.compute_damage_amount(u.atk * up.buff_atk_self * up.ally_awakening, float(k.atk_multiplier), weak, up.buff_next_attack, 1.0))
	return best

func test_all_words_have_english() -> void:
	TranslationServer.set_locale("en")
	for id in RBMAuthorChallenges.ORDER:
		var raw := RBMAuthorChallenges.raw(id)
		var words: Array = [raw.draft.boss_name, raw.draft.author_notes, raw.after]
		for skill in raw.draft.skills:
			words.append(skill.name)
		for w in words:
			assert_ne(RBMAuthorChallenges.text(w), str(w), "%s の英語がある: %s" % [id, w])
		assert_false(str(raw.title_en).is_empty(), id + " の英語の称号")
		assert_ne(str(raw.title_en), str(raw.title))
		var d := RBMAuthorChallenges.draft(id)
		assert_eq(d.boss_name, RBMAuthorChallenges.text(raw.draft.boss_name), "戦闘のボスの名前も英語")
		for i in d.skills.size():
			assert_eq(str(d.skills[i].name), RBMAuthorChallenges.text(raw.draft.skills[i].name), "技の名前も英語")
	for b in RBMAuthorChallenges.BOXES:
		assert_ne(RBMAuthorChallenges.text(b.letter), str(b.letter), "最後の手紙の英語")

# --- 手紙の行 -------------------------------------------------------------------

## 1行に入らない文は、言葉の切れ目で2行にする（1文字だけの行・空白で始まる行を作らない）。
func test_letters_break_lines_at_natural_places() -> void:
	var font := RBMDesktop.font_regular()
	for locale in ["ja", "en"]:
		TranslationServer.set_locale(locale)
		for id in RBMAuthorChallenges.ids():
			var e := RBMAuthorChallenges.entry(id)
			for text: String in [e.hint if e.side == "front" else e.story, e.after]:
				var lines := RBMAuthorLetter.lines(text, font, 24, 444.0)
				assert_between(lines.size(), 1, 4, "%s %s は4行まで: %s" % [locale, id, lines])
				assert_eq("".join(lines).replace(" ", ""), text.replace(" ", ""), "文は変わらない")
				for l in lines:
					assert_eq(l, l.strip_edges(), "空白で始まらない・終わらない: " + l)
					assert_gt(l.length(), 4, "短すぎる行を作らない: " + l)
					assert_true(font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x <= 444.0, "幅に入る: " + l)
	assert_eq(RBMAuthorLetter.lines("星の外に答えがあると信じて飛び立った。", font, 24, 444.0), PackedStringArray(["星の外に答えがあると", "信じて飛び立った。"]))
	assert_eq(RBMAuthorLetter.lines("短い文。もう1つ。", font, 24, 444.0), PackedStringArray(["短い文。", "もう1つ。"]))
	assert_eq(RBMAuthorLetter.lines("", font, 24, 444.0).size(), 0)

func test_every_letter_fits_in_every_language() -> void:
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		var entry := _entry()
		await wait_physics_frames(2)
		var view := entry.view()
		for beaten in [false, true]:
			if beaten:
				view.show_state(view.entries, RBMAuthorChallenges.ids(), "")
			for id in RBMAuthorChallenges.ids():
				view.select(id)
				for spec in [["AuthorBossName", 2], ["AuthorStory", 4], ["AuthorTitle", 1]]:
					var l := view.find_child(spec[0], true, false) as Label
					# 名前が2行に入らない時は、小さい字の3行（max_lines_visible も3になる）
					var most := maxi(int(spec[1]), l.max_lines_visible)
					assert_true(l.get_line_count() <= most, "%s %s %s は %d行まで: %s" % [locale, id, spec[0], most, l.text])
					assert_true(l.get_minimum_size().y <= l.size.y, "%s %s %s の高さ" % [locale, id, spec[0]])
					if spec[0] == "AuthorTitle":
						assert_true(l.get_minimum_size().x <= l.size.x, "%s %s の称号がリボンに入る" % [locale, id])

# --- 記録と称号 -----------------------------------------------------------------

func test_record_keeps_clears_and_title_per_account() -> void:
	var r := RBMAuthorRecord.new("76561198000000001")
	assert_true(r.mark_cleared("wolf", 9), "初めて倒した")
	assert_false(r.mark_cleared("wolf", 12), "2回目は初めてではない")
	assert_eq(int(r.data.cleared.wolf.turns), 9, "長いターンでは書き直さない")
	r.mark_cleared("wolf", 7)
	assert_eq(int(RBMAuthorRecord.new("76561198000000001").load_record().data.cleared.wolf.turns), 7, "短いターンは書き直す")
	assert_false(r.wear_title("dragon"), "倒していない称号はつけられない")
	assert_false(r.wear_title("fleece"), "全部倒すまで、特別な称号もつけられない")
	assert_true(r.wear_title("wolf"))
	var again := RBMAuthorRecord.new("76561198000000001").load_record()
	assert_eq(again.worn_title(), "wolf")
	assert_eq(again.cleared_ids(), ["wolf"] as Array[String])
	assert_true(RBMAuthorRecord.new("76561198000000002").load_record().cleared_ids().is_empty(), "ほかのアカウントには出ない")
	assert_true(again.wear_title(""), "はずせる")
	assert_eq(RBMAuthorRecord.new("76561198000000001").load_record().worn_title(), "")
	assert_false(r.mark_cleared("no_such_boss", 3))

## 手紙に書く「挑んだ回数」と「倒した日」。勝った後の回数は、何回目で初めて倒したか。
func test_record_counts_tries_and_keeps_the_day() -> void:
	var r := RBMAuthorRecord.new("tries")
	assert_eq(r.tries("wolf"), 0)
	for i in 3:
		r.begin_try("wolf")
	r.begin_try("no_such_boss")
	assert_eq(RBMAuthorRecord.new("tries").load_record().tries("wolf"), 3)
	assert_eq(r.cleared_at("wolf"), 0, "倒す前は日が無い")
	r.mark_cleared("wolf", 9)
	assert_eq(r.tries("wolf"), 3)
	assert_almost_eq(float(r.cleared_at("wolf")), Time.get_unix_time_from_system(), 5.0)
	var day := r.cleared_at("wolf")
	r.begin_try("wolf")
	r.mark_cleared("wolf", 7)
	var again := RBMAuthorRecord.new("tries").load_record()
	assert_eq([again.tries("wolf"), again.cleared_at("wolf")], [3, day], "倒した後にまた挑んでも、初めて倒した時のまま")
	assert_eq(again.data.tries.keys(), ["wolf"])
	for e in again.entries():
		assert_eq([e.tries, e.at], [3, day] if e.id == "wolf" else [0, 0])
	r.restore_cleared("dragon")
	assert_eq([r.is_cleared("dragon"), r.tries("dragon"), r.cleared_at("dragon")], [true, 0, 0], "Steam から戻した分は、回数も日もわからない")

func test_title_language_is_its_own_choice() -> void:
	var r := RBMAuthorRecord.new("lang")
	r.mark_cleared("dragon", 9)
	assert_eq(RBMAuthorChallenges.title("dragon", r.title_language()), "竜殺し", "選ぶ前は画面の言語と同じ")
	TranslationServer.set_locale("en")
	assert_eq(RBMAuthorChallenges.title("dragon", r.title_language()), "Dragonslayer")
	r.set_title_language("ja")
	r = RBMAuthorRecord.new("lang").load_record()
	assert_eq(RBMAuthorChallenges.title("dragon", r.title_language()), "竜殺し", "画面が英語でも、選んだ言語で出る")
	assert_eq(r.entries().filter(func(e): return e.id == "dragon")[0].title, "竜殺し", "手紙のリボンも同じ")
	r.set_title_language("zh")
	assert_eq(RBMAuthorRecord.new("lang").load_record().title_language(), "zh", "中国語も選べる（2027-01-02）")
	r.set_title_language("xx")
	assert_eq(RBMAuthorRecord.new("lang").load_record().title_language(), "")

func test_broken_record_file_is_put_aside() -> void:
	var r := RBMAuthorRecord.new("76561198000000001")
	r.mark_cleared("wolf", 9)
	var f := FileAccess.open(r.path(), FileAccess.WRITE)
	f.store_string("{ こわれた")
	f.close()
	assert_true(RBMAuthorRecord.new("76561198000000001").load_record().cleared_ids().is_empty())
	assert_true(r.mark_cleared("wolf", 9), "また記録できる")

## 手で書きかえた・古い版の記録でも止まらず、読める分だけ使う。
func test_record_with_wrong_values_is_read_safely() -> void:
	var r := RBMAuthorRecord.new("odd")
	r.mark_cleared("wolf", 9)
	var f := FileAccess.open(r.path(), FileAccess.WRITE)
	f.store_string(JSON.stringify({"format": RBMAuthorRecord.FORMAT, "tries": {"wolf": "x", "slime": -4, "ghost": 2.0, "nobody": 5},
		"cleared": {"wolf": {"at": "きのう", "turns": null}, "slime": 3, "nobody": {"at": 1}}, "title": 7, "title_language": [], "boxes_seen": {"a": 1}, "secret_seen": "yes"}))
	f.close()
	r = RBMAuthorRecord.new("odd").load_record()
	assert_eq(r.cleared_ids(), ["wolf"] as Array[String])
	assert_eq([r.tries("wolf"), r.cleared_at("wolf"), r.tries("ghost"), r.tries("slime"), r.worn_title(), r.title_language(), r.box_waiting()], [0, 0, 2, 0, "", "", ""])
	assert_eq(r.entries().size(), 30)

class FakeSteam:
	extends RefCounted
	var known := {}
	var set_names: Array[String] = []
	var stored := 0
	func getAchievement(n: String) -> Dictionary:
		return {"ret": known.has(n), "achieved": known.get(n, false)}
	func setAchievement(n: String) -> bool:
		known[n] = true
		set_names.append(n)
		return true
	func storeStats() -> bool:
		stored += 1
		return true

func test_steam_achievements_follow_the_clears() -> void:
	var steam := FakeSteam.new()
	RBMAuthorAchievements.steam_for_testing = steam
	var cleared: Array[String] = ["slime", "wolf"]
	assert_true(RBMAuthorAchievements.sync(cleared, true).is_empty(), "Steamworks にまだ作っていない間は何もしない")
	assert_eq(steam.stored, 0)
	steam.known = {"AUTHOR_SLIME": false, "AUTHOR_WOLF": true, "AUTHOR_ALL": false}
	assert_true(RBMAuthorAchievements.sync(cleared, false).is_empty(), "Steam につながっていない")
	assert_eq(RBMAuthorAchievements.sync(cleared, true), PackedStringArray(["AUTHOR_SLIME"]), "まだの物だけ解除する")
	assert_eq(steam.stored, 1)
	RBMAuthorAchievements.sync(cleared, true)
	assert_eq(steam.stored, 1, "全部済んでいれば送らない")
	RBMAuthorAchievements.sync(RBMAuthorChallenges.ORDER, true)
	assert_true(bool(steam.known.AUTHOR_ALL), "15個全部で AUTHOR_ALL")

## 別のパソコンで倒した分は、Steam の実績から記録に戻る。まだ解除していない物は、開いた時に解除される。
func test_opening_the_page_restores_titles_from_steam() -> void:
	var steam := FakeSteam.new()
	steam.known = {"AUTHOR_DRAGON": true, "AUTHOR_SLIME": false}
	RBMAuthorAchievements.steam_for_testing = steam
	var r := RBMAuthorRecord.new("76561198000000001")
	r.mark_cleared("slime", 9)
	var entry := RBMAuthorChallengeEntry.new()
	entry.account_source = func() -> String: return "76561198000000001"
	entry.steam_online = func() -> bool: return true
	add_child_autoqfree(entry)
	entry.enter()
	assert_eq(entry.record().cleared_ids(), ["slime", "dragon"] as Array[String])
	assert_eq(entry.view().cleared, ["slime", "dragon"] as Array[String])
	assert_true(bool(steam.known.AUTHOR_SLIME))

# --- 画面の流れ -----------------------------------------------------------------

func _entry() -> RBMAuthorChallengeEntry:
	var entry := RBMAuthorChallengeEntry.new()
	entry.set_anchors_preset(Control.PRESET_FULL_RECT)
	entry.account_source = func() -> String: return "flow"
	add_child_autoqfree(entry)
	entry.enter()
	return entry

## 表の15通を全部倒して、裏の箱が開いている記録にする（表の最後の手紙と、箱が出てくる所はもう見た）。
func _open_the_back(account := "flow") -> RBMAuthorRecord:
	var r := RBMAuthorRecord.new(account)
	for id in FRONT:
		r.mark_cleared(id, 9)
	r.mark_box_seen("silver")
	r.mark_box_opened("fleece")
	return r

func _press(host: Node, button: String) -> void:
	(host.find_child(button, true, false) as Button).pressed.emit()

func _button(host: Node, button: String) -> Button:
	return host.find_child(button, true, false) as Button

## 「会員証の箱」の1枚に書いてある称号
func _card_title(host: Node, id: String) -> String:
	return str(host.find_child("TitleChoice_" + id, true, false).get("title"))

func _word(host: Node, label: String) -> String:
	return (host.find_child(label, true, false) as Label).text

## 選んでいるボスに挑んで、勝って戻る（演出なしの時）。
func _win(entry: RBMAuthorChallengeEntry) -> void:
	_press(entry.view(), "AuthorChallengeButton")
	entry.battle_view().challenge_won.emit()
	entry.battle_view().returned_to_list.emit()

## 称号をもらう場面で、選ぶのを待っている演出（無ければ null）。
func _award(entry: RBMAuthorChallengeEntry) -> RBMTitleAwardFx:
	var fx := entry.fx() as RBMTitleAwardFx
	return fx if fx != null and fx.is_waiting() else null

func test_choose_fight_win_and_wear_the_title() -> void:
	_open_the_back()
	var entry := _entry()
	var view := entry.view()
	await wait_physics_frames(2)
	assert_eq(view.selected, ID_FIRST, "まだ倒していない最初の1本")
	view.select("wolf")
	assert_eq(_word(view, "AuthorBossName"), "裏・銀狼")
	assert_string_contains(_word(view, "AuthorStory"), "群れはもういません。")
	assert_false(_button(view, "AuthorWearTitleButton").visible, "倒すまでは称号をつけられない")
	_press(view, "AuthorChallengeButton")
	var battle := entry.battle_view()
	assert_true(battle.visible)
	assert_false(view.visible)
	assert_eq(battle.session.battle.boss.display_name, "裏・銀狼")
	assert_eq(_button(battle, "ReturnToListButton").text, "挑戦状へもどる")
	# 負けて戻っても、何ももらえない（挑んだ回数だけ増える）
	battle.returned_to_list.emit()
	assert_true(view.visible)
	assert_eq(entry.record().cleared_ids(), FRONT)
	assert_null(entry.fx())
	assert_eq(int(view.letter.entry.tries), 1)
	# 勝って戻る
	_win(entry)
	assert_true(entry.record().is_cleared("wolf"))
	var award := _award(entry)
	assert_not_null(award)
	assert_eq(award.title_id, "wolf")
	assert_string_contains(_word(view, "AuthorStory"), "遠吠えがやみました。", "物語の続きに替わる")
	assert_eq([int(view.letter.entry.tries), view.counts()], [2, Vector2i(1, 15)])
	# つけると、黒と金の会員証になったアカウントのページが開く
	_press(award, "AwardWearButton")
	assert_eq(entry.record().worn_title(), "wolf")
	var page := entry.account_page()
	assert_not_null(page)
	assert_true(page.is_visible_in_tree())
	assert_true(page.profile_card() is RBMBlackCard)
	assert_false(view.visible)
	page.closed.emit()
	await wait_process_frames(2)
	assert_null(entry.account_page())
	assert_true(view.visible)
	assert_eq(view.selected, "wolf")
	assert_true(_button(view, "AuthorWearTitleButton").disabled, "つけている称号")
	# 2回目に勝っても、もう聞かない
	_win(entry)
	assert_null(entry.fx())
	assert_true(view.visible)

func test_the_title_can_wait() -> void:
	_open_the_back()
	var entry := _entry()
	_win(entry)
	_press(_award(entry), "AwardLaterButton")
	assert_null(entry.fx())
	assert_null(entry.account_page())
	assert_true(entry.view().visible)
	assert_eq(entry.record().worn_title(), "", "つけるまでは、つかない")
	_press(entry.view(), "AuthorWearTitleButton")
	assert_eq(entry.record().worn_title(), ID_FIRST, "手紙のボタンで、いつでもつけられる")
	assert_true(_button(entry.view(), "AuthorWearTitleButton").disabled)

## 15個全部倒すと、最後の手紙と特別な称号が届く（1回だけ）。
func test_beating_all_fifteen_gives_the_special_title() -> void:
	var r := _open_the_back()
	for id in RBMAuthorChallenges.ORDER.slice(0, 14):
		r.mark_cleared(id, 9)
	var entry := _entry()
	assert_eq(entry.view().selected, "dragon")
	_win(entry)
	assert_eq(_award(entry).title_id, "dragon", "先に竜の称号")
	_press(_award(entry), "AwardLaterButton")
	var special := _award(entry)
	assert_not_null(special)
	assert_eq(special.title_id, "fleece")
	_press(special, "AwardWearButton")
	assert_eq(entry.record().worn_title(), "fleece")
	entry.account_page().closed.emit()
	await wait_process_frames(2)
	assert_null(entry.fx())
	assert_eq(RBMAuthorChallenges.title_boss("fleece"), "", "会員証にはボスではなく HAMAL の印")
	# もう一度開いても、もう届かない。ゲームを閉じて見なかった時は、次に開いた時に届く
	assert_null(_entry().fx())
	var other := RBMAuthorRecord.new("flow").load_record()
	other.data.boxes_seen = ["silver"]
	other._save()
	assert_eq(_award(_entry()).title_id, "fleece")

## 演出のある時も、同じ順で同じ結果になる: 封筒 → 手紙（クリックまで待つ）→ 箱 → 判子と燃える手紙（クリックまで待つ）→ 称号。
func test_the_motions_wait_for_the_player_and_lead_to_the_same_result() -> void:
	RBMDeskFx.mode = "on"
	var game := RBMGameRoot.new()
	add_child_autoqfree(game)
	await wait_process_frames(3)
	_open_the_back()
	var entry := game.author_entry
	entry.account_source = func() -> String: return "flow"
	_press(game, "AuthorChallengeOpenButton")
	var letter := entry.fx() as RBMLetterOpenFx
	assert_not_null(letter)
	assert_false(letter.is_waiting())
	assert_null(entry.battle_view(), "戦闘の画面は、手紙が開いてから用意する")
	letter.skip()
	assert_true(letter.is_waiting(), "クリックで、手紙が開いた所まで進む")
	assert_not_null(entry.battle_view())
	letter.skip()
	assert_true(letter.is_waiting(), "続けて押しても、読む前にはしまわれない")
	letter.jump(letter.frame + RBMDeskFx.SKIP_FROM + 1.0)
	letter.skip()
	assert_true(letter.is_playing() and not letter.is_waiting(), "手紙をクリックすると次へ")
	letter.jump(letter.frame + RBMDeskFx.SKIP_FROM + 1.0)
	letter.skip()
	assert_null(entry.fx())
	var view := entry.view()
	assert_true(view.is_visible_in_tree())
	assert_eq([view.offset_transform_position, view.letter.modulate], [Vector2.ZERO, Color.WHITE], "動かした物は元の場所")
	_win(entry)
	var burn := entry.fx() as RBMLetterBurnFx
	assert_not_null(burn)
	assert_string_contains(_word(view, "AuthorStory"), "どの冒険でも", "燃えるまでは、倒す前の手紙")
	assert_eq(view.shown_box(), "fleece")
	assert_eq(view.counts(), Vector2i(0, 15))
	burn.skip()
	assert_true(burn.is_waiting())
	assert_string_contains(_word(view, "AuthorStory"), RBMAuthorChallenges.entry(ID_FIRST).after.left(8))
	assert_eq(view.counts(), Vector2i(1, 15))
	burn.jump(burn.frame + RBMDeskFx.SKIP_FROM + 1.0)
	burn.skip()
	var award := entry.fx() as RBMTitleAwardFx
	assert_not_null(award)
	assert_null(_award(entry), "会員証が上がってくるまでは選べない")
	award.skip()
	assert_not_null(_award(entry))
	_press(award, "AwardWearButton")
	assert_eq(entry.record().worn_title(), ID_FIRST, "押した時に保存する")
	assert_true(award.is_playing())
	award.jump(award.frame + RBMDeskFx.SKIP_FROM + 1.0)
	award.skip()
	assert_null(entry.fx())
	assert_true(entry.account_page().is_visible_in_tree())
	entry.account_page().closed.emit()
	await wait_process_frames(2)
	assert_true(view.is_visible_in_tree())
	entry.leave()

func test_home_has_the_letter_only_in_the_full_game() -> void:
	for demo in [false, true]:
		RBMEdition.set_demo_for_testing(demo)
		var game := RBMGameRoot.new()
		add_child_autoqfree(game)
		await wait_physics_frames(2)
		var button := _button(game, "AuthorChallengeOpenButton")
		assert_eq(button != null, not demo, "体験版=%s" % demo)
		if button != null:
			button.pressed.emit()
			assert_true(game.author_entry.visible)
			assert_false(game.challenge_entry.visible)
			assert_eq(game.menu_bgm_track(), "challenge")
			game.author_entry.leave()
			assert_false(game.author_entry.visible)

# --- 箱を足した時（アップデートで第2弾などを入れる仕組み） -------------------------------

func _add_second_box() -> void:
	for id in ["later_1", "later_2"]:
		var made := RBMAuthorChallenges.raw("dragon").duplicate(true)
		made.title = "称号 " + id
		made.title_en = "Title " + id
		made.draft.boss_name = "第2弾 " + id
		RBMAuthorChallenges._raw[id] = made
	RBMAuthorChallenges.boxes_for_testing = [RBMAuthorChallenges.BOXES[1].merged({"needs": ""}, true),
		{"id": "second", "side": "back", "needs": "", "ids": ["later_1", "later_2"], "title": "第2弾の英雄", "title_en": "Second Hero", "letter": "第2弾の手紙。"}]

func test_a_second_box_can_be_added_later() -> void:
	assert_null(_button(_entry().view(), "AuthorBox_second"), "足す前は無い")
	_add_second_box()
	assert_eq(RBMAuthorChallenges.entries().size(), 17)
	assert_eq([RBMAuthorChallenges.number("later_1"), RBMAuthorChallenges.number("later_2")], [1, 2], "番号は箱の中の番号")
	var entry := _entry()
	var view := entry.view()
	assert_eq(view.selected, ID_FIRST)
	_press(view, "AuthorBox_second")
	assert_eq([view.selected, view.counts()], ["later_1", Vector2i(0, 2)])
	assert_true(_button(view, "AuthorSlot_later_2").visible)
	assert_false(_button(view, "AuthorSlot_slime").is_visible_in_tree())
	# 2つ目の箱だけ全部倒すと、その箱の特別な称号
	var steam := FakeSteam.new()
	steam.known = {"AUTHOR_ALL": false, "AUTHOR_ALL_SECOND": false}
	RBMAuthorAchievements.steam_for_testing = steam
	entry.steam_online = func() -> bool: return true
	_win(entry)
	_press(_award(entry), "AwardLaterButton")
	assert_null(entry.fx(), "あと1つ残っている")
	view.select("later_2")
	_win(entry)
	_press(_award(entry), "AwardLaterButton")
	assert_eq(_award(entry).title_id, "second")
	_press(_award(entry), "AwardLaterButton")
	assert_eq(steam.set_names, ["AUTHOR_ALL_SECOND"] as Array[String])
	assert_eq(entry.record().owned_titles(), ["later_1", "later_2", "second"] as Array[String])
	_press(view, "AuthorBox_fleece")
	assert_eq([view.selected, view.counts()], [ID_FIRST, Vector2i(0, 15)])
	# 会員証の箱も、箱ごとに見られる
	var box := RBMTitleBox.create(entry.record().owned_titles(), "second", "ja")
	add_child_autoqfree(box)
	assert_eq(_card_title(box, "second"), "第2弾の英雄")
	assert_null(_button(box, "TitleChoice_slime"))
	_press(box, "TitleBoxSide0")
	assert_true(_button(box, "TitleChoice_slime").disabled)
	assert_null(_button(box, "TitleChoice_second"))

# --- 裏ボスの仕組み（2026-12-25。中身はまだ無い） ---------------------------------

## 裏ボスの中身を入れたことにする（竜の挑戦状を借りる）。
func _put_secret() -> void:
	var fake := RBMAuthorChallenges.raw("dragon").duplicate(true)
	fake.title = "裏の称号"
	fake.draft.boss_name = "HAMAL"
	RBMAuthorChallenges._raw[SECRET] = fake

## 表と裏を全部倒した記録を作る（最後の手紙はもう見た）。
func _beat_all(account: String) -> void:
	var r := _open_the_back(account)
	for id in RBMAuthorChallenges.ORDER:
		r.mark_cleared(id, 9)
	r.mark_box_seen("fleece")

func test_secret_boss_is_nowhere_until_its_file_exists() -> void:
	if FileAccess.file_exists(RBMAuthorChallenges.DIR + SECRET + ".json"):
		pass_test("裏ボスの中身が入った")
		return
	_beat_all("flow")
	assert_false(RBMAuthorChallenges.has(SECRET))
	assert_eq(RBMAuthorChallenges.number(SECRET), 0)
	assert_eq(RBMAuthorChallenges.entries(RBMAuthorChallenges.ids()).size(), 30)
	assert_false(RBMAuthorRecord.new("flow").mark_cleared(SECRET, 5), "無い挑戦状は記録しない")
	var view := _entry().view()
	assert_eq(view.selected, "dragon", "全部倒していれば最後の1本")
	assert_eq(view.counts(), Vector2i(15, 15))
	assert_false(_button(view, "AuthorUnderButton").visible)
	assert_true(_button(view, "AuthorSlot_slime").visible)

func test_secret_boss_opens_after_all_fifteen() -> void:
	_put_secret()
	var fourteen := RBMAuthorChallenges.ORDER.slice(0, 14) as Array[String]
	assert_eq(RBMAuthorChallenges.entries().size(), 30)
	assert_eq(RBMAuthorChallenges.entries(FRONT + fourteen).size(), 30, "1つでも残っていれば出ない")
	assert_eq(RBMAuthorChallenges.entries(RBMAuthorChallenges.ORDER).size(), 30, "表が残っていても出ない")
	assert_true(RBMAuthorChallenges.entries(FRONT + RBMAuthorChallenges.ORDER)[30].secret)
	var r := _open_the_back()
	for id in fourteen:
		r.mark_cleared(id, 9)
	var entry := _entry()
	var view := entry.view()
	var under := _button(view, "AuthorUnderButton")
	assert_eq(view.selected, "dragon")
	assert_false(under.visible)
	# 15個目を倒して戻り、竜の称号・特別な称号の順にもらうと、裏ボスがあらわれる
	_win(entry)
	assert_eq(view.selected, "dragon", "先に竜の称号をもらう")
	_press(_award(entry), "AwardLaterButton")
	assert_eq([_award(entry).title_id, view.selected], ["fleece", "dragon"])
	_press(_award(entry), "AwardLaterButton")
	await wait_process_frames(2)
	assert_null(entry.fx())
	assert_eq(view.selected, SECRET)
	assert_eq(get_viewport().gui_get_focus_owner(), view.find_child("AuthorSlot_hamal", true, false), "キー操作の選択も裏ボスへ移る")
	assert_eq(view.counts(), Vector2i(15, 15), "15個の数には入らない")
	assert_true(_button(view, "AuthorSlot_hamal").visible)
	assert_false(_button(view, "AuthorSlot_dragon").visible, "箱の底には裏ボスだけ")
	# 箱と行き来できる
	under.pressed.emit()
	assert_eq(view.selected, "dragon")
	assert_true(_button(view, "AuthorSlot_dragon").visible)
	assert_false(_button(view, "AuthorSlot_hamal").visible)
	under.pressed.emit()
	assert_eq(view.selected, SECRET)
	# 倒すと称号をもらえる
	_press(view, "AuthorChallengeButton")
	assert_eq(entry.battle_view().session.battle.boss.display_name, "HAMAL")
	entry.battle_view().challenge_won.emit()
	entry.battle_view().returned_to_list.emit()
	assert_true(entry.record().is_cleared(SECRET))
	assert_eq(_award(entry).title_id, SECRET)
	assert_eq(RBMAuthorChallenges.title(SECRET, "ja"), "裏の称号")
	_press(_award(entry), "AwardLaterButton")
	assert_eq(view.counts(), Vector2i(15, 15))
	# あらわれる場面は1回だけ
	assert_false(RBMAuthorRecord.new("flow").load_record().secret_waiting())

## 先に15個を全部倒した人には、裏ボスが入った後、次に画面を開いた時にあらわれる。
func test_secret_boss_added_later_appears_once() -> void:
	_beat_all("flow")
	_put_secret()
	assert_eq(_entry().view().selected, SECRET)
	assert_eq(_entry().view().selected, "dragon", "2回目からは箱から")

func test_secret_boss_has_its_own_achievement_and_title() -> void:
	_put_secret()
	var steam := FakeSteam.new()
	RBMAuthorAchievements.steam_for_testing = steam
	steam.known = {"AUTHOR_ALL": false, "AUTHOR_HAMAL": false}
	var no_slime := (RBMAuthorChallenges.ORDER.slice(1) as Array[String]) + ([SECRET] as Array[String])
	assert_eq(RBMAuthorAchievements.sync(no_slime, true), PackedStringArray(["AUTHOR_HAMAL"]), "裏ボスは15個の数に入れない")
	assert_false(bool(steam.known.AUTHOR_ALL))
	var page := await _page({"title": "", "titles": RBMAuthorChallenges.owned_titles(RBMAuthorChallenges.ORDER)})
	page.open_title_picker()
	assert_null(page.find_child("TitleChoice_hamal", true, false), "倒すまでは、あることも見せない")
	page.close_title_picker()
	await wait_process_frames(2)
	page = await _page({"title": SECRET, "titles": RBMAuthorChallenges.owned_titles(RBMAuthorChallenges.ids())})
	page.open_title_picker()
	var choice := _button(page, "TitleChoice_hamal")
	assert_eq(_card_title(page, SECRET), "裏の称号")
	for b in choice.get_parent().find_children("Title*", "Button", true, false):
		if b != choice:
			assert_false((b as Button).get_global_rect().intersects(choice.get_global_rect()), "ほかのボタンに重ならない: " + b.name)

# --- アカウントページの会員証 --------------------------------------------------------

func _page(values: Dictionary) -> RBMAccountPage:
	var page := RBMAccountPage.new()
	values.since_unix = 1764900000
	page.data_source = func() -> Dictionary: return values.duplicate()
	add_child_autoqfree(page)
	page.open()
	await wait_physics_frames(2)
	return page

func test_account_page_shows_and_changes_the_title() -> void:
	var page := await _page({"title": "wolf", "titles": ["slime", "wolf"] as Array[String]})
	assert_true(page.profile_card() is RBMBlackCard, "称号をつけると、黒と金の会員証")
	assert_eq((page.find_child("CardTitle", true, false) as RBMMetalText).text, "銀狼狩り")
	watch_signals(page)
	page.open_title_picker()
	var picker := page.find_child("TitlePicker", true, false)
	var dragon := _button(picker, "TitleChoice_dragon")
	assert_true(dragon.disabled, "持っていない称号は選べない")
	assert_eq([_card_title(picker, "dragon"), dragon.tooltip_text], ["？？？", "？？？"], "持っていない称号の名前は出さない")
	assert_true(_button(picker, "TitleChoice_fleece").disabled)
	assert_eq(_button(picker, "TitleWearButton").text, "はずす", "つけている称号を選んでいる間")
	_press(picker, "TitleChoice_slime")
	assert_signal_not_emitted(page, "title_chosen", "カードは選ぶだけ")
	assert_eq(_word(picker, "TitleProof"), "裏・はじまりのスライムを倒した証")
	assert_eq(_button(picker, "TitleWearButton").text, "会員証につける")
	_press(picker, "TitleWearButton")
	assert_signal_emitted_with_parameters(page, "title_chosen", ["slime"])
	assert_eq((page.find_child("CardTitle", true, false) as RBMMetalText).text, "はじまり")
	page.open_title_picker()
	_press(page, "TitleWearButton")
	assert_signal_emitted_with_parameters(page, "title_chosen", [""])
	assert_false(page.profile_card() is RBMBlackCard, "はずすと、前からの会員証")

func test_title_language_is_chosen_in_the_box() -> void:
	var page := await _page({"title": "dragon", "titles": ["dragon"] as Array[String]})
	watch_signals(page)
	page.open_title_picker()
	_press(page, "TitleLanguage_en")
	assert_signal_emitted_with_parameters(page, "title_language_chosen", ["en"])
	assert_eq(_card_title(page, "dragon"), "Dragonslayer")
	page.close_title_picker()
	await wait_process_frames(2)
	assert_eq((page.find_child("CardTitle", true, false) as RBMMetalText).text, "Dragonslayer", "画面は日本語のまま、称号だけ英語")
	assert_eq(_button(page, "ChangeTitleButton").text, "称号を変える")

func test_account_page_without_titles_is_unchanged() -> void:
	var page := await _page({})
	assert_false(page.profile_card() is RBMBlackCard)
	assert_null(page.find_child("ChangeTitleButton", true, false))
	page = await _page({"title": "", "titles": ["slime"] as Array[String]})
	assert_false(page.profile_card() is RBMBlackCard, "つけていなければ、前からの会員証")
	assert_not_null(page.find_child("ChangeTitleButton", true, false), "持っていれば選べる")

func test_every_title_fits_on_the_card() -> void:
	for id in RBMAuthorChallenges.ids() + (["silver", "fleece"] as Array[String]):
		for language in ["ja", "en", "zh"]:
			var card := RBMBlackCard.create({}, id, language)
			add_child_autoqfree(card)
			var title := card.find_child("CardTitle", true, false) as RBMMetalText
			assert_eq([title.text, title.times], [RBMAuthorChallenges.title(id, language), 2], "%s %s は大きい字のまま、切れずに入る" % [language, id])
			assert_true(title.dots().x <= RBMBlackCard.TITLE_ROOM)

func test_author_cassette_has_its_own_shell() -> void:
	for size in [100, 75, 60, 50, 36, 26]:
		var c := RBMCassette.new().setup("dragon", "終焉の黒竜王", "AUTHOR", size) as RBMCassette
		add_child_autoqfree(c)
		assert_eq(c.mode, "AUTHOR")
		assert_true(c.cart_texture() != null and c.cart_texture().resource_path.contains("cart_f_a_%d" % size), "大きさ %d の金のカセット" % size)
