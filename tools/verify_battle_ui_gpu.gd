extends "res://tools/verify_real_skills_gpu.gd"

var ui_checks: Array = []
var long_message_captured := false
## 画面の言語（--locale ja|en、既定 ja）。前は保存してある言語のまま動き、英語の時に日本語の文字を探す2件が
## 落ちていた（2026-11-19・12-02。2026-12-11 に原因が分かった）。TranslationServer だけを変え、保存はしない。
var locale := "ja"

## 勇者の長い技の名前（日本語は翻訳の元の文字、英語はその訳）
func _long_skill_name() -> String:
	return TranslationServer.translate("炎属性高威力単体攻撃")

func _run() -> void:
	var user_args := OS.get_cmdline_user_args()
	for i in range(user_args.size()):
		if user_args[i] == "--locale" and i + 1 < user_args.size():
			locale = user_args[i + 1]
		elif user_args[i].begins_with("--locale="):
			locale = user_args[i].trim_prefix("--locale=")
	TranslationServer.set_locale(locale)
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	for mode in ["test", "clear_check", "challenge"]:
		await _open_view(mode, _definition_for("hero"), "appearance_knight")
		await _settle()
		await _capture(mode + "_normal.png")
		await _click(view.find_child("OpenSkillListButton", true, false))
		await _check_skills(mode)
		var snapshot: Dictionary = view.session.battle.snapshot().duplicate(true)
		var state: Dictionary = view.session.battle.presentation_state().duplicate(true)
		var selected: bool = view._skill_list_panel.visible
		await _click(view.find_child("LogButton", true, false))
		_ui_check(mode + " log opens", view._log_window_overlay["overlay"].visible)
		await _capture(mode + "_log_open.png")
		var close: Button = view._log_window_overlay["close_button"]
		_ui_check(mode + " close visible in viewport", _inside(close))
		await _click(close)
		_ui_check(mode + " log closes", not view._log_window_overlay["overlay"].visible)
		_ui_check(mode + " log preserves snapshot", snapshot == view.session.battle.snapshot())
		_ui_check(mode + " log preserves presentation", state == view.session.battle.presentation_state())
		_ui_check(mode + " log preserves selection", selected == view._skill_list_panel.visible)
		await _click(view._skill_list_panel.get_child(0))
		await _menu_checks(mode)
		await _click(view.find_child("AttackButton", true, false))
		await _settle()
		_ui_check(mode + " attack continues after log", not view._battle_log_history.is_empty() and snapshot != view.session.battle.snapshot())
		_layout_checks(mode)
		await _capture(mode + "_message.png")
		await _close_view()
	# Every ally's four real master skills, including longest labels/descriptions.
	for id in Assets.ALLY_IDS:
		await _open_view("test", _definition_for(id), "appearance_knight")
		var turns := 0
		while view.session.pending_ally_id() != _actor_id(id) and turns < 16:
			view.act_defend(view.session.pending_ally_id())
			await _settle()
			turns += 1
		await _click(view.find_child("OpenSkillListButton", true, false))
		await _check_skills(id)
		if id == "hero":
			view._presenter.entry_impact.connect(_long_message)
			view._presenter.entry_started.connect(_long_band)
			await _click(view._skill_list_panel.find_child("SkillButton_hero_burst_slash", true, false))
			await _settle()
			_ui_check("long actual skill captured at impact", long_message_captured)
			_layout_checks("long skill")
			await _click(view.find_child("LogButton", true, false))
			_ui_check("populated log retains skill history", view._log_window_body_label.text.contains(_long_skill_name()))
			if locale.begins_with("en"):
				# 英語のログに日本語の単位（ダメージ・回復）が残らない（2026-12-11 に直した「Test Boss: 422 ダメージ」）
				var body: String = view._log_window_body_label.text
				_ui_check("english log has no Japanese damage or heal word", not body.contains("ダメージ") and not body.contains("回復"))
			await _capture("populated_log.png")
			await _click(view._log_window_overlay["close_button"])
			_ui_check("populated log closes", not view._log_window_overlay["overlay"].visible)
		await _close_view()
	for boss in Assets.BOSS_IDS:
		await _open_view("test", _definition_for("samurai"), "appearance_" + boss)
		await _capture("boss_" + boss + ".png")
		await _close_view()
	await _open_view("test", _definition_for("samurai"), "appearance_knight")
	# Contact sheet inside the actual battlefield. Five visuals only; party stays four.
	for actor in stage._visuals.values(): actor.hide()
	for i in range(Assets.ALLY_IDS.size()):
		var id: String = Assets.ALLY_IDS[i]
		var actor := RBMCharacterVisual.new()
		stage.add_child(actor)
		actor.setup(id, Assets.display_height(id))
		actor.position = Vector2(stage.size.x * (i + 0.5) / 5.0, stage.size.y - 35) - actor.foot_position()
		var label := Label.new()
		label.text = id
		label.position = Vector2(stage.size.x * (i + 0.5) / 5.0 - 22, stage.size.y - 25)
		stage.add_child(label)
	await _settle()
	await _capture("all_five_healer_standard.png")
	_ui_check("gallery does not change party limit", view.session.battle.party.size() == 4)
	await _close_view()
	var result := {"passed": report["errors"].is_empty(), "errors": report["errors"], "checks": ui_checks, "viewport": [1280,720], "locale": locale, "adapter": RenderingServer.get_video_adapter_name(), "five_visuals_only": true}
	FileAccess.open(output_dir.path_join("ui-gpu-report.json"), FileAccess.WRITE).store_string(JSON.stringify(result, "\t"))
	print("UI_GPU_DONE passed=%s checks=%d" % [result["passed"], ui_checks.size()])
	quit(0 if result["passed"] else 1)

