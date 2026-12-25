extends "res://src/bossmaker/title_rooms/rbm_astronaut_title_room.gd"
## 宇宙飛行士の部屋に、START を押した後の「モニターへ寄って起動」（2026-12-21 ユーザー決定のタイトルの演出 A2）のための
## カメラ・補正・モニターの中の起動の画面を足した物。押す前の見た目は元の部屋と同じ（カメラを使っていない間は何も変えない）。
## 試作: C:\src\tools\claude-mc\title_boot_1221\room_proto2.gd（案B の起動ボタン・窓の枠は使わないので入れていない）。
## - 寄るほど画面全体を射影で補正して、モニターを正面から見た形にする（warp。斜めに傾いて見えないように）。
##   補正は部屋を映す TextureRect のシェーダー（display_mat）で行い、ここでは行列を渡すだけ。
## - 宇宙飛行士は手前の影として暗くなって外へ抜ける（astro_out）。モニターの光が部屋を照らす（screen_light・boot_light）。
## - 寄った時は、元の絵の階段の枠の上に、まっすぐな枠（draw_bezel）を重ねる。
## 部屋の座標は 640x360。描く大きさは base 倍（ウィンドウの画素に合わせる。RBMTitleBootLauncher が決める）。

const MON := Vector2(428.5, 164.5)   # モニターの画面の中心（部屋の座標）
const START_FOCUS := Vector2(320, 180)

var camera_active := false       # true の間だけ、カメラ（zoom・focus・warp）で位置と大きさを決める
var base := 1.0                  # 描く倍率（ビューポートの大きさ ÷ 640x360）
var zoom := 1.0                  # 部屋の拡大（1 = 今のまま）
var focus := START_FOCUS         # 画面の中心に来る点（部屋の座標）
var view_focus := START_FOCUS    # 部屋の端が見えないように寄せた後の中心
var screen_tex: Texture2D        # 起動の画面（SubViewport）
var screen_alpha := 0.0          # 起動の画面の濃さ
var screen_dark := 0.0           # 今の画面を暗くする（電源を切る）
var expand := 0.0                # 0 = モニターの形、1 = 見えている所いっぱい（まっすぐに）
var warp := 0.0                  # 0 = 今のまま、1 = モニターを正面から見た形（画面全体を射影で補正）
var display_mat: ShaderMaterial  # 部屋を映す TextureRect の補正シェーダー
var H := Basis.IDENTITY          # 部屋の座標 → 補正後の部屋の座標
var Hinv := Basis.IDENTITY
var astro_out := 0.0             # 宇宙飛行士が手前の影になって外へ抜ける（0〜1）
var screen_light := 1.0          # モニターの光（1 = 今の画面、0 = 消えた）
var boot_light := 0.0            # 起動の画面の水色の光

func advance(seconds: float) -> void:
	super.advance(seconds)
	if camera_active:
		apply_camera()

## 起動の前の状態へ戻す（タイトルをもう一度出す時）。
func reset_camera() -> void:
	camera_active = false
	base = 1.0
	zoom = 1.0
	focus = START_FOCUS
	view_focus = START_FOCUS
	screen_alpha = 0.0
	screen_dark = 0.0
	expand = 0.0
	warp = 0.0
	astro_out = 0.0
	screen_light = 1.0
	boot_light = 0.0
	scale = Vector2.ONE
	position = Vector2.ZERO
	H = Basis.IDENTITY
	Hinv = Basis.IDENTITY
	apply_identity_warp()
	queue_redraw()

## 補正のシェーダーを「そのまま読む」に戻す
func apply_identity_warp() -> void:
	if display_mat == null: return
	display_mat.set_shader_parameter("r0", Vector3(1, 0, 0))
	display_mat.set_shader_parameter("r1", Vector3(0, 1, 0))
	display_mat.set_shader_parameter("r2", Vector3(0, 0, 1))

func apply_camera() -> void:
	var hw := 320.0 / zoom
	var hh := 180.0 / zoom
	view_focus = Vector2(clampf(focus.x, hw, 640.0 - hw), clampf(focus.y, hh, 360.0 - hh))
	# 補正すると画面の端が映っていない所を読むので、補正の分だけ少し広く描いておく（余白）
	var zr := zoom / (1.0 + 0.14 * warp)
	var s := base * zr
	scale = Vector2(s, s)
	position = Vector2(320, 180) * base - view_focus * s
	_update_warp(zr)
	queue_redraw()

