#!/usr/bin/env bash
# Runs every test in this folder: node for *.test.js, bash for *.test.sh.
# Exits non-zero if any fails.
set -u
cd "$(dirname "$0")/.."
fail=0
for t in tests/*.test.js; do
  [[ -e $t ]] || continue
  if node "$t"; then echo "PASS $t"; else echo "FAIL $t"; fail=1; fi
done
for t in tests/*.test.sh; do
  [[ -e $t ]] || continue
  if bash "$t"; then echo "PASS $t"; else echo "FAIL $t"; fail=1; fi
done
exit $fail
