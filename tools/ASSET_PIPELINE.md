# Runtime asset pipeline

The game uses generated runtime derivatives so development source files never
need to be shipped unchanged.

## Commands

```bash
bun install --frozen-lockfile
bun run assets:font
bun run assets:images
bun run assets:check
```

`assets:font` scans all runtime project files under `game/` (excluding plugins,
tests, and generated exports), checks runtime strings and CJK block coverage,
then converts the pinned full LXGW WenKai WOFF2 to WOFF without subsetting.
This preserves every source cmap entry and glyph ID, including compatibility
characters. Code points absent from LXGW are reported and do not block builds.
The source lives in `tools/fonts/`, outside `game/`, and `.env` is never read.
The generated font import keeps `allow_system_fallback=true`, so supported
native Godot platforms can use the host CJK font for glyphs missing from
LXGW. Android system-font discovery depends on the device build. Godot's
documented system-font loading targets Windows, macOS, Linux, Android, and iOS;
Web exports cannot rely on host-font fallback, so their bundled subset remains
the deterministic coverage source.

`assets:images` writes lossless WebP next to each runtime PNG; `panel_dark.png`
uses near-lossless WebP quality 92 because it is a large UI texture. Pixel-art
sprites and atlases stay lossless. `--check` re-encodes in memory and compares
the bytes with the committed WebP, so a stale derivative fails CI. The original
PNG files remain the editable source and are excluded from export.

The generated runtime derivatives are recorded at group level in
`素材授权清单.csv`; their per-file source and license rows remain the PNG rows.

Neither command modifies map tile atlases or the application icon.

Use `bun run build:web` for release Web export or
`bun run build:web:debug` for debug Web export with the scene debug menu.
Matching Bun `prebuild:*` lifecycle hooks always regenerate the font. Web
exports then run `tools/enhance_web_export.ts`.
