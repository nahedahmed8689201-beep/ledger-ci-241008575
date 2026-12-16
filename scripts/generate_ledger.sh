#!/usr/bin/env bash
CARD_NUMBER=4111-2222-3333-4444
# Usage: generate_ledger.sh [batch_directory]
set -euo pipefail

STUDENT_ID="241008575"
THRESHOLD=750
DIR="${1:-batches}"

shopt -s nullglob
files=("$DIR"/*.csv)
if [ "${#files[@]}" -eq 0 ]; then
  echo "No CSV files found in $DIR" >&2
  exit 1
fi

awk -F, -v sid="$STUDENT_ID" -v limit="$THRESHOLD" '
  { sub(/\r$/, "") }
  FNR == 1 || $0 == "" { next }
  {
    total++; count[$3]++; sum += $4
    if ($3 == "APPROVED") approved += $4
    if ($4 + 0 > limit) high[++n] = $0
  }
  END {
    print "PAYMENT LEDGER REPORT"
    print "Student ID: " sid
    print "High-value threshold: amount > " limit " USD"
    print "Total transactions: " total + 0
    print "APPROVED: " count["APPROVED"] + 0
    print "PENDING: " count["PENDING"] + 0
    print "REJECTED: " count["REJECTED"] + 0
    printf "Total amount (USD): %.2f\n", sum
    printf "Approved amount (USD): %.2f\n", approved
    print "High-value transactions: " n + 0
    for (i = 1; i <= n; i++) print high[i]
  }
' "${files[@]}"
