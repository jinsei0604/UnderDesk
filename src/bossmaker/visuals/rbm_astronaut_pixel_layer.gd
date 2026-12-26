extends Node2D
## Transparent nearest-neighbor raster layer; allocated only for this boss.
const Vfx = preload("res://src/bossmaker/visuals/rbm_astronaut_vfx.gd")
var viewport: SubViewport
var picture: TextureRect
var effects: Node2D
var unit := 116.0/66.0

## 画面の外側に余分に描く幅（この絵の画素）。揺れで絵をずらしても、端に絵の無い帯が出ない（2026-12-14）。
var margin := 0

func configure(canvas_size: Vector2, outer := 0) -> void:
	margin = outer
	viewport = SubViewport.new()
	var inner := Vector2i(ceil(canvas_size.x/unit),ceil(canvas_size.y/unit))
	viewport.size = inner+Vector2i(margin,margin)*2
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.gui_disable_input = true
	add_child(viewport)
	effects = Vfx.new()
	effects.canvas_size = Vector2(inner)
	effects.edge_margin = margin
	effects.position = Vector2(margin,margin)
	viewport.add_child(effects)
	picture = TextureRect.new()
	picture.texture = viewport.get_texture()
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size = Vector2(viewport.size)*unit
	add_child(picture)
	place(Vector2.ZERO)

## 絵を置く（shift: 揺れのずれ、画面の px）。
func place(shift: Vector2) -> void:
	picture.position = shift-Vector2(margin,margin)*unit

func advance(t: float) -> void:
	effects.age = t
	effects.queue_redraw()