## 宇宙飛行士だけの余分な拡大（カメラが前へ出た分、手前の物ほど大きくなる）
func astro_k() -> float:
	return 1.0 + 0.7 * astro_out

func _draw() -> void:
	if rig.is_empty(): return
	draw_texture(ROOM, Vector2.ZERO)
	# ここから元の部屋と同じ（机の上のマウス・明かり・時計）
	draw_rect(Rect2(447,229,39,5),Color("1b2947"))
	draw_texture_rect_region(ROOM,Rect2(447,234,39,12),Rect2(486,241,26,7))
	stroke(Vector2(464,228),Vector2(468,236),Color("10182b"),2)
	draw_texture_rect_region(ROOM,Rect2(Vector2(413,234)+mouse_motion.round(),Vector2(27,12)),Rect2(447,229,38,17))
	for lamp in [Vector2(96,187),Vector2(403,64),Vector2(580,185)]:
		for j in range(4,0,-1):
			draw_circle(lamp,float(j)*9,Color(.015,.025,.06,.11),true,-1,false)
	draw_clock()
	draw_room_light()
	draw_monitor()
	# 宇宙飛行士（押す前は元と同じ。抜ける時は手前へ大きく、斜め下へ）
	var k := astro_k()
	var vf := view_focus
	var slide := Vector2(-0.5, 1.0) * 200.0 * astro_out * astro_out
	draw_set_transform(vf + (Vector2(338,322) - vf) * k + slide, 0, Vector2(k, k * .18))
	draw_circle(Vector2.ZERO,53,Color(.005,.01,.025,.32),true,-1,false)
	var origin: Vector2 = Vector2(rig.origin[0],rig.origin[1])
	var light: float = .018*sin(t*.71)+.008*sin(t*1.21)
	var sl := 0.78 + 0.22 * screen_light
	var shade: Color = Color(.68+light,.76+light,.91+light,1) * Color(sl, sl, sl, 1)
	shade = shade.lerp(Color(.05, .07, .12, 1), astro_out * 0.45).lerp(Color(.55, .85, .95, 1), boot_light * 0.12 * (1.0 - astro_out))
	draw_set_transform(vf + (origin - vf) * k + slide, 0, Vector2(k, k))
	draw_mesh(character_mesh,SEATED,Transform2D.IDENTITY,shade)
	draw_set_transform(Vector2.ZERO)
	draw_steam()
	var window_alpha: float=.10+.12*(.5+.5*sin(t*.35))
	draw_rect(Rect2(27,139,2,3),Color(.9,.61,.25,window_alpha))
	draw_rect(Rect2(18,157,2,2),Color(.66,.73,.90,window_alpha*.6))

## 丸めない screen_point（テクスチャを貼る網の目に使う）
func sp(p: Vector2) -> Vector2:
	var top: Vector2 = Vector2(356,129).lerp(Vector2(501,119),p.x/144)
	var bottom: Vector2 = Vector2(356,203).lerp(Vector2(501,207),p.x/144)
	return top.lerp(bottom,p.y/84)

## モニターの座標 p → 部屋の座標。expand でモニターの形から見えている所いっぱいの四角へ
func ep(p: Vector2) -> Vector2:
	var a := sp(p)
	if expand <= 0.0: return a
	var hw := 320.0 / zoom
	var hh := 180.0 / zoom
	var b := Vector2(lerpf(view_focus.x - hw, view_focus.x + hw, p.x / 144.0), lerpf(view_focus.y - hh, view_focus.y + hh, p.y / 84.0))
	return a.lerp(hp(Hinv, b), expand)

## 起動の画面を、8×8 の網の目に分けて貼る（モニターの形に合わせてゆがめるため）。
## 64枚を1回で描く。1枚ずつ描くと、1枚ごとに GPU のバッファを作り直し、ANGLE で描く PC では寄る間ずっと 50コマ/秒に落ちた（2026-12-25）。
func tex_quad(r: Rect2, tex: Texture2D, a: float) -> void:
	var n := 8
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for j in range(n):
		for i in range(n):
			var u0 := float(i) / n
			var u1 := float(i + 1) / n
			var v0 := float(j) / n
			var v1 := float(j + 1) / n
			var corner := pts.size()
			var quad := PackedVector2Array([
				ep(r.position + r.size * Vector2(u0, v0)), ep(r.position + r.size * Vector2(u1, v0)),
				ep(r.position + r.size * Vector2(u1, v1)), ep(r.position + r.size * Vector2(u0, v1))])
			for k in Geometry2D.triangulate_polygon(quad):
				indices.append(corner + k)
			pts.append_array(quad)
			uvs.append_array(PackedVector2Array([Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]))
	var colors := PackedColorArray()
	colors.resize(pts.size())
	colors.fill(Color(1, 1, 1, a))
	if indices.is_empty(): return
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, pts, colors, uvs, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())

