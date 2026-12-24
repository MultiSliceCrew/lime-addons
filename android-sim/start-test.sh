#!/usr/bin/env bash
set -euo pipefail

usage() {
	cat <<'TEXT'
Opens an Android package on a simulated Android and checks that the game starts.

Usage: start-test.sh <file.apk> [options]

  --seconds <n>    How long the game has to stay open (90)
  --frames <n>     Frames it has to draw in that time (60)
  --taps <list>    Touches as second,x,y;second,x,y on a 2304x1440 screen
  --package <id>   Application id told to the game
  --cpu <name>     Processor to simulate (cortex-a76)
  --log <file>     Where to write the full log (start-test.log)
  --verbose        Also log every call from the game to Java
TEXT
}

seconds=90
frames=60
taps=""
package="app"
cpu="cortex-a76"
log="start-test.log"
verbose=""
apk=""

while [ $# -gt 0 ]; do
	case "$1" in
	--seconds) seconds="$2"; shift 2 ;;
	--frames) frames="$2"; shift 2 ;;
	--taps) taps="$2"; shift 2 ;;
	--package) package="$2"; shift 2 ;;
	--cpu) cpu="$2"; shift 2 ;;
	--log) log="$2"; shift 2 ;;
	--verbose) verbose=1; shift ;;
	-h | --help) usage; exit 0 ;;
	*) apk="$1"; shift ;;
	esac
done

if [ -z "$apk" ] || [ ! -f "$apk" ]; then
	usage
	exit 2
fi

if [ "$(uname -s)" != "Linux" ]; then
	echo "The start test only runs on Linux."
	exit 2
fi

qemu="$(command -v qemu-aarch64 || command -v qemu-aarch64-static || true)"
clang="$(command -v clang || true)"
lld="$(command -v ld.lld || ls /usr/bin/ld.lld-* /usr/lib/llvm-*/bin/ld.lld 2>/dev/null | sort -V | tail -n 1 || true)"
jni=""

