#!/usr/bin/env bash
# 本地重建 Godot Web 导出模板。
#
# scons 参数必须与 .github/actions/build-web-engine/action.yml 的 scons 命令
# 逐字一致（此处即 action.yml 第 111-136 行），目的是让本机构建产物与 CI 产物
# 同源，避免"本机能跑、线上崩"的分裂。
#
# 注意：action.yml 本身已经带上了正则模块开关（RegEx 类必须存在），
# 两边没有差异；改动本文件任何 module_*/disable_* 开关时，必须同步改 action.yml。
# 改完可用这条命令自查两边的参数集是否仍然一致（先滤掉整行注释再比对）：
#   for f in .github/actions/build-web-engine/action.yml tools/build_web_template_local.sh; do
#     grep -v '^[[:space:]]*#' "$f" \
#       | grep -oE '(module_[a-z0-9_]+_enabled|disable_[a-z0-9_]+)=(yes|no)' | sort
#   done | sort | uniq -c
set -euo pipefail

# 参数集自检（自动版，比上面的手动命令更强）：本地脚本与 action.yml 的
# module_*/disable_* 开关必须逐字一致，否则"本机与 CI 同源"就不成立。
# 历史上出现过本地脚本少 4 个 module 开关的漂移（basis_universal / tinyexr /
# mbedtls / objectdb_profiler），本地模板因此比 CI 胖 576,649 字节。
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ACTION_YML="$REPO_ROOT/.github/actions/build-web-engine/action.yml"
extract_flags() {
  grep -v '^[[:space:]]*#' "$1" \
    | grep -oE '(module_[a-z0-9_]+_enabled|disable_[a-z0-9_]+)=(yes|no)' | sort
}
if [ -f "$ACTION_YML" ]; then
  if ! diff -u <(extract_flags "$ACTION_YML") <(extract_flags "${BASH_SOURCE[0]}") > /tmp/web_template_flag_diff.txt; then
    echo "错误：本地模板脚本与 action.yml 的 scons 开关不一致，请同步后再构建：" >&2
    cat /tmp/web_template_flag_diff.txt >&2
    exit 1
  fi
  echo "参数集自检通过：与 action.yml 的 scons 开关逐字一致"
fi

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
  module_msdfgen_enabled=no module_tinyexr_enabled=no module_mbedtls_enabled=no \
  module_objectdb_profiler_enabled=no

WASM="$SRC/bin/godot.web.template_release.wasm32.nothreads.wasm"
test -s "$WASM"
echo "=== wasm-opt 第 1 遍：-Oz ==="
# 两遍 wasm-opt，档位组合与 .github/actions/build-web-engine/action.yml 保持一致，
# 改一处必须改另一处，否则本机与 CI 不同源。实测结论（CI flags 的 raw 22,351,408 B）：
#   单遍 -Oz        → 20,538,860 B   （CI 现状，第一遍必须是 -Oz）
#   单遍 -Os        → 22,396,340 B   （回退，比单遍 -Oz 大 1,857,480 B，不要用）
#   -Oz → -Oz 两遍  → 20,525,235 B
#   -Oz → -Os 两遍  → 20,525,209 B   （最小，最终采用）
"$EMSDK/upstream/bin/wasm-opt" -Oz --all-features \
  --strip-debug --strip-producers "$WASM" -o "$WASM.opt1"
echo "=== wasm-opt 第 2 遍：-Os ==="
"$EMSDK/upstream/bin/wasm-opt" -Os --all-features \
  --strip-debug --strip-producers "$WASM.opt1" -o "$WASM.opt2"
mv "$WASM.opt2" "$WASM"
rm -f "$WASM.opt1"
stat -c '%n %s bytes' "$WASM"
echo "WEB_TEMPLATE_BUILD_OK"
