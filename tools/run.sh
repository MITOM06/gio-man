#!/bin/zsh
# Chạy Godot có giới hạn thời gian, ghi log ra file. Dùng: tools/run.sh <giây> <log> <tham số godot...>
secs=$1; log=$2; shift 2
# Cửa sổ thử không giành màn hình (Khang chơi game trong lúc AI chạy thử, 14/12): nạp tools/nofocus/libnofocus.dylib
# (dựng bằng tools/nofocus/build.sh). GM_FOCUS=1 để chạy như thường.
nf="${0:A:h}/nofocus/libnofocus.dylib"
if [ "${GM_FOCUS:-0}" != "1" ] && [ -f "$nf" ]; then
  export DYLD_INSERT_LIBRARIES="$nf"
fi
# ---- Giữ máy an toàn khi nhiều phiên AI cùng chạy thử (Khang dặn 26/12: tải tối đa ~90%, không để máy nóng) ----
# Mọi worktree dùng chung một dãy slot: tối đa GM_SLOTS lượt Godot cùng lúc (mỗi lượt ~1,6 GB RAM, máy 16 GB);
# lượt có cửa sổ tính 2 slot và mỗi lúc chỉ một cái (~3,5 GB, đo FPS cũng mới đúng). Có slot rồi mà CPU > 90%,
# CPU nóng quá GM_TEMP_MAX độ hoặc sắp hết RAM thì đợi bớt (tối đa GM_WAIT_MAX giây). GM_SLOTS=0 để bỏ qua.
slots=${GM_SLOTS:-5}; sdir=${GM_SLOT_DIR:-/tmp/gioman-slots}; held=(); pid=""
windowed=1; for a in "$@"; do [ "$a" = "--headless" ] && windowed=0; done
take() {
  local d=$sdir/$1 p
  if mkdir $d 2>/dev/null; then echo $$ > $d/pid; held+=($d); return 0; fi
  p=$(cat $d/pid 2>/dev/null)
  # Chủ slot đã chết (bị dừng giữa chừng): dọn, lượt sau lấy.
  if [ -n "$p" ] && ! kill -0 $p 2>/dev/null && [ "$(cat $d/pid 2>/dev/null)" = "$p" ]; then rm -rf $d; fi
  return 1
}
release() { for d in $held; do rm -rf $d; done; held=() }
drop_slots() { local keep=() d; for d in $held; do [[ $d == */excl ]] && keep+=($d) || rm -rf $d; done; held=($keep) }
# GM_EXCLUSIVE=1: lượt đo cần máy yên (FPS, thời gian nạp). Nó giữ chỗ "excl" để các lượt khác thôi lấy slot mới,
# đợi mọi lượt đang chạy xong rồi chiếm hết slot. Dùng dè: trong lúc đó mọi phiên khác phải chờ.
excl=${GM_EXCLUSIVE:-0}
acquire() {
  local i p n=0 need=$(( excl ? slots : (windowed ? 2 : 1) ))
  if (( ! excl )) && [ -d $sdir/excl ]; then
    p=$(cat $sdir/excl/pid 2>/dev/null)
    if [ -n "$p" ] && ! kill -0 $p 2>/dev/null; then rm -rf $sdir/excl; else return 1; fi
  fi
  (( windowed )) && { take win || return 1 }
  for i in {1..$slots}; do
    take s$i && (( ++n >= need )) && return 0
  done
  drop_slots; return 1
}
busy() {
  local idle free t
  idle=$(top -l 2 -n 0 -s 1 | awk '/CPU usage/{v=$7} END{print int(v)}')
  (( ${idle:-100} < 10 )) && return 0
  free=$(memory_pressure 2>/dev/null | awk '/free percentage/{print int($5)}')
  (( ${free:-100} < 12 )) && return 0
  if command -v macmon >/dev/null; then
    t=$(macmon pipe -s 1 -i 300 2>/dev/null | sed -E 's/.*"cpu_temp_avg":([0-9]+).*/\1/')
    [[ "$t" == <-> ]] && (( t >= ${GM_TEMP_MAX:-92} )) && return 0
  fi
  return 1
}
trap 'kill $pid 2>/dev/null; release; exit 143' INT TERM HUP
if (( slots > 0 )); then
  mkdir -p $sdir
  if (( excl )); then until take excl; do sleep 3; done; fi
  until acquire; do sleep $(( 2 + RANDOM % 3 )); done
  t0=$SECONDS
  while busy && (( SECONDS - t0 < ${GM_WAIT_MAX:-600} )); do sleep 5; done
fi
# Mặc định tắt tiếng (Khang dặn 30/11: chạy thử ban đêm không được phát tiếng). GM_SOUND=1 để bật.
if [ "${GM_SOUND:-0}" = "1" ]; then
  "${GODOT_BIN:-godot}" "$@" > "$log" 2>&1 &
else
  "${GODOT_BIN:-godot}" --audio-driver Dummy "$@" > "$log" 2>&1 &
fi
pid=$!
for i in $(seq 1 $secs); do
  sleep 1
  kill -0 $pid 2>/dev/null || break
done
if kill -0 $pid 2>/dev/null; then
  echo "TIMEOUT sau ${secs}s -> dừng PID $pid" >> "$log"
  kill $pid
fi
release
