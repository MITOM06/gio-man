#!/bin/zsh
# Chạy Godot có giới hạn thời gian, ghi log ra file. Dùng: tools/run.sh <giây> <log> <tham số godot...>
secs=$1; log=$2; shift 2
# Cửa sổ thử không giành màn hình (Khang chơi game trong lúc AI chạy thử, 14/12): nạp tools/nofocus/libnofocus.dylib
# (dựng bằng tools/nofocus/build.sh). GM_FOCUS=1 để chạy như thường.
nf="${0:A:h}/nofocus/libnofocus.dylib"
if [ "${GM_FOCUS:-0}" != "1" ] && [ -f "$nf" ]; then
  export DYLD_INSERT_LIBRARIES="$nf"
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
