class_name RBMShaderPrep
extends Control
## 起動して最初の1回だけの準備（2026-12-25）: 絵の効果（シェーダー）を全部、1コマに1つずつ小さく描いておく。
##
## ANGLE で描く PC（Intel のグラフィックなど）では、初めて描く効果の準備に1つ 0.1〜0.5 秒かかり、最初の戦闘の技の途中で画面が止まる
## （標準の OpenGL では 0.05 秒まで）。準備した物は PC に残る（user://shader_cache）ので、2回目の起動からは何もしない。
## - いつ: 起動の HAMAL のロゴの前（RBMLogoIntro が終わるまで待つ）。書き出したゲームだけ。
## - やり直す時: 描き方・グラフィックの名前と版・ゲームのファイルのどれかが変わった時（アップデート・ドライバーの更新）。
## - 効果は src/bossmaker と ally_awakening の .gdshader 全部と、スクリプトの中に書いてある物（SCRIPT_SHADERS）。
##   効果の無い描き方も、混ぜ方（普通・加算・アルファ掛け済み）と形（四角・多角形・線・並べる円・縁の付いた箱）ごとに1回ずつ描く。
## - 同じ効果でも、描く形が違うと準備は別になる。四角のほかの形で描いている効果は SHAPED に書く
##   （ANGLE で全部の画面を動かして、保存された物 user://shader_cache で確かめた。2026-12-25）。
signal finished

const DIRS := ["res://src/bossmaker", "res://ally_awakening"]
## スクリプトの中に書いてある効果（スクリプト、定数の名前）。書き足し忘れは test_rbm_shader_prep.gd が見つける。
const SCRIPT_SHADERS := [
	["visuals/rbm_musha_aura_shaders.gd", "POST"], ["visuals/rbm_musha_aura_shaders.gd", "BLOT"], ["visuals/rbm_musha_aura_shaders.gd", "ALLY"],
	["visuals/rbm_musha_brush.gd", "SHADER_CODE"], ["visuals/rbm_musha_frame_presentation.gd", "FLAT_SHADER"], ["visuals/rbm_musha_glyph.gd", "INK_SHADER_CODE"],
	["visuals/rbm_musha_ink_director.gd", "RIM_SHADER"], ["visuals/rbm_musha_ink_director.gd", "POOL_SHADER"],
	["visuals/rbm_musha_ink_director.gd", "HUD_OVER_SHADER"], ["visuals/rbm_musha_ink_director.gd", "SPACE_SHADER"],
	["title_rooms/rbm_title_boot_sequence.gd", "SHADER"],
]
const SHAPED := [
	["res://src/bossmaker/visuals/encounter/rbm_encounter_sprite.gdshader", Shape.POLYGON],
	["res://src/bossmaker/visuals/encounter/rbm_encounter_sprite.gdshader", Shape.LINE],
	["res://src/bossmaker/visuals/encounter/shaders/rbm_intro_musha_ink.gdshader", Shape.POLYGON],
	["res://src/bossmaker/visuals/encounter/shaders/rbm_encounter_cool.gdshader", Shape.POLYGON],
	["res://src/bossmaker/visuals/hero_boss/shaders/ribbon.gdshader", Shape.POLYGON],
	["res://src/bossmaker/visuals/fxbook/shaders/puffs.gdshader", Shape.POLYGON],
	["res://src/bossmaker/visuals/fxbook/shaders/rocks.gdshader", Shape.POLYGON],
	["res://src/bossmaker/visuals/fxbook/shaders/liquid_field.gdshader", Shape.POLYGON],
]
const BLENDS := [CanvasItemMaterial.BLEND_MODE_MIX, CanvasItemMaterial.BLEND_MODE_ADD, CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA]
enum Shape { QUAD, POLYGON, LINE, COPIES, BOX }
const InkDots := preload("res://src/bossmaker/visuals/rbm_musha_ink_dots.gd")
const AuraShaders := preload("res://src/bossmaker/visuals/rbm_musha_aura_shaders.gd")
const BACK := Color("05070f")
const CREAM := Color("f6f1e4")
const DIM := Color("18203a")
## 進み具合の四角の数
const MARKS := 24
## 窓が出てから始める
const START_FRAMES := 6

## テスト・確かめ用: -1 = 通常、0 = しない、1 = する
static var override := -1

## [材質を作る関数, 形]
var _jobs: Array[Array] = []
var _at := 0
var _wait := START_FRAMES
var _spot: Node2D
var _shape := Shape.QUAD
var _dots := InkDots.new()
var _words: Control

static func mark_path() -> String:
	return RBMEdition.data_root().path_join("shader_prep.json")

static func needed() -> bool:
	if override >= 0:
		return override == 1
	return RenderingServer.get_current_rendering_driver_name() == "opengl3_angle" and _read_mark() != key()

