# EdgeOne Makers Web 部署

## 产物策略

Godot Web 导出预设为 `Web`，输出目录 `game/build/web/`。运行时固定为单线程：

- `variant/thread_support=false`
- `progressive_web_app/ensure_cross_origin_isolation_headers=false`

因此 EdgeOne 静态托管**当前**不需要 COOP/COEP 响应头才能跑起来。Web 产物**不切分
wasm、不切分 PCK、不做预压缩**；`index.wasm` 与 `index.pck` 原样上传，由 EdgeOne
平台负责传输压缩。

不过产物目录里**已经预置**了跨源隔离响应头配置，用来给「将来一键开多线程」铺路：

- `game/build/web/edgeone.json` —— EdgeOne Pages 专用。官方约定放在项目根目录，
  `headers[].source` 是 URL 路径匹配（不是文件系统 Glob），header 条数上限 30 条、
  key 1–100 字符、value 1–1000 字符且不支持中文。本项目只发两个头：
  `Cross-Origin-Opener-Policy: same-origin` 与
  `Cross-Origin-Embedder-Policy: require-corp`。
- `game/build/web/_headers` —— Cloudflare Pages 专用，作用等价。两个文件由
  `tools/web_deploy_config.ts` 在每次 Web 导出后生成，**随产物一起上传**，
  部署命令不需要额外参数，产物与配置永远同版本。

这两个文件由 `tools/enhance_web_export.ts` 写入导出目录（release 与 debug 各一份），
内容说明写在 `tools/web_deploy_config.ts` 的文件头注释里。要点：

- 当前单线程（`GODOT_THREADS_ENABLED = false`），这两个头现在**不是运行依赖**；
- 将来开多线程时它们是**必要条件**：官方 threads 模板需要 SharedArrayBuffer，
  浏览器在缺少 COOP/COEP 时不会暴露它；
- 但现在**暂不开**多线程：Godot 4.7.2 官方 threads 模板是 wasm64（`arch=wasm64`），
  会直接排除 Safari / iOS，兼容性倒退；
- COOP/COEP 是开多线程的**必要非充分**条件：COOP 只作用于顶层文档，页面被跨源
  iframe 嵌入（如 itch.io）时，iframe 内的 `crossOriginIsolated` 恒为 false；
- 不要给自有资源加 `Cross-Origin-Resource-Policy: same-origin`，那会堵死跨源 iframe
  嵌入；将来若引入 CDN 字体/图片/脚本，必须由资源侧发
  `Cross-Origin-Resource-Policy: cross-origin`，否则在 COEP 生效时会被浏览器静默拦截。

EdgeOne 单个存储文件上限为 25 MiB。普通 Godot Web 模板的 `index.wasm` 约 39.5 MB，
超过上限；本项目用 Emscripten 官方 SCons 参数裁剪运行时，并用官方 Binaryen
`wasm-opt` **两遍**优化（先 `-Oz` 再 `-Os`，档位组合是实测结论）。
当前优化资源流水线后的本地 Web 产物（采样于 2026-12-02 的一次本机构建）为
`index.wasm` 20,525,209 B（约 19.57 MiB）、`index.pck` 15,860,444 B（约 15.12 MiB）。
**这些数字随资源流水线（引擎模板、字体子集化、音频重编码、纹理压缩等）持续变动，
本文件里的值只是采样、不是契约。准绳是 CI 的硬断言**：单文件 < 25,000,000 B，
且 `index.wasm` 与 `index.pck` 各自 < 23,000,000 B（数值单一来源在
`tools/build_web.ts` 的 `WEB_SIZE_BUDGETS`，CI 与本机共用同一份）。
逐项体积构成看 CI 里跑的 `python3 tools/pck_size_report.py game`。
旧构建的 `index.pck` 仍可能保留在 `game/build/`，重新导出前不要用旧产物估算发行体积。

## 发布包内容校验

release 的 `index.pck` 不允许携带调试内容。这条由 `tools/build_web.ts` 在构建
末尾自动断言（debug 构建不施加该断言，因为调试产物必须带调试场景）：

- 断言用 `tools/pck_contents.ts` **精确解析 PCK 目录表**列出条目，不靠 grep 扫
  二进制内容（grep 会在「漏」和「误」两个方向出错）；
- 禁止出现的前缀：`scripts/dev/`、`scenes/debug/`、`tools/`；
- 还要反查 `.godot/exported/<hash>/export-<md5>-<名字>.scn` 形式的**转换产物**残留：
  Godot 把 `.tscn` 转成二进制后放在该目录下，原路径只留一个 `.remap` 存根，
  只排原路径的话调试场景的数据仍会随包发布，而且不会有任何运行时报错。


## 自定义 Web 引擎

构建逻辑在 `.github/actions/build-web-engine/action.yml`，只调用 Godot 官方构建链：

- Godot 源码 tag 取自 `game/.godot-version`；
- Emscripten SDK 固定 `4.0.20`；Godot 4.7.2 要求 `>=4.0.0`，其官方 Web
  workflow 固定 `4.0.11`，本项目采用同一 4.0 稳定线的新补丁版本；
