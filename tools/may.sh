#!/bin/zsh
# Ghi sức khoẻ máy mỗi 30 giây lúc AI chạy thử lâu: giờ, nhiệt CPU / GPU, % CPU, công suất, vòng quạt, RAM trống, swap, số lượt Godot.
# Dùng: tools/may.sh <file.csv> [phút=240]. In ra màn hình CHỈ khi có chuyện (nóng, sắp hết RAM), để đặt làm báo động.
out=$1; mins=${2:-240}; last=""
[ -s "$out" ] || echo "gio,cpu_c,gpu_c,cpu_pct,watt,quat,ram_trong_pct,swap_gb,godot,nghi" > "$out"
for i in {1..$(( mins * 2 ))}; do
  line=$(macmon pipe -s 1 -i 500 2>/dev/null | python3 -c '
import json,sys
d=json.loads(sys.stdin.readline()); t=d.get("temp",{}); m=d.get("memory",{})
print("%.0f,%.0f,%.0f,%.1f,%.0f,%s,%.1f" % (t.get("cpu_temp_avg",0), t.get("gpu_temp_avg",0), 100*d.get("cpu_active_ratio",0), d.get("all_power",0), (d.get("fans") or [{}])[0].get("rpm",0), "RAM", m.get("swap_usage",0)/2**30))' 2>/dev/null)
  [ -n "$line" ] || line=",,,,,RAM,"      # macmon trượt một nhịp: vẫn giữ đủ cột
  ram=$(memory_pressure 2>/dev/null | awk '/free percentage/{print int($5)}')
  n=$(pgrep -x godot | wc -l | tr -d ' ')
  rest=$([ -e /tmp/gioman-slots/nong -o -e /tmp/gioman-slots/nghi ] && echo 1 || echo 0)
  echo "$(date +%H:%M:%S),${line/RAM/$ram},$n,$rest" >> "$out"
  c=${line%%,*}; st=ok
  [[ "$c" == <-> ]] && (( c >= 92 )) && st="NÓNG $c độ"
  q=$(print -r -- "$line" | cut -d, -f5); [[ "$q" == <-> ]] && (( q >= 4200 )) && st="QUẠT $q vòng"
  (( ${ram:-100} < 8 )) && st="SẮP HẾT RAM còn $ram%"
  if [ "$st" != "$last" ]; then [ "$st" != ok -o -n "$last" ] && echo "$(date +%H:%M) máy: $st"; last=$st; fi
  sleep 30
done
