#!/bin/zsh
# Xuất game thành .app, ký lại (ad-hoc) và cài vào /Applications.
# Dùng: tools/build_app.sh           -> chỉ build vào build/GioMan.app
#       tools/build_app.sh install   -> build rồi chép đè vào "/Applications/Gió Mặn.app"
set -e
cd "$(dirname "$0")/.."
mkdir -p build
rm -rf build/GioMan.app
godot --headless --import > build/import.log 2>&1 || true
godot --headless --export-release "macOS" build/GioMan.app > build/export.log 2>&1
# Tên file bên trong .app phải không dấu (có dấu thì chữ ký báo "sealed resource invalid"),
# nên tên hiển thị tiếng Việt được ghi vào Info.plist ở đây, rồi ký lại bằng codesign của Apple.
/usr/libexec/PlistBuddy -c "Set :CFBundleName Gió Mặn" -c "Set :CFBundleDisplayName Gió Mặn" build/GioMan.app/Contents/Info.plist
codesign --force --deep -s - build/GioMan.app
codesign --verify --deep build/GioMan.app
echo "Build xong: build/GioMan.app"
if [[ "$1" == "install" ]]; then
  dest="/Applications/Gió Mặn.app"
  rm -rf "$dest"
  ditto build/GioMan.app "$dest"
  codesign --verify --deep "$dest"
  echo "Đã cài: $dest"
fi
