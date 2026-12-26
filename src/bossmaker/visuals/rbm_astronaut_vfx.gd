extends Node2D
## 2026-12-26 爆発・ブラックホール・銀河は rbm_astronaut_fx.gd が描く（動き・時刻・音・当たりは前と同じ）
## Astronaut-only effects, drawn in a low-resolution transparent viewport.
## All coordinates use the same pixel grid as the approved 66 px body/props.
const ROCKET = preload("res://assets_bossmaker/battle/astronaut/props/rocket.png")
const PLANET = preload("res://assets_bossmaker/battle/astronaut/props/planet.png")
const METEOR = preload("res://assets_bossmaker/battle/astronaut/props/meteor.png")
const ShapeBatch = preload("res://src/bossmaker/visuals/rbm_shape_batch.gd")
var kind := "single"
var age := 0.0
var boss := Vector2(492,270)
var target := Vector2(226,282)
var center := Vector2(153,228)
var canvas_size := Vector2(640,360)
## 画面全体の幕（暗転・閃光）を外側へ広げる幅（揺れでずれても端がのぞかない。rbm_astronaut_pixel_layer.gd の margin）
var edge_margin := 0
var attack_attribute := "NEUTRAL"
var hit_points: Array[Vector2] = []
## 多角形と線はここに溜めて、まとめて描く（1コマに約1000個。1個ずつ描くと ANGLE の PC で1コマ 0.1 秒かかる。2026-12-25）。
## ほかの物（絵・四角）を描く時は、先に溜めた分を描く（重なりの順を守る）。
var _batch := ShapeBatch.new()
## 円の点（64等分の cos・sin）
static var _cos := PackedFloat64Array()
static var _sin := PackedFloat64Array()

func _init() -> void: texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

static func sample(i: int, channel: int = 0) -> float:
	return fposmod(sin(float(i*127+channel*311+19))*43758.5453, 1.0)

func ink(hex: String, alpha: float = 1.0) -> Color:
	var c := Color(hex); c.a = clampf(alpha,0,1); return c

func line(points: Array, color: Color, width: float = 1) -> void:
	if color.a <= 0: return
	var p := PackedVector2Array()
	for v in points: p.append(Vector2(v).round())
	if p.size() > 1: _batch.polyline(p,color,maxf(1,roundf(width)))

func poly(points: Array, color: Color) -> void:
	if color.a <= 0: return
	var p := PackedVector2Array()
	for v in points: p.append(Vector2(v).round())
	# Very small collapsing silhouettes can become degenerate after pixel snapping.
	if absf(_area(p)) > .1: _batch.polygon(p,color)

func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size(): a += p[i].cross(p[(i+1)%p.size()])
	return a*.5

func ellipse(c: Vector2, radius: Vector2, color: Color, width: float = 0) -> void:
	if radius.x < .6 or radius.y < .6 or color.a <= 0: return
	if _cos.is_empty():
		for i in 65:
			_cos.append(cos(i*TAU/64))
			_sin.append(sin(i*TAU/64))
	var n := 65 if width > 0 else 64
	var p := PackedVector2Array()
	p.resize(n)
	for i in n: p[i] = (c+Vector2(_cos[i]*radius.x,_sin[i]*radius.y)).round()
	if width > 0: _batch.polyline(p,color,maxf(1,roundf(width)))
	elif minf(radius.x,radius.y) > 2 or absf(_area(p)) > .1: _batch.polygon(p,color)

func star(c: Vector2, radius: float, color: Color) -> void:
	if color.a > 0:
		_batch.segment((c-Vector2(radius,0)).round(),(c+Vector2(radius,0)).round(),color,1)
		_batch.segment((c-Vector2(0,radius)).round(),(c+Vector2(0,radius)).round(),color,1)
	if radius > 4: ellipse(c,Vector2.ONE*radius*.35,color)

func rect(area: Rect2, color: Color) -> void:
	_batch.flush(self)
	draw_rect(area,color)

func picture(texture: Texture2D, at: Vector2) -> void:
	_batch.flush(self)
	draw_texture(texture,at)

func glow(c: Vector2, radius: Vector2, color: Color, strength: float) -> void:
	for i in range(8,0,-1): ellipse(c,radius*float(i)/8,Color(color.r,color.g,color.b,strength*.045))

func reticle(t: float, all_party: bool) -> void:
	var u := t-(1.1 if all_party else .8)
	if u < 0 or u > 2.55: return
	var c := target-Vector2(0,29)
	var fade := 1.0-(smoothstep(2.09,2.17,u) if all_party else smoothstep(2.2,2.55,u))
	var red := ink("ff453b",fade)
	var r := lerpf(54,89 if all_party else 25,smoothstep(0,.45,u))
	if all_party: ellipse(target,Vector2(r,r*.35),red,2)
	else:
		for sx in [-1,1]:
			for sy in [-1,1]:
				var p := c+Vector2(sx*r,sy*r)
				line([p-Vector2(sx*9,0),p,p-Vector2(0,sy*9)],red,2)
		ellipse(c,Vector2.ONE*13,ink("ff453b",fade*.75),1)
		ellipse(target,Vector2(25,7),red,2)
	if .5 < u and u < 2.15:
		var p := target-Vector2(0,89)
		poly([p-Vector2(0,9),p+Vector2(-10,8),p+Vector2(10,8)],ink("ff6335",fade))
		line([p-Vector2(0,4),p+Vector2(0,2)],ink("fff5c9"),2)
		rect(Rect2(p+Vector2(-1,5),Vector2(3,2)),ink("fff5c9"))
		for side in [-1,1]: line([p+Vector2(side*15,0),p+Vector2(side*28,0)],red,2)

