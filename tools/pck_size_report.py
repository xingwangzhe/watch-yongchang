#!/usr/bin/env python3
"""统计将被打包进 PCK 的资源体积构成。

原理：Godot 导出时把 res:// 下的源文件替换为 .import 指向的导入产物
（.godot/imported/xxx.ctex 等）。因此「导出后体积」≈
所有 .import 的 dest_files 大小之和 + 未导入的原始文件大小。

用法：python3 tools/pck_size_report.py [游戏目录]
"""
import os
import re
import sys
from collections import defaultdict

GAME = sys.argv[1] if len(sys.argv) > 1 else "game"
ROOT = os.path.abspath(GAME)
IMPORTED = os.path.join(ROOT, ".godot", "imported")


def load_exclude_patterns(preset_path: str) -> list[str]:
    """从 export_presets.cfg 读取 exclude_filter，避免与导出预设各写一份。

    排除项是唯一事实源：preset 里排掉什么，本报告就该少算什么。
    写死一份副本必然漂移（历史上就漏过 scenes/debug/ 与 scripts/dev/）。
    """
    patterns: list[str] = []
    if not os.path.exists(preset_path):
        return patterns
    with open(preset_path, "r", encoding="utf-8", errors="replace") as fh:
        for line in fh:
            m = re.search(r'^exclude_filter\s*=\s*"(.*)"\s*$', line.strip())
            if not m:
                continue
            for item in m.group(1).split(","):
                item = item.strip()
                if item:
                    patterns.append(item)
            break
    return patterns


def excluded(rel_path: str, patterns: list[str]) -> bool:
    """rel_path 是相对 res:// 的路径。

    匹配语义对齐 Godot 的 exclude_filter：glob 的 `*` 不跨 `/`，
    所以 `*.import` 只命中根目录下的 .import 文件，而不是任意层级。
    用 fnmatch 会让 `*` 跨斜杠（fnmatch 的 `*` 匹配包括 `/` 在内的任意字符），
    这会让 `*.import` 误杀全部 .import 文件。
    """
    # .godot/ 是导入缓存，Godot 打包时不会把它当运行时资源带上，
    # 但它也不在 exclude_filter 里（引擎自己知道要跳过），所以本报告要显式排除。
    if rel_path == ".godot" or rel_path.startswith(".godot/"):
        return True
    for pattern in patterns:
        if _glob_match(rel_path, pattern):
            return True
        # "scenes/dev" 这类不带通配的目录写法要覆盖其下全部内容。
        if not any(ch in pattern for ch in "*?["):
            if rel_path == pattern or rel_path.startswith(pattern + "/"):
                return True
    return False


def _glob_match(rel_path: str, pattern: str) -> bool:
    """`*` 不跨 `/` 的 glob 匹配（对齐 Godot 的 exclude_filter 语义）。"""
    # 目录前缀模式（如 "build/*"）匹配该目录本身及其下所有内容。
    if pattern.endswith("/*"):
        prefix = pattern[:-2]
        if rel_path == prefix or rel_path.startswith(prefix + "/"):
            return True
    regex = re.escape(pattern).replace(r"\*", "[^/]*").replace(r"\?", "[^/]")
    return re.fullmatch(regex, rel_path) is not None

dest_re = re.compile(r'dest_files\s*=\s*\[(.*?)\]', re.S)
path_re = re.compile(r'"(res://[^"]+)"')

rows = []
missing = 0
# 排除项直接取自 export_presets.cfg 的 exclude_filter，不另写一份。
EXCLUDE_PATTERNS = load_exclude_patterns(os.path.join(ROOT, "export_presets.cfg"))
for dirpath, dirnames, filenames in os.walk(ROOT):
    rel_dir = os.path.relpath(dirpath, ROOT).replace(os.sep, "/")
    if rel_dir == ".":
        rel_dir = ""
    if excluded(rel_dir, EXCLUDE_PATTERNS) or excluded(rel_dir + "/", EXCLUDE_PATTERNS):
        dirnames[:] = []
        continue
    dirnames[:] = [d for d in dirnames if not excluded(f"{rel_dir}/{d}", EXCLUDE_PATTERNS)]
    for name in filenames:
        if not name.endswith(".import"):
            continue
        imp_rel = f"{rel_dir}/{name}" if rel_dir else name
        if excluded(imp_rel, EXCLUDE_PATTERNS):
            continue
        imp_path = os.path.join(dirpath, name)
        with open(imp_path, "r", encoding="utf-8", errors="replace") as fh:
            text = fh.read()
        m = dest_re.search(text)
        if not m:
            continue
        total = 0
        found = False
        for dest in path_re.findall(m.group(1)):
            rel = dest[len("res://"):]
            # .godot/imported/ 下的缓存文件在 res:// 内映射到 imported/
            candidate = os.path.join(ROOT, ".godot", "imported", os.path.basename(rel))
            if os.path.exists(candidate):
                total += os.path.getsize(candidate)
                found = True
            else:
                candidate = os.path.join(ROOT, rel)
                if os.path.exists(candidate):
                    total += os.path.getsize(candidate)
                    found = True
        if not found:
            missing += 1
            continue
        source = os.path.splitext(imp_path)[0]
        rel_src = os.path.relpath(source, ROOT)
        rows.append((total, rel_src, os.path.basename(imp_path)))

# 未被导入的原始文件（.txt/.md/.json 等）也进 PCK
raw_total = 0
raw_count = 0
for dirpath, dirnames, filenames in os.walk(ROOT):
    rel_dir = os.path.relpath(dirpath, ROOT).replace(os.sep, "/")
    if rel_dir == ".":
        rel_dir = ""
    if excluded(rel_dir, EXCLUDE_PATTERNS) or excluded(rel_dir + "/", EXCLUDE_PATTERNS):
        dirnames[:] = []
        continue
    dirnames[:] = [d for d in dirnames if not excluded(f"{rel_dir}/{d}", EXCLUDE_PATTERNS)]
    for name in filenames:
        if name.endswith(".import"):
            continue
        if name.endswith((".ttf", ".otf", ".woff", ".woff2")):
            continue  # 字体源文件由 exclude_filter 排除
        rel_file = f"{rel_dir}/{name}" if rel_dir else name
        if excluded(rel_file, EXCLUDE_PATTERNS):
            continue
        p = os.path.join(dirpath, name)
        raw_total += os.path.getsize(p)
        raw_count += 1

rows.sort(reverse=True)
imported_total = sum(r[0] for r in rows)

print("=== 导入产物 TOP 30（会进 PCK）===")
for size, src, imp in rows[:30]:
    print(f"{size:>10}  {src}")
print()
print("=== 按资源目录聚合 ===")
by_dir = defaultdict(int)
for size, src, _imp in rows:
    key = os.path.dirname(src)
    by_dir[key] += size
for key in sorted(by_dir, key=lambda k: -by_dir[k])[:20]:
    print(f"{by_dir[key]:>10}  {key}")
print()
print(f"导入产物合计      : {imported_total:>12,} ({imported_total/1048576:.2f} MiB)")
print(f"未导入原始文件    : {raw_total:>12,} ({raw_total/1048576:.2f} MiB)  {raw_count} 个")
print(f"估算 PCK 内容总计 : {imported_total+raw_total:>12,} ({(imported_total+raw_total)/1048576:.2f} MiB)")
print(f"无法定位的 import : {missing}")
