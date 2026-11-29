# Git 二进制历史清理记录（2026-11-29）

使用 `git-filter-repo` 重写分支与标签历史，移除已淘汰且不应恢复的角色拼装素材和旧预览：

- `game/assets/character_forge/`
- `game/assets/units/forge/`
- `game/assets/actors/`
- `game/assets/tiles/yongchang/`
- `pixel-art/character_forge/`
- `assets/units/` 与根目录 `assets/预览-*.jpg`

保留当前完整人物/地图图集、正式音频与字体、授权资料和当前运行所需二进制资产。过滤前后远端镜像 pack 从 257.84 MiB 降至 116.53 MiB，减少 141.31 MiB（约 54.8%）。过滤后已检查所有保留分支与标签的可达历史，以上路径均无残留。

历史重写会更改旧提交及标签的对象 ID。重新克隆仓库，或先备份本地改动，再将本地分支重置到新历史；不要把旧克隆的分支直接推回远端。改写前镜像保存在执行机临时目录，供本次恢复使用。
