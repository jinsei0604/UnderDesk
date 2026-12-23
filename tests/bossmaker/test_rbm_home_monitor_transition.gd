extends GutTest

## ホーム画面モニター（左下「挑戦」／右下「ボス作成」、承認済み独立プレビュー
## の本実装）— 回帰テスト。
##
## 見た目・演出の質感（発光の強さ・タイミングの気持ちよさ等）はGUTでは
## 無理に検証せず、GPU実機のスクリーンショット/動画で別途確認する
## （ユーザー指示どおり）。ここでは以下だけを直接検証する:
##   - 確定Rect(左/右)が固定値のまま
##   - ホバー/クリック判定が各Rect（＝Controlのposition/size）に限定される
##   - 左クリックでChallenge遷移処理が呼ばれる
##   - 右クリックでCreator遷移処理が呼ばれる
##   - BOOT中の状態遷移(IDLE→BOOTING→タイトルへ戻るとIDLEへ復帰)が正常
##   - 二重入力/二重遷移が起きない
##
## 既存のdirtyな test_rbm_phase35_title_screen.gd には一切触れない
## （ユーザー指示どおり、新規ファイルとして追加）。

# 2026-12-21: パソコンのデスクトップの2つの窓（ホーム案A、ユーザー承認の試作 01）。
const CHALLENGE_RECT := Rect2(28.0, 60.0, 544.0, 516.0)
const CREATE_RECT := Rect2(596.0, 60.0, 544.0, 516.0)

func _make_root() -> RBMGameRoot:
	get_tree().root.size = Vector2i(1280, 720)
	var root := RBMGameRoot.new()
	add_child_autoqfree(root)
	await get_tree().process_frame
	await get_tree().process_frame
	return root

## test_rbm_e2e_full_journey.gd / test_rbm_phase35_step4_battle_ui.gdが既に
## 確立している「合成InputEventMouseButtonをgui_inputへ直接emitする」手法を
## そのまま踏襲する（RBMHomeMonitorPanelはPanelContainer系のControlと同様、
## gui_inputシグナルへの接続でクリックを検知するため）。
func _click(panel: RBMHomeMonitorPanel) -> void:
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	panel.gui_input.emit(release)

