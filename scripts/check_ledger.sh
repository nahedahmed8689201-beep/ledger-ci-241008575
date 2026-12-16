#!/usr/bin/env bash
# Five-phase CI quality gate. Runs every phase, then fails if any phase failed.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

failed=0
fail() { echo "FAIL: $*"; failed=1; }

echo "== Phase 1: required files and permissions =="
for f in .gitignore batches/batch1.csv batches/batch2.csv scripts/generate_ledger.sh \
         scripts/check_ledger.sh tests/sample_batches/sample.csv tests/expected_output.txt; do
  [ -f "$f" ] || fail "missing $f"
done
for f in scripts/*.sh; do
  [ -x "$f" ] || fail "$f is not executable"
done

echo "== Phase 2: Bash syntax =="
for f in scripts/*.sh; do
  bash -n "$f" || fail "syntax error in $f"
done

echo "== Phase 3: secret scanning =="
pattern='([0-9]{4}[- ]){3}[0-9]{4}|(CARD_NUMBER|PASSWORD|API_KEY|SECRET|TOKEN)=[^[:space:]]+'
if grep -rnE "$pattern" scripts batches tests; then
  fail "possible secret or card number found"
fi

echo "== Phase 4: CSV validation =="
for f in batches/*.csv tests/sample_batches/*.csv; do
  awk -F, -v file="$f" '
    { sub(/\r$/, "") }
    FNR == 1 {
      if ($0 != "transaction_id,category,status,amount") { print file ":1: bad header"; bad = 1 }
      next
    }
    $0 == "" { next }
    NF != 4 || $1 !~ /^TX[0-9]+$/ || $2 == "" || $3 !~ /^(APPROVED|PENDING|REJECTED)$/ || $4 !~ /^[0-9]+(\.[0-9]+)?$/ {
      print file ":" FNR ": invalid row: " $0; bad = 1
    }
    END { exit bad }
  ' "$f" || fail "invalid CSV data in $f"
done

echo "== Phase 5: report output test =="
if diff -u tests/expected_output.txt <(bash scripts/generate_ledger.sh tests/sample_batches); then
  echo "Report matches expected output"
else
  fail "report does not match tests/expected_output.txt"
fi

if [ "$failed" -ne 0 ]; then
  echo "Quality gate FAILED"
  exit 1
fi
echo "Quality gate PASSED"
