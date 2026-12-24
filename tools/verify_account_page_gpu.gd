extends RefCounted
## アカウントページ（2026-12-03、rbm_account_page.gd。2026-12-07 案B から棚を除いた形・アカウントの画像）の実画面の確認。
## 本物の RBMGameRoot を起動し、ホームの「アカウント」から 名札 → 画像を選ぶ → 決める → 名前を変える（2026-12-07、初期は無名）→
## 倒したボス → 作ったボス → 公開中のボス と
## 本物のクリックでたどって撮る。ホームの「設定」のお問い合わせの行と、オンラインの一覧のカード・詳細の作者の画像も撮る（日本語・英語）。
## 保存先は出力フォルダの中の一時フォルダだけ（見本の討伐記録・回数・保存したボスを入れる）。通信・Steam には触れない
## （画像をサーバーへ伝える送り手は Steam が使えない偽物に差し替え、オンラインの一覧は偽物の応答）。
## 起動: Godot --path . res://tools/gpu_runner.tscn -- --tool=res://tools/verify_account_page_gpu.gd --output=<dir>

var _gpu_verification_completed := false
var tree: SceneTree
var out := ""
var checks: Array = []

## [ボスID, 名前, 外見, 作者, モード, 難関, 作者の画像]
const SAMPLE := [
	["b1", "紅蓮の竜王", "appearance_dragon", "takumi", "advanced", true, "lion"],
	["b2", "零式・修羅", "appearance_musha", "Kei", "advanced", false, "musha"],
	["b3", "ぷるぷる大王", "appearance_slime", "mochi", "simple", false, ""],
	["b4", "霧の夜会", "appearance_gentleman", "noir", "advanced", true, "healer"],
	["b5", "", "", "", "simple", false, ""],
]

func _check(name: String, ok: bool, detail: Variant = "") -> void:
	checks.append({"name": name, "ok": ok, "detail": str(detail)})
	print("CHECK ", "OK  " if ok else "FAIL", " ", name, " ", detail)

func _frames(n: int) -> void:
	for i in range(n):
		await tree.process_frame

func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await tree.process_frame
		t += tree.root.get_process_delta_time()

func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(out.path_join(tag + ".png"))

## キーボードで文字を打つ（1文字ずつ、本物の入力と同じ道を通す）。
func _type(text: String) -> void:
	for i in range(text.length()):
		for pressed in [true, false]:
			var e := InputEventKey.new()
			e.unicode = text.unicode_at(i)
			e.pressed = pressed
			tree.root.push_input(e)
		await _frames(1)

