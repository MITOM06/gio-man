#!/bin/zsh
# Dựng libnofocus.dylib (file dựng ra không vào git). SDK 27.2 của CLT lỗi linker → thử SDK 26.5 nếu có.
cd "${0:A:h}"
sdk=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk
[ -d $sdk ] || sdk=$(xcrun --show-sdk-path)
clang -dynamiclib -arch arm64 -isysroot $sdk -framework Cocoa -fobjc-arc -O2 -o libnofocus.dylib nofocus.m && echo "OK: ${0:A:h}/libnofocus.dylib"
