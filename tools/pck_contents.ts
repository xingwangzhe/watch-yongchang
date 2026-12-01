import { readFileSync } from "node:fs";

/**
 * Godot PCK 内容清单解析器。
 *
 * 为什么不用 grep：PCK 是二进制容器，文件路径以长度前缀的变长字符串存在目录表里，
 * grep 会在两种方向出错——
 *   - 漏：路径被切在缓冲区边界、或目录表被其它数据隔开时，字符串匹配不到；
 *   - 误：文件名是另一个路径的后缀（如 a.gd 与 a.gd.uid）时会同时命中。
 * 「PCK 里到底装了什么」是发布正确性问题（release 包不该带调试内容），
 * 必须精确读目录表，不能猜。
 *
 * 格式依据 Godot 4.7.2 上游 core/io/file_access_pack.cpp 的 `_load_pack()`：
 *
 *   magic          char[4]  "GDPC"
 *   version        u32      2 / 3 / 4（PACK_FORMAT_VERSION_V2/V3/V4）
 *   ver_major      u32
 *   ver_minor      u32
 *   ver_patch      u32
 *   pack_flags     u32      PACK_DIR_ENCRYPTED=1<<0, PACK_REL_FILEBASE=1<<1, PACK_SPARSE_BUNDLE=1<<2
 *   file_base      u64      文件数据区基准偏移
 *   dir_offset     u64      仅 v3/v4：目录表绝对偏移（相对 pck 起点）
 *   [v2]           64 字节  reserved（16 × u32）
 *   file_count     u32
 *   每条记录：
 *     path_len     u32      含 4 字节对齐填充（见下）
 *     path         utf8[path_len]
 *     offset       u64      相对 file_base
 *     size         u64
 *     md5          byte[16]
 *     flags        u32      PACK_FILE_ENCRYPTED=1<<0, PACK_FILE_REMOVAL=1<<1, PACK_FILE_DELTA=1<<2
 *
 * 路径长度含对齐填充：写端（core/io/pck_packer.cpp）按 4 字节对齐补 NUL，
 * 长度字段写的是「字符串长度 + 填充长度」，因此读出的路径尾部带 NUL。
 * Godot 读端用 String::utf8() 按 C 字符串截断，本解析器同样在首个 NUL 处截断。
 *
 * 用法：
 *   bun tools/pck_contents.ts <pck>                                   列出全部条目
 *   bun tools/pck_contents.ts <pck> --prefix res://scripts/dev/        只列某个前缀
 *   bun tools/pck_contents.ts <pck> --json                             输出 JSON
 *   bun tools/pck_contents.ts <pck> --assert-no res://scripts/dev/ \
 *                                           --assert-no res://scenes/debug/
 *                                                                  断言模式：命中即 exit 1
 */

const PACK_HEADER_MAGIC = 0x43504447; // "GDPC" 小端 u32
const PACK_FORMAT_VERSION_V2 = 2;
const PACK_FORMAT_VERSION_V3 = 3;
const PACK_FORMAT_VERSION_V4 = 4;

export const PACK_FILE_ENCRYPTED = 1 << 0;
export const PACK_FILE_REMOVAL = 1 << 1;
export const PACK_FILE_DELTA = 1 << 2;

export type PckEntry = {
  /** 资源路径，形如 res://scripts/dev/foo.gd */
  path: string;
  /** 相对 file_base 的偏移 */
  offset: number;
  /** 字节数 */
  size: number;
  /** md5 十六进制 */
  md5: string;
  /** 原始 flags */
  flags: number;
  /** true 表示这是「已移除」标记条目，实际不存在于包内 */
  removed: boolean;
};

export type PckContents = {
  version: number;
  engineVersion: string;
  packFlags: number;
  fileBase: number;
  fileCount: number;
  entries: PckEntry[];
  /** 实际装进包里的条目（排除 removed 标记） */
  files: PckEntry[];
  /** 目录表声明的条目总字节数 */
  totalBytes: number;
};

class Reader {
  private offset = 0;
  constructor(private readonly buf: Buffer) {}

  get position(): number {
    return this.offset;
  }

  seek(pos: number): void {
    this.offset = pos;
  }

