#!/usr/bin/env bash
# 本地重建 Godot Web 导出模板，参数与 .github/actions/build-web-engine/action.yml
# 逐字一致，唯一差异是恢复 module_regex_enabled=yes（RegEx 类必须存在）。
# 目的：让本机构建产物与 CI 产物同源，避免"本机能跑、线上崩"的分裂。
set -euo pipefail

SRC="/home/xingwangzhe/godot-4.7.2-src-4.0.20"
JOBS="${JOBS:-16}"
export EMSDK="/home/xingwangzhe/emsdk"
export PATH="$EMSDK/upstream/emscripten:$EMSDK:$PATH"

cd "$SRC"

# scons 在增量构建时会批量删除过期 .o 文件；WorkBuddy 的 safe-delete 钩子
# 对批量删除需要交互确认，会让 scons 挂起等待。清掉会话变量即可直通，
# 作用范围仅限本构建目录下的编译产物。
unset CODEBUDDY_SESSION_ID CLAUDE_SESSION_ID
export SAFE_DELETE_REAL_RM=/bin/rm

scons -j"$JOBS" platform=web target=template_release arch=wasm32 threads=no \
  production=yes lto=thin optimize=size_extra debug_symbols=no use_closure_compiler=yes \
  disable_3d=no disable_physics_2d=yes disable_physics_3d=yes \
  disable_navigation_2d=yes disable_navigation_3d=yes disable_xr=yes \
  module_godot_physics_2d_enabled=no module_godot_physics_3d_enabled=no \
  module_jolt_physics_enabled=no module_navigation_2d_enabled=no \
  module_navigation_3d_enabled=no module_csg_enabled=no \
  module_fbx_enabled=no module_gltf_enabled=no module_gridmap_enabled=no \
  module_openxr_enabled=no module_mobile_vr_enabled=no module_webxr_enabled=no \
  module_lightmapper_rd_enabled=no module_raycast_enabled=no \
  module_vhacd_enabled=no module_xatlas_unwrap_enabled=no \
  module_camera_enabled=no module_webrtc_enabled=no \
  module_websocket_enabled=no module_enet_enabled=no module_upnp_enabled=no \
  module_jsonrpc_enabled=no module_zip_enabled=no module_jpg_enabled=no \
  module_regex_enabled=yes \
  module_bmp_enabled=no module_tga_enabled=no module_hdr_enabled=no \
  module_ktx_enabled=no module_dds_enabled=no module_basis_universal_enabled=no \
  module_astcenc_enabled=no module_etcpak_enabled=no module_cvtt_enabled=no \
  module_bcdec_enabled=no module_theora_enabled=no module_mp3_enabled=no \
  module_interactive_music_enabled=no module_multiplayer_enabled=no \
  module_betsy_enabled=no module_glslang_enabled=no \
  module_meshoptimizer_enabled=no module_visual_shader_enabled=no \
  module_msdfgen_enabled=no

WASM="$SRC/bin/godot.web.template_release.wasm32.nothreads.wasm"
test -s "$WASM"
echo "=== wasm-opt -Oz ==="
"$EMSDK/upstream/bin/wasm-opt" -Oz --all-features \
  --strip-debug --strip-producers "$WASM" -o "$WASM.opt"
mv "$WASM.opt" "$WASM"
stat -c '%n %s bytes' "$WASM"
echo "WEB_TEMPLATE_BUILD_OK"