func _settle() -> void:
	for i in range(8): await process_frame
	var ticks := 0
	while is_instance_valid(view) and view._presenter.is_playing() and ticks < 1200:
		await process_frame
		ticks += 1
	for i in range(8): await process_frame

func _long_message(entry: Dictionary) -> void:
	if str(entry.get("skill_id", "")) != "hero_burst_slash": return
	await process_frame
	await _capture("hero_long_skill_message.png")
	_ui_check("actual long skill in the latest info", view._log_label.text.contains(_long_skill_name()))
	long_message_captured = true

## 技の名前の帯（02C「属性が走る」）: 長い名前でも省略されず、画面の中に収まる。
func _long_band(entry: Dictionary) -> void:
	if str(entry.get("skill_id", "")) != "hero_burst_slash": return
	var banner: Control = view._world_battle.banner
	for i in range(18): await process_frame
	var seen: Dictionary = banner.audit()
	_ui_check("band shows the real long skill name", str(seen.get("name", "")) == _long_skill_name())
	_ui_check("band inside the screen", _inside(banner))
	await _capture("hero_long_skill_band.png")

func _click(button: Control) -> void:
	if button == null:
		_ui_check("button exists", false)
		return
	var point := button.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = point
	Input.parse_input_event(move)
	await process_frame
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await _settle()

func _inside(control: Control) -> bool:
	return control.is_visible_in_tree() and Rect2(Vector2.ZERO, Vector2(1280,720)).encloses(control.get_global_rect())

func _ui_check(label: String, passed: bool) -> void:
	ui_checks.append({"name":label,"passed":passed})
	if not passed: _fail(label)

func _check_skills(label: String) -> void:
	_ui_check(label + " skill panel opens", view._skill_list_panel.visible)
	var count := 0
	for child in view._skill_list_panel.get_children():
		if child is Button:
			count += 1
			_ui_check(label + " visible " + child.name, _inside(child))
	# 「戻る」＋その味方の本物のスキルすべて（ハンマー使いは5つ。以前は全員4つの前提で、ハンマー使いが不合格になっていた。2026-10-18）
	var unit = view._unit_by_id(view.session.pending_ally_id())
	var expected: int = 1 + (unit.skills.size() if unit != null else 4)
	_ui_check(label + " back plus every skill (%d)" % (expected - 1), count == expected)
	_ui_check(label + " no skill scroll required", not view._skill_list_panel.get_parent() is ScrollContainer)
	# どの技の説明を出している時も、「戻る」と全部の技のボタンが、技の一覧の枠（スクロールの見える範囲）の中に
	# 見えること（2026-10-18。画面の中かどうかだけを見ていたので、枠の下に隠れた「戻る」を見逃していた）
	var clip := _visible_clip(view._skill_list_panel)
	if unit != null:
		for skill in unit.skills:
			view._show_skill_detail(skill)
			for i in range(3): await process_frame
			for child in view._skill_list_panel.get_children():
				if child is Button:
					_ui_check("%s %s fully visible while showing %s" % [label, child.name, str(skill.get("id", ""))], clip.encloses(child.get_global_rect()))
		view._show_skill_detail(unit.skills[0])
		for i in range(3): await process_frame
	_layout_checks(label)
	await _capture(label + "_skills.png")

