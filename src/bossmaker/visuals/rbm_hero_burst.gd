extends "res://src/bossmaker/visuals/rbm_hero_action.gd"
## 勇者の必殺技「鳳炎爆」（2026-12-02 作り直し。ユーザー案「狼の全体攻撃の何回も切り裂く演出を勇者の必殺技に。剣に炎を纏い、
## 高速で姿は見えないが炎の斬撃が出る。最後にその斬撃から炎がだんだん出てきて、全体に広がって爆発」）。
## 剣を前に立てて構え、炎をまとう（溜め）→ 身を沈め、高速で姿が消える → 姿は見えず炎の斬撃だけがボスを12回切り裂く
## → 最後の一閃で元の位置へ戻って現れる → 斬撃の跡から炎が出て全体へ広がり、2.05 で炎の大輪の爆発。
## エフェクトは party_fx/party_fx_hero_burst.gd（時刻はこのスクリプトと同じ値）。
## 爆発（命中・爆発の音）は、炎が出て広がる時間を取るため 1.63 → 2.05 へ移した（技の長さ 3.08 は同じ）。
## 斬撃のうち6回で小さな数字（エフェクトの hits()）、爆発で合計（ボス側の何回も当たる攻撃と同じ stage.begin_multi_hit()）。
## 表示専用（戦闘の状態・乱数には触れない）。
const VANISH:=0.62
const LEG0:=0.64
const DASH:=0.04
const STOP:=0.025
const LEGS:=12
var _played: Dictionary={}
var _cued: Dictionary={}
var _ghosts: Array=[]

func _init() -> void:
	kind="burst"
	duration=3.08
	impact_time=2.05
	release_time=0.62
	return_time=2.7

static func warm_paths(asset_id: String, action_kind: String) -> Array[String]:
	var paths: Array[String]=preload("res://src/bossmaker/visuals/rbm_hero_action.gd").warm_paths(asset_id,action_kind)
	for key in ["fire_move","fire_burst","fire_end"]:
		paths.append(str(preload("res://src/bossmaker/rbm_audio_catalog.gd").FILES[key]))
	return paths

func _cue(at: float,key: String,gain: float) -> void:
	if age>=at and not _played.has(key):
		_played[key]=true
		_stage._sound.play_sound(key,gain)

func _cue_once(id: String,at: float,key: String,gain: float) -> void:
	if age>=at and not _cued.has(id):
		_cued[id]=true
		_stage._sound.play_sound(key,gain)

func _advance(t: float) -> void:
	if not active:return
	for node in _shake_nodes:
		if is_instance_valid(node):node.position-=_shake
	age=t
	_update_motion()
	_cue(0.16,"fire_cast",-5)
	_cue(0.62,"fire_swing",-1)
	_cue(0.90,"fire_impact_light",-8)
	_cue(1.00,"fire_move",-6)
	_cue(impact_time,"fire_burst",0)
	_cue(impact_time,"fire_impact_heavy",-4)
	if t>=release_time and not _release:
		_release=true
	if t>=impact_time and not _hit:
		_hit=true
		_stage._pose("boss",11)
		_stage._flash("boss")
		_stage.impact.emit(_stage._entry.duplicate(true))
	if t>impact_time+0.23:_stage._pose("boss",0)
	var force:=0.0
	if t>=impact_time and t<impact_time+0.25:
		force=4.0*(1.0-smoothstep(impact_time+0.05,impact_time+0.25,t))
	_shake=(Vector2(sin(t*141),cos(t*167))*force*float(_stage.get_meta("presentation_shake_strength",1.0))).snapped(Vector2(2,2))
	for node in _shake_nodes:
		if is_instance_valid(node):node.position+=_shake
	position=_shake
	if t>duration-0.12:
		for player in _stage._sound._players:
			if player.playing:player.volume_db=minf(player.volume_db,-12-42*smoothstep(duration-0.12,duration,t))
	queue_redraw()

