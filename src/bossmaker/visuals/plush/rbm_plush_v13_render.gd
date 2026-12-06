extends "res://src/bossmaker/visuals/plush/rbm_plush_v12_render.gd"
## 覚醒の「前に飛び出して驚かす」場面（2026-12-07 ユーザー採用。試作の案I＝案Bが土台・案Cの驚かし方・案Dの不気味さを
## 「止まってから」入れる。試作の記録 prototypes/plush_scare_2026-12-06/）。
## 変えるのは覚醒の 2.70 秒（真っ暗）から正体を現すまでだけ。溜めの 0〜2.70 秒・正体を現した後の姿・覚醒以外の技は v12 のまま。
## 戦闘の状態・乱数には触れない（確定した覚醒のイベントを、presentation の時間 age で描いて鳴らすだけ）。
##
## 流れ（覚醒の演出の中の秒）:
##   2.70 真っ暗・無音 → 3.15 暗闇の奥に小さな顔と赤い目、心臓の音2回 → 3.95 目がふっと消えて無音
##   → 4.40 見ていた真ん中ではなく、左下のすぐ近くに顔（弦の不協和音の一撃・耳鳴り。動かずに見つめる）
##   → 5.15・5.40・5.62 首がカクッと傾く（間のコマなし、きしみ）→ 5.80 口の縫い目が裂ける
##   → 6.20 叫んで真ん中へ飛びかかる（低い衝撃・大きな揺れ）→ 6.85 真っ暗 → 7.00 正体を現す
## 顔は暗く・下から照らし・赤い目が光る。暗闇の上の専用の層（HUD より上、z 95・96）に描き、戦場は透けない。
## 顔の層は画面に固定（top_level）で、揺れはこの層だけの決まった揺れ（毎回同じ）。
const V12=preload("res://src/bossmaker/visuals/plush/rbm_plush_v12_render.gd")
const SCARE_AUDIO="res://assets_bossmaker/battle/plush/v13/audio/"
const SCARE_SOUNDS=["heartbeat","stab","ring","creak_0","creak_1","creak_2","rip","boom","scream_high"]
const SCARE_EYES:=3.15
const SCARE_EYES_OUT:=3.95
const SCARE_JUMP:=4.40
const SCARE_TILTS:=[5.15,5.40,5.62]
const SCARE_RIP:=5.80
const SCARE_LUNGE:=6.20
const SCARE_FACE_END:=6.85
const SCARE_REVEAL:=7.00
## 正体を現してから演出が終わるまで（v9 の 6.5 − 3.68 と同じ）
const SCARE_AFTER:=2.82
## 顔の絵（v8 の loom の 0.30 秒のコマ）の中の点。絵の原点（鼻のあたり）から。
const FACE_FOCUS:=Vector2(-4,12)   # 目と口の間。画面の上の位置はこの点で指定する
const FACE_EYE:=Vector2(14.1,0.6)  # 赤く光る目
const FACE_MOUTH:=Vector2(-5,24)   # 歯の途中（ここから下へ口が裂けて開く）
const FACE_FRAME_TIME:=.30
const FAR_POINT:=Vector2(640,300)   # 暗闇の奥の小さな顔
const NEAR_POINT:=Vector2(430,430)  # 左下のすぐ近く
const LUNGE_POINT:=Vector2(600,300) # 飛びかかる先（裂けた口が画面に収まる高さ）
const NEAR_SCALE:=12.0
const TILT_ANGLES:=[-.14,-.28,-.42,-.56]
const LUNGE_ANGLE:=-.18

class ScareLayer extends Node2D:
	var painter
	var additive:=false
	func _draw() -> void:
		if is_instance_valid(painter):painter.draw_scare(self,additive)

var scare_layer: ScareLayer
var scare_glow_layer: ScareLayer
var _scare_players: Dictionary={}
var _shakes: Array=[]
var _glow_texture: GradientTexture2D
var _vignette_texture: GradientTexture2D

static func clip_duration(key: String) -> float:
	if key=="awakening":return SCARE_REVEAL+SCARE_AFTER
	return V12.clip_duration(key)
static func clip_impact(key: String) -> float:
	if key=="awakening":return SCARE_REVEAL
	return V12.clip_impact(key)
static func extra_paths() -> Array[String]:
	var paths:=V12.extra_paths()
	for key in SCARE_SOUNDS:paths.append(SCARE_AUDIO+key+".wav")
	return paths

