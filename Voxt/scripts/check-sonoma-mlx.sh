#!/usr/bin/env bash
# Check a bundled Qwen transcription through the running application's CLI.
set -euo pipefail
app="$(cd "${1:-/Applications/Voxt Sonoma MLX.app}" && pwd -P)"
exe="$app/Contents/MacOS/Voxt Sonoma MLX"
omni="$app/Contents/Resources/omni/bin"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
codesign --verify --deep --strict "$app"
say -v Tingting -r 170 -o "$work/sample.aiff" '今天天气很好，我们下午三点开会。'
open -g "$app"
socket="$HOME/Library/Application Support/Voxt Sonoma MLX/transcribe.sock"
for ((i=0; i<60; i++)); do
  [[ -S "$socket" ]] && break
  sleep 1
done
text=$("$exe" transcribe --lang zh --format txt "$work/sample.aiff")
printf 'Transcript: %s\n' "$text"
[[ "$text" == *天气* && "$text" == *开会* ]] || { echo 'Unexpected Mandarin transcript.' >&2; exit 1; }
# Require a process using the exact server executable from this .app.
pids=$(lsof -t "$omni/qwen3_asr_server")
for pid in $pids; do
  lsof -Fn -p "$pid" > "$work/mapped"
  if grep -Fxq "n$omni/libmlx.dylib" "$work/mapped" && grep -Fxq "n$omni/mlx.metallib" "$work/mapped"; then
    printf 'Verified Qwen server PID %s loaded MLX and Metal kernels from %s\n' "$pid" "$app"
    exit 0
  fi
done
echo 'Could not verify the bundled MLX libraries in the Qwen server process.' >&2
exit 1
