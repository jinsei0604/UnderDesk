extends GutTest
## 矢印キーで見た目どおりの隣へ移ること（2027-01-02、src/bossmaker/rbm_arrow_keys.gd）と、追加した画面の Esc。

const ArrowKeys := preload("res://src/bossmaker/rbm_arrow_keys.gd")
const ReportCard := preload("res://src/bossmaker/social/rbm_report_card.gd")

var _dir := ""

func before_each() -> void:
	_dir = "user://test_arrow_keys_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_dir)
	RBMLocalStageRepository.set_stages_dir_for_testing(_dir)
	RBMDeskFx.mode = "off"

func after_each() -> void:
	RBMDeskFx.mode = ""
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	for f in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(f))
	DirAccess.remove_absolute(_dir)

func _place(parent: Node, n: String, r: Rect2, disabled := false) -> Button:
	var b := Button.new()
	b.name = n
	b.position = r.position
	b.size = r.size
	b.custom_minimum_size = r.size
	b.disabled = disabled
	parent.add_child(b)
	return b

func _next(b: Control, side: Side) -> String:
	var to := ArrowKeys.neighbor(b, side)
	return "" if to == null else String(to.name)

func test_left_and_right_stay_on_the_same_row() -> void:
	var root := Control.new()
	add_child_autoqfree(root)
	_place(root, "Sign", Rect2(28, 48, 254, 60))  # 札のすぐ上の大きな看板
	var a := _place(root, "A", Rect2(28, 116, 162, 40))
	var b := _place(root, "B", Rect2(202, 116, 92, 40))
	_place(root, "Off", Rect2(302, 116, 90, 40), true)
	_place(root, "C", Rect2(402, 116, 92, 40))
	_place(root, "Card", Rect2(200, 160, 240, 270))
	await wait_process_frames(2)
	assert_eq(_next(a, SIDE_RIGHT), "B", "not the sign above it")
	assert_eq(_next(b, SIDE_LEFT), "A")
	assert_eq(_next(b, SIDE_RIGHT), "C", "a disabled button is skipped")
	assert_eq(_next(b, SIDE_BOTTOM), "Card")
	assert_eq(_next(a, SIDE_TOP), "Sign")

func test_down_prefers_the_same_column_unless_it_is_far_away() -> void:
	var root := Control.new()
	add_child_autoqfree(root)
	var tab := _place(root, "Tab", Rect2(40, 40, 60, 30))
	_place(root, "Content", Rect2(130, 90, 300, 80))
	_place(root, "Back", Rect2(32, 650, 150, 40))
	var box := _place(root, "Box", Rect2(470, 2, 104, 32))
	_place(root, "Page", Rect2(772, 38, 72, 30))
	_place(root, "Slot", Rect2(440, 140, 128, 166))
	await wait_process_frames(2)
	assert_eq(_next(tab, SIDE_BOTTOM), "Content", "not the button at the far bottom")
	assert_eq(_next(box, SIDE_BOTTOM), "Slot", "not the page on the other side")

func test_rows_hidden_by_another_list_are_not_chosen() -> void:
	var root := Control.new()
	add_child_autoqfree(root)
	var outside := _place(root, "Outside", Rect2(0, 0, 100, 30))
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(200, 0)
	scroll.size = Vector2(120, 60)
	root.add_child(scroll)
	var box := VBoxContainer.new()
	scroll.add_child(box)
	var rows: Array = []
	for i in 6:
		rows.append(_place(box, "Row%d" % i, Rect2(0, 0, 100, 30)))
	await wait_process_frames(3)
	assert_eq(_next(outside, SIDE_RIGHT), "Row0")
	assert_eq(_next(rows[1], SIDE_BOTTOM), "Row2", "the next row of its own list, even while it is out of sight")
	scroll.scroll_vertical = 9999
	await wait_process_frames(2)
	assert_ne(_next(outside, SIDE_RIGHT), "Row0", "scrolled away")

func _key(code: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		get_viewport().push_input(e)
		await wait_process_frames(1)

func test_the_creator_entrance_moves_between_its_cards_and_the_samples_close_with_escape() -> void:
	var game := RBMGameRoot.new()
	add_child_autoqfree(game)
	await wait_process_frames(4)
	game._on_create_pressed()
	await wait_process_frames(6)
	var entry := game.creator_entry
	assert_true(entry.visible and entry._top_panel.visible)
	var new_card := entry.find_child("NewBossButton", true, false) as Control
	new_card.grab_focus()
	await _key(KEY_RIGHT)
	assert_eq(String(get_viewport().gui_get_focus_owner().name), "EditSavedBossButton")
	assert_true(new_card.get_focus_neighbor(SIDE_RIGHT).is_empty(), "only for that one press")
	await _key(KEY_DOWN)
	assert_eq(String(get_viewport().gui_get_focus_owner().name), "SampleStripButton")
	await _key(KEY_LEFT)
	assert_eq(String(get_viewport().gui_get_focus_owner().name), "BackToRootButton")
	await _key(KEY_UP)
	assert_eq(String(get_viewport().gui_get_focus_owner().name), "NewBossButton")
	entry.open_samples()
	await wait_process_frames(2)
	assert_false(entry._top_panel.visible)
	await _key(KEY_ESCAPE)
	assert_true(entry._top_panel.visible, "back to the entrance")
	assert_false(entry._sample_panel.visible)
	assert_true(entry.visible, "not out of the creator")

func test_the_report_paper_keeps_the_keys_and_escape_closes_only_the_paper() -> void:
	var host := Control.new()
	host.size = Vector2(1280, 720)
	add_child_autoqfree(host)
	var back := _place(host, "Behind", Rect2(900, 600, 200, 40))
	back.grab_focus()
	var card: ReportCard = ReportCard.open(host, "ボス")
	await wait_process_frames(3)
	assert_true(card.is_ancestor_of(get_viewport().gui_get_focus_owner()), "the paper takes the keys")
	assert_eq(back.get_focus_mode_with_override(), Control.FOCUS_NONE, "nothing behind it can be chosen")
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		for b in card.find_children("*", "Button", true, false):
			var to := ArrowKeys.neighbor(b, side)
			assert_true(to == null or card.is_ancestor_of(to) or not host.is_ancestor_of(to), "%s %d" % [b.name, side])
	var closed := [0]
	card.closed.connect(func() -> void: closed[0] += 1)
	await _key(KEY_ESCAPE)
	assert_eq(closed[0], 1)
	await wait_process_frames(2)
	assert_eq(get_viewport().gui_get_focus_owner(), back, "back where it was")
