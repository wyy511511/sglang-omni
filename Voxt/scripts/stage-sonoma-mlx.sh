#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work="$PWD/build/sonoma-mlx"
bin=resources/darwin-arm64/omni/bin
model=resources/darwin-arm64/sonoma/qwen-0.6b-4bit
mkdir -p "$work" "$bin" "$model"
wheel=mlx_metal-0.32.5-py3-none-macosx_14_0_arm64.whl
python3 -m pip download --no-deps --only-binary=:all: --platform macosx_14_0_arm64 --dest "$work" mlx-metal==0.32.5
printf '%s  %s\n' c662c3543b9c5da2cbe121269cdf099d14447a48dac2d4d3e96965df3629c787 "$work/$wheel" | shasum -a 256 -c -
unzip -qo "$work/$wheel" -d "$work/wheel"
lib="$work/wheel/mlx/lib"
cmake -S ../sglang_omni_mlx/native -B "$work/native" -DMLX_DIR="$work/wheel/mlx/share/cmake/MLX" -DCMAKE_OSX_DEPLOYMENT_TARGET=14.7 -DCMAKE_BUILD_TYPE=Release
cmake --build "$work/native" --target qwen3_asr_server --parallel 4
cp "$work/native/qwen3_asr_server" "$lib/libmlx.dylib" "$lib/libjaccl.dylib" "$lib/mlx.metallib" "$bin/"
install_name_tool -delete_rpath "$lib" "$bin/qwen3_asr_server"
codesign --force --sign - "$bin/qwen3_asr_server"
model_url=https://huggingface.co/mlx-community/Qwen3-ASR-0.6B-4bit/resolve/313d850181767edf09f00a9c289becca70e58cd0
while read -r digest name; do
    if [[ -f "$model/$name" ]] && printf '%s  %s\n' "$digest" "$model/$name" | shasum -a 256 -c -; then continue; fi
    curl -fLsS --retry 3 "$model_url/$name" -o "$model/$name.part"
    printf '%s  %s\n' "$digest" "$model/$name.part" | shasum -a 256 -c -
    mv "$model/$name.part" "$model/$name"
done < scripts/sonoma-qwen.sha256