## 一番近いスクロールの見える範囲（無ければ画面全体）
func _visible_clip(node: Node) -> Rect2:
	var n := node.get_parent()
	while n != null:
		if n is ScrollContainer:
			return (n as ScrollContainer).get_global_rect()
		n = n.get_parent()
	return Rect2(Vector2.ZERO, Vector2(1280, 720))

## 2026-12-14 ユーザーが採用した画面（01C・02C・03B・04C・05B）の並び。
func _layout_checks(label: String) -> void:
	var boss_panel: Control = view.find_child("BossPanel",true,false)
	var order: Control = view.find_child("TurnOrderBackdrop",true,false)
	var speed: Control = view.find_child("BattleSpeedButton",true,false)
	var log_button: Control = view.find_child("LogButton",true,false)
	var menu_button: Control = view.find_child("BattleMenuButton",true,false)
	var field: Rect2 = view._battlefield.get_global_rect()
	# 前の「最新の行動と結果」の欄は出さない（技の名前の帯に替わった）。文字は今までどおり作っている
	_ui_check(label + " latest info hidden", not view.find_child("LatestInfoPanel",true,false).is_visible_in_tree())
	# 上の段: ボス・行動順・（倍速／LOG・メニュー）の3つが、上端と下端をそろえて横に並び、重ならない
	_ui_check(label + " top row order", boss_panel.get_global_rect().end.x <= order.get_global_rect().position.x and order.get_global_rect().end.x <= speed.get_global_rect().position.x)
	_ui_check(label + " top row same top", is_equal_approx(boss_panel.get_global_rect().position.y, order.get_global_rect().position.y) and is_equal_approx(order.get_global_rect().position.y, speed.get_global_rect().position.y))
	_ui_check(label + " top row same bottom", is_equal_approx(boss_panel.get_global_rect().end.y, order.get_global_rect().end.y) and is_equal_approx(order.get_global_rect().end.y, log_button.get_global_rect().end.y) and is_equal_approx(log_button.get_global_rect().end.y, menu_button.get_global_rect().end.y))
	# 倍速のボタンは、下の LOG とメニューを合わせた幅（2026-12-14「小さくなっている」への対応）
	_ui_check(label + " speed button fills its column", is_equal_approx(speed.get_global_rect().position.x, log_button.get_global_rect().position.x) and is_equal_approx(speed.get_global_rect().end.x, menu_button.get_global_rect().end.x) and speed.size.y >= 32)
	for pair in [[speed, log_button], [speed, menu_button], [log_button, menu_button]]:
		_ui_check("%s %s clear of %s" % [label, pair[0].name, pair[1].name], not pair[0].get_global_rect().intersects(pair[1].get_global_rect()))
	for c in [boss_panel, order, speed, log_button, menu_button, view.find_child("BossTurnChip",true,false)]:
		_ui_check(label + " inside " + str(c.name), _inside(c))
	_ui_check(label + " top row above battlefield", boss_panel.get_global_rect().end.y <= field.position.y)
	_ui_check(label + " battlefield height", view._battlefield.size.y >= 260)
	_ui_check(label + " HP panels inside", _inside(view._party_rows))
	_ui_check(label + " commands below turn order", view._command_area.get_global_rect().position.y >= view._turn_order_panel.get_global_rect().end.y)
	# やめるは、メニューの中
	_ui_check(label + " quit only in menu", not view._quit_button.is_visible_in_tree())

## メニュー: 押すと開き、やめる（と REWIND・やり直す）が中に収まって見え、もう一度押すと閉じる。戦闘は進まない。
func _menu_checks(label: String) -> void:
	var button: Control = view.find_child("BattleMenuButton",true,false)
	var before: Dictionary = view.session.battle.snapshot().duplicate(true)
	await _click(button)
	var panel: Control = view.find_child("BattleMenuPanel",true,false)
	_ui_check(label + " menu opens inside", _inside(panel))
	_ui_check(label + " quit in menu", _inside(view._quit_button) and panel.get_global_rect().encloses(view._quit_button.get_global_rect()))
	await _capture(label + "_menu.png")
	await _click(button)
	_ui_check(label + " menu closes", not panel.is_visible_in_tree())
	_ui_check(label + " menu keeps the battle", before == view.session.battle.snapshot())
