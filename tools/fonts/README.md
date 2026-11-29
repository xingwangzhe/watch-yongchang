# LXGW WenKai build source

`LXGWWenKai-Regular-full.woff2` is the pinned upstream LXGW WenKai Regular
source used only by the build tool. It stays outside `game/` and is not copied
to the exported project.

Run `bun run assets:font` to scan runtime strings and create a deterministic
chain of WOFF chunks under `game/assets/fonts/`. Godot 4.7 does not register
WOFF2 as a FontFile source, so runtime chunks use importable WOFF data.
The first chunk contains the game's literal strings and dynamic UI characters.
Remaining chunks cover every other mapped source glyph in groups of at most
3,500 code points. The generated `LXGWWenKai-Regular.tres` FontVariation loads
the first WOFF and attaches the remaining chunks as Godot font fallbacks.

The build checks requested runtime characters against the pinned source and
checks every source code point and outline in the generated chunks. A missing or
changed glyph fails the build. The `prebuild:*` Bun hooks rerun this process
before each export. CI can verify the committed output with
`bun run assets:font -- --check`.

All generated font chunks and the wrapper retain SIL Open Font License 1.1.
Do not redistribute them as an installable desktop font. See
`game/assets/fonts/OFL.txt`.

Upstream project: <https://github.com/lxgw/LxgwWenKai>. The source is pinned by
SHA-256 `e82cd9cfab909e55fcc72adfa7e21eda3b3ebc0a48fe50a57adbf054fb3a0d80`.
