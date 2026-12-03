extends "res://src/bossmaker/visuals/rbm_samurai_action.gd"
func _init() -> void:
	# 何回も当たる攻撃（2026-12-02）: 大きな三日月（0.57）と続けざまの風の刃で小さな数字、最後の刃（0.725）で合計。
	# 命中（合計の数字・重い当たりの音）を最後の刃へ移し、三日月には軽い当たりの音（party_fx/party_fx_samurai_all.gd の hits()）
	kind="all";duration=1.36;release_time=0.52;impact_time=0.725;retreat_time=0.95
	poses=[[0,0],[0.07,1],[0.16,2],[0.22,3],[0.31,2],[0.38,8],[0.52,9],[0.66,10],[0.86,11],[0.95,12],[1.04,13],[1.25,14],[1.31,15]]
	cues=[[0.19,"wind_move",-13],[release_time,"wind_swing",-4],[0.57,"wind_impact_light",-9],[impact_time,"wind_impact_heavy",-7]]
