extends Node2D
## Transparent nearest-neighbor raster layer; allocated only for this boss.
const Vfx = preload("res://src/bossmaker/visuals/rbm_astronaut_vfx.gd")
const Cosmos = preload("res://src/bossmaker/visuals/rbm_astronaut_cosmos.gdshader")
var viewport: SubViewport
var picture: TextureRect
var effects: Node2D
var cosmos: ColorRect
var unit := 116.0/66.0

## 画面の外側に余分に描く幅（この絵の画素）。揺れで絵をずらしても、端に絵の無い帯が出ない（2026-12-14）。
## 星雲の模様の格子（2画素）がずれないよう偶数にする。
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
	cosmos = ColorRect.new()
	cosmos.size = Vector2(viewport.size)
	cosmos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nebula := ShaderMaterial.new()
	nebula.shader = Cosmos
	nebula.set_shader_parameter("canvas_size",Vector2(viewport.size))
	cosmos.material = nebula
	cosmos.visible = false
	viewport.add_child(cosmos)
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

## 星雲の中心（effects と同じ座標で渡す）。
func set_cosmos_center(at: Vector2) -> void:
	cosmos.material.set_shader_parameter("center",at+Vector2(margin,margin))

func advance(t: float) -> void:
	cosmos.material.set_shader_parameter("age",t)
	effects.age = t
	effects.queue_redraw()
