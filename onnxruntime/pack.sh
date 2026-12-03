#!/usr/bin/env bash
# build.sh action's pack step, run in the onnxruntime tree: cpu (or cuda) shared lib + headers into $OUT
set -euo pipefail
args=(--config Release --build_shared_lib --parallel --skip_tests --compile_no_warning_as_error --use_cache
  --build_dir "build-$PLATFORM_OS-$PLATFORM_ARCH" --cmake_extra_defines CMAKE_POLICY_VERSION_MINIMUM=3.5 "FETCHCONTENT_BASE_DIR=$HOME/.cache/onnx-deps")
inc=(include/onnxruntime/core/session/*.h include/onnxruntime/core/providers/cpu/cpu_provider_factory.h)
if [ "$PLATFORM_OS" = darwin ]; then
  [ "$PLATFORM_ARCH" = arm64 ] && args+=(--osx_arch arm64) || args+=(--osx_arch x86_64)
fi
if [ "${CUDA:-}" = 1 ]; then
  args+=(--allow_running_as_root --use_cuda --cuda_home /usr/local/cuda --cudnn_home /usr
    "CMAKE_CUDA_ARCHITECTURES=75;80;86;89;90")
  inc+=(include/onnxruntime/core/providers/cuda/*.h)
fi
export CCACHE_DIR=$HOME/.ccache CCACHE_MAXSIZE=2G
./build.sh "${args[@]}"
n=$(basename "$OUT" .tar.gz)
rm -rf "/tmp/$n" && mkdir -p "/tmp/$n/lib" "/tmp/$n/include"
find "build-$PLATFORM_OS-$PLATFORM_ARCH" -path '*Release*' \( -name 'libonnxruntime*.so*' -o -name 'libonnxruntime*.dylib' \) -not -path '*/_deps/*' -exec cp -a {} "/tmp/$n/lib/" \;
cp "${inc[@]}" "/tmp/$n/include/"
tar -C /tmp -czf "$OUT" "$n"
