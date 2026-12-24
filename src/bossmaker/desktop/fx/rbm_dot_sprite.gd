class_name RBMDotSprite
extends Control
## 回したり大きさを変えたりしても、ドットの升目に合ったまま描く絵（押した時の短い演出の、飛ぶ物・はずむ物）。
## 場所・ずれはドット（1ドット = RBMDesktop.K px）。

const K := RBMDesktop.K
const SHADER := preload("res://src/bossmaker/desktop/fx/rbm_dot_sprite.gdshader")

var texture: Texture2D
## 絵の1ドットが何画素か（SubViewport で K 倍で描いた絵は 2）
var per_dot := 1.0
var shadow_offset := Vector2.ZERO
var shadow_alpha := 0.0
var tint := Color.WHITE
var _center := Vector2.ZERO
var _basis := Transform2D.IDENTITY
var _material: ShaderMaterial

func _init(t: Texture2D = null, p_per_dot := 1.0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture = t
	per_dot = p_per_dot
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	material = _material

func art_size() -> Vector2:
	return texture.get_size() / per_dot if texture != null else Vector2.ONE

## 絵の中心を center に、angle（ラジアン）回して、zoom 倍で置く。
func place(center: Vector2, angle := 0.0, zoom := Vector2.ONE) -> void:
	visible = true
	_center = center.round()
	_basis = Transform2D(angle, zoom, 0.0, Vector2.ZERO)
	var inv := _basis.affine_inverse()
	_material.set_shader_parameter("center", _center)
	_material.set_shader_parameter("row_x", Vector2(inv.x.x, inv.y.x))
	_material.set_shader_parameter("row_y", Vector2(inv.x.y, inv.y.y))
	_material.set_shader_parameter("art", art_size())
	_material.set_shader_parameter("per_dot", per_dot)
	_material.set_shader_parameter("shadow_at", shadow_offset.round())
	_material.set_shader_parameter("shadow_a", shadow_alpha)
	queue_redraw()

func _draw() -> void:
	if texture == null:
		return
	var h := art_size() / 2.0
	var r := Rect2(_basis * Vector2(-h.x, -h.y), Vector2.ZERO)
	for q in [Vector2(h.x, -h.y), h, Vector2(-h.x, h.y)]:
		r = r.expand(_basis * q)
	r = r.grow(1.0)
	if shadow_alpha > 0.0:
		r = r.merge(Rect2(r.position + shadow_offset, r.size))
	r.position += _center
	draw_texture_rect(texture, Rect2(r.position.floor() * K, r.size.ceil() * K), false, tint)
