#!/bin/bash
# Render a char_test contact sheet with software Vulkan.
#   tools/chars_shot.sh /abs/out.png --anim=walk --t=0.4 [--view=quarter|front|side|back|game] [--kinds=a,b] [--weapons]
cd "$(dirname "$0")/.."
out="$1"; shift
VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" \
  godot --rendering-driver vulkan --resolution 1600x900 res://scenes/char_test.tscn -- --shot="$out" "$@" 2>&1 \
  | grep -E "saved|SCRIPT ERROR|ERROR: res|Parse Error|Invalid" | grep -v ALSA
