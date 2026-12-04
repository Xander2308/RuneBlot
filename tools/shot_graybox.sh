#!/bin/sh
# Dev only: screenshots of Graybox 1 via Xvfb + software rendering (Mesa). Output: build/shots/
G=${GODOT:-$HOME/godot/Godot_v4.7.2-stable_linux.x86_64}
cd "$(dirname "$0")/.." && xvfb-run -a -s "-screen 0 1600x900x24" "$G" --rendering-driver opengl3 --path . -s tools/shot_graybox.gd
