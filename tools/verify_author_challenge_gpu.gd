extends RefCounted
## HAMALからの挑戦状（2026-12-25、src/bossmaker/author/）の実画面の確認。本物の RBMGameRoot を起動し、本物のクリックとキーで動かす。
##   --part=play（既定）: ホーム → 封筒と手紙 → 箱の画面 → カセットを選ぶ → テレビで挑戦状が燃える → 戦闘 → 勝つ → 終わりの演出
##                        → 判子・手紙が燃えて続きが出る → 称号 → つける → アカウントのページ → 会員証の箱 → ホーム
##   --part=pages:        15本の手紙（倒す前・後）と、字が枠に収まるか
##   --part=cards:        黒と金の会員証（全部の称号・長い名前・大きい数）と会員証の箱（0個・途中・全部、日本語と英語の称号）
##   --part=last:         15本目を倒した時の、最後の手紙と特別な称号
##   --part=perf:         撮らずに、演出ごとの1コマの時間を測る（play と同じ道のり）
## --side=front（既定。表の15通・銀の称号・ヒント）か back（表を全部倒した後の、裏の15通・金の称号・物語）。2027-01-02 から箱が2つ
## 演出は時間をゆっくりにして（Engine.time_scale）、決まった時刻の絵を撮る。戦闘は早く終わらせるため、始まった後にボスのHPを1にする（この道具の中だけ）。
## 保存先は出力フォルダの中だけ。通信・Steam には触れない。
## 起動: Godot --path . res://tools/gpu_runner.tscn -- --tool=res://tools/verify_author_challenge_gpu.gd --output=<dir>
##   [--locale=ja|en]（既定 ja） [--size=1920x1080]（既定 1280x720） [--part=…] [--side=front|back] [--boss=front_dragon]（play・perf で挑戦する1本）

const SLOW := 0.3
const BoxUnlock := preload("res://src/bossmaker/author/fx/rbm_box_unlock_fx.gd")

var _gpu_verification_completed := false
var tree: SceneTree
var out := ""
var locale := "ja"
var part := "play"
var side := "front"
var boss := ""
var checks: Array = []
var game: RBMGameRoot
var entry: RBMAuthorChallengeEntry
var _saving: Array = []
## 測っている区間の名前と、その区間の1コマごとの時間（ミリ秒）
var _phase := ""
var _times: Dictionary = {}
## 25ms を超えたコマ（重い所を探すため）
var _slow: Array[String] = []
var _last := 0

func _check(name: String, ok: bool, detail: Variant = "") -> void:
	checks.append({"name": name, "ok": ok, "detail": str(detail)})
	print("CHECK ", "OK  " if ok else "FAIL", " ", locale, " ", name, " ", detail)

func _frames(n: int) -> void:
	for i in n:
		await tree.process_frame

func _wait(sec: float) -> void:
	await tree.create_timer(sec).timeout

## 条件がそろうまで待つ（sec 秒まで）。
func _until(condition: Callable, sec: float) -> bool:
	var limit := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < limit:
		if condition.call():
			return true
		await tree.process_frame
	return false

func _shot(tag: String) -> void:
	if part == "perf":
		return
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(out.path_join("%s_%s.png" % [locale, tag]))

## 演出をゆっくり流して、marks の時刻（now が返す値）の絵を撮る。
func _film(tag: String, now: Callable, marks: Array, limit := 90.0) -> void:
	if part == "perf":
		await _until(func(): return now.call() >= marks[-1], limit)
		return
	Engine.time_scale = SLOW
	var until := Time.get_ticks_msec() + int(limit * 1000.0)
	for m: float in marks:
		while now.call() < m and Time.get_ticks_msec() < until:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		_saving.append([out.path_join("%s_%s_%s.png" % [locale, tag, ("%07.2f" % m).replace(".", "_")]), tree.root.get_texture().get_image()])
	Engine.time_scale = 1.0
	for s: Array in _saving:
		(s[1] as Image).save_png(s[0])
	_saving.clear()

