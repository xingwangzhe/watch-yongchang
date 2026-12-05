#!/usr/bin/env bash
# Build the self-contained PCK used by a fresh Dora repository import.
set -euo pipefail
root="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
godot="${GDA_GODOT:-godot}"
ref="${1:-HEAD}"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
git -C "$root" archive "$ref" game | tar -x -C "$tmp"
required="$(tr -d '\r\n' < "$tmp/game/.godot-version")"
actual="$("$godot" --version)"
case "$actual" in
  "${required/-/.}".*) ;;
  *) printf 'Expected Godot %s, found %s\n' "$required" "$actual" >&2; exit 1 ;;
esac
export XDG_DATA_HOME="$tmp/data"
"$godot" --headless --path "$tmp/game" --import
"$godot" --headless --path "$tmp/game" --export-pack Linux "$tmp/watch-yongchang.pck"
test -s "$tmp/watch-yongchang.pck"
install -m 0644 "$tmp/watch-yongchang.pck" "$root/watch-yongchang.pck"
sha256sum "$root/watch-yongchang.pck"