func flat_quad(r: Rect2, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([ep(r.position), ep(r.position + Vector2(r.size.x, 0)), ep(r.end), ep(r.position + Vector2(0, r.size.y))]), col)

func draw_monitor() -> void:
	draw_bezel()
	# ここから元の部屋と同じ（今の編集画面）
	var glow: float=.95+.02*sin(t*.71)
	screen_rect(Rect2(0,0,144,84),Color(.10,.16,.27,1)*Color(glow,glow,glow,1))
	screen_rect(Rect2(0,0,144,5),Color("597eaa"))
	screen_rect(Rect2(0,76,144,8),Color("263c5b"))
	screen_rect(Rect2(3,8,20,65),Color("293d59"))
	screen_rect(Rect2(112,8,29,65),Color("263852"))
	for x in range(28,109,10):stroke(screen_point(Vector2(x,10)),screen_point(Vector2(x,72)),Color(.31,.47,.61,.25))
	for y in range(12,72,10):stroke(screen_point(Vector2(27,y)),screen_point(Vector2(107,y)),Color(.31,.47,.61,.25))
	var frame: Texture2D=ASTRO_WORK if mouse_work>.5 else ASTRO
	draw_texture_rect_region(frame,Rect2(415,139,22,46),Rect2(33,20,32,67),Color(.75,.82,.95,1))
	draw_texture_rect_region(ASTRO,Rect2(360,140,11,23),Rect2(33,20,32,67),Color(.60,.72,.84,1))
	draw_texture_rect_region(ASTRO_WORK,Rect2(360,170,11,23),Rect2(33,20,32,67),Color(.60,.72,.84,1))
	for i in range(5):
		var yy: float=14+i*11
		screen_rect(Rect2(117,yy,18,2),Color("5d738c"))
		screen_rect(Rect2(117,yy+4,8+(i*5)%12,2),Color("3e5977"))
	for i in range(4):screen_rect(Rect2(117+i*5,68,4,4),[Color("9dadae"),Color("465576"),Color("6092a4"),Color("af8359")][i])
	var step: int=int(t/3.0)%4
	screen_rect(Rect2(31+step*15,79,10,2),Color("7698b4"))
	var col: Color=Color(.56,.74,.86,.40+.12*sin(t))
	for p in [Vector2(407,136),Vector2(442,136),Vector2(407,188),Vector2(442,188)]:draw_rect(Rect2(p,Vector2(2,2)),col)
	var cursor_shape: Array=[Vector2(0,0),Vector2(0,9),Vector2(2,7),Vector2(4,11),Vector2(6,10),Vector2(4,6),Vector2(8,6)]
	var cursor_poly: PackedVector2Array=PackedVector2Array()
	for p in cursor_shape:cursor_poly.append(screen_point(pointer+p))
	if screen_alpha < 1.0:
		draw_colored_polygon(cursor_poly,Color("bfdaeb"))
		var border: PackedVector2Array=cursor_poly.duplicate()
		border.append(border[0])
		draw_polyline(border,Color("15243b"),1,false)
	if mouse_work>.8 and (fposmod(t,1.15)<.13):
		screen_rect(Rect2(117,36,18,2),Color("8baec4"))
	# 押した後: 電源を切る → 起動の画面 → まっすぐに広がる
	if screen_dark > 0.0:
		flat_quad(Rect2(0, 0, 144, 84), Color(0.012, 0.03, 0.045, screen_dark))
	if screen_alpha > 0.0 and screen_tex != null:
		tex_quad(Rect2(0, 0, 144, 84), screen_tex, screen_alpha)

# ---- 正面から見た形への補正（射影）
const QUAD := [Vector2(356, 129), Vector2(501, 119), Vector2(501, 207), Vector2(356, 203)]
const RECT := [Vector2(356, 124), Vector2(501, 124), Vector2(501, 205), Vector2(356, 205)]