func console(t: float, large: bool = false) -> void:
	if t < .5 or t > 2.2: return
	var p := boss+Vector2(-18,-35)
	var q := sin(clampf((t-.5)/1.7,0,1)*PI)
	poly([p+Vector2(-8,-5),p+Vector2(6,-4),p+Vector2(8,4),p+Vector2(-7,3)],ink("182736",q))
	if large: ellipse(p,Vector2(4,3),ink("ff5b48",q))
	else:
		for i in 3: line([p+Vector2(-5,-2+i*2),p+Vector2(2+i,-2+i*2)],ink("87f4ff",q))
	star(p,3,ink("d7efff",q*.8))

func _single(t: float) -> void:
	console(t); reticle(t,false)
	var entry := Vector2(target.x+61, maxf(15,target.y-262))
	if 2.0 < t and t < 3.10:
		var f := smoothstep(2,2.45,t)*(1-smoothstep(2.9,3.10,t))
		glow(entry,Vector2.ONE*28,ink("97ccff"),f); star(entry,12*f,ink("e5f5ff",f))
	if 2.91 < t and t < 3.27:
		var p := (t-2.91)/.36; var c := entry.lerp(target-Vector2(0,7),pow(p,1.7))
		picture(METEOR,(c-Vector2(METEOR.get_width()/2.0,METEOR.get_height()/2.0)).round())

func _rocket(t: float) -> void:
	console(t,true); reticle(t,true)
	if 1.3 < t and t < 3.25:
		var q := smoothstep(1.3,3.2,t)
		star(Vector2(target.x,maxf(8,target.y-275)),14*smoothstep(1.7,2.5,t),ink("dfefff",1-smoothstep(2.4,2.8,t)))
	if 2.35 < t and t < 3.25:
		var p := (t-2.35)/.90
		var bottom := lerpf(-20,target.y,pow(p,2.25))
		var c := Vector2(target.x,bottom-ROCKET.get_height())
		picture(ROCKET,(c-Vector2(ROCKET.get_width()/2.0,0)).round())

func _planet(t: float) -> void:
	var pressure := smoothstep(.75,3.2,t)*(1-smoothstep(4.12,4.16,t))
	if pressure > 0:
		rect(Rect2(Vector2.ZERO,canvas_size).grow(edge_margin),ink("030614",pressure*.30))
	if 2.8 < t and t < 4.15:
		var p := (t-2.8)/1.35
		var c := Vector2(target.x,lerpf(-144,target.y-116,pow(p,1.75)))
		picture(PLANET,(c-PLANET.get_size()/2).round())

func _awakening(t: float) -> void:
	var build := smoothstep(.7,6.2,t); var after := smoothstep(6.45,10.7,t)
	rect(Rect2(Vector2.ZERO,canvas_size).grow(edge_margin),ink("04091f",build*(1-smoothstep(6.42,6.50,t))*.34))
	for k in 180:
		var p := Vector2(sample(k)*canvas_size.x,sample(k,1)*canvas_size.y)
		star(p,1 if k%19 else 3,ink("bab9f2",build*(1-after)*(.3+.6*pow(sin(t*2+k),2))))
	for k in 58:
		var a := t*(.45+sample(k))+k*2.399; var r := (23+sample(k,1)*99)*(1-build*.15)
		var p := boss+Vector2(cos(a)*r,-7-sample(k,2)*135*build+sin(a)*r*.3)
		star(p,2 if k%7==0 else 1,ink("aaa4ff",build*(1-after*.7)))

func _support(t: float) -> void:
	console(t)
	var color := ink("71da87" if kind=="heal" else "ef4847")
	var strength := smoothstep(.3,1.5,t)*(1-smoothstep(1.7,3,t))
	glow(boss-Vector2(0,35),Vector2(45,60),color,strength)
	for i in 32:
		var p := fposmod(sample(i)+t*.35,1)
		var c := boss+Vector2((sample(i,1)-.5)*64,-p*92)
		star(c,1 if i%5 else 3,Color(color.r,color.g,color.b,strength*sin(p*PI)))
	ellipse(boss,Vector2(20+age*8,6+age*2),Color(color.r,color.g,color.b,strength),2)

func _draw() -> void:
	_draw_kind()
	_batch.flush(self)

func _draw_kind() -> void:
	match kind:
		"single": _single(age)
		"all": _rocket(age)
		"planet": _planet(age)
		"awakening": _awakening(age)
		"buff", "heal": _support(age)
