#!/bin/sh
# Runs Godot on this project with a hard time limit: tools/gd.sh <seconds> <args...>
t=$1; shift
timeout -k 5 "$t" .tools/godot/Godot_v4.8-stable_win64_console.exe --path . "$@" 2>&1
