extends "res://src/bossmaker/visuals/encounter/rbm_defeat_stage_base.gd"
## 本体をキーポーズの絵（1画素=1ドット）で描くボス（金環の聖獣・白磁のカラー・熔鉱炉の番人・振り子の給仕長）の撃破の共通部分
## （2026-12-27。表示専用）。使うボスの build で set_key() を先に呼ぶ（prepare の中）。

const KNOCK := Vector2(18, 0)
var key_tex: Texture2D
var key_origin := Vector2(176, 155)
## 覚醒後の常時オーラ（本体の後ろ）と、その絵（どの技の何枚目か）・強さ
var aura: Node2D
var aura_pose := ["post_all", 4]
var aura_power := 1.0

func set_key(path: String, origin: Vector2) -> void:
	key_tex = load(path)
	key_origin = origin

## 足元（とどめで後ろへずれた後。ステージ／ドット）
func stand() -> Vector2:
	return home() + KNOCK

func ground() -> Vector2:
	return dot(stand())

func add_aura(f: RBMHeroFxBase, node: Node2D) -> void:
	aura = node
	f.back.add_child(aura)
	aura.setup()

func _step_all(f: RBMHeroFxBase, t: float) -> void:
	super._step_all(f, t)
	if is_instance_valid(aura):
		var g := dot(Vector2(bs.get("foot", home())))
		aura.show_pose(str(aura_pose[0]), int(aura_pose[1]), g - key_origin, g, aura_power, maxf(blow_t, 0.0) + 2.0)

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	if key_tex == null or mod.a <= 0.003:
		return
	var foot: Vector2 = Vector2(bs.foot) + Vector2(0, sink)
	ci.draw_texture_rect(key_tex, Rect2(foot - key_origin * 2.0, key_tex.get_size() * 2.0), false, mod)

static var _key_imgs := {}
func key_image() -> Image:
	var k := key_tex.resource_path
	if not _key_imgs.has(k):
		_key_imgs[k] = key_tex.get_image()
	return _key_imgs[k]

## 絵の中の、透明でない所。絵ごとに1回だけ調べて覚えておく（ほどける光の粒1つごとに聞かれる。毎回調べると1コマに 10ms かかった）
static var _key_used := {}
func key_used() -> Rect2i:
	var k := key_tex.resource_path
	if not _key_used.has(k):
		_key_used[k] = key_image().get_used_rect()
	return _key_used[k]

func pose_area(_pose: int, foot: Vector2) -> Rect2:
	var u := key_used()
	return Rect2(foot + (Vector2(u.position) - key_origin) * 2.0, Vector2(u.size) * 2.0)

## 上から下へ燃えて（ほどけて）消える。u 0〜1。絵の実際の高さに合わせる
func burn_down(u: float, dir: float = 0.80, grain: float = 0.09) -> void:
	var a := pose_area(0, stand())
	body["burn"] = u
	body["burn_from"] = Vector2(stand().x, a.position.y - 4.0)
	body["burn_axis"] = Vector2(0, 1)
	body["burn_reach"] = a.size.y + 12.0
	body["burn_dir"] = dir
	body["burn_grain"] = grain

## その時に燃えている高さ（ドット）
func burn_line(u: float) -> float:
	var a := pose_area(0, stand())
	return (a.position.y + (a.size.y + 4.0) * u) * 0.5

## 今の本体の絵を、足元 foot（ステージ）に立っている形のまま n 個の欠片に割る。hub: 細かく割れる所（ドット。INF で一様）
func shatter_key(parent: Node2D, foot: Vector2, n: int, seed_: int, hub: Vector2 = Vector2.INF) -> Node2D:
	var s := Shards.make(parent, key_tex)
	s.cut(Rect2(key_used()), dot(foot) - key_origin, 1.0, n, seed_, hub, key_image())
	return s
