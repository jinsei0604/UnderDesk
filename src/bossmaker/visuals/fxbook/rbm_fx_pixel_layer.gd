class_name RBMFxPixelLayer
extends Node
## 線・粒の三角形を、キャラのドットと同じ大きさの画素（画面の半分の解像度）で描いて、2倍に拡大して重ねる層（2026-12-26）。
## 細い線や粒の縁が斜めになめらかに出て、ドット絵の上に別の絵を重ねたように見えるのを防ぐ。

var canvas: Node2D
var layer: Node2D
var viewport: SubViewport
var display: Sprite2D
var batches: Array = []

static func make(parent: Node2D, additive: bool) -> RBMFxPixelLayer:
	var h := RBMFxPixelLayer.new()
	h.layer = parent
	h.viewport = SubViewport.new()
	h.viewport.transparent_bg = true
	h.viewport.disable_3d = true
	h.viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	h.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	h.viewport.size = Vector2i(2, 2)
	h.add_child(h.viewport)
	h.canvas = Node2D.new()
	h.viewport.add_child(h.canvas)
	h.display = Sprite2D.new()
	h.display.centered = false
	h.display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	h.display.texture = h.viewport.get_texture()
	if additive:
		var sm := ShaderMaterial.new()
		sm.shader = RBMFxBook.shader("pixel_add")
		h.display.material = sm
	else:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
		h.display.material = m
	h.display.visible = false
	parent.add_child(h.display)
	parent.add_child(h)
	RenderingServer.frame_pre_draw.connect(h._sync)
	return h

func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_sync):
		RenderingServer.frame_pre_draw.disconnect(_sync)

func _sync() -> void:
	if not is_instance_valid(layer) or not layer.is_inside_tree():
		return
	var on := false
	for b in batches:
		if is_instance_valid(b) and b._p.size() > 0:
			on = true
	on = on and layer.is_visible_in_tree()
	display.visible = on
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if not on:
		return
	var vp := layer.get_viewport()
	var t := vp.get_final_transform() * layer.get_global_transform_with_canvas()
	var win := (vp.get_final_transform().basis_xform(vp.get_visible_rect().size)).abs()
	var size := Vector2i(ceili(win.x * 0.5), ceili(win.y * 0.5))
	if viewport.size != size:
		viewport.size = size
	viewport.canvas_transform = Transform2D(0.0, Vector2(0.5, 0.5), 0.0, Vector2.ZERO) * t
	display.transform = t.affine_inverse() * Transform2D(0.0, Vector2(2.0, 2.0), 0.0, Vector2.ZERO)
