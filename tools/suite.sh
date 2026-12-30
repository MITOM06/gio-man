#!/bin/zsh
# Chạy toàn bộ kịch bản GM_SCENE (headless, tắt tiếng) + decks cho đủ 9 tàu + layout_check.
# Dùng: tools/suite.sh <thư mục log> [số chạy song song, mặc định 2]
# Xem kết quả: grep -l "SCRIPT ERROR" <dir>/*.log ; grep -h -E "FAIL|ok=false" <dir>/*.log
# course / duel / nations / soak / playtest chạy lâu hơn 420 s là bình thường (TIMEOUT không phải lỗi; playtest
# chạy đủ thì dùng --fixed-fps 30, xem docs/phat-trien.md).
# Chạy 3 cái song song trở lên thì sailtear / charge đôi khi hỏng vì máy bận: chạy lại riêng để chắc.
out=${1:?thư mục log}; par=${2:-2}; mkdir -p $out
cd "${0:A:h}/.."
n=$(grep -n "^\tmatch scene:" scripts/world.gd | head -1 | cut -d: -f1)
scenes=($(awk -v s=$n 'NR>s && /^\t\t"[a-z0-9_]+":/{gsub(/[\t":]/,""); print} NR>s && /^\t[^\t]/{exit}' scripts/world.gd))
ships=($(awk '/^const SHIPS := \[/{f=1} f&&/"id": "/{match($0,/"id": "[a-z_]+"/); print substr($0,RSTART+7,RLENGTH-8)} f&&/^\]/{exit}' scripts/game.gd))
jobs_list=()
for sc in $scenes; do
  case $sc in decks) ;; gangway) jobs_list+=("gangway:bao_tap");; *) jobs_list+=("$sc:");; esac
done
for sh in $ships; do jobs_list+=("decks:$sh"); done
# GM_BO="soak duel": bỏ các kịch bản đang chạy ở máy khác.
for b in ${=GM_BO:-}; do jobs_list=("${(@)jobs_list:#$b:}"); done
run_one() { local sc=${1%%:*} sh=${1#*:}; local log=$out/${sc}${sh:+_$sh}.log
  local fast=(); [[ $sc = (noclip|ar2|chua) ]] && fast=(--fixed-fps 60)      # đo từng khung chân tay: khung cố định cho kết quả như nhau; noclip dài hơn 420 giây đồng hồ
  env GM_NOSAVE=1 GM_SCENE=$sc ${sh:+GM_SHIP=$sh} tools/run.sh 420 $log --headless $fast --path . ; }
# Luôn giữ đủ $par cái đang chạy (không đợi cả cặp xong mới chạy tiếp).
for j in $jobs_list; do
  while (( ${#jobstates} >= par )); do sleep 0.5; done
  run_one $j &
done
wait
tools/run.sh 300 $out/layout_check.log --headless --path . res://tools/layout_check.tscn
echo "SUITE DONE: ${#jobs_list} kịch bản" | tee $out/DONE
