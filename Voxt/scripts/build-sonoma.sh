#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $(uname -s) != Darwin || $(uname -m) != arm64 ]]; then
    echo 'Build on an Apple silicon Mac.' >&2
    exit 1
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
runtime=resources/darwin-arm64/sonoma
mkdir -p "$runtime" "$work/whisper"
revision=a91dd3be72f70dd1b3cb6e252f35fa17b93f596c
curl -fsSL --retry 3 "https://codeload.github.com/ggml-org/whisper.cpp/tar.gz/$revision" | tar -xz --strip-components 1 -C "$work/whisper"
cmake -S "$work/whisper" -B "$work/build" -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_OSX_DEPLOYMENT_TARGET=14.7 -DBUILD_SHARED_LIBS=OFF \
    -DGGML_METAL_EMBED_LIBRARY=ON -DGGML_NATIVE=OFF -DGGML_OPENMP=OFF -DWHISPER_BUILD_TESTS=OFF
cmake --build "$work/build" --target whisper-cli --parallel 4
install -m 755 "$work/build/bin/whisper-cli" "$runtime/whisper-cli"
model=ggml-small-q5_1.bin
model_sha=ae85e4a935d7a567bd102fe55afc16bb595bdb618e11b2fc7591bc08120411bb
verify_model() { printf '%s  %s\n' "$model_sha" "$1" | shasum -a 256 -c -; }
if [[ ! -f "$runtime/$model" ]] || ! verify_model "$runtime/$model"; then
    curl -fLsS --retry 3 "https://huggingface.co/ggerganov/whisper.cpp/resolve/5359861c739e955e79d9a303bcbc70fb988958b1/$model" -o "$work/$model"
    verify_model "$work/$model"
    mv "$work/$model" "$runtime/$model"
fi
scripts/stage-sonoma-mlx.sh
scripts/build-helper.sh
go tool mygo build
codesign --verify --deep --strict 'build/darwin-arm64/Voxt Sonoma MLX.app'
