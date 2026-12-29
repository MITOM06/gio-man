#!/bin/zsh
# Chạy Godot có giới hạn thời gian, ghi log ra file. Dùng: tools/run.sh <giây> <log> <tham số godot...>
secs=$1; log=$2; shift 2
# Cửa sổ thử không giành màn hình (Khang chơi game trong lúc AI chạy thử, 14/12): nạp tools/nofocus/libnofocus.dylib
# (dựng bằng tools/nofocus/build.sh). GM_FOCUS=1 để chạy như thường.
nf="${0:A:h}/nofocus/libnofocus.dylib"
if [ "${GM_FOCUS:-0}" != "1" ] && [ -f "$nf" ]; then
  export DYLD_INSERT_LIBRARIES="$nf"
fi
# ---- Giữ máy an toàn khi nhiều phiên AI cùng chạy thử (Khang dặn 29/12: tải tối đa 85%, không giữ lâu, canh nhiệt và quạt) ----
# Mọi worktree dùng chung một dãy slot: tối đa GM_SLOTS lượt Godot cùng lúc (mỗi lượt ~1,6 GB RAM, máy 16 GB);
# lượt có cửa sổ tính 2 slot (~3,5 GB), ai tới trước vào trước, mỗi lúc một cái; RAM trống từ GM_WIN2_RAM % trở lên
# thì cho cái thứ hai (ảnh, phim, kịch bản; còn đo FPS phải dùng GM_EXCLUSIVE). Có slot rồi mà CPU > GM_CPU_MAX %,
# hoặc sắp hết RAM thì đợi bớt (tối đa GM_WAIT_MAX giây); nóng thì xem hot() bên dưới. GM_SLOTS=0 để bỏ qua.
slots=${GM_SLOTS:-3}; sdir=${GM_SLOT_DIR:-/tmp/gioman-slots}; held=(); pid=""
windowed=1; for a in "$@"; do [ "$a" = "--headless" ] && windowed=0; done
take() {
  local d=$sdir/$1 p
  if mkdir $d 2>/dev/null; then echo $$ > $d/pid; held+=($d); return 0; fi
  p=$(cat $d/pid 2>/dev/null)
  # Chủ slot đã chết (bị dừng giữa chừng): dọn, lượt sau lấy.
  if [ -n "$p" ] && ! kill -0 $p 2>/dev/null && [ "$(cat $d/pid 2>/dev/null)" = "$p" ]; then rm -rf $d; fi
  return 1
}
release() { for d in $held; do rm -rf $d; done; held=(); [ -n "$ve" ] && rm -f $ve; ve="" }
drop_slots() { local keep=() d; for d in $held; do [[ $d == */excl ]] && keep+=($d) || rm -rf $d; done; held=($keep) }
# Hàng chờ của lượt có cửa sổ: mỗi lượt một vé <giờ>_<pid>, chỉ vé cũ nhất còn sống được xin chỗ.
ve=""
my_turn() {
  local f p
  for f in $(ls $sdir/cho 2>/dev/null | sort -n); do
    p=${f#*_}
    if ! kill -0 $p 2>/dev/null; then rm -f $sdir/cho/$f; continue; fi
    [ "$p" = "$$" ]; return
  done
  return 0
}
ram_free() { memory_pressure 2>/dev/null | awk '/free percentage/{print int($5)}' }
# GM_EXCLUSIVE=1: lượt đo cần máy yên (FPS, thời gian nạp). Nó giữ chỗ "excl" để các lượt khác thôi lấy slot mới,
# đợi mọi lượt đang chạy xong rồi chiếm hết slot. Dùng dè: trong lúc đó mọi phiên khác phải chờ.
excl=${GM_EXCLUSIVE:-0}
acquire() {
  local i p n need=$(( excl ? slots : (windowed ? 2 : 1) ))
  if (( ! excl )) && [ -d $sdir/excl ]; then
    p=$(cat $sdir/excl/pid 2>/dev/null)
    # Có lượt đo độc quyền: trả hết chỗ đang giữ dở, không thì hai bên đợi nhau mãi.
    if [ -n "$p" ] && ! kill -0 $p 2>/dev/null; then rm -rf $sdir/excl; else drop_slots; return 1; fi
  fi
  if (( windowed )) && [[ "$held" != */win* ]]; then
    if (( ! excl )); then my_turn || return 1; fi
    take win || { (( ! excl )) && (( $(ram_free) >= ${GM_WIN2_RAM:-45} )) && take win2 } || return 1
  fi
  n=$(print -l $held | grep -c '/s[0-9]*$')
  (( n >= need )) && return 0
  for i in {1..$slots}; do
    take s$i && (( ++n >= need )) && return 0
  done
  # Lượt có cửa sổ tới lượt rồi thì giữ chỗ đã xin được, đợi thêm chỗ nữa; trả lại là bị lượt nhỏ chen mãi.
  (( windowed && ! excl )) || drop_slots
  return 1
}
# Nhiệt độ có hai ngưỡng (Khang dặn 27/12: chạy mạnh nhưng chen lúc nghỉ cho máy mát): CPU chạm GM_TEMP_MAX độ hoặc quạt tới GM_FAN_MAX vòng thì
# MỌI phiên thôi mở lượt mới cho tới khi xuống GM_TEMP_OK độ, không phải chỉ đợi vừa dưới ngưỡng rồi ép tiếp.
hot() {
  command -v macmon >/dev/null || return 1
  local j=$(macmon pipe -s 1 -i 300 2>/dev/null) t q
  t=$(print -r -- "$j" | sed -E 's/.*"cpu_temp_avg":([0-9]+).*/\1/')
  q=$(print -r -- "$j" | sed -nE 's/.*"rpm":([0-9]+).*/\1/p')
  # Đo trượt (hiếm, ~1%): giữ nguyên trạng thái cũ, đang nghỉ thì nghỉ tiếp.
  if ! [[ "$t" == <-> ]]; then [ -e $sdir/nong ]; return; fi
  if (( t >= ${GM_TEMP_MAX:-85} || ${q:-0} >= ${GM_FAN_MAX:-3500} )); then touch $sdir/nong; return 0; fi
  if [ -e $sdir/nong ]; then
    (( t > ${GM_TEMP_OK:-68} )) && return 0
    rm -f $sdir/nong
  fi
  return 1
}
# Ca làm: máy chạy thử liền GM_WORK giây thì mọi phiên nghỉ GM_REST giây rồi mới mở lượt mới, kể cả khi chưa nóng.
# ca = lúc bắt đầu ca, cuoi = lúc lượt gần nhất xong (vắng 3 phút thì coi như đã nghỉ), nghi = nghỉ tới lúc nào.
tired() {
  local now=$(date +%s) a b
  if [ -e $sdir/nghi ]; then
    b=$(cat $sdir/nghi 2>/dev/null)
    (( now < ${b:-0} )) && return 0
    rm -f $sdir/nghi; echo $now > $sdir/ca
  fi
  a=$(cat $sdir/ca 2>/dev/null); b=$(cat $sdir/cuoi 2>/dev/null)
  if [ -z "$a" ] || { ! pgrep -x godot >/dev/null && (( now - ${b:-0} > 180 )) }; then echo $now > $sdir/ca; return 1; fi
  (( now - a > ${GM_WORK:-1500} )) || return 1
  echo $(( now + ${GM_REST:-300} )) > $sdir/nghi
  return 0
}
busy() {
  local idle free
  idle=$(top -l 2 -n 0 -s 1 | awk '/CPU usage/{v=$7} END{print int(v)}')
  (( ${idle:-100} < 100 - ${GM_CPU_MAX:-85} )) && return 0
  free=$(ram_free)
  (( ${free:-100} < 12 )) && return 0
  return 1
}
trap 'kill $pid 2>/dev/null; release; exit 143' INT TERM HUP
if (( slots > 0 )); then
  mkdir -p $sdir
  if (( excl )); then until take excl; do sleep 3; done; fi
  if (( windowed && ! excl )); then mkdir -p $sdir/cho; ve=$sdir/cho/$(date +%s)_$$; touch $ve; fi
  until acquire; do sleep $(( 2 + RANDOM % 3 )); done
  [ -n "$ve" ] && rm -f $ve; ve=""
  t0=$SECONDS
  while busy && (( SECONDS - t0 < ${GM_WAIT_MAX:-600} )); do sleep 5; done
  # Nóng thì đợi mát hẳn, không tính vào hạn chờ ở trên (tối đa 30 phút phòng khi cảm biến hỏng).
  t0=$SECONDS
  while { hot || tired } && (( SECONDS - t0 < 1800 )); do sleep 15; done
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
(( slots > 0 )) && date +%s > $sdir/cuoi
release