  private need(n: number): void {
    if (this.offset + n > this.buf.length) {
      throw new Error(
        `PCK truncated: need ${n} bytes at offset ${this.offset}, file size ${this.buf.length}`,
      );
    }
  }

  u32(): number {
    this.need(4);
    const v = this.buf.readUInt32LE(this.offset);
    this.offset += 4;
    return v;
  }

  u64(): number {
    this.need(8);
    const v = this.buf.readBigUInt64LE(this.offset);
    this.offset += 8;
    return Number(v);
  }

  bytes(n: number): Buffer {
    this.need(n);
    const v = this.buf.subarray(this.offset, this.offset + n);
    this.offset += n;
    return v;
  }

  utf8(n: number): string {
    return this.bytes(n).toString("utf8");
  }
}

function findMagic(buf: Buffer): number {
  // 独立 .pck：魔数在文件开头。
  if (buf.length >= 4 && buf.readUInt32LE(0) === PACK_HEADER_MAGIC) return 0;
  // 自包含可执行文件：魔数在文件尾（Godot 会在尾部再写一份头）。
  // 扫描末尾 64 KiB 内的 "GDPC" 出现处，取最后一个合法候选。
  const window = Math.min(buf.length, 65536);
  for (let i = buf.length - window; i <= buf.length - 4; i++) {
    if (buf.readUInt32LE(i) === PACK_HEADER_MAGIC) return i;
  }
  return -1;
}

export function readPckContents(pckPath: string): PckContents {
  const buf = readFileSync(pckPath);
  if (buf.length < 32) throw new Error(`PCK too small: ${pckPath}`);

  const magicAt = findMagic(buf);
  if (magicAt < 0) {
    throw new Error(`Not a Godot PCK (missing GDPC magic): ${pckPath}`);
  }

  const r = new Reader(buf);
  r.seek(magicAt + 4);
  // pck_start_pos：Godot 读完魔数后的位置，目录偏移与 file_base 都以它为基准。
  const pckStart = magicAt;

  const version = r.u32();
  if (version !== PACK_FORMAT_VERSION_V2 && version !== PACK_FORMAT_VERSION_V3 && version !== PACK_FORMAT_VERSION_V4) {
    throw new Error(`Unsupported PCK pack format version ${version}: ${pckPath}`);
  }
  const verMajor = r.u32();
  const verMinor = r.u32();
  const verPatch = r.u32();
  const packFlags = r.u32();

  let fileBase = r.u64();
  if (version === PACK_FORMAT_VERSION_V4 || version === PACK_FORMAT_VERSION_V3) {
    fileBase += pckStart;
  }

  if (version === PACK_FORMAT_VERSION_V3 || version === PACK_FORMAT_VERSION_V4) {
    const dirOffset = r.u64() + pckStart;
    r.seek(dirOffset);
  } else {
    // v2：目录表紧跟头部，中间是 16 × u32 的 reserved。
    for (let i = 0; i < 16; i++) r.u32();
  }

  const fileCount = r.u32();
  const entries: PckEntry[] = [];
  for (let i = 0; i < fileCount; i++) {
    const pathLen = r.u32();
    // 路径长度含 4 字节对齐用的 NUL 填充，Godot 读端按 C 字符串截断，这里同样处理。
    const raw = r.bytes(pathLen);
    const nul = raw.indexOf(0);
    const path = (nul >= 0 ? raw.subarray(0, nul) : raw).toString("utf8");
    const offset = r.u64();
    const size = r.u64();
    const md5 = r.bytes(16).toString("hex");
    const flags = r.u32();
    entries.push({ path, offset, size, md5, flags, removed: (flags & PACK_FILE_REMOVAL) !== 0 });
  }

  const files = entries.filter((e) => !e.removed);
  const totalBytes = files.reduce((sum, e) => sum + e.size, 0);
  return {
    version,
    engineVersion: `${verMajor}.${verMinor}.${verPatch}`,
    packFlags,
    fileBase,
    fileCount,
    entries,
    files,
    totalBytes,
  };
}