## 単位の正方形 → 四角形（Heckbert）。Basis の列 = 行列の列
static func sq2q(q: Array) -> Basis:
	var x0: float = q[0].x; var y0: float = q[0].y; var x1: float = q[1].x; var y1: float = q[1].y
	var x2: float = q[2].x; var y2: float = q[2].y; var x3: float = q[3].x; var y3: float = q[3].y
	var dx1 := x1 - x2; var dx2 := x3 - x2; var dy1 := y1 - y2; var dy2 := y3 - y2
	var sx := x0 - x1 + x2 - x3; var sy := y0 - y1 + y2 - y3
	var den := dx1 * dy2 - dx2 * dy1
	var g := (sx * dy2 - dx2 * sy) / den
	var h := (dx1 * sy - sx * dy1) / den
	return Basis(Vector3(x1 - x0 + g * x1, y1 - y0 + g * y1, g), Vector3(x3 - x0 + h * x3, y3 - y0 + h * y3, h), Vector3(x0, y0, 1))

static func hp(m: Basis, p: Vector2) -> Vector2:
	var v := m * Vector3(p.x, p.y, 1.0)
	return Vector2(v.x / v.z, v.y / v.z)

func _update_warp(zr: float) -> void:
	var tgt: Array = []
	for i in range(4): tgt.append((QUAD[i] as Vector2).lerp(RECT[i], warp))
	H = sq2q(tgt) * sq2q(QUAD).inverse()
	Hinv = H.inverse()
	if display_mat == null: return
	# 画面の UV ← 補正後の部屋 ← 部屋 ← 画面の UV（出力の各点が、部屋の映像のどこを読むか）
	var z := zoom
	var cam := Basis(Vector3(z / 640.0, 0, 0), Vector3(0, z / 360.0, 0), Vector3((320.0 - view_focus.x * z) / 640.0, (180.0 - view_focus.y * z) / 360.0, 1))
	var cam_r := Basis(Vector3(zr / 640.0, 0, 0), Vector3(0, zr / 360.0, 0), Vector3((320.0 - view_focus.x * zr) / 640.0, (180.0 - view_focus.y * zr) / 360.0, 1))
	var m := cam_r * Hinv * cam.inverse()
	display_mat.set_shader_parameter("r0", Vector3(m.x.x, m.y.x, m.z.x))
	display_mat.set_shader_parameter("r1", Vector3(m.x.y, m.y.y, m.z.y))
	display_mat.set_shader_parameter("r2", Vector3(m.x.z, m.y.z, m.z.z))

## モニターの光: 消えると部屋が少し暗くなり、起動の画面の水色がモニターのまわりを照らす（画面の中は照らさない）
func draw_room_light() -> void:
	var dim := (1.0 - screen_light) * 0.30
	if dim > 0.0:
		draw_rect(Rect2(0, 0, 640, 360), Color(0.0, 0.008, 0.03, dim))
	if boot_light > 0.0:
		for j in range(7, 0, -1):
			draw_circle(MON + Vector2(0, 8), 36.0 + j * 16.0, Color(0.22, 0.75, 0.85, 0.018 * boot_light), true, -1, false)

## 寄った時のモニターの枠（モニターの座標で描くので、補正の後はまっすぐの四角になる）。
## 元の絵の枠は斜めの線が階段になっていて、寄ると「まだ斜め」に見えたので、寄るほどこの枠で覆う
func draw_bezel() -> void:
	var a := clampf((zoom - 1.6) / 0.8, 0.0, 1.0)
	a = a * a * (3.0 - 2.0 * a)
	if a <= 0.0: return
	var lit := 0.55 + 0.45 * maxf(screen_light, boot_light)
	flat_quad(Rect2(-10, -10, 166, 106), Color("0a0f20") * Color(1, 1, 1, a))
	flat_quad(Rect2(-8.6, -8.6, 163.2, 103.2), Color("121a33") * Color(1, 1, 1, a))
	flat_quad(Rect2(-8.6, -8.6, 163.2, 0.8), Color("26365c") * Color(1, 1, 1, a))
	var rim := Color("3a74e0") * Color(lit, lit, lit, a)
	var hi := Color("6d9cf2") * Color(lit, lit, lit, a)
	flat_quad(Rect2(-1.6, -1.6, 147.2, 1.4), hi)
	flat_quad(Rect2(-1.6, 84.2, 147.2, 1.4), rim)
	flat_quad(Rect2(-1.6, -1.6, 1.4, 87.2), rim)
	flat_quad(Rect2(144.2, -1.6, 1.4, 87.2), rim)
	flat_quad(Rect2(70, 88.6, 4, 1), Color("4a8ff0") * Color(1, 1, 1, a * (0.4 + 0.6 * maxf(screen_light, boot_light))))
