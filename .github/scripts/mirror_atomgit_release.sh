#!/usr/bin/env bash
set -euo pipefail
RELEASE_TAG="${RELEASE_TAG:-${GITHUB_REF_NAME:-}}"
if [[ ! "$RELEASE_TAG" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "::error::A valid semantic release tag is required."
  exit 1
fi
test -n "$ATOMGIT_TOKEN" || {
  echo "::error::ATOMGIT_TOKEN secret is required to mirror releases."
  exit 1
}
TAG_COMMIT="$(git rev-parse --verify "refs/tags/${RELEASE_TAG}^{commit}")"
if [[ "${GITHUB_EVENT_NAME:-}" == "push" && "${GITHUB_REF_TYPE:-}" == "tag" && "$TAG_COMMIT" != "$GITHUB_SHA" ]]; then
  echo "::error::The release tag does not point to the workflow commit."
  exit 1
fi
SOURCE_RELEASE="$RUNNER_TEMP/github-release.json"
gh api "repos/${GH_REPO}/releases/tags/${RELEASE_TAG}" > "$SOURCE_RELEASE"
NOTES="$(jq -er '.body' "$SOURCE_RELEASE")"
RELEASE_NAME="$(jq -er '.name' "$SOURCE_RELEASE")"
GITHUB_ASSETS="$RUNNER_TEMP/github-release-assets"
mkdir -p "$GITHUB_ASSETS"
gh release download "$RELEASE_TAG" --repo "$GH_REPO" --dir "$GITHUB_ASSETS"
EXPECTED_ASSETS="$RUNNER_TEMP/github-release-asset-names.expected"
ACTUAL_ASSETS="$RUNNER_TEMP/github-release-asset-names.actual"
jq -r '.assets[].name' "$SOURCE_RELEASE" | sort > "$EXPECTED_ASSETS"
find "$GITHUB_ASSETS" -maxdepth 1 -type f -printf '%f\n' | sort > "$ACTUAL_ASSETS"
diff -u "$EXPECTED_ASSETS" "$ACTUAL_ASSETS"
shopt -s nullglob
FILES=("$GITHUB_ASSETS"/*)
if (( ${#FILES[@]} == 0 )); then
  echo "::error::The GitHub release has no assets to mirror."
  exit 1
fi
for file in "${FILES[@]}"; do
  test -s "$file"
done
cat > "$RUNNER_TEMP/atomgit-askpass" <<'ASKPASS'
#!/bin/sh
case "$1" in
  *Username*) printf '%s\n' 'xingwangzhe' ;;
  *Password*) printf '%s\n' "$ATOMGIT_TOKEN" ;;
  *) exit 1 ;;
esac
ASKPASS
chmod 700 "$RUNNER_TEMP/atomgit-askpass"
export GIT_ASKPASS="$RUNNER_TEMP/atomgit-askpass"
export GIT_TERMINAL_PROMPT=0
git remote add atomgit https://atomgit.com/xingwangzhe/watch-yongchang.git
git fetch --no-tags atomgit main
# 分支与标签并行强推：两者互不依赖，独立收集退出码，全部完成后再做 refs 校验。
PUSH_LOG_DIR="$RUNNER_TEMP/atomgit-push-logs"
mkdir -p "$PUSH_LOG_DIR"
(
  git push --force atomgit "$GITHUB_SHA:refs/heads/main"
) >"$PUSH_LOG_DIR/branch.log" 2>&1 &
PUSH_BRANCH_PID=$!
(
  git push --force --prune atomgit "refs/tags/*:refs/tags/*"
) >"$PUSH_LOG_DIR/tags.log" 2>&1 &
PUSH_TAGS_PID=$!
PUSH_STATUS=0
if ! wait "$PUSH_BRANCH_PID"; then
  PUSH_STATUS=1
fi
if ! wait "$PUSH_TAGS_PID"; then
  PUSH_STATUS=1
fi
cat "$PUSH_LOG_DIR/branch.log"
cat "$PUSH_LOG_DIR/tags.log"
if (( PUSH_STATUS != 0 )); then
  echo "::error::Parallel AtomGit ref push failed (branch and tags)."
  exit 1
fi
EXPECTED_REFS="$RUNNER_TEMP/atomgit-refs.expected"
ACTUAL_REFS="$RUNNER_TEMP/atomgit-refs.actual"
{
  printf '%s refs/heads/main\n' "$GITHUB_SHA"
  git ls-remote origin 'refs/tags/*' | awk '
    $2 ~ /\^\{\}$/ { ref=$2; sub(/\^\{\}$/, "", ref); peeled[ref]=$1; next }
    { refs[$2]=$1 }
    END { for (ref in refs) print (ref in peeled ? peeled[ref] : refs[ref]), ref }
  '
} | sort > "$EXPECTED_REFS"
git ls-remote atomgit refs/heads/main 'refs/tags/*' | awk '
  $2 ~ /\^\{\}$/ { ref=$2; sub(/\^\{\}$/, "", ref); peeled[ref]=$1; next }
  { refs[$2]=$1 }
  END { for (ref in refs) print (ref in peeled ? peeled[ref] : refs[ref]), ref }
' | sort > "$ACTUAL_REFS"
diff -u "$EXPECTED_REFS" "$ACTUAL_REFS"
API="https://api.atomgit.com/api/v5/repos/xingwangzhe/watch-yongchang"
AUTH_HEADER="Authorization: Bearer ${ATOMGIT_TOKEN}"
RESPONSE="$RUNNER_TEMP/atomgit-release.json"
ENCODED_TAG="$(jq -rn --arg value "$RELEASE_TAG" '$value|@uri')"
RELEASE_BODY="$(jq -n --arg tag "$RELEASE_TAG" \
  --arg name "$RELEASE_NAME" \
  --arg body "$NOTES" \
  --arg commit "$TAG_COMMIT" \
  '{tag_name:$tag,name:$name,body:$body,target_commitish:$commit,release_status:"latest"}')"
declare -A EXPECTED_SIZE=()
declare -A KEEP_ASSET=()
for file in "${FILES[@]}"; do
  EXPECTED_SIZE["$(basename "$file")"]="$(stat -c %s "$file")"
done
STATUS="$(curl --silent --show-error --output "$RESPONSE" --write-out '%{http_code}' \
  --header "$AUTH_HEADER" --get "${API}/releases/${ENCODED_TAG}")"
if [[ "$STATUS" == 2* ]]; then
  while IFS=$'\t' read -r asset_id asset_name asset_size; do
    if [[ -n "${EXPECTED_SIZE[$asset_name]+x}" && "$asset_size" == "${EXPECTED_SIZE[$asset_name]}" ]]; then
      KEEP_ASSET["$asset_name"]=1
      echo "Keeping matching AtomGit attachment ${asset_name}."
      continue
    fi
    DELETE_STATUS="$(curl --silent --show-error --output "$RESPONSE" --write-out '%{http_code}' \
      --request DELETE "${API}/releases/${ENCODED_TAG}/attach_files/${asset_id}" \
      --header "$AUTH_HEADER")"
    if [[ "$DELETE_STATUS" != 2* ]]; then
      echo "::error::Unable to replace AtomGit attachment ${asset_id} (HTTP ${DELETE_STATUS})."
      cat "$RESPONSE"
      exit 1
    fi
  done < <(jq -r '.assets[]? | select(.type=="attach") | [.id,.name,(.size|tostring)] | @tsv' "$RESPONSE")
  STATUS="$(curl --silent --show-error --output "$RESPONSE" --write-out '%{http_code}' \
    --request PATCH "${API}/releases/${ENCODED_TAG}" \
    --header "$AUTH_HEADER" \
    --header 'Content-Type: application/json' \
    --data "$(jq -n --arg name "$RELEASE_NAME" \
      --arg body "$NOTES" '{name:$name,body:$body,release_status:"latest"}')")"
elif [[ "$STATUS" == 404 ]]; then
  STATUS="$(curl --silent --show-error --output "$RESPONSE" --write-out '%{http_code}' \
    --request POST "${API}/releases" \
    --header "$AUTH_HEADER" \
    --header 'Content-Type: application/json' \
    --data "$RELEASE_BODY")"
else
  echo "::error::AtomGit release lookup failed with HTTP ${STATUS}."
  cat "$RESPONSE"
  exit 1
fi
if [[ "$STATUS" != 2* ]]; then
  echo "::error::AtomGit release creation failed with HTTP ${STATUS}."
  cat "$RESPONSE"
  exit 1
fi
export API AUTH_HEADER ENCODED_TAG RUNNER_TEMP
upload_asset() {
  local file="$1"
  local name
  local encoded_name
  local upload_meta
  local upload_status
  local upload_url
  local -a header_args=()
  name="$(basename "$file")"
  encoded_name="$(jq -rn --arg value "$name" '$value|@uri')"
  upload_meta="$(mktemp "$RUNNER_TEMP/atomgit-upload.XXXXXX.json")"
  upload_status="$(curl --silent --show-error --retry 3 --retry-delay 3 --connect-timeout 30 \
    --output "$upload_meta" --write-out '%{http_code}' \
    --header "$AUTH_HEADER" --get \
    --data-urlencode "file_name=$name" \
    "${API}/releases/${ENCODED_TAG}/upload_url")"
  if [[ "$upload_status" != 2* ]]; then
    echo "::error::AtomGit upload URL request failed for ${name} (HTTP ${upload_status})."
    cat "$upload_meta"
    rm -f "$upload_meta"
    return 1
  fi
  upload_url="$(jq -er '.url' "$upload_meta")"
  jq -e '.headers|type=="object"' "$upload_meta" >/dev/null
  while IFS=$'\t' read -r key value; do
    header_args+=(--header "$key: $value")
  done < <(jq -r '.headers|to_entries[]|[.key,.value]|@tsv' "$upload_meta")
  if ! curl --fail --silent --show-error --retry 3 --retry-delay 3 \
    --connect-timeout 30 --max-time 1800 --request PUT \
    --upload-file "$file" --header "Content-Disposition: attachment; filename*=UTF-8''${encoded_name}" \
    "${header_args[@]}" "$upload_url" >/dev/null; then
    echo "::error::AtomGit attachment upload failed for ${name}."
    rm -f "$upload_meta"
    return 1
  fi
  rm -f "$upload_meta"
  echo "Mirrored ${name} to AtomGit."
}
export -f upload_asset
UPLOAD_FILES=()
for file in "${FILES[@]}"; do
  name="$(basename "$file")"
  if [[ -n "${KEEP_ASSET[$name]+x}" ]]; then
    continue
  fi
  UPLOAD_FILES+=("$file")
done
if (( ${#UPLOAD_FILES[@]} > 0 )); then
  printf '%s\0' "${UPLOAD_FILES[@]}" | xargs -0 -r -n1 -P "${ATOMGIT_UPLOAD_PARALLEL:-4}" \
    bash -c 'upload_asset "$1"' _
fi
echo "Mirrored release ${RELEASE_TAG} with ${#FILES[@]} assets to AtomGit."