func _key(keycode: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = keycode
		e.physical_keycode = keycode
		e.pressed = pressed
		Input.parse_input_event(e)
		await _frames(2)

func _click_at(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = tree.root.get_final_transform() * at
	move.global_position = move.position
	Input.parse_input_event(move)
	await _frames(2)
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = move.position
		e.global_position = move.position
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		Input.parse_input_event(e)
		await _frames(1 if pressed else 2)

func _click(c: Control) -> void:
	await _click_at(c.get_global_rect().get_center())

func _find(node_name: String) -> Control:
	return game.find_child(node_name, true, false) as Control

func _title_card(id: String) -> Button:
	return _find("TitleChoice_" + id) as Button

## 今の演出の時刻（コマ）。演出が無ければ、とても大きい値。
func _fx_frame() -> float:
	return entry.fx().frame if entry.fx() != null else 99999.0

func _waiting(kind: Variant) -> bool:
	return is_instance_of(entry.fx(), kind) and entry.fx().is_waiting()

func _measure() -> void:
	var now := Time.get_ticks_usec()
	if not _phase.is_empty() and _last > 0:
		if not _times.has(_phase):
			_times[_phase] = []
		var ms := (now - _last) / 1000.0
		(_times[_phase] as Array).append(ms)
		if ms > 25.0:
			_slow.append("%s の %d コマ目（演出の %.1f）= %.1fms" % [_phase, (_times[_phase] as Array).size(), _fx_frame(), ms])
	_last = now

func run_gpu_verification(scene_tree: SceneTree, directory: String) -> int:
	tree = scene_tree
	out = directory
	var size := Vector2i(1280, 720)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--locale="):
			locale = a.trim_prefix("--locale=")
		elif a.begins_with("--part="):
			part = a.trim_prefix("--part=")
		elif a.begins_with("--boss="):
			boss = a.trim_prefix("--boss=")
		elif a.begins_with("--side="):
			side = a.trim_prefix("--side=")
		elif a.begins_with("--size="):
			var p := a.trim_prefix("--size=").split("x")
			size = Vector2i(int(p[0]), int(p[1]))
	if boss.is_empty():
		boss = _ids()[0]
	side = "front" if boss.begins_with("front_") else "back"
	DirAccess.make_dir_recursive_absolute(out)
	tree.root.mode = Window.MODE_WINDOWED
	tree.root.borderless = true
	tree.root.size = size
	tree.root.content_scale_size = Vector2i(1280, 720)
	tree.root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var stages := out.path_join("save_%s_%d" % [locale, Time.get_ticks_usec()]).path_join("stages")
	DirAccess.make_dir_recursive_absolute(stages)
	RBMLocalStageRepository.set_stages_dir_for_testing(stages)
	game = RBMGameRoot.new()
	tree.root.add_child(game)
	await _frames(12)
	TranslationServer.set_locale(locale)
	game._on_locale_changed(locale) # 言語のボタンと同じ道（設定ファイルには書かない）
	await _frames(6)
	var start := _find("StartButton") as Button
	if start != null and start.is_visible_in_tree():
		await _click(start)
	var launcher := game.get("_title_boot_launcher") as Control
	await _until(func(): return not is_instance_valid(launcher) or not launcher.is_visible_in_tree(), 12.0)
	await _wait(0.6)
	entry = game.author_entry
	if side == "back":
		for id in RBMAuthorChallenges.FRONT_ORDER:
			entry.record().mark_cleared(id, 9)
		entry.record().mark_box_seen("silver")
		entry.record().mark_box_opened("fleece")
	tree.process_frame.connect(_measure)
	match part:
		"pages": await _pages()
		"cards": await _cards()
		"last": await _last_letter()
		_: await _play()
	for name: String in _times:
		var list: Array = _times[name]
		if part != "perf" or list.is_empty():
			continue
		var total := 0.0
		for t: float in list:
			total += t
		print("PERF %s コマ=%d 平均=%.1fms 最悪=%.1fms 20ms超=%d 33ms超=%d" % [name, list.size(), total / list.size(), list.max(),
			list.filter(func(t): return t > 20.0).size(), list.filter(func(t): return t > 33.4).size()])
	for s in _slow:
		if part == "perf":
			print("SLOW ", s)
	var bad := checks.filter(func(c): return not c.ok).size()
	print("AUTHOR_GPU_DONE %s %s checks=%d failed=%d" % [locale, part, checks.size(), bad])
	_gpu_verification_completed = true
	return 0 if bad == 0 else 1

## この回で見る箱の15通
func _ids() -> Array[String]:
	return RBMAuthorChallenges.FRONT_ORDER if side == "front" else RBMAuthorChallenges.ORDER

## 封筒 → 手紙 → 箱の画面。
func _open_box() -> void:
	var letter := _find("AuthorChallengeOpenButton") as Button
	_check("ホームに挑戦状のアイコン", letter != null and letter.is_visible_in_tree(), letter.text if letter != null else "")
	await _shot("00_home")
	_phase = "1_封筒と手紙"
	await _click(letter)
	_check("封筒が届く演出が始まる", entry.fx() is RBMLetterOpenFx)
	await _film("01_open", _fx_frame, [1, 5, 9, 13, 17, 21, 24, 30, 33.5, 35, 38, 42, 46, 50, 54, 58, 62, 66, 70, 74, 78, 82, 86, 88, 109, 125])
	await _until(_waiting.bind(RBMLetterOpenFx), 6.0)
	_check("手紙が開いて、クリックを待つ", _waiting(RBMLetterOpenFx))
	_phase = ""
	await _wait(0.4)
	var at := entry.fx().frame
	_phase = "2_箱が開く"
	await _click_at(Vector2(640, 400))
	await _film("02_box", func(): return _fx_frame() - at, [2, 6, 10, 14, 18, 22, 26, 30, 34, 38, 42, 46, 50, 54, 58, 61, 64, 67, 70, 74, 78, 84, 90, 98, 109])
	await _until(func(): return entry.fx() == null, 6.0)
	_phase = ""
	_check("箱の画面が使える", entry.visible and entry.view().is_visible_in_tree() and entry.fx() == null)

func _pages() -> void:
	RBMDeskFx.mode = "off"
	await _click(_find("AuthorChallengeOpenButton"))
	await _wait(0.5)
	var fits := true
	for after in [false, true]:
		if after:
			for id in _ids():
				entry.record().mark_cleared(id, 9)
			entry.record().mark_box_seen("silver" if side == "front" else "fleece")
			entry.wear_title(_ids()[1])
		for id in _ids():
			await _click(entry.view().slot(id))
			_check("押したカセットが選ばれる %s" % id, entry.view().selected == id)
			fits = _letter_fits(id) and fits
			await _shot("letter_%s_%02d_%s" % ["b" if after else "a", RBMAuthorChallenges.number(id), id])
	_check("15本の手紙の文字が枠に収まる", fits)

## 手紙の文字が、決まった枠に収まっているか。
func _letter_fits(id: String) -> bool:
	var ok := true
	for spec in [["AuthorBossName", 2], ["AuthorStory", 5], ["AuthorTitle", 1]]:
		var l := entry.view().letter.find_child(spec[0], true, false) as Label
		var h := l.get_line_count() * l.get_line_height() + (l.get_line_count() - 1) * l.get_theme_constant("line_spacing")
		if l.get_line_count() > int(spec[1]) or h > l.size.y + 6 or l.get_minimum_size().x > l.size.x + 1:
			print("OVER ", id, " ", spec[0], " 行 ", l.get_line_count(), " 高さ ", h, " / ", l.size.y, " 幅 ", l.get_minimum_size().x, " / ", l.size.x, " 「", l.text, "」")
			ok = false
	return ok

func _cards() -> void:
	RBMDeskFx.mode = "off"
	var r := entry.record()
	await _click(_find("AccountButton"))
	await _wait(0.4)
	_check("称号が無い時は「称号を変える」が出ない", _find("ChangeTitleButton") == null)
	await _shot("30_no_title")
	await _key(KEY_ESCAPE)
	for i in 10:
		r.mark_cleared(RBMAuthorChallenges.ORDER[i], 9)
	await _click(_find("AccountButton"))
	await _wait(0.4)
	await _shot("31_have_titles_none_worn")
	await _click(_find("ChangeTitleButton"))
	await _wait(0.3)
	await _shot("32_box_10")
	await _click(_title_card("astronaut"))
	await _wait(0.2)
	await _shot("33_box_10_chosen")
	await _click(_find("TitleLanguage_%s" % ("en" if locale == "ja" else "ja")))
	await _wait(0.2)
	await _shot("34_box_other_language")
	await _click(_find("TitleWearButton"))
	await _wait(0.25)
	await _shot("35_worn_shine")
	_check("つけると称号がつく", r.worn_title() == "astronaut", r.worn_title())
	await _key(KEY_ESCAPE)
	for id in RBMAuthorChallenges.ids():
		r.mark_cleared(id, 9)
	for b in RBMAuthorChallenges.boxes():
		r.mark_box_seen(b.id)
	var values := game.account_values()
	values.merge({"challenges": 128, "wins": 57, "counts": {"simple": 41, "hardcore": 16, "hard": 3}, "avatar": "samurai"}, true)
	for language in ["ja", "en"]:
		for id: String in r.owned_titles():
			await _card_picture("card_%s_%s" % [language, id], values.merged({"name": "HAMAL"}, true), id, language)
	await _card_picture("card_long_name", values.merged({"name": "あいうえおかきくけこさしすせそたちつてと", "challenges": 98765, "wins": 12345}, true), "lion", "ja")
	await _card_picture("card_long_name2", values.merged({"name": "WWWWWWWWWWWWWWWWWWWW", "challenges": 1280, "wins": 570}, true), "clock", "ja")
	await _card_picture("card_no_name", values.merged({"name": "", "challenges": 0, "wins": 0, "counts": {}}, true), "dragon", "ja")
	r.wear_title("fleece")
	await _click(_find("AccountButton"))
	await _wait(0.4)
	await _click(_find("ChangeTitleButton"))
	await _wait(0.3)
	await _shot("36_box_all")

func _card_picture(tag: String, values: Dictionary, id: String, language: String) -> void:
	var dark := ColorRect.new()
	dark.color = Color("2b2f45")
	dark.size = Vector2(1280, 720)
	dark.z_index = 4000
	game.add_child(dark)
	var c := RBMBlackCard.create(values, id, language)
	c.position = Vector2(92, 104)
	dark.add_child(c)
	await _frames(3)
	await _shot(tag)
	dark.queue_free()

func _play() -> void:
	await _open_box()
	var view := entry.view()
	_check("15本ある", _ids().size() == 15 and _ids().all(func(id): return view.slot(id) != null and view.slot(id).is_visible_in_tree()))
	_check("まだ倒していない最初の1本が選ばれている", view.selected == _ids()[0], view.selected)
	# 矢印で動く → 決定で「挑戦する」へ
	await _key(KEY_RIGHT)
	await _key(KEY_DOWN)
	_check("矢印で選べる", view.selected == _ids()[6], view.selected)
	await _shot("03_keyboard")
	await _key(KEY_ENTER)
	await _frames(2)
	_check("決定で「このカセットで挑戦する」へ進む", _find("AuthorChallengeButton").has_focus(), str(tree.root.gui_get_focus_owner()))
	# 本物の挑戦
	await _click(view.slot(boss))
	await _wait(1.6) # 裏で素材を読む時間（本当の遊び方でも、手紙を読む間に読み終わる）
	_phase = "3_テレビと挑戦状"
	await _click(_find("AuthorChallengeButton"))
	var tv: Node = null
	for n in tree.get_nodes_in_group("rbm_screen_close"):
		tv = n
	_check("テレビの演出が始まる", tv != null)
	var held := [tv]
	tv = null
	await _film("10_tv", func(): return float(held[0].get("_age")) if is_instance_valid(held[0]) else 99.0,
		[0.02, 0.12, 0.22, 0.34, 0.5, 0.7, 0.9, 1.05, 1.2, 1.4, 1.58, 1.8, 2.05, 2.3, 2.5, 2.75, 2.95, 3.1, 3.2, 3.26, 3.32, 3.5, 3.62, 3.72, 3.84, 3.96, 4.1, 4.25, 4.4, 4.55, 4.7, 4.85, 5.0, 5.12, 5.5, 6.0], 200.0)
	_phase = ""
	var battle := entry.battle_view()
	var ready := await _until(_can_attack.bind(battle), 40.0)
	_check("燃えきって戦闘が始まる", ready)
	await _wait(0.6)
	await _shot("11_battle")
	_check("挑んだ回数が増える", entry.record().tries(boss) == 1, entry.record().tries(boss))
	var core := battle.session.battle
	core.boss.hp = 1
	core.boss.atk = 1
	if core.survive_turns > 0:
		core.current_turn = core.survive_turns # 耐える戦闘は、このターンの終わりに勝つ
	var retry := battle.get("_retry_button") as Button
	var limit := Time.get_ticks_msec() + 60000
	while not retry.has_focus() and Time.get_ticks_msec() < limit:
		if _can_attack(battle):
			await _click(_attack_button(battle))
		await tree.process_frame
	_check("終わりの演出の後にメニューが出る", retry.has_focus())
	await _wait(0.8)
	await _shot("12_result")
	await _click(battle.get("_return_button"))
	_check("挑戦状へ戻る", await _until(func(): return view.is_visible_in_tree(), 20.0))
	_check("倒した記録が残る", entry.record().is_cleared(boss))
	_check("手紙が燃える演出が始まる", entry.fx() is RBMLetterBurnFx)
	_phase = "4_手紙が燃える"
	await _film("13_burn", _fx_frame, [2, 20, 27, 29, 34, 48, 52, 58, 66, 74, 82, 90, 98, 106, 114, 122, 130, 138, 147, 165])
	await _until(_waiting.bind(RBMLetterBurnFx), 6.0)
	_phase = ""
	_check("続きが出て、クリックを待つ", _waiting(RBMLetterBurnFx))
	await _wait(0.4)
	_phase = "5_会員証が上がる"
	await _click_at(Vector2(640, 500))
	_check("称号の演出が始まる", entry.fx() is RBMTitleAwardFx)
	await _film("14_award", _fx_frame, [2, 8, 14, 20, 26, 32, 38, 47])
	await _until(_waiting.bind(RBMTitleAwardFx), 6.0)
	_phase = ""
	_check("つけるか聞かれる", _waiting(RBMTitleAwardFx) and _find("AwardWearButton").has_focus())
	await _wait(0.4)
	await _shot("15_ask")
	var at := entry.fx().frame
	_phase = "6_箔をおす"
	await _click(_find("AwardWearButton"))
	await _film("16_press", func(): return _fx_frame() - at, [3, 10, 16, 22, 27, 29, 33, 42, 52, 58, 64, 70, 78, 88, 98, 108, 120, 140, 166, 174, 182, 190, 198, 208, 220, 245, 262, 285])
	await _until(func(): return entry.fx() == null, 8.0)
	_phase = ""
	_check("つけると称号がつく", entry.record().worn_title() == boss, entry.record().worn_title())
	_check("アカウントのページが開いている", entry.account_page() != null and entry.account_page().is_visible_in_tree() and entry.account_page().profile_card() is RBMBlackCard)
	await _wait(0.3)
	await _shot("17_page")
	await _click(_find("ChangeTitleButton"))
	await _wait(0.4)
	_check("会員証の箱が開く", _find("TitlePicker") != null and _find("TitlePicker").is_visible_in_tree())
	await _shot("18_title_box")
	await _key(KEY_ESCAPE)
	await _wait(0.2)
	_check("Esc で箱だけ閉じる", _find("TitlePicker") == null and entry.account_page() != null)
	await _key(KEY_ESCAPE)
	await _wait(0.3)
	_check("もう一度 Esc で挑戦状の画面へ", entry.account_page() == null and view.is_visible_in_tree())
	await _shot("19_back_in_box")
	await _key(KEY_ESCAPE)
	await _wait(0.4)
	_check("Esc でホームへ戻る", not entry.visible)
	_check("戻った時にアイコンが選ばれている", _find("AuthorChallengeOpenButton").has_focus())
	await _click(_find("AccountButton"))
	await _wait(0.4)
	_check("アカウントの会員証も黒と金", _find("ProfileCard") is RBMBlackCard and _find("ProfileCard").is_visible_in_tree())
	await _shot("20_account")

## 14本を倒した所から、最後の1本に勝つ。表なら、そのあと裏の箱が開く。
func _last_letter() -> void:
	var last: String = _ids()[14]
	var special := "silver" if side == "front" else "fleece"
	for id in _ids():
		if id != last:
			entry.record().begin_try(id)
			entry.record().mark_cleared(id, 9)
	entry.wear_title(_ids()[13])
	RBMDeskFx.mode = "off"
	await _click(_find("AuthorChallengeOpenButton"))
	await _wait(0.6)
	RBMDeskFx.mode = ""
	_check("まだの1本が選ばれている", entry.view().selected == last, entry.view().selected)
	entry.set("_playing", last)
	entry.record().begin_try(last)
	entry.record().mark_cleared(last, 9)
	entry.set("_won", last)
	entry._on_battle_left()
	await _until(_waiting.bind(RBMLetterBurnFx), 8.0)
	await _shot("40_dragon_after")
	await _click_at(Vector2(640, 500))
	await _until(_waiting.bind(RBMTitleAwardFx), 8.0)
	await _shot("41_dragon_ask")
	await _click(_find("AwardLaterButton"))
	await _until(func(): return entry.fx() is RBMLetterOpenFx, 6.0)
	_check("「あとで」でしまうと、最後の手紙が届く", entry.fx() is RBMLetterOpenFx)
	await _film("42_last", _fx_frame, [4, 12, 20, 34, 44, 56, 70, 80, 109, 125])
	await _until(_waiting.bind(RBMLetterOpenFx), 8.0)
	await _click_at(Vector2(640, 500))
	await _until(func(): return entry.fx() is RBMTitleAwardFx, 6.0)
	await _until(_waiting.bind(RBMTitleAwardFx), 8.0)
	_check("特別な称号がもらえる", _waiting(RBMTitleAwardFx) and (entry.fx() as RBMTitleAwardFx).title_id == special)
	await _shot("43_special_ask")
	var at := entry.fx().frame
	await _click(_find("AwardWearButton"))
	await _film("44_special", func(): return _fx_frame() - at, [10, 30, 60, 90, 110, 150, 190, 250, 285])
	await _until(func(): return entry.fx() == null, 8.0)
	await _wait(0.3)
	await _shot("45_special_page")
	_check("特別な称号がつく", entry.record().worn_title() == special, entry.record().worn_title())
	await _key(KEY_ESCAPE)
	await _wait(0.4)
	if side == "front":
		# 勝手には開かない。「裏の箱」のボタンを押すと、鍵が来て錠前が開く（曲は止まり、箱が開いた時の音楽が鳴り終わってから戻る）
		await _wait(0.5)
		_check("ボタンを押すまでは表の箱のまま", entry.fx() == null and entry.view().shown_box() == "silver" and (_find("AuthorBox_fleece") as Button).icon != null)
		await _shot("46_key_waiting")
		await _click(_find("AuthorBox_fleece"))
		await _until(func(): return entry.fx() is BoxUnlock, 2.0)
		_check("「裏の箱」を押すと鍵が来る", entry.fx() is BoxUnlock)
		_check("鍵の演出の間は曲なし", game._menu_bgm.is_held())
		await _film("47_unlock", _fx_frame, [30, 60, 110, 160, 200, 214, 240, 272, 300, 330, 360, 380, 410, 440])
		await _until(func(): return entry.fx() == null, 12.0)
		await _wait(0.3)
		_check("裏の箱が開く", entry.view().shown_box() == "fleece" and not entry.view().locked_paper.visible, entry.view().shown_box())
	_check("箱の画面へ戻る（もう知らせは無い）", entry.view().is_visible_in_tree() and entry.fx() == null)
	await _shot("48_box_done")

func _can_attack(battle: RBMChallengeBattleView) -> bool:
	return battle.is_visible_in_tree() and battle.session != null and battle.session.is_waiting_for_ally_action() and _attack_button(battle) != null

func _attack_button(battle: Node) -> Control:
	var button := battle.find_child("AttackButton", true, false) as Button
	return button if button != null and button.is_visible_in_tree() and not button.disabled else null
