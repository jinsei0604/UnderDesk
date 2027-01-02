extends RefCounted
## 鍵を開ける立体の場面を1コマずつ描いて、色の番号の絵にして1つのファイルへ入れる（README.md）。
const Scene := preload("res://tools/key_scene/key_scene.gd")
const Reel := preload("res://src/bossmaker/author/fx/rbm_frame_reel.gd")
## 演出のコマは、ちょうどの数より少しだけ先（RBMDeskFx._advance）。ユーザーが見た動画と1ドットも違わないよう、そろえて焼く
const AHEAD := 0.001
var _gpu_verification_completed := false

func run_gpu_verification(tree: SceneTree, out: String) -> int:
	var scene := Scene.new()
	tree.root.add_child(scene)
	var reel := Reel.new()
	var count := int(Scene.T.end) + 34 # 光が箱の中へ引ききるまで
	var numbers := {0: 0} # 色 → 番号（0 = 透明）
	reel.colors.append(Color(0, 0, 0, 0))
	scene.pose(AHEAD)
	await RenderingServer.frame_post_draw
	for f in count:
		scene.pose(f + AHEAD)
		await RenderingServer.frame_post_draw
		var shot := scene.view.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		reel.add(_numbered(shot.get_data().to_int32_array(), numbers, reel), scene.bow)
	if reel.colors.size() > 32:
		push_error("色が多すぎる: %d" % reel.colors.size())
		return 1
	var path := out.path_join("unlock_key.res")
	var error := ResourceSaver.save(reel, path)
	print("KEY_BAKE_DONE ", reel.count(), "コマ ", reel.colors.size(), "色 ", reel.data.size(), "バイト ", error_string(error), " ", path)
	_gpu_verification_completed = error == OK
	return 0 if error == OK else 1

## 1ドット = 4バイトの絵を、1ドット = 1バイトの番号へ。初めての色には次の番号を付ける。
func _numbered(dots: PackedInt32Array, numbers: Dictionary, reel: Reel) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(dots.size())
	var last := 0
	var number := 0
	for i in dots.size():
		var dot := dots[i]
		if dot != last:
			last = dot
			var key := dot & 0xffffffff if dot & 0xff000000 else 0
			if not numbers.has(key):
				numbers[key] = reel.colors.size()
				reel.colors.append(Color8(key & 255, key >> 8 & 255, key >> 16 & 255))
			number = numbers[key]
		out[i] = number
	return out