func _await_seconds(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds:
		await get_tree().process_frame
		var dt: float = get_tree().root.get_process_delta_time()
		if dt <= 0.0:
			dt = 1.0 / 60.0
		elapsed += dt

# =============================================================================
# 確定Rect
# =============================================================================

func test_confirmed_rects_are_fixed() -> void:
	assert_eq(RBMGameRoot.HOME_MONITOR_CHALLENGE_RECT, CHALLENGE_RECT, "left rect must not be re-adjusted")
	assert_eq(RBMGameRoot.HOME_MONITOR_CREATE_RECT, CREATE_RECT, "right rect must not be re-adjusted")

func test_monitor_panels_are_positioned_and_sized_from_the_confirmed_rect_only() -> void:
	var root := await _make_root()
	assert_eq(root._challenge_monitor.position, CHALLENGE_RECT.position)
	assert_eq(root._challenge_monitor.size, CHALLENGE_RECT.size)
	assert_eq(root._creator_monitor.position, CREATE_RECT.position)
	assert_eq(root._creator_monitor.size, CREATE_RECT.size)

# =============================================================================
# ホバー/クリック判定範囲
# =============================================================================

## GodotのControlは既定でposition/sizeそのものが当たり判定(_has_point)の
## 矩形になる——この2つが確定Rectと一致していることは、上のテストで既に
## 検証済み。ここでは実際にmouse_filter=STOPで入力を受け取る状態であり、
## かつそのControl自身の矩形がその外側へはみ出していないことを併せて
## 確認する。
func test_monitor_panels_accept_input_only_within_their_own_rect() -> void:
	var root := await _make_root()
	assert_eq(root._challenge_monitor.mouse_filter, Control.MOUSE_FILTER_STOP)
	assert_eq(root._creator_monitor.mouse_filter, Control.MOUSE_FILTER_STOP)
	assert_eq(root._challenge_monitor.get_rect(), CHALLENGE_RECT)
	assert_eq(root._creator_monitor.get_rect(), CREATE_RECT)

func test_hover_brings_that_window_to_the_front() -> void:
	# 2026-12-21: 乗せた窓が手前（見出しが赤茶）になり、押すボタンが明るくなる。もう一方を暗くはしない。
	var root := await _make_root()
	var home := root.find_child("DesktopHome", true, false) as RBMDesktopHome
	assert_eq(home.active, "challenge", "ふだんは挑戦が手前")
	assert_eq(home.hover, "")
	root._creator_monitor.mouse_entered.emit()
	assert_eq(home.active, "create")
	assert_eq(home.hover, "create")
	root._creator_monitor.mouse_exited.emit()
	assert_eq(home.hover, "")
	root._challenge_monitor.mouse_entered.emit()
	assert_eq(home.active, "challenge")
	assert_eq(home.hover, "challenge")
	assert_eq(root._creator_monitor.modulate, Color.WHITE)

# =============================================================================
# クリック→遷移
# =============================================================================

func test_left_click_eventually_triggers_challenge_transition() -> void:
	var root := await _make_root()
	_click(root._challenge_monitor)
	await _await_seconds(3.0)
	assert_true(root.challenge_entry.visible, "挑戦 monitor must navigate to Challenge")
	assert_false(root._title_screen.visible)

func test_right_click_eventually_triggers_creator_transition() -> void:
	var root := await _make_root()
	_click(root._creator_monitor)
	await _await_seconds(3.0)
	assert_true(root.creator_entry.visible, "ボス作成 monitor must navigate to Creator")
	assert_false(root._title_screen.visible)

## 2026-12-07 ユーザー: 押した時の英語の「LINK ESTABLISHED」は出さない。
## 2026-12-21: 照準・走査線・起動の電子音もやめ、窓が画面いっぱいへ広がる線（昔のパソコンの窓を開く時の線）だけにした。
## 音の合図は boot_started（押した瞬間に1回）。
func test_the_english_link_text_is_never_shown_but_still_cues_its_sound() -> void:
	var root := await _make_root()
	for monitor in [root._creator_monitor, root._challenge_monitor]:
		var status := monitor.find_child("HomeMonitorStatusLabel", true, false) as Label
		var trail := monitor.find_child("DesktopZoomTrail", true, false) as Control
		assert_not_null(trail, "窓が広がる線の部品")
		var cues := [0]
		monitor.boot_started.connect(func(): cues[0] += 1)
		_click(monitor)
		assert_eq(cues[0], 1, "%s: 押した瞬間に音の合図が1回" % monitor.name)
		var shown := false
		var elapsed := 0.0
		while elapsed < 2.0 and not root.creator_entry.visible and not root.challenge_entry.visible:
			await get_tree().process_frame
			elapsed += maxf(get_tree().root.get_process_delta_time(), 1.0 / 60.0)
			shown = shown or (status.is_visible_in_tree() and status.modulate.a > 0.01) or monitor._reticle.is_visible_in_tree() or monitor._panel_draw.is_visible_in_tree()
		assert_false(shown, "%s: 英語の文字・照準・走査線は画面に出さない" % monitor.name)
		assert_eq(cues[0], 1, "%s: 合図は1回だけ" % monitor.name)
		if root.creator_entry.visible:
			root._on_creator_exit_requested()
		if root.challenge_entry.visible:
			root._on_challenge_exit_requested()
		await _await_seconds(0.5)

# =============================================================================
# BOOT中の状態遷移
# =============================================================================

func test_boot_state_transitions_from_idle_to_booting_and_back_to_idle_on_return() -> void:
	var root := await _make_root()
	assert_eq(root._challenge_monitor._state, RBMHomeMonitorPanel._State.IDLE)

	_click(root._challenge_monitor)
	await get_tree().process_frame
	assert_eq(root._challenge_monitor._state, RBMHomeMonitorPanel._State.BOOTING, "must enter BOOTING immediately on click")

	await _await_seconds(3.0)
	assert_true(root.challenge_entry.visible)
	assert_eq(root._challenge_monitor._state, RBMHomeMonitorPanel._State.BOOTING, "stays BOOTING until the title screen is shown again")

	# 戻り導線: Challengeから戻るとタイトルのモニターは通常表示へ復帰する。
	root._on_challenge_exit_requested()
	assert_eq(root._challenge_monitor._state, RBMHomeMonitorPanel._State.IDLE, "returning to the title screen must reset to IDLE")
	assert_eq(root._challenge_monitor.position, CHALLENGE_RECT.position)
	assert_eq(root._challenge_monitor.size, CHALLENGE_RECT.size)
	assert_eq(root._challenge_monitor.mouse_filter, Control.MOUSE_FILTER_STOP, "interactivity must be restored")

func test_expand_animation_grows_the_same_control_toward_fullscreen() -> void:
	var root := await _make_root()
	var monitor: RBMHomeMonitorPanel = root._challenge_monitor
	_click(monitor)
	await get_tree().process_frame
	assert_true(root._title_screen.visible, "窓が広がる間はまだホームの上")
	assert_false(root.challenge_entry.visible)
	var elapsed := 0.0
	while elapsed < 2.0 and not root.challenge_entry.visible:
		await get_tree().process_frame
		elapsed += maxf(get_tree().root.get_process_delta_time(), 1.0 / 60.0)
	assert_true(root.challenge_entry.visible)
	assert_gt(elapsed, 0.1, "一瞬で切り替わらず、線が広がるのが見える")
	assert_lt(elapsed, 1.0, "待たされない（約0.3秒）")
	assert_eq(monitor.size, RBMHomeMonitorPanel.SCREEN_SIZE, "the same Control has grown to fill the screen after expansion")

# =============================================================================
# 二重入力/二重遷移防止
# =============================================================================

func test_double_click_on_the_same_panel_during_boot_is_ignored() -> void:
	var root := await _make_root()
	# GDScriptのラムダはローカル変数を値渡しでキャプチャするため、可変
	# 参照として使えるよう1要素配列に包む（このセッションで既に確認済みの
	# 定石）。
	var activation_count := [0]
	root._challenge_monitor.activated.connect(func(): activation_count[0] += 1)

	_click(root._challenge_monitor)
	await get_tree().process_frame
	_click(root._challenge_monitor)
	_click(root._challenge_monitor)
	await _await_seconds(3.0)

	assert_eq(activation_count[0], 1, "a second click mid-BOOT must not trigger a second activation")

func test_boot_on_one_panel_disables_input_on_the_other() -> void:
	var root := await _make_root()
	_click(root._challenge_monitor)
	await get_tree().process_frame
	assert_eq(root._creator_monitor.mouse_filter, Control.MOUSE_FILTER_IGNORE, "the other monitor must not be clickable while one is booting")
	await _await_seconds(3.0)

func test_clicking_the_other_panel_while_one_is_booting_does_not_start_a_second_boot() -> void:
	var root := await _make_root()
	var challenge_activations := [0]
	var creator_activations := [0]
	root._challenge_monitor.activated.connect(func(): challenge_activations[0] += 1)
	root._creator_monitor.activated.connect(func(): creator_activations[0] += 1)

	_click(root._challenge_monitor)
	await get_tree().process_frame
	# 反対側はmouse_filter=IGNOREになっているはずだが、念のためロジック側の
	# ガードも直接突いて二重遷移が起きないことを確認する。
	_click(root._creator_monitor)
	await _await_seconds(3.0)

	assert_eq(challenge_activations[0], 1)
	assert_eq(creator_activations[0], 0, "the other monitor must never activate while the first is still booting")

# ---------------------------------------------------------------------------
# 2026-12-21: 窓の絵・字は RBMDesktopHome が描く（モニターは押す所だけ）。

func test_each_window_art_is_drawn_by_the_desktop_home_and_never_blocks_clicks() -> void:
	var root := await _make_root()
	assert_null(root.find_child("TopMonitorBattlePreview", true, false))
	var home := root.find_child("DesktopHome", true, false) as RBMDesktopHome
	assert_not_null(home)
	assert_eq(home.mouse_filter, Control.MOUSE_FILTER_IGNORE, "clicks still reach the windows")
	assert_not_null(home._challenge_art, "挑戦の窓の絵")
	assert_not_null(home._create_art, "ボス作成の窓の絵")
	for pair in [[root._challenge_monitor, "challenge"], [root._creator_monitor, "create"]]:
		var monitor: RBMHomeMonitorPanel = pair[0]
		assert_true(monitor.desktop_style)
		assert_null(monitor.card_art, "前の版のカードの絵は出さない")
		assert_eq(monitor.get_global_rect(), RBMDesktopHome.window_rect(pair[1]), "押す所は描いた窓と同じ場所")
		assert_lt(home.get_index(), monitor.get_index(), "押す所は絵より手前")
	assert_false(root._title_background.visible, "the 3-frame home image is not shown behind the desktop")

func test_opening_a_window_shows_its_button_pressed() -> void:
	var root := await _make_root()
	var home := root.find_child("DesktopHome", true, false) as RBMDesktopHome
	assert_eq(home.pressed_window, "")
	_click(root._creator_monitor)
	assert_eq(home.pressed_window, "create", "開く間はボタンがへこんで見える")
	assert_eq(home.active, "create", "その窓が手前")
	await _await_seconds(1.5)

func test_the_home_looks_the_same_after_returning() -> void:
	var root := await _make_root()
	var home := root.find_child("DesktopHome", true, false) as RBMDesktopHome
	root._challenge_monitor.mouse_entered.emit()
	_click(root._challenge_monitor)
	await _await_seconds(1.5)
	assert_true(root.challenge_entry.visible)
	root._on_challenge_exit_requested()
	await get_tree().process_frame
	assert_true(home.is_visible_in_tree())
	assert_eq(home.pressed_window, "")
	assert_eq(root._challenge_monitor.get_global_rect(), CHALLENGE_RECT)
	assert_true((root._challenge_monitor.find_child("DesktopZoomTrail", true, false).get("trail") as Array).is_empty(), "窓が広がる線は残らない")

func test_home_texts_follow_the_language() -> void:
	var before := RBMLocale.current_locale()
	RBMLocale.set_locale("ja")
	var root := await _make_root()
	var home := root.find_child("DesktopHome", true, false) as RBMDesktopHome
	home.continue_entry = {}
	assert_eq(home.continue_text(), "作りかけのカセットはありません")
	RBMLocale.set_locale("en")
	await get_tree().process_frame
	for key in ["挑戦", "みんなのカセットで遊ぶ", "挑戦する", "ボス作成", "カセットを作って公開する", "作成する", "おしらせ", "つづき", "作りかけのカセットはありません"]:
		assert_ne(home.tr(key), key, "英語がある: " + key)
	assert_ne(home.continue_text(), "作りかけのカセットはありません")
	RBMLocale.set_locale(before)
