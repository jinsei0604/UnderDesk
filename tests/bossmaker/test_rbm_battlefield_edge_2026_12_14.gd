extends GutTest
## 2026-12-14 の不具合の修正: 揺れの時に画面の端へのぞいた帯と、竜・武者の絵に残っていた線のかけら。
## - 帯: 戦場がずれた時だけ、その帯を埋める部品（rbm_battlefield_edge_fill.gdshader）が今の戦場の四角に合わせて出る。揺れの量・時間は変えない。
## - 背景の絵の続き（rbm_battlefield_bleed.gd）が、背景の子と、戦場の後ろにある。
## 実際の見た目は実GPUで確かめる（全ボス・全味方の技の端を調べる道具。2026-12-14 の記録）。

const Camera := preload("res://src/bossmaker/visuals/rbm_battlefield_camera.gd")
const Bleed := preload("res://src/bossmaker/visuals/rbm_battlefield_bleed.gd")

func _battlefield() -> Control:
	var canvas := Control.new()
	canvas.size = Vector2(1280, 720)
	add_child_autofree(canvas)
	var stage := Control.new()
	stage.size = Vector2(1280, 720)
	canvas.add_child(stage)
	var background := TextureRect.new()
	background.name = "FullScreenBattleBackground"
	background.texture = load("res://assets_bossmaker/battle/backgrounds/knight/background.png")
	stage.add_child(background)
	background.size = Vector2(1280, 720)
	return stage

func test_the_edge_fill_is_only_there_while_the_battlefield_is_off_the_screen() -> void:
	var stage := _battlefield()
	var parent := stage.get_parent()
	var camera := Camera.new()
	camera.attach(stage)
	var copy := parent.get_node("BattlefieldCameraEdgeCopy") as BackBufferCopy
	var fill := (copy.get_child(0) as ColorRect).material as ShaderMaterial
	assert_false(copy.visible, "hidden while nothing is shaken")
	assert_lt(copy.z_index, 20, "below the HUD")
	camera._offset = Vector2(6, -4)
	camera.apply()
	assert_eq(stage.position, Vector2(6, -4), "the shake itself is unchanged")
	assert_true(copy.visible)
	assert_eq(fill.get_shader_parameter("stage_rect"), Vector4(6, -4, 1286, 716))
	assert_eq((parent.get_node("BattlefieldCameraBacking") as Control).position, Vector2(6, -4), "the picture behind moves along")
	camera.cut(2, Vector2(640, 360))
	assert_false(copy.visible, "a close-up covers the whole screen")
	camera.reset_keep()
	assert_false(copy.visible)
	assert_eq(stage.position, Vector2.ZERO)
	camera.reset()
	await get_tree().process_frame
	assert_null(parent.get_node_or_null("BattlefieldCameraEdgeCopy"), "nothing is left behind")
	assert_null(parent.get_node_or_null("BattlefieldCameraBacking"))

## 画面全体の仕上げ（色ずれ・波紋）は、揺れている間だけ、読む範囲を今の戦場の四角に合わせる（枠の外の絵を取り込むと、端に明るい筋が出る）。
func test_the_finishing_pass_reads_only_inside_the_shaken_battlefield() -> void:
	var stage := _battlefield()
	var post := ColorRect.new()
	var material := ShaderMaterial.new()
	material.shader = load(Camera.POST_SHADER)
	post.material = material
	stage.add_child(post)
	var camera := Camera.new()
	camera.attach(stage)
	camera._offset = Vector2(8, 0)
	camera.apply()
	var screen := stage.get_viewport_rect().size
	var shown := (stage.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, stage.size)).intersection(Rect2(Vector2.ZERO, screen))
	var area: Vector4 = material.get_shader_parameter("area")
	assert_almost_eq(area.x, shown.position.x / screen.x, 0.0001)
	assert_gt(area.x, 0.0, "the strip the battlefield left is not read")
	assert_almost_eq(area.z, shown.end.x / screen.x, 0.0001)
	camera.reset_keep()
	assert_eq(material.get_shader_parameter("area"), Vector4(0, 0, 1, 1), "back to the whole screen when the shake ends")
	camera.reset()

func test_a_stage_without_a_full_screen_background_gets_no_edge_parts() -> void:
	var canvas := Control.new()
	add_child_autofree(canvas)
	var stage := Control.new()
	canvas.add_child(stage)
	var camera := Camera.new()
	camera.attach(stage)
	assert_eq(canvas.get_child_count(), 1)
	camera._offset = Vector2(6, 0)
	camera.apply()
	assert_eq(stage.position, Vector2(6, 0))
	camera.reset()

func test_the_real_battle_screen_has_the_background_continuation() -> void:
	var view := RBMChallengeBattleView.new()
	add_child_autoqfree(view)
	var definition: Dictionary = RBMDataLoader.load_dict("res://data_bossmaker/definitions/test_definition_a.json")
	view.start_battle(definition, RBMBattleUiKit.ALL_VISIBLE)
	for i in range(3):
		await get_tree().process_frame
	var background: TextureRect = view._world_battle.background
	var bleed := background.get_node(Bleed.NODE_NAME) as Control
	assert_eq(bleed.size, background.size)
	assert_gt(Bleed.MARGIN, 46.0, "wider than the strongest shake (the dragon's awakening)")
	assert_eq(bleed.texture_repeat, CanvasItem.TEXTURE_REPEAT_MIRROR)

## 体から離れた線のかけら（竜の覚醒後の攻撃で見えていた黒い線など）が、絵に残っていない。
func test_no_stray_pieces_are_left_in_the_awakened_frames() -> void:
	var places := {
		"dragon_awakened/frames/09.png": Rect2i(566, 386, 12, 68),
		"dragon_awakened/frames/10.png": Rect2i(150, 298, 12, 28)}
	for i in range(12):
		places["musha_awakened/frames/%02d.png" % i] = Rect2i(131, 504, 10, 19)
	for path in places:
		var image: Image = (load("res://assets_bossmaker/battle/" + path) as Texture2D).get_image()
		assert_eq(image.get_region(places[path]).get_used_rect().size, Vector2i.ZERO, path)
		assert_gt(image.get_used_rect().size.x, 100, path + " still has its body")