for home in "${JAVA_HOME:-}" "${JAVA_HOME_21_X64:-}" "${JAVA_HOME_17_X64:-}" /usr/lib/jvm/*; do
	if [ -n "$home" ] && [ -f "$home/include/jni.h" ]; then
		jni="$home/include"
		break
	fi
done

if [ -z "$qemu" ] || [ -z "$clang" ] || [ -z "$lld" ] || [ -z "$jni" ]; then
	echo "The start test needs qemu-aarch64, clang, ld.lld and a JDK:"
	echo "  sudo apt-get install qemu-user clang lld default-jdk-headless"
	exit 2
fi

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
apk="$(cd "$(dirname "$apk")" && pwd)/$(basename "$apk")"
cache="${LIME_ADDONS_SIM_CACHE:-${XDG_CACHE_HOME:-$HOME/.cache}/lime-addons/android-sim}"
commit="16662afc286a629f597981f32b879d5faeb2b9f4"
system="$cache/system-$commit"
mkdir -p "$cache"

if [ ! -x "$system/system/bin/linker64" ]; then
	echo "Downloading the Android 9 system libraries (from termux-docker)..."
	source="$(mktemp -d "$cache/source.XXXXXX")"
	git -C "$source" init -q
	git -C "$source" fetch -q --depth 1 --filter=blob:none https://github.com/termux/termux-docker.git "$commit"
	git -C "$source" config remote.origin.url https://github.com/termux/termux-docker.git
	git -C "$source" config remote.origin.promisor true
	git -C "$source" config remote.origin.partialclonefilter blob:none
	git -C "$source" checkout -q FETCH_HEAD -- system/arm
	mkdir -p "$system"
	mv "$source/system/arm" "$system/system"
	rm -rf "$source"
fi

key="$(cat "$here"/*.c "$here"/*.h "$here/start-test.sh" | sha1sum | cut -c1-16)"
sim="$cache/sim-$key"

if [ ! -x "$sim/start" ]; then
	build="$(mktemp -d "$cache/build.XXXXXX")"
	mkdir -p "$build/include"
	echo '#include "bionic.h"' >"$build/include/stdio.h"
	flags=(--target=aarch64-linux-android28 -O1 -fPIC -fno-stack-protector -fno-builtin -nostdinc -w
		-isystem "$("$clang" -print-resource-dir)/include" -I"$here" -I"$build/include")
	libc=("$system/system/lib64/libc.so" "$system/system/lib64/libdl.so")
	: >"$build/empty.c"

	library() {
		"$clang" "${flags[@]}" -c "$1" -o "$build/$2.o"
		"$lld" -shared -z max-page-size=16384 -soname "$2.so" -o "$build/$2.so" "$build/$2.o" "${libc[@]}"
	}

	library "$here/log.c" liblog
	library "$here/android.c" libandroid
	library "$here/aaudio.c" libaaudio
	library "$here/gl.c" libGLESv2
	library "$here/egl.c" libEGL
	library "$build/empty.c" libOpenSLES
	cp "$build/libGLESv2.so" "$build/libGLESv3.so"
	"$clang" "${flags[@]}" -I"$jni" -I"$jni/linux" -c "$here/main.c" -o "$build/main.o"
	"$clang" "${flags[@]}" -c "$here/crt.c" -o "$build/crt.o"
	"$lld" -pie -dynamic-linker /system/bin/linker64 -z max-page-size=16384 --export-dynamic -o "$build/start" "$build/crt.o" "$build/main.o" "${libc[@]}"
	rm -rf "$sim"
	mv "$build" "$sim"
fi

run="$(mktemp -d "${TMPDIR:-/tmp}/start-test.XXXXXX")"
trap 'rm -rf "$run"' EXIT
mkdir -p "$run/data"
unzip -qo "$apk" 'assets/*' 'lib/arm64-v8a/*' -d "$run" || true

if [ ! -d "$run/lib/arm64-v8a" ]; then
	echo "$(basename "$apk") has no arm64-v8a libraries."
	exit 2
fi

echo "Opening $(basename "$apk") for $seconds seconds..."
code=0
(
	cd "$run"
	export SIM_ASSETS="$run/assets" SIM_DATA="$run/data" SIM_PACKAGE="$package" SIM_APK="$apk" SIM_SECONDS="$seconds" SIM_TAPS="$taps"
	[ -n "$verbose" ] && export SIM_VERBOSE=1
	timeout "$((seconds + 120))" "$qemu" -cpu "$cpu" -L "$system" -E "LD_LIBRARY_PATH=$sim:$run/lib/arm64-v8a" "$sim/start"
) >"$run/log" 2>&1 || code=$?

cp "$run/log" "$log"
drawn="$(sed -n 's/^\[egl\] frame \([0-9]*\)$/\1/p' "$run/log" | tail -n 1)"
drawn="${drawn:-0}"
result=""

if grep -aq '^\*\*\*\* SIGNAL' "$run/log"; then
	result="The game crashed"
elif grep -aq 'FAILED:' "$run/log"; then
	result="A library of the game could not be loaded"
elif grep -aq '^== nativeRunMain returned' "$run/log"; then
	result="The game closed by itself"
elif [ "$code" != 0 ]; then
	result="The game stopped with code $code"
elif [ "$drawn" -lt "$frames" ]; then
	result="The game only drew $drawn frames"
fi

report() {
	echo "$1"
	[ -n "${GITHUB_STEP_SUMMARY:-}" ] && echo "$1" >>"$GITHUB_STEP_SUMMARY"
	return 0
}

if [ -n "$result" ]; then
	report "### $result"
	report ""
	report '```'
	report "$(grep -av '^\[egl\]\|^$' "$run/log" | sed 's/\x1b\[[0-9;]*m//g' | tail -n 60 | cut -c1-300)"
	report '```'
	[ -n "${GITHUB_ACTIONS:-}" ] && echo "::error title=Android start test::$result"
	exit 1
fi

sound="no sound"
grep -aq '^\[aaudio\] callback 1 done' "$run/log" && sound="sound playing"
report "The game opened and stayed open for $seconds seconds: $drawn frames, $sound."
