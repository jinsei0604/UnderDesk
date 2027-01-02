extends Resource
## 先に1コマずつ描いておいた場面（表示専用）。絵は色の番号（0 = 何も無い）だけを持ち、1コマずつ圧縮してある。
## その場で計算すると重い立体の場面を、どのパソコンでも同じ速さで出すために使う（出すのは rbm_box_unlock_fx.gd の Screen）。

@export var size := Vector2i(640, 360)
## 番号の色（0番は透明）
@export var colors := PackedColorArray()
## コマごとの、data の中の終わりの場所
@export var ends := PackedInt32Array()
@export var data := PackedByteArray()
## コマごとの目印の場所（ドット。鍵の場面では、鍵の持ち手のまん中）
@export var marks := PackedVector2Array()

func count() -> int:
	return ends.size()

## i コマ目の絵（1ドット = 1バイトの色の番号）。
func pixels(i: int) -> PackedByteArray:
	return data.slice(0 if i == 0 else ends[i - 1], ends[i]).decompress(size.x * size.y, FileAccess.COMPRESSION_DEFLATE)

func add(image: PackedByteArray, mark := Vector2.ZERO) -> void:
	data.append_array(image.compress(FileAccess.COMPRESSION_DEFLATE))
	ends.append(data.size())
	marks.append(mark)
