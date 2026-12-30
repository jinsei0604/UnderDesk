extends RefCounted
## ボス図鑑の、覚醒できるボスの写真2枚（before_*.png = ふだんの姿、awakened_*.png = 覚醒した姿）を、本物の戦闘画面から写して作る（2026-12-30 ユーザー「覚醒後の姿はちゃんとオーラもいれて」）。
## 使い方（GPU が要る）: godot --path . --fixed-fps 60 --disable-vsync res://tools/gpu_runner.tscn -- --tool=res://tools/make_boss_book_photos.gd --output=<プロジェクト>/assets_bossmaker/ui/boss_book [--bosses=musha,dragon]
var _gpu_verification_completed := false
var tree: SceneTree
## ボスごとの、写す大きさ（1 = 戦闘画面と同じ）と、オーラがよく見えるコマ（始まってから何コマ目か）
const SHOTS := {
	"dragon": [1.0, 380], "musha": [1.5, 500], "astronaut": [1.5, 260], "gentleman": [1.5, 260], "plush": [1.5, 260],
	"hero_boss": [1.5, 320], "lion": [1.0, 620], "flower": [1.0, 440], "lava": [1.0, 560], "clock": [1.5, 380],
}
## ふだんの姿の写す大きさ（書いていないボスは 1）
const BEFORE_ZOOM := {"astronaut": 1.5}
## ふだんの姿の、写す所を右へずらす量（px。しっぽの長い竜が切れないように）
const BEFORE_SHIFT := {"dragon": 22}
## 写真の大きさ（px。図鑑の頁の、写真の内側と同じ）と、足もとから下のふちまで
const SIZE := Vector2i(380, 400)
const BELOW := 28
const BEFORE_SIZE := Vector2i(272, 212)
const BEFORE_BELOW := 14

func run_gpu_verification(scene_tree: SceneTree, directory: String) -> int:
	tree = scene_tree
	var bosses := ",".join(SHOTS.keys())
	for arg in OS.get_cmdline_user_args():
		if str(arg).begins_with("--bosses="):
			bosses = str(arg).get_slice("=", 1)
	tree.root.content_scale_size = Vector2i(1280, 720)
	tree.root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	DirAccess.make_dir_recursive_absolute(directory)
	for boss in bosses.split(","):
		await _take(boss, false, float(BEFORE_ZOOM.get(boss, 1.0)), 30, BEFORE_SIZE, BEFORE_BELOW, directory.path_join("before_%s.png" % boss))
		await _take(boss, true, SHOTS[boss][0], SHOTS[boss][1], SIZE, BELOW, directory.path_join("awakened_%s.png" % boss))
	_gpu_verification_completed = true
	return 0

func _take(boss: String, awakened: bool, zoom: float, wait: int, area: Vector2i, below: int, path: String) -> void:
	tree.root.size = Vector2i(roundi(1280 * zoom), roundi(720 * zoom))
	await tree.process_frame
	var stage := _stage(boss, awakened)
	for i in wait:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	var img := tree.root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var foot := Vector2i((stage._foot("boss") * zoom).round())
	var shift := 0 if awakened else int(BEFORE_SHIFT.get(boss, 0))
	img.get_region(Rect2i(foot + Vector2i(shift - area.x / 2, below - area.y), area)).save_png(path)
	print("SHOT ", path.get_file())
	stage.queue_free()
	for i in 6:
		await tree.process_frame

## 本物の戦闘のステージ。味方は写さない
func _stage(boss: String, awakened: bool) -> RBMBattleStage:
	var draft := RBMCreatorDraft.new()
	draft.boss_name = boss
	draft.appearance_id = "appearance_" + boss
	draft.hp = 3000
	draft.atk = 40
	draft.spd = 1
	draft.add_party_character("hero")
	draft.add_skill({"name": "Photo", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	var battle = RBMDefinitionLoader.start_battle(draft.to_definition(), 20261230).battle
	battle.is_awakened = awakened
	var stage := RBMBattleStage.new()
	stage.size = Vector2(1280, 720)
	stage.set_meta("fullscreen_formation", true)
	tree.root.add_child(stage)
	var bg := TextureRect.new()
	bg.name = "FullScreenBattleBackground"
	bg.texture = load("res://assets_bossmaker/battle/backgrounds/%s/background.png" % boss)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.add_child(bg)
	stage.move_child(bg, 0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.configure(battle, draft.appearance_id)
	stage.set_state(battle.presentation_state())
	stage._sound.muted = true
	for key in stage._visuals:
		if key != "boss":
			stage._visuals[key].modulate.a = 0.0
	return stage
