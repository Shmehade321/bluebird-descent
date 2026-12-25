#!/bin/sh
# Runs Godot on this project with a hard time limit: tools/gd.sh <seconds> <args...>
t=$1; shift
gd=.tools/godot/Godot_v4.8-stable_win64_console.exe
[ "$(uname)" = Darwin ] && gd=.tools/godot/Godot.app/Contents/MacOS/Godot
timeout -k 5 "$t" "$gd" --path . "$@" 2>&1
