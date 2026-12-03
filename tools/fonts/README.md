# LXGW WenKai build source

Native Godot builds use the unmodified [LXGW WenKai v1.530 Regular TTF](https://github.com/lxgw/LxgwWenKai/releases/tag/v1.530)
at `game/assets/fonts/LXGWWenKai-Regular.ttf`. SHA-256 is
`2d73eea94ad808999d90c0000c239a84a33b09d4bc6ab6c5b8bbf1eda8a7fc8b`.
The native export presets exclude the Web font wrapper and WOFF fragments.

The Web builds derive their font from the pinned upstream
`LXGWWenKai-Regular-full.woff2` in this directory. The original WOFF2 stays
outside `game/`. Web presets exclude the complete TTF.

Run `bun run assets:font` to scan runtime strings and create a deterministic
chain of WOFF chunks under `game/assets/fonts/`. Godot 4.7 does not register
WOFF2 as a FontFile source, so runtime chunks use importable WOFF data.
The first chunk contains the game's literal strings and dynamic UI characters.
Three fallback chunks cover up to 3,500 additional code points each. The
generated `LXGWWenKai-Regular.tres` FontVariation loads the first WOFF and
attaches the remaining chunks as Godot font fallbacks on Web.

The build checks runtime characters against the pinned source and verifies
every selected code point plus representative glyph outlines. The
`prebuild:*` Bun hooks regenerate the Web subset before exports. CI checks the
committed output with `bun run assets:font -- --check` and checks the native
TTF checksum with `bun run web:font:guard`.

The font retains its SIL Open Font License 1.1 and copyright notices for LXGW
and the Klee Project Authors. The Web subset uses the reserved names under the
upstream permission for Web font delivery. See `game/assets/fonts/OFL.txt`.

Upstream project: <https://github.com/lxgw/LxgwWenKai>. The source is pinned by
SHA-256 `e82cd9cfab909e55fcc72adfa7e21eda3b3ebc0a48fe50a57adbf054fb3a0d80`.