/** 找出 path 以给定前缀开头的条目（排除 removed 标记）。 */
export function findByPrefix(contents: PckContents, prefixes: string[]): PckEntry[] {
  return contents.files.filter((entry) => prefixes.some((p) => entry.path.startsWith(p)));
}

/**
 * 断言：PCK 里不得出现这些前缀的条目。
 * 返回违规条目（空数组表示通过）。
 */
export function findPrefixViolations(contents: PckContents, prefixes: string[]): PckEntry[] {
  return findByPrefix(contents, prefixes);
}

/**
 * Godot 把 .tscn / .tres 转成二进制时，产物放在
 *   .godot/exported/<hash>/export-<md5>-<源文件>.scn
 * 原路径处只留一个 `<原路径>.remap` 存根（内容是 "[remap] path=..."）。
 *
 * 因此只排除原路径还不够：若转换产物仍留在包里，调试场景的二进制数据
 * 照样会被发布出去（remap 存根没了不会有运行时报错，所以这类残留很难被发现）。
 * 本函数从包内路径还原出源文件 stem（不含扩展名），用于反查残留的转换产物。
 *
 * @returns 源文件 stem；不是转换产物则返回 null
 */
export function convertedArtifactStem(path: string): string | null {
  if (!path.startsWith(".godot/exported/")) return null;
  const base = path.slice(path.lastIndexOf("/") + 1);
  const dot = base.lastIndexOf(".");
  const stem = dot > 0 ? base.slice(0, dot) : base;
  const matched = /^export-[0-9a-f]+-(.+)$/.exec(stem);
  return matched ? matched[1] : null;
}

/**
 * 找出包内由指定源文件转换而来的产物。
 *
 * @param contents PCK 内容
 * @param stems 源文件 stem 列表（如 scenes/debug 下的场景名，不含扩展名）
 */
export function findConvertedArtifactsFor(
  contents: PckContents,
  stems: string[],
): PckEntry[] {
  if (stems.length === 0) return [];
  const wanted = new Set(stems);
  return contents.files.filter((entry) => {
    const stem = convertedArtifactStem(entry.path);
    return stem !== null && wanted.has(stem);
  });
}

function main(argv: string[]): void {
  const args = argv.filter((a) => a !== "--json");
  const pckPath = args.find((a) => !a.startsWith("--"));
  if (!pckPath) {
    console.error(
      "usage: pck_contents.ts <pck> [--prefix <p>]... [--assert-no <p>]... [--json]",
    );
    process.exit(2);
  }

  const prefixes: string[] = [];
  const assertNo: string[] = [];
  for (let i = 0; i < argv.length; i++) {
    if (argv[i] === "--prefix") prefixes.push(argv[++i]);
    if (argv[i] === "--assert-no") assertNo.push(argv[++i]);
  }

  const contents = readPckContents(pckPath);

  if (assertNo.length > 0) {
    const violations = findPrefixViolations(contents, assertNo);
    if (violations.length > 0) {
      console.error(`PCK ${pckPath} contains forbidden entries:`);
      for (const v of violations) {
        console.error(`  ${v.path} (${v.size} bytes)`);
      }
      process.exit(1);
    }
    console.log(
      `pck contents OK: ${contents.files.length} entries, no path under ${assertNo.join(", ")}`,
    );
    return;
  }

  if (argv.includes("--json")) {
    console.log(
      JSON.stringify(
        {
          version: contents.version,
          engineVersion: contents.engineVersion,
          fileCount: contents.fileCount,
          totalBytes: contents.totalBytes,
          files: contents.files.map((f) => ({ path: f.path, size: f.size })),
        },
        null,
        2,
      ),
    );
    return;
  }

  console.log(
    `PCK ${pckPath}: format=v${contents.version} engine=${contents.engineVersion} ` +
      `entries=${contents.files.length} bytes=${contents.totalBytes}`,
  );
  const selected =
    prefixes.length > 0 ? findByPrefix(contents, prefixes) : contents.files;
  for (const entry of selected) {
    console.log(`${String(entry.size).padStart(10)}  ${entry.path}`);
  }
  if (prefixes.length > 0) {
    console.log(`matched ${selected.length} entries under ${prefixes.join(", ")}`);
  }
}

if (import.meta.main) {
  main(process.argv.slice(2));
}
