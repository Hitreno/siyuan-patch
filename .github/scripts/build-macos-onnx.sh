#!/usr/bin/env bash
set -euo pipefail

# Same Microsoft source commit as SiYuan's Dockerfile, fetched from the NXP mirror.
project=$PWD/siyuan
commit=$(awk -F= '/^ARG ONNX_COMMIT=/{print $2}' "$project/Dockerfile")
version=$(awk -F= '/^ARG ONNX_VERSION=/{print $2; exit}' "$project/Dockerfile")
[[ $commit =~ ^[a-f0-9]{40}$ && $version =~ ^[0-9]+[.][0-9]+[.][0-9]+$ ]]
source_dir="$RUNNER_TEMP/onnxruntime-source"
git init "$source_dir"
git -C "$source_dir" remote add origin https://github.com/nxp-imx/onnxruntime-imx.git
git -C "$source_dir" sparse-checkout set --no-cone '/*' '!/onnxruntime/test/testdata/' '!/winml/test/'
git -C "$source_dir" fetch --depth=1 --no-tags origin "$commit"
git -C "$source_dir" checkout --detach FETCH_HEAD
[[ $(git -C "$source_dir" rev-parse HEAD) == "$commit" ]]
[[ $(< "$source_dir/VERSION_NUMBER") == "$version" ]]
git -C "$source_dir" submodule update --init --recursive --depth=1
python3 "$source_dir/tools/ci_build/build.py" --build_dir "$source_dir/build" \
  --config Release --update --build --parallel 3 --build_shared_lib --skip_tests \
  --compile_no_warning_as_error --osx_arch arm64 --apple_deploy_target 12.0 \
  --cmake_extra_defines onnxruntime_BUILD_UNIT_TESTS=OFF
out="$RUNNER_TEMP/onnx-macos"
mkdir -p "$out"
cp -L "$source_dir/build/Release/libonnxruntime.dylib" "$out/"
[[ $(lipo -archs "$out/libonnxruntime.dylib") == arm64 ]]
cp "$source_dir/LICENSE" "$source_dir/ThirdPartyNotices.txt" "$out/"
