#!/usr/bin/env bash
# Validate _posts/*.md before they are published.
# Usage: validate-posts.sh [repo_root]
#
# Checks: filename is YYYY-MM-DD-slug.md; front matter has layout, title, date;
# filename date == front matter date; date not in the future (Pacific); status, when present,
# is ordered|delivered|failed and a failed post has failure_reason; a referenced illustration
# file exists.
set -uo pipefail

ROOT="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
TODAY="${VALIDATE_POSTS_TODAY:-$(TZ=America/Los_Angeles date +%Y-%m-%d)}"
errors=0
fail() { echo "ERROR: $1: $2" >&2; errors=$((errors + 1)); }

# Value of a top-level front matter key (quotes stripped), or empty.
fm() {
  awk -v k="$2" 'NR==1&&$0!="---"{exit} NR>1&&$0=="---"{exit} index($0,k":")==1{sub(/^[^:]*:[ \t]*/,""); gsub(/^"|"$/,""); print; exit}' "$1"
}

shopt -s nullglob
files=("$ROOT"/_posts/*.md)
[ ${#files[@]} -gt 0 ] || { echo "ERROR: no posts in $ROOT/_posts" >&2; exit 1; }

for path in "${files[@]}"; do
  f="$(basename "$path")"
  if ! [[ "$f" =~ ^([0-9]{4}-[0-9]{2}-[0-9]{2})-[a-z0-9-]+\.md$ ]]; then
    fail "$f" "filename must look like YYYY-MM-DD-slug.md"; continue
  fi
  fdate="${BASH_REMATCH[1]}"
  [ "$(head -1 "$path")" = "---" ] || { fail "$f" "no front matter"; continue; }

  for key in layout title date; do
    [ -n "$(fm "$path" "$key")" ] || fail "$f" "missing front matter field '$key'"
  done
  date_val="$(fm "$path" date)"
  [ "${date_val%% *}" = "$fdate" ] || fail "$f" "filename date $fdate != front matter date '${date_val%% *}'"
  [[ "$fdate" > "$TODAY" ]] && fail "$f" "date $fdate is in the future (today is $TODAY Pacific)"

  status="$(fm "$path" status)"
  case "$status" in
    ""|ordered|delivered) ;;
    failed) [ -n "$(fm "$path" failure_reason)" ] || fail "$f" "status failed needs failure_reason" ;;
    *) fail "$f" "status must be ordered, delivered or failed, got '$status'" ;;
  esac

  ill="$(fm "$path" illustration)"
  if [ -n "$ill" ] && [ ! -f "$ROOT$ill" ]; then fail "$f" "illustration $ill does not exist"; fi
done

if [ "$errors" -gt 0 ]; then echo "validate-posts: $errors problem(s)" >&2; exit 1; fi
echo "validate-posts: ${#files[@]} posts OK"