func _ready() -> void:
	super._ready()
	for key in SCARE_SOUNDS:sound_streams["scare_"+key]=load(SCARE_AUDIO+key+".wav")
	scare_layer=ScareLayer.new();scare_layer.painter=self
	scare_layer.top_level=true;scare_layer.z_as_relative=false;scare_layer.z_index=95
	scare_layer.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST;scare_layer.visible=false;add_child(scare_layer)
	scare_glow_layer=ScareLayer.new();scare_glow_layer.painter=self;scare_glow_layer.additive=true
	scare_glow_layer.top_level=true;scare_glow_layer.z_as_relative=false;scare_glow_layer.z_index=96;scare_glow_layer.visible=false
	var add:=CanvasItemMaterial.new();add.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD;scare_glow_layer.material=add
	add_child(scare_glow_layer)
	_make_textures()

func _make_textures() -> void:
	# 光と画面の端の暗さ（小さな丸い階調の絵。演出ごとに作る）
	var g:=Gradient.new();g.set_color(0,Color(1,1,1,1));g.set_color(1,Color(1,1,1,0));g.add_point(.35,Color(1,1,1,.45))
	_glow_texture=GradientTexture2D.new();_glow_texture.gradient=g;_glow_texture.fill=GradientTexture2D.FILL_RADIAL
	_glow_texture.fill_from=Vector2(.5,.5);_glow_texture.fill_to=Vector2(1,.5);_glow_texture.width=128;_glow_texture.height=128
	var v:=Gradient.new();v.set_color(0,Color(0,0,0,0));v.set_color(1,Color(0,0,0,1));v.add_point(.55,Color(0,0,0,0))
	_vignette_texture=GradientTexture2D.new();_vignette_texture.gradient=v;_vignette_texture.fill=GradientTexture2D.FILL_RADIAL
	_vignette_texture.fill_from=Vector2(.5,.5);_vignette_texture.fill_to=Vector2(1.05,.5);_vignette_texture.width=256;_vignette_texture.height=256

## 今どの段階か（テスト・検証の道具が読む）: "" 覚醒以外・溜め / "black" / "eyes" / "gone" / "face" / "lunge" / "revealed"
func scare_phase() -> String:
	if kind!="awakening" or age<BLACK_FULL:return ""
	if age>=SCARE_REVEAL:return "revealed"
	if age>=SCARE_FACE_END:return "black"
	if age>=SCARE_LUNGE:return "lunge"
	if age>=SCARE_JUMP:return "face"
	if age>=SCARE_EYES_OUT:return "gone"
	if age>=SCARE_EYES:return "eyes"
	return "black"

func face_visible() -> bool:
	return kind=="awakening" and age>=SCARE_JUMP and age<SCARE_FACE_END

# ---------- 進行 ----------
func show_action(key: String,t: float) -> void:
	if key!="awakening":
		scare_layer.visible=false;scare_glow_layer.visible=false
		super.show_action(key,t);return
	is_new=true;kind=key;age=t;at=t;boss=home;anim=key;frame_record={"v13":scare_phase()}
	screen_fx.visible=false;space.visible=false;support_display.visible=false
	support_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	veil.visible=true;dark_front.visible=true;scare_layer.visible=true;scare_glow_layer.visible=true
	if t>.55 and t<BLACK_FULL:camera.cut(2,home+Vector2(0,-86))
	elif t>=SCARE_REVEAL and t<SCARE_REVEAL+.22:camera.cut(2,home+Vector2(0,-86))
	else:camera.cut(1,Vector2(640,360))
	if t<BLACK_FULL:
		if t>=1.2:sound("neutral_blunt_swing",.52,"seam0")
		if t>=1.9:sound("neutral_impact_light",.53,"seam1")
	if t>=BLACK_FULL and not sound_marks.has("silence"):
		audio.stop_all();sound_marks["silence"]=true
	_scare_sounds(t)
	camera.advance(maxf(0,t-old_age));old_age=t
	queue_redraw();front.queue_redraw();veil.queue_redraw();dark_front.queue_redraw()
	scare_layer.queue_redraw();scare_glow_layer.queue_redraw()

func _scare_sounds(t: float) -> void:
	if t>=SCARE_EYES:scare_sound("heartbeat","scare_hb0",0)
	if t>=SCARE_EYES+.45:scare_sound("heartbeat","scare_hb1",2)
	if t>=SCARE_JUMP:
		# 出た瞬間は叫ばない。弦の一撃と耳鳴りだけで、じっと見つめる
		scare_sound("stab","scare_stab",5);scare_sound("ring","scare_ring",-2);shake_at("jump",6,.3)
	for i in SCARE_TILTS.size():
		if t>=float(SCARE_TILTS[i]):
			scare_sound("creak_"+str(i),"scare_creak"+str(i),4,1.0-i*.06);shake_at("tilt"+str(i),3,.12)
	if t>=SCARE_RIP:scare_sound("rip","scare_rip",5)
	if t>=SCARE_LUNGE:
		scare_silence("scare_ring")
		scare_sound("boom","scare_boom",4);scare_sound("scream_high","scare_scream",8);shake_at("lunge",14,.55)

