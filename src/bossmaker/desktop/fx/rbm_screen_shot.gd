class_name RBMScreenShot
extends SubViewport
## 今出ている画面の写し（画面が切り替わる演出で、前の画面の窓や札を動かすのに使う）。
## GPU の中で写すだけで、CPU へは読み出さない。子の SubViewport は画面より先に描かれるので、作ったコマに
## 「1つ前のコマに出ていた画面」が写る。画面を切り替える直前に take() し、演出が終わったら片付ける。

const K := RBMDesktop.K
const CUT := preload("res://src/bossmaker/desktop/fx/rbm_screen_cut.gdshader")
const DOTS := Vector2(640, 360)

## host = 写しを置く部品（切り替わっても消えない物）。
static func take(host: Node) -> RBMScreenShot:
	var shot := RBMScreenShot.new()
	var screen := host.get_viewport().get_texture()
	shot.name = "ScreenShot"
	shot.size = Vector2i(screen.get_size())
	shot.disable_3d = true
	shot.transparent_bg = false
	shot.render_target_update_mode = SubViewport.UPDATE_ONCE
	var r := TextureRect.new()
	r.texture = screen
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.size = Vector2(shot.size)
	shot.add_child(r)
	host.add_child(shot)
	return shot

## 写しの一部（region、ドット）を c の (x, y) に描く。
func draw_part(c: CanvasItem, region: Rect2, x: float, y: float, m := Color.WHITE) -> void:
	c.draw_texture_rect_region(get_texture(), Rect2(Vector2(roundf(x), roundf(y)) * K, region.size * K), _source(region), m)

func _source(region: Rect2) -> Rect2:
	var s := Vector2(size) / DOTS
	return Rect2(region.position * s, region.size * s)

## 動かせる1枚。cut = true なら机の地の所を抜く（keep の四角の中は抜かない。region の左上からのドット）。
func piece(region: Rect2, cut := false, keep := Rect2()) -> Piece:
	var out := Piece.new()
	out.shot = self
	out.region = region
	if cut:
		var m := ShaderMaterial.new()
		m.shader = CUT
		m.set_shader_parameter("ground", RBMDesktop.ground_texture())
		var k := Rect2(region.position + keep.position, keep.size)
		m.set_shader_parameter("keep", Vector4(k.position.x, k.position.y, k.end.x, k.end.y) if keep.has_area() else Vector4.ZERO)
		out.material = m
	return out

class Piece:
	extends Control
	var shot: RBMScreenShot
	var region := Rect2()
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	## 元の場所から offset ドットだけ動かす
	func move(offset: Vector2) -> void:
		position = (region.position + offset).round() * K
	func _draw() -> void:
		if is_instance_valid(shot):
			shot.draw_part(self, region, 0, 0)
