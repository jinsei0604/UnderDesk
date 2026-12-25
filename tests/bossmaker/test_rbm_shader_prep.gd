extends GutTest
## 起動して最初の1回だけの準備（RBMShaderPrep、2026-12-25）。ANGLE で描く PC では、初めて使う効果（シェーダー）の準備に1つ 0.1〜0.5 秒
## かかる。戦闘の技の途中で止まらないよう、起動の HAMAL のロゴの前に全部済ませる。
## - 準備する物は、ゲームの効果の全部（.gdshader とスクリプトの中に書いた物）
## - するのは ANGLE の時だけ・1回だけ（グラフィックかゲームのファイルが変わったらもう一度）
## - 終わるまでロゴは始まらず、押しても下のタイトルへ漏れない

func before_each() -> void:
	_forget()

func after_each() -> void:
	RBMShaderPrep.override = -1
	RBMLogoIntro.play_override = -1
	_forget()

func _forget() -> void:
	if FileAccess.file_exists(RBMShaderPrep.mark_path()):
		DirAccess.remove_absolute(RBMShaderPrep.mark_path())

func _walk(dir: String, out: Array, ending: String = ".gdshader") -> void:
	for d in DirAccess.get_directories_at(dir):
		_walk(dir.path_join(d), out, ending)
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(ending):
			out.append(dir.path_join(f))

func test_every_shader_of_the_game_is_prepared() -> void:
	var found: Array = []
	for d in RBMShaderPrep.DIRS:
		_walk(d, found)
	var listed := Array(RBMShaderPrep.shader_paths())
	found.sort()
	listed.sort()
	assert_gt(found.size(), 60)
	assert_eq(listed, found)
	for p in listed:
		assert_eq((load(p) as Shader).get_mode(), Shader.MODE_CANVAS_ITEM, "2D の効果（四角に描いて準備できる）: " + p)

## 同じ効果でも、四角・多角形・線で準備が別になる。四角のほかの形で描く効果は SHAPED に書く
func test_effects_drawn_in_other_shapes_are_prepared_in_those_shapes_too() -> void:
	var paths := RBMShaderPrep.shader_paths()
	var seen := {}
	for shaped: Array in RBMShaderPrep.SHAPED:
		assert_true(paths.has(shaped[0]), str(shaped[0]))
		assert_ne(shaped[1], RBMShaderPrep.Shape.QUAD, "四角は全部の効果で描く")
		assert_false(seen.has(shaped), "同じ物を2回描かない")
		seen[shaped] = true
	var prep := autofree(RBMShaderPrep.new()) as RBMShaderPrep
	var plain := RBMShaderPrep.BLENDS.size() * 3 + 2
	assert_eq(prep.total(), plain + paths.size() + RBMShaderPrep.SHAPED.size() + RBMShaderPrep.SCRIPT_SHADERS.size())

## スクリプトの中に書いた効果を足した時に、SCRIPT_SHADERS へ書き忘れると落ちる
func test_every_shader_written_inside_a_script_is_prepared() -> void:
	var scripts: Array = []
	for d in RBMShaderPrep.DIRS:
		_walk(d, scripts, ".gd")
	var listed: Array = []
	for spec: Array in RBMShaderPrep.SCRIPT_SHADERS:
		listed.append("res://src/bossmaker/%s %s" % spec)
		var s := RBMShaderPrep.script_shader(spec)
		assert_eq(s.get_mode(), Shader.MODE_CANVAS_ITEM, str(spec))
		assert_true(s.code.strip_edges().begins_with("shader_type canvas_item;"), str(spec))
	var found: Array = []
	for path: String in scripts:
		if not "shader_type canvas_item" in FileAccess.get_file_as_string(path):
			continue
		var constants: Dictionary = (load(path) as GDScript).get_script_constant_map()
		for n: String in constants:
			if constants[n] is String and (constants[n] as String).strip_edges().begins_with("shader_type canvas_item"):
				found.append("%s %s" % [path, n])
	found.sort()
	listed.sort()
	assert_eq(listed, found)

func test_only_when_the_picture_is_drawn_with_angle() -> void:
	assert_false(RBMShaderPrep.needed(), "ここ（ヘッドレス）では要らない")

func test_the_mark_remembers_that_it_is_done_and_survives_a_broken_file() -> void:
	assert_eq(RBMShaderPrep._read_mark(), "", "まだしていない")
	RBMShaderPrep._write_mark()
	assert_eq(RBMShaderPrep._read_mark(), RBMShaderPrep.key(), "した後は同じ印")
	for broken in ["", "{", "[]", "{\"key\": 3}", "\u0001"]:
		var f := FileAccess.open(RBMShaderPrep.mark_path(), FileAccess.WRITE)
		f.store_string(broken)
		f.close()
		assert_ne(RBMShaderPrep._read_mark(), RBMShaderPrep.key(), "壊れていたらもう一度する: " + broken)

func test_the_logo_waits_until_everything_is_prepared() -> void:
	RBMShaderPrep.override = 1
	RBMLogoIntro.play_override = 1
	var root := RBMGameRoot.new()
	add_child_autoqfree(root)
	await get_tree().process_frame
	var logo := root.find_child("LogoIntro", false, false) as RBMLogoIntro
	var prep := logo.find_child("ShaderPrep", false, false) as RBMShaderPrep
	assert_not_null(prep, "ロゴの中で準備する")
	var launcher := root.find_child("TitleBootLauncher", true, false)
	for i in 12:
		await get_tree().process_frame
	assert_gt(prep.done(), 0)
	assert_false(logo._started, "準備の間はロゴを始めない")
	assert_false(launcher.can_process(), "タイトルも止まっている")
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	Input.parse_input_event(key)
	await get_tree().process_frame
	assert_false(logo._finishing, "準備の間は飛ばせない")
	assert_false(launcher._starting, "下のタイトルの START まで押さない")
	var total := prep.total()
	for i in total + 30:
		if not is_instance_valid(prep):
			break
		await get_tree().process_frame
	assert_false(is_instance_valid(prep), "全部終わったら消える")
	assert_eq(RBMShaderPrep._read_mark(), RBMShaderPrep.key(), "終わった印を残す")
	await get_tree().create_timer(0.4).timeout
	assert_true(logo._started, "続けてロゴが始まる")

func test_words_are_translated() -> void:
	var before := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	assert_eq(tr("準備をしています"), "Getting ready")
	TranslationServer.set_locale(before)