func on_impact(key: String) -> void:
	if key=="awakening":camera.shake(4,.3);return
	super.on_impact(key)

func blackout() -> float:
	if kind=="awakening":return smoothstep(BLACK_START,BLACK_FULL,age) if age<SCARE_REVEAL else 0.0
	return super.blackout()

func draw_darkness(ci: CanvasItem,foreground: bool=false) -> void:
	if kind=="awakening":
		# 顔は scare_layer に描く。ここは戦場を暗くするだけ
		if not foreground:
			var dark:=blackout()
			if dark>0:ci.draw_rect(Rect2(-32,-32,1344,784),Color(0,0,0,dark))
		return
	super.draw_darkness(ci,foreground)

func _draw() -> void:
	if kind=="awakening":
		if age<BLACK_FULL:stamp(self,"awakening",minf(age,BLACK_START),home)
		elif age>=SCARE_REVEAL:
			Mist.paint(self,new_sheets,age,home,1)
			stamp(self,"awakening",minf(7.2,4.25+age-SCARE_REVEAL),home)
			Mist.paint(self,new_sheets,age,home,1,true)
		return
	super._draw()

# ---------- 音 ----------
## local_sound と同じ（同時に鳴らせる数の上限・ミュート・中断は今の音の持ち主に任せる）。途中で止める音のために鳴らした先を覚える。
func scare_sound(key: String,mark: String,gain: float=0.0,pitch: float=1.0) -> void:
	if sound_marks.has(mark) or not is_instance_valid(production_stage):return
	sound_marks[mark]=true
	audio.muted=production_stage._sound.muted
	if audio.muted or audio._players.is_empty():return
	var player: AudioStreamPlayer=audio._players[audio._next]
	audio._next=(audio._next+1)%audio._players.size()
	player.stop();player.stream=sound_streams["scare_"+key];player.volume_db=-9.0+gain;player.pitch_scale=pitch;player.play()
	_scare_players[mark]=player
func scare_silence(mark: String) -> void:
	if sound_marks.has(mark+"_off"):return
	sound_marks[mark+"_off"]=true
	var player=_scare_players.get(mark)
	if is_instance_valid(player) and player.stream==sound_streams["scare_ring"]:player.stop()

# ---------- 揺れ（この層だけの決まった揺れ） ----------
func shake_at(mark: String,amp: float,dur: float) -> void:
	if sound_marks.has("shake_"+mark):return
	sound_marks["shake_"+mark]=true;_shakes.append([age,amp,dur])
func shake_offset() -> Vector2:
	var o:=Vector2.ZERO
	var step:=floorf(age*30.0)
	for s in _shakes:
		var q:float=(age-float(s[0]))/float(s[2])
		if q<0 or q>=1:continue
		var k:float=float(s[1])*pow(1-q,2)
		o+=Vector2(sin(step*12.9898+float(s[0])*78.2)*43758.5,sin(step*39.346+float(s[0])*11.1)*24634.6).posmod(1.0)*2*k-Vector2(k,k)
	return o.round()
## 30分の1秒ごとに変わる小さな震え（決まった値）
func jitter(amp: float) -> Vector2:
	var step:=floorf(age*30.0)
	return (Vector2(fmod(abs(sin(step*12.9898)*43758.5),1.0),fmod(abs(sin(step*78.233)*24634.6),1.0))*2-Vector2.ONE)*amp

# ---------- 絵 ----------
func draw_scare(ci: CanvasItem,add: bool) -> void:
	if kind!="awakening" or age<BLACK_FULL or age>=SCARE_REVEAL:return
	if age<SCARE_EYES_OUT:
		_draw_far_eyes(ci,add);return
	if age<SCARE_JUMP or age>=SCARE_FACE_END:
		if not add:_black(ci)
		return
	_draw_near_face(ci,add)

## 暗闇の奥の、こちらを見ている小さな顔（ほとんど見えない。赤い目だけ光る）
func _draw_far_eyes(ci: CanvasItem,add: bool) -> void:
	if not add:
		_black(ci)
		if age>=SCARE_EYES:_face(ci,FAR_POINT,1.0,.22*smoothstep(SCARE_EYES,SCARE_EYES+.4,age))
	elif age>=SCARE_EYES:
		_glow(ci,_face_point(FACE_EYE,FAR_POINT,1.0),9.0*smoothstep(SCARE_EYES,SCARE_EYES+.25,age),Color(1,.1,.08,.9))