## 動き: 溜め（剣を前に立てる）→ 身を沈める → 消える（斬撃の間は姿を見せない）→ 最後の一閃で元の位置へ戻って現れる
func _update_motion() -> void:
	_actor.visible=false
	var appear:=LEG0+LEGS*(DASH+STOP)-STOP
	if age<0.12:
		_foot=_home
		_original(0)
	elif age<0.54:
		# 溜め: 剣を前に立てて構え、炎をまとう
		_foot=_home
		_frame=15
	elif age<VANISH:
		# 身を沈めて構える
		_foot=_home+Vector2(-3,3*smoothstep(0.54,0.58,age))
		_frame=4
	elif age<appear:
		# 見えない速さ: 姿は見せず、炎の斬撃だけが見える。ボスは通るたびに一瞬ひるむ
		_foot=_home
		_frame=-1
		for i in range(LEGS-1):
			var at:=LEG0+float(i)*(DASH+STOP)+DASH*0.5
			_boss_pose_once("leg%d"%i,at,at+0.04)
		_cue_once("sw1",LEG0+1.0*(DASH+STOP),"neutral_sword_swing",-9)
		_cue_once("sw4",LEG0+4.0*(DASH+STOP),"neutral_sword_swing",-10)
		_cue_once("sw7",LEG0+7.0*(DASH+STOP),"neutral_sword_swing",-9)
		_cue_once("sw10",LEG0+10.0*(DASH+STOP),"fire_swing",-7)
	elif age<appear+0.16:
		# 最後の一閃で元の位置へ戻って現れる（勢いで少し滑る）
		var u:=smoothstep(appear,appear+0.16,age)
		_foot=_home+Vector2(16*(1.0-u),2*(1.0-u))
		_frame=4
	else:
		_foot=_home
		_original(0)
	# 斬撃の跡から炎が出はじめる・全体に広がる・燃え尽きる
	_cue_once("kindle",1.52,"fire_cast",-9)
	_cue_once("spread",1.80,"fire_move",-6)
	_cue_once("end",2.75,"fire_end",-10)
	_apply_knock(impact_time+0.03,Vector2(10,6),0.42)
	_ghost_push((age>=0.5 and age<VANISH) or (age>=appear and age<appear+0.06),0.12)
	_foot=_foot.round()

## ボスが一瞬ひるむ（光らせない。速い連続の光りは目に負担）
func _boss_pose_once(id: String,at: float,until: float) -> void:
	if age>=at and not _cued.has(id):
		_cued[id]=true
		_stage._pose("boss",11)
	if age>=until and _cued.has(id) and not _cued.has(id+"_end"):
		_cued[id+"_end"]=true
		if not _hit:_stage._pose("boss",0)

## 消える直前と現れた瞬間の残像（炎の色）
func _ghost_push(window: bool,life: float) -> void:
	if window and _frame>=0:
		_ghosts.append({"frame":_frame,"foot":_foot,"t":age})
	while not _ghosts.is_empty() and age-float(_ghosts[0].t)>life:_ghosts.pop_front()

func _draw_frame(f: int,foot: Vector2,mod: Color) -> void:
	var tex: Texture2D=_return_sheet if f>=16 else _sheet
	var r: Rect2=RETURN_CELLS[f-16] if f>=16 else CELLS[f]
	var pivot: Vector2=RETURN_PIVOTS[f-16] if f>=16 else PIVOTS[f]
	var sc: float=RETURN_SCALE if f>=16 else PIXEL_SCALE
	draw_texture_rect_region(tex,Rect2((foot+(r.position-pivot)*sc).round(),r.size*sc),r,mod)

func _draw() -> void:
	if not active:return
	for g in _ghosts:
		var k:=1.0-(age-float(g.t))/0.12
		if k>0.0 and float(g.t)<age-0.01:
			_draw_frame(int(g.frame),Vector2(g.foot),Color(1.0,0.45,0.2,0.42*k))
	if _frame>=0:
		_draw_frame(_frame,_foot,Color.WHITE)

## 爆発でボスを押す（のけぞり・沈み込み）。位置は毎コマの差だけ動かし、終わりや中断で元に戻す
var _knock_off:=Vector2.ZERO
func _apply_knock(at: float,push: Vector2,life: float) -> void:
	if not _stage._visuals.has("boss"):return
	var b: Control=_stage._visuals["boss"]
	var k:=Vector2.ZERO
	var a:=age-at
	if a>=0.0 and a<life:
		k=push*minf(a/0.03,1.0)*pow(1.0-a/life,2.0)
	var kr:=k.round()
	b.position+=kr-_knock_off
	_knock_off=kr

func stop() -> void:
	if is_instance_valid(_stage) and _stage._visuals.has("boss"):
		_stage._visuals["boss"].position-=_knock_off
	_knock_off=Vector2.ZERO
	super.stop()