func _key(keycode: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = keycode
		e.physical_keycode = keycode
		e.pressed = pressed
		tree.root.push_input(e)
	await _frames(1)

## ホイールを1目盛り回す（up=true で上へ）。
func _wheel(c: Control, up: bool) -> void:
	var at := c.get_global_rect().get_center()
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
		e.pressed = pressed
		e.factor = 1.0
		e.position = at
		e.global_position = at
		tree.root.push_input(e)
	await _frames(1)

func _click(c: Control) -> void:
	var at := c.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	tree.root.push_input(move)
	await _frames(1)
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.global_position = at
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		tree.root.push_input(e)
		await _frames(1)
	await _frames(4)

func run_gpu_verification(scene_tree: SceneTree, directory: String) -> int:
	tree = scene_tree
	out = directory
	# 押した時の短い演出（2026-12-24、RBMDeskFx）の間は、次のクリックは演出を飛ばすだけになる。ここは画面そのものの点検なので出さない
	RBMDeskFx.mode = "off"
	DirAccess.make_dir_recursive_absolute(out)
	tree.root.size = Vector2i(1280, 720)
	tree.root.content_scale_size = Vector2i(1280, 720)
	tree.root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	for locale in ["ja", "en"]:
		await _run(locale)
	var bad := checks.filter(func(c): return not c.ok).size()
	FileAccess.open(out.path_join("account-report.json"), FileAccess.WRITE).store_string(JSON.stringify({"checks": checks, "failed": bad}, "  "))
	print("ACCOUNT_GPU_DONE checks=%d failed=%d" % [checks.size(), bad])
	_gpu_verification_completed = true
	return 0 if bad == 0 else 1

func _run(locale: String) -> void:
	var stages := out.path_join(locale).path_join("stages")
	DirAccess.make_dir_recursive_absolute(stages)
	RBMLocalStageRepository.set_stages_dir_for_testing(stages)
	# 見本: 保存したボス3体（1体は公開中）
	for i in range(3):
		var d := RBMCreatorDraft.new()
		d.boss_name = ["試練の竜", "ぷるぷる道場", "時計塔の番人"][i]
		d.appearance_id = ["appearance_dragon", "appearance_slime", "appearance_clock"][i]
		d.set_creator_mode(RBMCreatorDraft.CREATOR_MODE_ADVANCED if i != 1 else RBMCreatorDraft.CREATOR_MODE_SIMPLE)
		d.author_name = "check"
		d.add_skill({"name": "強襲", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
		if i == 0:
			d.record_clear_check_success()
			d.set_online_boss_id("00000000-0000-4000-8000-00000000000%d" % i)
			d.set_online_published(true)
		RBMLocalStageRepository.save_new(d)
	var game: Node = RBMGameRoot.new()
	tree.root.add_child(game)
	await _frames(12)
	TranslationServer.set_locale(locale)
	await _frames(6)
	var book := RBMDefeatRecord.new("local")
	book.load_records()
	for i in range(SAMPLE.size()):
		var s: Array = SAMPLE[i]
		var info := {} if str(s[1]).is_empty() else {"name": s[1], "appearance": s[2], "author": s[3], "author_avatar": s[6]}
		book.record_clear(s[0], s[4], 0.1, 1764900000 + i * 86400, s[5], info)
	var stats := RBMAccountStats.new("local")
	stats.load_stats()
	for i in range(9):
		stats.add_challenge()
	for i in range(5):
		stats.add_win()
	game.challenge_entry.set_defeat_record_for_testing(book)
	game.challenge_entry.set_account_stats_for_testing(stats)
	# 画像をサーバーへ伝える送り手は、Steam が使えない偽物（本物のサーバー・Steam に触れない）
	var fake_auth := RBMSteamAuth.new()
	var fake_steam := RBMFakeSteamAdapter.new()
	fake_steam.configure_unavailable()
	fake_auth.set_adapter_for_testing(fake_steam)
	var fake_api := RBMFakeBossApiAdapter.new()
	var sender := RBMBossPublisher.new()
	game.add_child(fake_auth)
	game.add_child(fake_api)
	game.add_child(sender)
	fake_auth.initialize()
	sender.set_steam_auth_for_testing(fake_auth)
	sender.set_api_adapter_for_testing(fake_api)
	game.set_avatar_publisher_for_testing(sender)
	# タイトル（START）を押してホームへ（本物の流れ）
	var start := game.find_child("StartButton", true, false) as Button
	if start != null and start.is_visible_in_tree():
		await _click(start)
	await _wait_for_home(game)
	var button := game.find_child("AccountButton", true, false) as Button
	_check(locale + " ホームにアカウントのボタン", button != null and button.is_visible_in_tree(), button.text if button != null else "")
	await _shot(locale + "_00_home")
	await _click(button)
	var page: RBMAccountPage = game.get("_account_page")
	_check(locale + " ページが開く", page != null and page.visible)
	await _frames(4)
	await _shot(locale + "_01_card")
	_check(locale + " SIMPLE の数", (page.find_child("StatSimple", true, false).find_child("ValueLabel", true, false) as Label).text == "2")
	_check(locale + " HARDCORE の数", (page.find_child("StatHardcore", true, false).find_child("ValueLabel", true, false) as Label).text == "3")
	_check(locale + " 難関の数", (page.find_child("StatHard", true, false).find_child("ValueLabel", true, false) as Label).text == "2")
	_check(locale + " 挑戦・勝利の回数", (page.find_child("LineChallengesValue", true, false) as Label).text == "9" and (page.find_child("LineWinsValue", true, false) as Label).text == "5")
	_check(locale + " 入口の数（倒した・作った・公開中）", _value(page, "DefeatedBossesButton").begins_with("5") and _value(page, "MadeBossesButton").begins_with("3") and _value(page, "PublishedBossesButton").begins_with("1"),
		[_value(page, "DefeatedBossesButton"), _value(page, "MadeBossesButton"), _value(page, "PublishedBossesButton")])
	_check(locale + " お気に入り・最近倒したボスの棚は無い", page.find_child("FavoritesButton", true, false) == null and page.find_child("*Shelf*", true, false) == null)
	_check(locale + " 初期のアイコン", (page.find_child("AvatarFrame", true, false).get_node("Avatar") as TextureRect).texture == RBMAvatar.default_texture())
	_check(locale + " 文字がはみ出さない", _no_overflow(page))
	_check(locale + " 名札と入口が画面に収まる", _inside_screen(page, ["ProfileCard", "DefeatedBossesButton", "MadeBossesButton", "PublishedBossesButton", "ChangeAvatarButton", "ChangeNameButton"]))
	_check(locale + " 名前を決めていなければ「無名」（Steam の名前は出さない）", (page.find_child("PlayerNameLabel", true, false) as Label).text == TranslationServer.translate("無名"),
		(page.find_child("PlayerNameLabel", true, false) as Label).text)
	# 画像を選ぶ → 金環の聖獣 → 決める
	await _click(page.find_child("ChangeAvatarButton", true, false) as Control)
	await _frames(4)
	await _shot(locale + "_02_picker")
	var picker := page.find_child("AvatarPicker", true, false)
	_check(locale + " 選ぶ窓が開く（初期のアイコン＋味方5＋味方の覚醒5＋ボス15＋覚醒したボス10＋ボスのしるし15＋味方の得物5）", picker != null and picker.find_children("AvatarChoice_*", "Button", true, false).size() == 56,
		picker.find_children("AvatarChoice_*", "Button", true, false).size() if picker != null else -1)
	_check(locale + " 選ぶ窓の文字がはみ出さない", _no_overflow(picker))
	# 窓の中のスクロール: 画像の上でホイールを回すと一覧が動く・一番下まで行ける・覚醒したボスを選べる
	var scroll := picker.find_child("AvatarPickerScroll", true, false) as ScrollContainer
	var before := scroll.scroll_vertical
	for i in range(12):
		await _wheel(picker.find_child("AvatarChoice_slime", true, false) as Control, false)
	await _frames(4)
	_check(locale + " ホイールで一覧が下へ動く", scroll.scroll_vertical > before, [before, scroll.scroll_vertical])
	await _shot(locale + "_02b_picker_scrolled")
	var aw := picker.find_child("AvatarChoice_musha_awakened", true, false) as Control
	_check(locale + " ホイールで覚醒したボスまで来る", scroll.get_global_rect().encloses(aw.get_global_rect()))
	await _click(aw)
	await _frames(3)
	await _shot(locale + "_02c_picker_musha_awakened")
	_check(locale + " 覚醒したボスを選べる", page.picker_choice() == "musha_awakened" and (picker.find_child("AvatarPickerChoiceName", true, false) as Label).text.replace("\n", "") == RBMAvatar.display_name("musha_awakened"))
	for i in range(14):
		await _wheel(scroll, false)
	await _frames(4)
	var last := picker.find_child("AvatarChoice_sigil_tank", true, false) as Control
	_check(locale + " 一番下の味方の得物まで行ける", scroll.get_global_rect().encloses(last.get_global_rect()))
	await _click(picker.find_child("AvatarChoice_sigil_gentleman", true, false) as Control)
	await _frames(3)
	await _shot(locale + "_02d_picker_sigils")
	_check(locale + " しるしを選べる", page.picker_choice() == "sigil_gentleman" and (picker.find_child("AvatarPickerChoiceName", true, false) as Label).text == RBMAvatar.display_name("sigil_gentleman"))
	for i in range(30):
		# 一覧の真ん中で回す（上へ動くと選んだ画像は窓の外へ出るので、画像の位置では回さない）
		await _wheel(scroll, true)
	await _frames(4)
	_check(locale + " ホイールで一番上へ戻る", scroll.scroll_vertical == 0, scroll.scroll_vertical)
	# 金環の聖獣はボスの2段目（一番上の位置では窓の外）。見える所まで送ってから押す
	scroll.ensure_control_visible(picker.find_child("AvatarChoice_lion", true, false) as Control)
	await _frames(3)
	await _click(picker.find_child("AvatarChoice_lion", true, false) as Control)
	await _frames(3)
	await _shot(locale + "_03_picker_lion")
	_check(locale + " 選んだ画像の名前", (picker.find_child("AvatarPickerChoiceName", true, false) as Label).text == RBMAvatar.display_name("lion"))
	await _click(picker.find_child("AvatarPickerOkButton", true, false) as Control)
	await _frames(6)
	await _shot(locale + "_04_card_lion")
	_check(locale + " 決めた画像が名札に出る", (page.find_child("AvatarFrame", true, false).get_node("Avatar") as TextureRect).texture == RBMAvatar.texture("lion"))
	var saved := RBMAccountStats.new("local")
	saved.load_stats()
	_check(locale + " 画像を保存（サーバーへはまだ）", saved.avatar() == "lion" and saved.avatar_needs_sync(), [saved.avatar(), saved.avatar_needs_sync()])
	_check(locale + " 偽物の送り手は何も送らない", fake_api.set_author_avatar_calls.is_empty())
	# 名前を変える（2026-12-07）: 窓を開く → キーで打つ → 決める → 名札に出る・保存される。長い名前も撮る
	await _click(page.find_child("ChangeNameButton", true, false) as Control)
	await _frames(4)
	await _shot(locale + "_04b_name_editor")
	var editor := page.find_child("NameEditor", true, false)
	var edit := page.find_child("NameEdit", true, false) as LineEdit
	_check(locale + " 名前の窓が開き、入力欄にフォーカス", editor != null and edit != null and edit.has_focus())
	_check(locale + " 名前の窓の文字がはみ出さない", _no_overflow(editor))
	await _type("かさ★Maker")
	await _frames(3)
	await _shot(locale + "_04c_name_typed")
	_check(locale + " 打った文字が入る", edit.text == "かさ★Maker", edit.text)
	await _click(page.find_child("NameEditorOkButton", true, false) as Control)
	await _frames(6)
	await _shot(locale + "_04d_card_named")
	_check(locale + " 決めた名前が名札に出る", (page.find_child("PlayerNameLabel", true, false) as Label).text == "かさ★Maker")
	var named := RBMAccountStats.new("local")
	named.load_stats()
	_check(locale + " 名前を保存（手元だけ）", named.player_name() == "かさ★Maker", named.player_name())
	await _click(page.find_child("ChangeNameButton", true, false) as Control)
	await _frames(4)
	edit = page.find_child("NameEdit", true, false) as LineEdit
	edit.text = "あ".repeat(RBMAccountStats.MAX_NAME_LENGTH)
	await _key(KEY_ENTER)
	await _frames(6)
	await _shot(locale + "_04e_card_long_name")
	var long_label := page.find_child("PlayerNameLabel", true, false) as Label
	_check(locale + " 20文字の名前も「画像を変える」「名前を変える」に重ならない", long_label.text.length() == RBMAccountStats.MAX_NAME_LENGTH and long_label.get_global_rect().end.x <= (page.find_child("ChangeAvatarButton", true, false) as Control).get_global_rect().position.x,
		[long_label.text.length(), long_label.get_theme_font_size("font_size")])
	await _click(page.find_child("DefeatedBossesButton", true, false) as Control)
	await _frames(4)
	await _shot(locale + "_05_defeated")
	var rows := page.find_child("AccountListRows", true, false)
	_check(locale + " 倒したボスの行の数", rows != null and rows.get_child_count() == 5, rows.get_child_count() if rows != null else -1)
	_check(locale + " 作者の画像（作者のいる4行）", rows.find_children("AuthorAvatar", "Panel", true, false).size() == 4)
	_check(locale + " 倒したボスの文字がはみ出さない", _no_overflow(page))
	await _click(page.find_child("AccountListBackButton", true, false) as Control)
	await _frames(4)
	await _click(page.find_child("MadeBossesButton", true, false) as Control)
	await _frames(4)
	await _shot(locale + "_06_made")
	rows = page.find_child("AccountListRows", true, false)
	_check(locale + " 作ったボスの行の数", rows != null and rows.get_child_count() == 3)
	await _click(page.find_child("AccountListBackButton", true, false) as Control)
	await _frames(4)
	await _click(page.find_child("PublishedBossesButton", true, false) as Control)
	await _frames(4)
	await _shot(locale + "_07_published")
	rows = page.find_child("AccountListRows", true, false)
	_check(locale + " 公開中のボスの行の数", rows != null and rows.get_child_count() == 1)
	await _click(page.find_child("AccountListBackButton", true, false) as Control)
	await _frames(4)
	await _click(page.find_child("AccountBackButton", true, false) as Control)
	await _frames(4)
	_check(locale + " 戻るでホームへ", not page.visible and button.is_visible_in_tree())
	# 設定のお問い合わせ
	var settings_button := game.find_child("SettingsButton", true, false) as Button
	if settings_button != null:
		await _click(settings_button)
		await _frames(4)
		var panel := game.find_child("SettingsPanel", true, false) as RBMSettingsPanel
		var copied: Array = []
		panel.copy_text = func(text: String) -> void: copied.append(text)
		await _click(panel.find_child("SupportCopyButton", true, false) as Control)
		await _frames(2)
		await _shot(locale + "_08_settings_support")
		_check(locale + " お問い合わせの行", (panel.find_child("SupportEmailLabel", true, false) as Label).text == RBMSettingsPanel.SUPPORT_EMAIL and copied == [RBMSettingsPanel.SUPPORT_EMAIL])
		_check(locale + " 設定の文字がはみ出さない", _no_overflow(panel))
		_check(locale + " 設定の窓が画面に収まる", _inside_screen(panel, ["SettingsWindow"]))
		await _click(panel.find_child("SettingsCloseButton", true, false) as Control)
		await _frames(4)
	else:
		_check(locale + " 設定のボタン", false)
	game.queue_free()
	await _frames(6)
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	await _online(locale)

## オンラインの一覧のカードと詳細（作者名の横の画像）。偽物の応答で一覧だけを出す。
func _online(locale: String) -> void:
	TranslationServer.set_locale(locale)
	var api := RBMFakeBossApiAdapter.new()
	tree.root.add_child(api)
	var rows: Array = []
	var avatars := ["lion_awakened", "", "sigil_healer", "musha_awakened", "sigil_gentleman"]
	for i in range(avatars.size()):
		rows.append({"id": "0000000%d-0000-4000-8000-000000000000" % i, "boss_name": ["紅蓮の竜王", "ぷるぷる大王", "霧の夜会", "零式・修羅", "白磁の庭"][i],
			"author_name": ["Kei", "mochi", "noir", "takumi", "sora"][i], "author_avatar": avatars[i],
			"appearance_id": ["appearance_dragon", "appearance_slime", "appearance_gentleman", "appearance_musha", "appearance_flower"][i],
			"creator_mode": "advanced" if i % 2 == 0 else "simple", "published_at": "2026-12-0%dT10:00:00Z" % (7 - i), "unique_challengers": 10 + i, "unique_clearers": i})
	api.configure_list_response({"ok": true, "bosses": rows})
	var d := RBMCreatorDraft.new()
	d.boss_name = "紅蓮の竜王"
	d.appearance_id = "appearance_dragon"
	d.author_name = "Kei"
	d.add_skill({"name": "強襲", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	d.add_party_character("hero")
	d.record_clear_check_success()
	var built := RBMOnlineBossPayload.build_for_publish(d)
	api.configure_get_response({"ok": true, "boss": {"id": rows[0].id, "boss_name": "紅蓮の竜王", "author_name": "Kei", "author_avatar": "lion_awakened", "revision": 1, "payload": built.get("payload", {})}})
	var view := RBMOnlineBossListView.new()
	view.set_api_adapter_for_testing(api)
	tree.root.add_child(view)
	await view.refresh_with("", RBMOnlineBossListView.CATEGORY_NEW, tr("新着"))
	await _frames(6)
	var card := view.find_child("OnlineBossRow_%s" % rows[0].id, true, false) as Control
	if card != null:
		await _click(card)
	await _wait(0.6)
	await _shot(locale + "_09_online_cards")
	# 2026-12-21: 棚のカセットには作者を書かない（箱の裏にだけ出る）
	_check(locale + " 棚のカセットに作者の画像は無い", view.find_child("OnlineListRows", true, false).find_children("AuthorAvatar", "Panel", true, false).is_empty())
	_check(locale + " 詳細の作者の画像", view.find_child("DetailAuthorAvatar", true, false) != null)
	view.queue_free()
	api.queue_free()
	await _frames(4)

## 題の画面の「起動」の動き（2026-12-21、約2〜3秒）が終わってホームが見えるまで待つ。
func _wait_for_home(game: RBMGameRoot) -> void:
	var launcher := game.get("_title_boot_launcher") as Control
	var limit := Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < limit and is_instance_valid(launcher) and launcher.is_visible_in_tree():
		await tree.process_frame
	await _wait(0.4)

func _value(page: Node, button_name: String) -> String:
	var b := page.find_child(button_name, true, false)
	var l := b.find_child("ValueLabel", true, false) as Label if b != null else null
	return l.text if l != null else "<none>"

## 名前の部品が、どれも 1280×720 の画面の中にあるか。
func _inside_screen(root_node: Node, names: Array) -> bool:
	var screen := Rect2(0, 0, 1280, 720)
	for n in names:
		var c := root_node.find_child(str(n), true, false) as Control
		if c == null or not screen.encloses(c.get_global_rect()):
			print("OUTSIDE ", n, " ", c.get_global_rect() if c != null else "missing")
			return false
	return true

## 見えている Label の文字が、自分の枠からはみ出していないか（clip しているものは除く）。
func _no_overflow(root_node: Node) -> bool:
	for l in root_node.find_children("*", "Label", true, false):
		var label := l as Label
		if not label.is_visible_in_tree() or label.clip_text or label.text.is_empty() or label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			continue
		if label.get_combined_minimum_size().x > label.size.x + 1.0:
			print("OVERFLOW ", label.name, " ", label.text, " ", label.get_combined_minimum_size().x, " > ", label.size.x)
			return false
	return true