- 编译完成的模板按 Godot / Emscripten / SCons / Action 版本缓存；命中后跳过整棵
  Godot 源码编译，仍会校验 ZIP 与 wasm 大小；
- SCons `production=yes lto=thin optimize=size_extra debug_symbols=no use_closure_compiler=yes`；
- `threads=no arch=wasm32`，关闭物理、导航、XR、网络、ZIP、视频等未使用模块；
- 保留最小 3D mesh 支持（`disable_3d=no`），因为战斗背景使用 `QuadMesh`；
- 保留 WebP、FreeType、WOFF2、OGG/Vorbis、SVG、文本服务等运行时必需模块；
  Godot 的无损纹理 `.ctex` 内含 WebP 数据，关闭 WebP 会导致所有导入纹理解码失败；
- 构建后执行两遍 `wasm-opt`（先 `-Oz --all-features`，再 `-Os --all-features`，
  均带 `--strip-debug --strip-producers`）；
- 打包为 `web_nothreads_release.zip` 并断言 wasm 小于 25 MiB。

不使用自写 wasm 分片器、浏览器端拼接 loader 或预压缩脚本。

## GitHub Actions

工作流使用仓库 Secret：

```text
EDGEONE_API_TOKEN
```

获取方式：

1. 打开 EdgeOne Makers 控制台，进入项目 `shouwang` 的工作空间；
2. 切换到「设置」页的「API Token」Tab；
3. 点击「创建 API Token」，填写描述 `watch-yongchang GitHub Actions`，选择 90 天有效期；
4. 复制 Token，在 GitHub 仓库 `Settings -> Secrets and variables -> Actions`
   新建 `EDGEONE_API_TOKEN`，不要把 Token 写入仓库、日志或文档。

当前仓库已在 2026-11-25 配置 `EDGEONE_API_TOKEN`。除非轮换凭据，不要重复创建
短期 Token。需要自助获取时，上述控制台路径仍适用。GitHub Actions 日志只显示
脱敏后的 Secret 占位符；不要把 CLI 返回的带 `eo_token` 预览地址写入仓库或文档，
生产入口统一使用自定义域名。

EdgeOne 官方 GitHub Actions 教程：
<https://pages.edgeone.ai/zh/document/use-github-actions>。
教程中的 CLI 示例按 EdgeOne Pages 编写；本项目使用 EdgeOne Makers，因此部署命令为
`edgeone makers deploy`，Secret 名与 `-t` 传参方式保持一致。

`main` 分支推送与手工触发会构建 Web 并部署到：

```text
项目名：shouwang
部署区域：global
在线域名：https://2026shouwang.needhelp.icu
```

部署命令等价于：

```bash
bunx -y edgeone@1.7.7 makers deploy game/build/web \
  -n shouwang \
  -t "$EDGEONE_API_TOKEN" \
  --area global \
  --skip-ai-gateway-sync \
  --json
```

标签发布工作流按 Linux、Windows、macOS、Web 四个平台并行构建；Web 汇总产物验证通过后，
同样部署到该项目。GitHub Release 中的 Web ZIP 是未压缩原始静态站，可直接用于普通
静态服务器。

## 自定义域名（DNSPod 海内外分流）

`2026shouwang.needhelp.icu` 已由用户在 DNSPod 配置好海内外分流：境外使用
Cloudflare Pages，境内保留 EdgeOne 镜像。部署脚本只上传静态产物，不查询、
修改或重置 CNAME/DNS。

如需调整分流：

1. 先确认 EdgeOne Makers 与 Cloudflare Pages 两个项目都已成功部署。
2. 仅由域名所有者在 DNSPod 控制台调整分流记录，不从 CI、CLI 或本仓库自动化中修改。
3. 调整后检查 HTTPS、`/index.wasm`、`/index.pck` 与浏览器控制台。

不要删除任一平台的项目或自定义域配置，否则再次切换需要重新验证。

## 已验收状态（2026-11-25）

- 项目：`shouwang`，Project ID `makers-hmgmargzbiuc`，Zone ID `zone-3kfm4dogb99e`。
- 已核验 CI 部署：`Web build and EdgeOne deploy` 成功，Deployment ID
  `dp0x63yipejk`；对应四平台全绿 run
  <https://github.com/xingwangzhe/watch-yongchang/actions/runs/45594130561>。
  原始目录直传，不再使用 `web-edgeone` 分片目录，也不再有
  `edgeone-manifest.json` 或 `*.part*` 文件。
- DNS：保留用户已完成的 DNSPod 海内外分流；部署流程不修改 CNAME。
- HTTPS：由 Cloudflare Pages 自动签发并续期；EdgeOne 免费证书仍保留在镜像侧。
- EdgeOne 域名控制台不再是当前生产 DNS 的事实来源；回滚方式见上一节。
- 线上检查：`/`、`/index.wasm`、`/index.pck` 均返回 200；wasm 25,781,160 B，
  PCK 18,333,032 B。
- 浏览器实测：主菜单、1386 汤和序章、王陆选择页、正篇战斗均正常渲染；
  生产环境控制台无 error / warning。
