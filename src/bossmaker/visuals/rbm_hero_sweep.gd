extends "res://src/bossmaker/visuals/rbm_hero_action.gd"
## 勇者の全体攻撃「紅蓮薙ぎ」（2026-12-02 作り直し。ユーザー「全体攻撃はまだ改善必要だから作り直して」→ 案C を採用）:
## 中ほどまで駆け込む → 剣を引くと手元から剣先へ火が走る → 振りかぶって大きく払い、剣先から地を這う炎の大波を放つ
## → 0.49 大波がボスにぶつかって炎が高く立ち昇る（波はボスを越えて消える）→ 振り抜いた構えのまま → 跳び退く。
## エフェクトは party_fx/party_fx_hero_sweep.gd（払う所・時刻はこのスクリプトと同じ値）。
## 大波が走る時間を取るため、振りを 0.395 → 0.33 に早めた（振りの音も同じ時刻。命中 0.49・長さ 1.12 は同じ）。
## 表示専用（戦闘の状態・乱数には触れない）。
## 払う所（ボスの前に着く所 _land からの差）
const SPOT:=Vector2(-200,0)
var _ghosts: Array=[]

func _init() -> void:
	kind = "sweep"
	duration = 1.12
	impact_time = 0.49
	release_time = 0.33
	return_time = 0.72

## 順番のコマ: [[開始の時刻, コマ], ...] から今のコマ
func _seq(steps: Array) -> void:
	for i in range(steps.size()-1,-1,-1):
		if age>=float(steps[i][0]):
			_frame=int(steps[i][1])
			return

## 駆け込む間と跳び退く間の残像（炎の色）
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

## 戻り（跳び退いて家へ）
func _return_motion(from: Vector2) -> void:
	var u:=clampf((age-return_time)/(duration-0.055-return_time),0,1)
	_foot=from.lerp(_home,smoothstep(0,1,u))
	_foot.y-=sin(u*PI)*14
	_frame=16 if u<0.18 else (17 if u<0.67 else 18)

## 動き: 駆け込む → 剣を引く（火が刃を走る）→ 振りかぶる → 大きく払う（大波を放つ）→ 振り抜いた構え → 跳び退く
func _update_motion() -> void:
	_actor.visible=false
	var spot:=_land+SPOT
	if age<0.04:
		_foot=_home+Vector2(-4,2)
		_original(1)
	elif age<0.20:
		var u:=clampf((age-0.04)/0.16,0,1)
		_foot=(_home+Vector2(-4,0)).lerp(spot,pow(u,1.2))
		_foot.y-=abs(sin(u*PI*2.0))*4
		_frame=[0,1,2,3][mini(3,int(u*6.0)%4)]
	elif age<return_time:
		_seq([[0.20,8],[0.29,9],[0.33,10],[0.355,11]])
		if age<0.29:_foot=spot+Vector2(-5,2)
		elif age<0.355:_foot=spot
		else:_foot=spot+Vector2(12*smoothstep(0.355,0.5,age),0)
	elif age<duration-0.055:
		_return_motion(spot+Vector2(12,0))
	else:
		_foot=_home
		_original(0)
	_foot=_foot.round()
	_apply_knock(impact_time,Vector2(12,0),0.32)
	_ghost_push((age>=0.06 and age<0.26) or age>=return_time,0.12)

## 大波が当たった後にボスを押す。位置は毎コマの差だけ動かし、終わりや中断で元に戻す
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
