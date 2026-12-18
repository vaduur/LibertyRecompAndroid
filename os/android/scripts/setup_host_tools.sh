#!/bin/bash
# Host shader tools the gta4-native override cache needs at build time.
#   - DXC: the copy bundled in tools/XenosRecomp (1.8.2407) crashes on the
#     Bink pixel shaders, so a newer official release is used.
#   - glslangValidator: GLSL overrides (motion blur).
#   - spirv-val ships with the NDK and needs no download.
# Everything lands in out/host-tools inside the repository.
set -euo pipefail
. "$(dirname "$0")/env.sh"

case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*)
    DEST="$REPO/out/host-tools"
    DXC_URL="https://github.com/microsoft/DirectXShaderCompiler/releases/download/v1.9.2609/dxc_2026_09_29.zip"
    GLSLANG_URL="https://github.com/KhronosGroup/glslang/releases/download/16.6.0/glslang-16.6.0-windows-x86_64-release.zip"
    mkdir -p "$DEST"
    cd "$DEST"

    if [ ! -x dxc/bin/x64/dxc.exe ]; then
      curl -fsSL -o dxc.zip "$DXC_URL"
      # The archive uses backslash separators, which unzip mangles.
      powershell -NoProfile -Command "Expand-Archive -Force dxc.zip dxc"
    fi
    if [ ! -x glslang/bin/glslangValidator.exe ]; then
      curl -fsSL -o glslang.zip "$GLSLANG_URL"
      unzip -q -o glslang.zip -d glslang
      cp glslang/bin/glslang.exe glslang/bin/glslangValidator.exe
    fi
    dxc/bin/x64/dxc.exe --version
    glslang/bin/glslangValidator.exe --version | head -1
    ;;
  Darwin)
    GLSLANG_VALIDATOR="$(command -v glslangValidator || true)"
    [ -x "$GLSLANG_VALIDATOR" ] || { echo "!! glslangValidator not found (install via: brew install glslang)"; exit 1; }
    SPIRV_VAL="$ANDROID_NDK/shader-tools/$NDK_HOST_TAG/spirv-val"
    [ -x "$SPIRV_VAL" ] || { echo "!! spirv-val not found at $SPIRV_VAL"; exit 1; }

    case "$(uname -m)" in
      arm64|aarch64) _dxc_arch=arm64 ;;
      *)             _dxc_arch=x64 ;;
    esac
    DXC_BIN="$REPO/tools/XenosRecomp/thirdparty/dxc-bin/bin/$_dxc_arch/dxc-macos"
    if [ -f /opt/homebrew/lib/libdxcompiler.dylib ]; then
      DXC_LIB_DIR=/opt/homebrew/lib
    elif [ -f /usr/local/lib/libdxcompiler.dylib ]; then
      DXC_LIB_DIR=/usr/local/lib
    else
      DXC_LIB_DIR="$REPO/tools/XenosRecomp/thirdparty/dxc-bin/lib/$_dxc_arch"
    fi
    if [ -x "$DXC_BIN" ]; then
      DYLD_LIBRARY_PATH="$DXC_LIB_DIR${DYLD_LIBRARY_PATH:+:$DYLD_LIBRARY_PATH}" "$DXC_BIN" --version
    elif command -v dxc >/dev/null 2>&1; then
      dxc --version
    else
      echo "!! neither bundled dxc-macos nor host dxc found (install via: brew install directx-shader-compiler)"
      exit 1
    fi
    "$GLSLANG_VALIDATOR" --version | sed -n '1p'
    "$SPIRV_VAL" --version | sed -n '1p'
    ;;
  *)
    GLSLANG_VALIDATOR="$(command -v glslangValidator || true)"
    [ -x "$GLSLANG_VALIDATOR" ] || { echo "!! glslangValidator not found on PATH"; exit 1; }
    SPIRV_VAL="$ANDROID_NDK/shader-tools/$NDK_HOST_TAG/spirv-val"
    [ -x "$SPIRV_VAL" ] || { echo "!! spirv-val not found at $SPIRV_VAL"; exit 1; }
    DXC_BIN="$REPO/tools/XenosRecomp/thirdparty/dxc-bin/bin/x64/dxc-linux"
    [ -x "$DXC_BIN" ] || DXC_BIN="$(command -v dxc || true)"
    [ -x "$DXC_BIN" ] || { echo "!! dxc not found"; exit 1; }
    "$GLSLANG_VALIDATOR" --version | sed -n '1p'
    "$SPIRV_VAL" --version | sed -n '1p'
    ;;
esac
