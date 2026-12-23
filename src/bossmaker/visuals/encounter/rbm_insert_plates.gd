extends Resource
## カセットを差し込む場面（rbm_tv_entry.gd）の部屋のコマ画像（表示専用）。朝・夜で1つずつ。
## 640×360 の WebP（A はテレビのガラスの場所）をそのまま持ち、再生しながら1枚ずつ開く（全部を開くと 130MB になる）。
## 作る道具: prototypes/cassette_world_2026-12-21/tools/bake_insert_plates.gd

@export var first := 18
## コマの番号（first から）→ frames の番号。同じ絵が続く所は1枚にまとめてある。
@export var index := PackedInt32Array()
@export var frames: Array[PackedByteArray] = []

func slot(frame: int) -> int:
	return index[clampi(frame - first, 0, index.size() - 1)]

func decode(i: int) -> Image:
	var image := Image.new()
	return image if image.load_webp_from_buffer(frames[i]) == OK else null
