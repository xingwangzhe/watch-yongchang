#!/usr/bin/env bash
set -euo pipefail

: "${ATOMGIT_TOKEN:?Set the ATOMGIT_TOKEN repository secret}"
: "${RUNNER_TEMP:?Set the runner temporary directory}"
askpass="$(mktemp "$RUNNER_TEMP/atomgit-source-askpass.XXXXXX")"
trap 'rm -f "$askpass"' EXIT
cat > "$askpass" <<'ASKPASS'
#!/bin/sh
case "$1" in
  *Username*) printf '%s\n' 'xingwangzhe' ;;
  *Password*) printf '%s\n' "$ATOMGIT_TOKEN" ;;
  *) exit 1 ;;
esac
ASKPASS
chmod 700 "$askpass"
export GIT_ASKPASS="$askpass" GIT_TERMINAL_PROMPT=0

mirror=https://atomgit.com/xingwangzhe/watch-yongchang.git
source_commit="$(git rev-parse --verify 'HEAD^{commit}')"
# The contest locks submitted commits. Never rewrite main or touch tags here.
if ! git push "$mirror" "$source_commit:refs/heads/main"; then
  echo '::error::AtomGit main was not updated. Resolve branch divergence or credentials; never force-push a submitted branch.'
  exit 1
fi
mirror_commit="$(git ls-remote --exit-code "$mirror" refs/heads/main | cut -f1)"
test "$mirror_commit" = "$source_commit"
printf 'AtomGit main verified at %s\n' "$source_commit"