## 左下のすぐ近く → 首がカクッと傾く → 口の縫い目が裂ける → 真ん中へ飛びかかる
func _draw_near_face(ci: CanvasItem,add: bool) -> void:
	var rot:=float(TILT_ANGLES[0])
	for i in SCARE_TILTS.size():if age>=float(SCARE_TILTS[i]):rot=float(TILT_ANGLES[i+1])
	var s:=NEAR_SCALE
	var p:=NEAR_POINT
	if age>=SCARE_LUNGE:
		# 2コマで 12 → 14 → 16 倍（画素の格子が保たれる整数の倍率）
		var q:=age-SCARE_LUNGE
		s=12.0 if q<.017 else (14.0 if q<.034 else 16.0)
		var k:=minf(1.0,q/.05)
		p=p.lerp(LUNGE_POINT,k)
		rot=lerpf(rot,LUNGE_ANGLE,k)
		p+=jitter(5.0)
	p+=shake_offset()
	var open:=smoothstep(SCARE_RIP,SCARE_RIP+.32,age)
	var eye:=1.15+.5*open
	if not add:
		_black(ci)
		_face(ci,p,s,.80,rot)
		_torn_mouth(ci,p,s,rot,open)
		_under_light(ci)
		ci.draw_texture_rect(_vignette_texture,Rect2(-60,-60,1400,840),false)
	else:
		var e:=_face_point(FACE_EYE,p,s,rot)
		var pulse:=.85+.15*sin(age*31.0)
		_glow(ci,e,s*7.5*eye,Color(1,.12,.10,.85*pulse))
		_glow(ci,e,s*2.2*eye,Color(1,.55,.45,.9))

## 顔を描く。p＝画面の上で FACE_FOCUS が来る点、s＝倍率、rot＝傾き（ラジアン）
func _face(ci: CanvasItem,p: Vector2,s: float,bright: float,rot: float=0.0) -> void:
	var clip: Dictionary=Art8.ART.animations.loom
	var ref: Dictionary=clip.frames[clampi(int(FACE_FRAME_TIME*float(clip.fps)),0,clip.frames.size()-1)]
	var m: Dictionary=Art8.ART.frames[int(ref.id)]
	var r:=Rect2(m.rect[0],m.rect[1],m.rect[2],m.rect[3])
	var off:=Vector2(m.offset[0],m.offset[1])
	ci.draw_set_transform(p.round(),rot,Vector2(s,s))
	ci.draw_texture_rect_region(new_sheets[int(m.page)],Rect2(off-FACE_FOCUS,r.size),r,Color(bright*.95,bright*.84,bright*.88))
	ci.draw_set_transform(Vector2.ZERO)
func _face_point(local: Vector2,p: Vector2,s: float,rot: float=0.0) -> Vector2:
	return p.round()+((local-FACE_FOCUS)*s).rotated(rot)
## 口の縫い目が裂けて開く（open 0〜1）。顔と同じ画素の格子（倍率 s）の上に描く。
func _torn_mouth(ci: CanvasItem,p: Vector2,s: float,rot: float,open: float) -> void:
	if open<=0:return
	ci.draw_set_transform(p.round(),rot,Vector2(s,s))
	var depth:=int(round(open*13.0))
	var top:=FACE_MOUTH.y+1-FACE_FOCUS.y
	for x in range(-16,9):
		var jag:=int(abs(sin(float(x)*1.7))*3.0)+int(abs(sin(float(x)*.6))*2.0)
		var edge:=float(-abs(float(x)+4.0))*.25
		var h:=int(maxf(0,depth-jag+edge))
		if h<=0:continue
		ci.draw_rect(Rect2(Vector2(float(x)-FACE_FOCUS.x,top),Vector2(1,h)),Color(.10,.015,.04))
		if x%3==0 and h>2:ci.draw_rect(Rect2(Vector2(float(x)-FACE_FOCUS.x,top+h),Vector2(1,1)),Color(.62,.56,.48))
		if (x+16)%5==2 and h>4:ci.draw_rect(Rect2(Vector2(float(x)-FACE_FOCUS.x,top),Vector2(1,mini(h,3))),Color(.70,.62,.50))
	ci.draw_set_transform(Vector2.ZERO)
## 下から照らした暗さ（上が暗い）
func _under_light(ci: CanvasItem) -> void:
	ci.draw_polygon(PackedVector2Array([Vector2(-40,-40),Vector2(1320,-40),Vector2(1320,760),Vector2(-40,760)]),
		PackedColorArray([Color(0,0,0,.72),Color(0,0,0,.72),Color(0,0,0,.12),Color(0,0,0,.12)]))
func _glow(ci: CanvasItem,p: Vector2,radius: float,color: Color) -> void:
	ci.draw_texture_rect(_glow_texture,Rect2(p-Vector2(radius,radius),Vector2(radius,radius)*2),false,color)
func _black(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(-40,-40,1360,800),Color(0,0,0,1))
