#!/bin/bash
# 爆発の「本」を焼く（README.md）。 使い方: bash tools/fx_books/bake.sh <出す所> [名前 …]（名前を省くと全部。全部で約20分）
# 道具は Windows に入っている C# のコンパイラー（csc.exe）だけで作る。出来た絵は assets_bossmaker/battle/fx_books/ へ置く。
set -e
cd "$(dirname "$0")"; OUT="${1:?出す所}"; shift; mkdir -p "$OUT"; OUT="$(cd "$OUT"; pwd -W 2>/dev/null || pwd)"
MSYS2_ARG_CONV_EXCL='-' /c/Windows/Microsoft.NET/Framework64/v4.0.30319/csc.exe -nologo -unsafe -optimize+ -platform:x64 -codepage:65001 -out:"$OUT/bake.exe" -r:System.Drawing.dll Fluid.cs Render.cs Splash.cs Solid.cs Bake.cs Scenes.cs
b(){ local n=$1; shift; [ ${#WANT[@]} = 0 ] || [[ " ${WANT[*]} " == *" $n "* ]] || return 0; "$OUT/bake.exe" "$1" "$2" "$OUT/$n" "${@:3}"; }
WANT=("$@")
# 名前 場面 細かさ 設定…
b burst_a ground 0.8 buoy=170 weight=-60 cool=.45 coollin=.45 soot=1.0 fade=.8 expand=70 push=1.2 dragq=.003 drag=.5 vort=18 n=16 sootk=.45 emit=1.2 seed=11 turb=800 wave=12
b burst_b ground 0.8 buoy=170 weight=-60 cool=.5 coollin=.42 soot=1.0 fade=.8 expand=66 push=1.4 dragq=.003 drag=.5 vort=16 n=18 sootk=.47 emit=1.15 seed=5 turb=600 wave=11
b air_a air 0.72 seed=34 n=24
b air_b air 0.72 seed=57 n=18 push=1.6 turb=900
b column column 0.62 frames=60 speed=1750 r0=15 len=2.1 on=1.45 expand=20 ash=.5 dragq=.0008
b surge surge 0.6 expand=5 top=24 weight=60 buoy=34 vort=22 speed=950 dragq=.0009 fade=.5 cool=.45 coollin=.5
b flame flame 0.62 drag=0 dragq=0 vort=24 expand=50 wind=520 side=2.0 pulse=1 r0=14
b blaze blaze 0.48 soot=.7 ash=.1 cool=.55 coollin=1.7 speed=420 buoy=520 fade=1.6 vort=30 lob=3.4 lob0=1.25 fuelk=1.9 burn=5 expand=8 lean=.5 edge=.45
b puff puff 1 seed=3 vort=8 expand=52 cool=.7 coollin=1.2 fade=1.0 drag=1.4 turb=210 wave=11 r0=7.6
b splash_a splash 1 n=14000 speed=360 len=1.35
b splash_b splash 1 n=14000 speed=300 len=1.25 seed=8 globs=46 big=1.15 jet=.2
b slab_slam slabs 1 n=24 r=120 seed=9 dir=-1 kick=1.15
b slab_up slabs 1 n=26 r=124 seed=14 dir=1 kick=1.0 tilt=1.25 len=1.2
b rocks rocks 1
b giant giant 1
rm -f "$OUT/bake.exe"
