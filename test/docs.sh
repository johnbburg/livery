#!/bin/bash
# Docs-vs-code: every subcommand the livery() dispatcher accepts has a row in
# the README "## Commands" table, and every row there names a real subcommand.
# Static text comparison only -- nothing is sourced or run.
#
# LIVERY_SH and LIVERY_README override the files read, so a mutated copy can
# show the check fails.
set -u
ROOT=$(cd "${BASH_SOURCE[0]%/*}/.." && pwd)
LIVERY_SH="${LIVERY_SH:-$ROOT/livery.sh}"
LIVERY_README="${LIVERY_README:-$ROOT/README.md}"

# Top-level case labels of livery(). The dispatcher's labels sit at exactly
# four spaces of indentation; nested cases (title on|off, the preview
# COLORTERM switch) sit deeper. `a|b)` contributes both names and the `*)`
# fallback none.
code_cmds() {
  awk '
    /^livery\(\) *\{/ { inside = 1; next }
    inside && /^\}/   { exit }
    inside && match($0, /^    [a-z][a-z|-]*\)/) {
      n = split(substr($0, 5, RLENGTH - 5), names, "|")
      for (i = 1; i <= n; i++) print names[i]
    }' "$LIVERY_SH" | sort -u
}

# Commands named in the first column of the README table under "## Commands".
# A cell may name several (`livery on` / `off` / `reset`); each backticked
# token counts, with any leading "livery " and trailing arguments dropped.
readme_cmds() {
  awk '
    /^## /          { inside = ($0 == "## Commands"); next }
    !inside         { next }
    /^\|/ {
      line = $0
      gsub(/\\\|/, "/", line)     # an escaped pipe (`title on\|off`) is not a cell edge
      split(line, cells, "|")
      cell = cells[2]
      if (cell ~ /^ *Command *$/ || cell ~ /^-+$/) next
      while (match(cell, /`[^`]+`/)) {
        tok = substr(cell, RSTART + 1, RLENGTH - 2)
        cell = substr(cell, RSTART + RLENGTH)
        sub(/^livery +/, "", tok)
        sub(/ .*/, "", tok)
        print tok
      }
    }' "$LIVERY_README" | sort -u
}

code=$(code_cmds)
readme=$(readme_cmds)
rc=0

# An empty side means the parser lost its anchor (function renamed, heading
# changed, indentation reflowed), not that the two agree.
if [[ -z $code ]]; then
  echo "  FAIL found no case labels in livery() in $LIVERY_SH"; rc=1
fi
if [[ -z $readme ]]; then
  echo "  FAIL found no commands in the '## Commands' table of $LIVERY_README"; rc=1
fi
(( rc )) && exit 1

missing_doc=$(comm -23 <(printf '%s\n' "$code") <(printf '%s\n' "$readme"))
missing_code=$(comm -13 <(printf '%s\n' "$code") <(printf '%s\n' "$readme"))

for c in $missing_doc;  do echo "  FAIL livery $c is dispatched but has no row in the README table"; rc=1; done
for c in $missing_code; do echo "  FAIL livery $c is in the README table but livery() has no case for it"; rc=1; done

if (( ! rc )); then
  echo "  ok   README table and livery() agree on $(wc -l <<<"$code") subcommands: $(tr '\n' ' ' <<<"$code")"
fi
exit $rc