## 準備をやり直すかを決める印（グラフィックと、ゲームのファイルの大きさと日時）
static func key() -> String:
	var parts := PackedStringArray([RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])
	var exe := OS.get_executable_path()
	for f in [exe, exe.get_basename() + ".pck"]:
		if FileAccess.file_exists(f):
			parts.append("%d-%d" % [FileAccess.get_size(f), FileAccess.get_modified_time(f)])
	return "|".join(parts).md5_text()

static func _read_mark() -> String:
	var json := JSON.new()
	if not FileAccess.file_exists(mark_path()) or json.parse(FileAccess.get_file_as_string(mark_path())) != OK or not (json.data is Dictionary):
		return ""
	return str(json.data.get("key", ""))

static func _write_mark() -> void:
	DirAccess.make_dir_recursive_absolute(mark_path().get_base_dir())
	var f := FileAccess.open(mark_path(), FileAccess.WRITE)
	if f != null: # 書けなくても遊べる（次の起動でもう一度準備する）
		f.store_string(JSON.stringify({"key": key()}))

static func shader_paths() -> PackedStringArray:
	var out := PackedStringArray()
	for d: String in DIRS:
		_collect(d, out)
	return out

static func _collect(dir: String, out: PackedStringArray) -> void:
	for entry in ResourceLoader.list_directory(dir):
		if entry.ends_with("/"):
			_collect(dir.path_join(entry.trim_suffix("/")), out)
		elif entry.ends_with(".gdshader"):
			out.append(dir.path_join(entry))

static func script_shader(spec: Array) -> Shader:
	var script := load("res://src/bossmaker/" + str(spec[0])) as GDScript
	if script == AuraShaders: # 使う時に、共通の関数を足した物になる
		return AuraShaders.material(str(spec[1]).to_lower()).shader
	var s := Shader.new()
	s.code = script.get_script_constant_map()[spec[1]]
	return s

static func _with(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	return m

static func _plain(blend: int) -> CanvasItemMaterial:
	if blend == CanvasItemMaterial.BLEND_MODE_MIX:
		return null
	var m := CanvasItemMaterial.new()
	m.blend_mode = blend as CanvasItemMaterial.BlendMode
	return m

func _init() -> void:
	name = "ShaderPrep"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for blend: int in BLENDS:
		for shape: int in [Shape.QUAD, Shape.POLYGON, Shape.LINE]:
			_jobs.append([_plain.bind(blend), shape])
	for shape: int in [Shape.COPIES, Shape.BOX]:
		_jobs.append([_plain.bind(CanvasItemMaterial.BLEND_MODE_MIX), shape])
	for p in shader_paths():
		_jobs.append([func() -> Material: return _with(load(p)), Shape.QUAD])
	for shaped: Array in SHAPED:
		_jobs.append([func() -> Material: return _with(load(shaped[0])), shaped[1]])
	for spec: Array in SCRIPT_SHADERS:
		_jobs.append([func() -> Material: return _with(script_shader(spec)), Shape.QUAD])
	_spot = Node2D.new()
	_spot.draw.connect(_draw_spot)
	add_child(_spot)
	var cover := ColorRect.new()
	cover.color = BACK
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cover)
	_words = Control.new()
	_words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_words.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_words.draw.connect(_draw_words)
	add_child(_words)

func total() -> int:
	return _jobs.size()

func done() -> int:
	return _at

func _process(_delta: float) -> void:
	if _wait > 0:
		_wait -= 1
		return
	if _at >= _jobs.size():
		_write_mark()
		set_process(false)
		finished.emit()
		queue_free()
		return
	_spot.material = _jobs[_at][0].call()
	_shape = _jobs[_at][1]
	_spot.queue_redraw()
	_at += 1
	_words.queue_redraw()

func _draw_spot() -> void:
	match _shape:
		Shape.QUAD:
			_spot.draw_rect(Rect2(0, 0, 4, 4), BACK)
		Shape.POLYGON:
			_spot.draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(4, 0), Vector2(0, 4)]), BACK)
		Shape.LINE:
			_spot.draw_line(Vector2(0, 0), Vector2(4, 4), BACK, 2.0)
		Shape.COPIES:
			_dots.begin()
			_dots.add(Vector2(2, 2), 2.0)
			_dots.flush(_spot)
		Shape.BOX:
			_spot.draw_style_box(_box(), Rect2(0, 0, 4, 4))

## 縁の付いた箱（9つに分けて描く絵。画面のボタンや札の下地）
static func _box() -> StyleBoxTexture:
	var pic := Image.create(3, 3, false, Image.FORMAT_RGBA8)
	pic.fill(BACK)
	var box := StyleBoxTexture.new()
	box.texture = ImageTexture.create_from_image(pic)
	box.set_texture_margin_all(1.0)
	return box

func _draw_words() -> void:
	RBMDesktop.draw_text(_words, 0, 164, tr("準備をしています"), 12, CREAM, true, HORIZONTAL_ALIGNMENT_CENTER, 640)
	var x := 320.0 - MARKS * 4.0
	for i in MARKS:
		RBMDesktop.rect(_words, x + i * 8, 188, 6, 6, CREAM if i * _jobs.size() < _at * MARKS else DIM)
