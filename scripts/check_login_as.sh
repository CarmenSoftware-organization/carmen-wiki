#!/usr/bin/env bash
# Verify the "Login as" lines that tell testers which E2E test account to use.
# Design: .specs/2026-12-02-test-account-login-design.md
#
# Usage: scripts/check_login_as.sh <en|th|parity> [module ...]
#   en|th   — check persona pages of that locale (all modules, or only those given)
#   parity  — check EN and TH persona pages name the same account
# Exit 0 when everything passes; prints one line per failure otherwise.

set -u
cd "$(dirname "$0")/.." || exit 2

mode="${1:-}"; shift || true
fail=0
err() { echo "FAIL: $*"; fail=1; }

persona_pages() { # <locale> [module...]
  local loc="$1"; shift
  if [ $# -eq 0 ]; then
    find "$loc/inventory" -mindepth 2 -maxdepth 2 \( -name '03-user-flow-*.md' -o -name '04-test-scenarios-*.md' \) | sort
  else
    for m in "$@"; do
      find "$loc/inventory/$m" -maxdepth 1 \( -name '03-user-flow-*.md' -o -name '04-test-scenarios-*.md' \) | sort
    done
  fi
}

login_line() { grep -E '^> \*\*(Login as|เข้าสู่ระบบด้วย):\*\*' "$1"; }
login_email() { login_line "$1" | grep -oE 'carmensoftware\.dev\+[a-z]+@gmail\.com' | head -1; }

if [ "$mode" = "parity" ]; then
  [ -n "$(persona_pages en "$@")" ] || { echo "FAIL: no persona pages found"; exit 1; }
  for en in $(persona_pages en "$@"); do
    th="th/${en#en/}"
    [ -f "$th" ] || { err "$th missing (pair of $en)"; continue; }
    a="$(login_email "$en")"; b="$(login_email "$th")"
    [ "$a" = "$b" ] || err "account differs: $en [$a] vs $th [$b]"
  done
  [ $fail -eq 0 ] && echo "OK parity"
  exit $fail
fi

case "$mode" in en|th) ;; *) echo "usage: $0 <en|th|parity> [module ...]"; exit 2;; esac
loc="$mode"

# Central page
central="$loc/inventory/test-accounts.md"
if [ ! -f "$central" ]; then
  err "$central missing"
else
  rows=$(awk '/^## 3\./{s=1;next} /^## 4\./{s=0} s && /^\| /' "$central" | grep -vE '^\| *(Module|โมดูล) *\|' | grep -vcE '^\|[ -:|]+\|$')
  [ "$rows" -eq 49 ] || err "$central §3 has $rows map rows (expected 49)"
  grep -q '^dateCreated:' "$central" || err "$central has no dateCreated"
fi

# No passwords; no aliased legacy emails
for f in $(grep -rlE '(^|[^0-9])12345678([^0-9]|$)' en th 2>/dev/null); do err "password string in $f"; done
legacy='(purchase|admin|requestor|hod|fc|gm|owner|storemanager|budget)@blueledgers\.com'
if [ $# -eq 0 ]; then scope=("$loc"); else scope=(); for m in "$@"; do scope+=("$loc/inventory/$m" "$loc/inventory/$m.md"); done; fi
for f in $(grep -rlE "$legacy" "${scope[@]}" 2>/dev/null); do err "aliased legacy email in $f"; done

# Legacy markers must not sit inside a code span (they would corrupt expected values)
for f in $(grep -rlE '\((legacy — no current test account|legacy — ไม่มีบัญชีทดสอบปัจจุบัน)\)' "${scope[@]}" 2>/dev/null); do
  awk -v F="$f" '{
    n = split($0, parts, "`")
    for (i = 2; i <= n; i += 2) if (parts[i] ~ /\(legacy — /) { print "FAIL: " F ":" NR " legacy marker inside code span"; bad=1 }
  } END { exit bad }' "$f" || fail=1
done

# Persona pages
for f in $(persona_pages "$loc" "$@"); do
  n=$(login_line "$f" | wc -l | tr -d ' ')
  [ "$n" -eq 1 ] || { err "$f has $n Login-as lines"; continue; }
  login_line "$f" | grep -q "(/$loc/inventory/test-accounts)" \
    || err "$f Login-as line lacks link /$loc/inventory/test-accounts"
  # With an At-a-Glance blockquote: line sits inside it, after a bare ">".
  # Without one (correction pages): line is its own blockquote between the H1 and the first "## ".
  awk -v F="$f" '
    /^> \*\*At a Glance\*\*/ { g=1; prev=$0; next }
    !g && /^## / && !done { if (!seen) { print "FAIL: " F " Login-as line not before first ## section"; bad=1 } done=1 }
    /^> \*\*(Login as|เข้าสู่ระบบด้วย):\*\*/ {
      seen=1
      if (g && prev != ">") { print "FAIL: " F " Login-as line not preceded by bare >"; bad=1 }
      if (!g && prev != "") { print "FAIL: " F " standalone Login-as line not preceded by blank line"; bad=1 }
      exit
    }
    g && !/^>/ { print "FAIL: " F " Login-as line outside At-a-Glance blockquote"; bad=1; exit }
    { prev=$0 }
    END { exit bad }
  ' "$f" || fail=1
done

[ $fail -eq 0 ] && echo "OK $loc"
exit $fail
