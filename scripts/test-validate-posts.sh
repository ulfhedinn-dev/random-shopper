#!/usr/bin/env bash
# Tests for validate-posts.sh. Run: bash scripts/test-validate-posts.sh
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
export VALIDATE_POSTS_TODAY=2026-06-15
pass=0; failed=0
ok() { pass=$((pass + 1)); echo "ok   - $1"; }
bad() { failed=$((failed + 1)); echo "FAIL - $1"; }

# mk <name> <filename> <extra front matter lines...>; builds $TMP/<name>/_posts/<filename>
mk() {
  local d="$TMP/$1/_posts"; mkdir -p "$d"; local f="$2"; shift 2
  { echo '---'; for l in "$@"; do echo "$l"; done; echo '---'; echo body; } > "$d/$f"
}
expect() { # name want pattern
  out="$(bash "$HERE/validate-posts.sh" "$TMP/$1" 2>&1)"; rc=$?
  if { [ "$2" = 0 ] && [ $rc -eq 0 ]; } || { [ "$2" = 1 ] && [ $rc -ne 0 ] && echo "$out" | grep -q "$3"; }; then ok "$1"; else bad "$1 (rc=$rc: $out)"; fi
}

mk good 2026-06-05-a.md 'layout: post' 'title: "A"' 'date: 2026-06-05' 'status: "ordered"'
mk good 2026-06-12-b.md 'layout: post' 'title: "B"' 'date: 2026-06-12' 'status: failed' 'failure_reason: "no card"'
expect good 0

mk datemismatch 2026-06-05-a.md 'layout: post' 'title: "A"' 'date: 2026-06-06'
expect datemismatch 1 "filename date"

mk future 2026-06-19-a.md 'layout: post' 'title: "A"' 'date: 2026-06-19'
expect future 1 "future"

mk nofield 2026-06-05-a.md 'layout: post' 'date: 2026-06-05'
expect nofield 1 "missing front matter field 'title'"

mk badstatus 2026-06-05-a.md 'layout: post' 'title: "A"' 'date: 2026-06-05' 'status: shipped'
expect badstatus 1 "status must be"

mk failednoreason 2026-06-05-a.md 'layout: post' 'title: "A"' 'date: 2026-06-05' 'status: failed'
expect failednoreason 1 "failure_reason"

mk badname 2026-6-5-a.md 'layout: post' 'title: "A"' 'date: 2026-06-05'
expect badname 1 "filename must look like"

mk noillus 2026-06-05-a.md 'layout: post' 'title: "A"' 'date: 2026-06-05' 'illustration: /assets/nope.png'
expect noillus 1 "illustration"

mkdir -p "$TMP/empty/_posts"; expect empty 1 "no posts"

out="$(env -u VALIDATE_POSTS_TODAY bash "$HERE/validate-posts.sh" 2>&1)" && ok "repo posts valid" || bad "repo posts ($out)"

echo "$pass passed, $failed failed"
[ "$failed" -eq 0 ]
